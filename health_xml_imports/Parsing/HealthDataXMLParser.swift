// Copyright 2025 Radim Simanek
// License: MIT

import Foundation
import HealthKit

struct ParseOutput {
    let records: [String: [HealthRecord]]
    let sleep: [SleepRecord]
    let workouts: [WorkoutRecord]
    let types: Set<String>

    static let empty = ParseOutput(records: [:], sleep: [], workouts: [], types: [])
}

enum ParseError: LocalizedError {
    case fileNotFound(String)
    case malformedXML(String)

    var errorDescription: String? {
        switch self {
        case .fileNotFound(let path):
            return "File not found at \(path)"
        case .malformedXML(let detail):
            return "Could not read the XML file: \(detail)"
        }
    }
}

final class HealthDataXMLParser: NSObject, XMLParserDelegate {
    private var healthRecords: [String: [HealthRecord]] = [:]
    private var sleepRecords: [SleepRecord] = []
    private var workoutRecords: [WorkoutRecord] = []
    private var dataTypes: Set<String> = []
    private var parseProgress: ((Double) -> Void)?
    private var totalBytes: Int64 = 0
    private var elementCount = 0

    // Apple Health exports use "yyyy-MM-dd HH:mm:ss Z"; some tools emit ISO8601.
    private let exportDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return formatter
    }()

    private let isoDateFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private let isoDateFormatterNoFraction = ISO8601DateFormatter()

    private func date(from string: String) -> Date? {
        exportDateFormatter.date(from: string)
            ?? isoDateFormatter.date(from: string)
            ?? isoDateFormatterNoFraction.date(from: string)
    }

    func parse(fileURL: URL, progress: @escaping (Double) -> Void) throws -> ParseOutput {
        parseProgress = progress

        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            throw ParseError.fileNotFound(fileURL.path)
        }

        let fileAttributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
        totalBytes = fileAttributes[.size] as? Int64 ?? 0

        // Stream from disk instead of loading the whole export (often >500MB) into memory.
        guard let parser = XMLParser(contentsOf: fileURL) else {
            throw ParseError.malformedXML("Unable to open file")
        }
        parser.delegate = self

        guard parser.parse() else {
            let detail = parser.parserError?.localizedDescription ?? "Unknown XML error"
            throw ParseError.malformedXML(detail)
        }

        return ParseOutput(records: healthRecords, sleep: sleepRecords, workouts: workoutRecords, types: dataTypes)
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        elementCount += 1
        if elementCount % 2000 == 0, totalBytes > 0 {
            // Rough byte-based progress: average Record elements are ~280 bytes in exports.
            let approxBytes = Int64(elementCount) * 280
            parseProgress?(min(Double(approxBytes) / Double(totalBytes), 0.99))
        }

        if elementName == "Record" {
            guard let type = attributeDict["type"] else { return }

            dataTypes.insert(type)

            guard let startDateString = attributeDict["startDate"],
                  let startDate = date(from: startDateString),
                  let endDateString = attributeDict["endDate"],
                  let endDate = date(from: endDateString) else { return }

            if type == "HKCategoryTypeIdentifierSleepAnalysis" {
                if let valueString = attributeDict["value"] {
                    let sleepValue: HKCategoryValueSleepAnalysis

                    switch valueString {
                    case "HKCategoryValueSleepAnalysisInBed":
                        sleepValue = .inBed
                    case "HKCategoryValueSleepAnalysisAsleepUnspecified",
                         "HKCategoryValueSleepAnalysisAsleep":
                        sleepValue = .asleepUnspecified
                    case "HKCategoryValueSleepAnalysisAwake":
                        sleepValue = .awake
                    case "HKCategoryValueSleepAnalysisAsleepCore":
                        sleepValue = .asleepCore
                    case "HKCategoryValueSleepAnalysisAsleepDeep":
                        sleepValue = .asleepDeep
                    case "HKCategoryValueSleepAnalysisAsleepREM":
                        sleepValue = .asleepREM
                    default:
                        sleepValue = .asleepUnspecified
                    }

                    let sleepRecord = SleepRecord(
                        startDate: startDate,
                        endDate: endDate,
                        value: sleepValue,
                        sourceName: attributeDict["sourceName"]
                    )
                    sleepRecords.append(sleepRecord)
                }
            } else if let valueString = attributeDict["value"],
                      let value = Double(valueString) {

                var metadata: [String: String] = [:]
                if let device = attributeDict["device"] {
                    metadata[HKMetadataKeyDeviceName] = device
                }
                if let sourceName = attributeDict["sourceName"] {
                    metadata["SourceName"] = sourceName
                }
                if let sourceVersion = attributeDict["sourceVersion"] {
                    metadata["SourceVersion"] = sourceVersion
                }

                let record = HealthRecord(
                    type: type,
                    value: value,
                    unit: attributeDict["unit"],
                    startDate: startDate,
                    endDate: endDate,
                    sourceName: attributeDict["sourceName"],
                    metadata: metadata
                )

                healthRecords[type, default: []].append(record)
            }
        } else if elementName == "Workout" {
            guard let workoutActivityTypeString = attributeDict["workoutActivityType"],
                  let startDateString = attributeDict["startDate"],
                  let startDate = date(from: startDateString),
                  let endDateString = attributeDict["endDate"],
                  let endDate = date(from: endDateString) else { return }

            let activityType = mapWorkoutActivityType(from: workoutActivityTypeString)

            let duration = attributeDict["duration"].flatMap(Double.init) ?? endDate.timeIntervalSince(startDate)
            let totalEnergyBurned = attributeDict["totalEnergyBurned"].flatMap(Double.init)
            let totalDistance = attributeDict["totalDistance"].flatMap(Double.init)

            let workout = WorkoutRecord(
                activityType: activityType,
                startDate: startDate,
                endDate: endDate,
                duration: duration,
                totalEnergyBurned: totalEnergyBurned,
                totalDistance: totalDistance,
                sourceName: attributeDict["sourceName"]
            )
            workoutRecords.append(workout)
        }
    }

    private func mapWorkoutActivityType(from string: String) -> HKWorkoutActivityType {
        let cleanedString = string.replacingOccurrences(of: "HKWorkoutActivityType", with: "")

        switch cleanedString.lowercased() {
        case "running": return .running
        case "walking": return .walking
        case "cycling": return .cycling
        case "swimming": return .swimming
        case "yoga": return .yoga
        case "functionalstrengthtraining", "strengthtraining": return .functionalStrengthTraining
        case "hiking": return .hiking
        case "elliptical": return .elliptical
        case "rowing": return .rowing
        case "stairclimbing": return .stairClimbing
        case "highintensityintervaltraining", "hiit": return .highIntensityIntervalTraining
        case "pilates": return .pilates
        case "dance": return .dance
        case "coretraining": return .coreTraining
        case "crosstraining": return .crossTraining
        default: return .other
        }
    }

    func parserDidEndDocument(_ parser: XMLParser) {
        parseProgress?(1.0)
    }
}
