// Copyright 2025 Radim Simanek
// License: MIT

import Foundation
import SwiftUI

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Wraps Apple's on-device Foundation Models framework. The model only ever
/// sees the compact analytics digest, never raw health records, and nothing
/// leaves the device.
@MainActor
final class HealthInsightsGenerator: ObservableObject {

    enum Availability {
        case available
        case unavailable(reason: String)

        var isAvailable: Bool {
            if case .available = self { return true }
            return false
        }
    }

    enum GenerationState: Equatable {
        case idle
        case generating
        case finished
        case failed(String)
    }

    @Published private(set) var state: GenerationState = .idle
    @Published private(set) var output: String = ""

    private var generationTask: Task<Void, Never>?

    private static let instructions = """
    You are a friendly health data analyst summarizing a user's own historical \
    health metrics, computed locally on their device.

    Rules you must follow:
    - Never diagnose conditions, never name diseases the user might have, and \
    never give medication or treatment advice.
    - Frame everything as observations about the data, not medical conclusions.
    - Be encouraging and concrete; reference actual numbers from the data.
    - Mention correlation findings as relationships in the data, noting that \
    correlation is not causation.

    Structure your answer as:
    1. A short overall summary paragraph (2-3 sentences).
    2. 3 to 5 notable observations as a bulleted list, each one sentence.
    3. A gentle one-sentence closing note encouraging healthy habits.
    """

    static func checkAvailability() -> Availability {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return .available
            case .unavailable(.deviceNotEligible):
                return .unavailable(reason: "This device doesn't support Apple Intelligence.")
            case .unavailable(.appleIntelligenceNotEnabled):
                return .unavailable(reason: "Apple Intelligence is turned off. Enable it in Settings to generate AI summaries.")
            case .unavailable(.modelNotReady):
                return .unavailable(reason: "The on-device model is still downloading. Try again in a little while.")
            case .unavailable:
                return .unavailable(reason: "The on-device model is currently unavailable.")
            }
        } else {
            return .unavailable(reason: "AI summaries require iOS 26 or later.")
        }
        #else
        return .unavailable(reason: "AI summaries require iOS 26 or later.")
        #endif
    }

    func generate(from digest: AnalyticsDigest) {
        cancel()
        output = ""
        state = .generating

        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let prompt = """
            Here is the user's health data summary:

            \(digest.renderedForAI())

            Write the summary now.
            """

            generationTask = Task {
                do {
                    let session = LanguageModelSession(instructions: Self.instructions)
                    let stream = session.streamResponse(to: prompt)
                    for try await partial in stream {
                        guard !Task.isCancelled else { return }
                        // Each element is a cumulative snapshot of the response.
                        self.output = partial.content
                    }
                    self.state = .finished
                } catch is CancellationError {
                    self.state = .idle
                } catch {
                    self.state = .failed(error.localizedDescription)
                }
            }
            return
        }
        #endif

        state = .failed("AI summaries are not supported on this device.")
    }

    func cancel() {
        generationTask?.cancel()
        generationTask = nil
        if state == .generating {
            state = .idle
        }
    }
}
