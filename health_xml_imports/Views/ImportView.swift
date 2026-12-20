// Copyright 2025 Radim Simanek
// License: MIT

import SwiftUI
import UniformTypeIdentifiers

// MARK: - Import Manager

class ImportManager: ObservableObject {
    @Published var importProgress: Double = 0
    @Published var currentStatus: String = ""
    @Published var isImporting: Bool = false
    @Published var importResults: [String: ImportResult] = [:]

    struct ImportResult {
        let type: String
        let recordCount: Int
        let success: Bool
        let error: String?
    }

    func importData(records: [String: [HealthRecord]], sleep: [SleepRecord], selectedTypes: Set<String>) async {
        await MainActor.run {
            isImporting = true
            importProgress = 0
            importResults = [:]
        }

        let totalTypes = selectedTypes.count
        var completedTypes = 0

        // Import sleep records if selected
        if selectedTypes.contains("HKCategoryTypeIdentifierSleepAnalysis") && !sleep.isEmpty {
            await MainActor.run {
                currentStatus = "Importing Sleep Analysis..."
            }

            await withCheckedContinuation { continuation in
                HealthKitHelper.shared.saveSleepRecords(sleep, progress: { progress in
                    Task { @MainActor in
                        self.importProgress = (Double(completedTypes) + progress) / Double(totalTypes)
                    }
                }) { success, error in
                    Task { @MainActor in
                        self.importResults["HKCategoryTypeIdentifierSleepAnalysis"] = ImportResult(
                            type: "Sleep Analysis",
                            recordCount: sleep.count,
                            success: success,
                            error: error?.localizedDescription
                        )
                        completedTypes += 1
                    }
                    continuation.resume()
                }
            }
        }

        // Import other records
        for type in selectedTypes where type != "HKCategoryTypeIdentifierSleepAnalysis" {
            guard let typeRecords = records[type], !typeRecords.isEmpty else { continue }

            let typeName = HealthKitHelper.supportedTypes[type]?.name ?? type

            await MainActor.run {
                currentStatus = "Importing \(typeName)..."
            }

            await withCheckedContinuation { continuation in
                HealthKitHelper.shared.saveRecords(typeRecords, type: type, progress: { progress in
                    Task { @MainActor in
                        self.importProgress = (Double(completedTypes) + progress) / Double(totalTypes)
                    }
                }) { success, error in
                    Task { @MainActor in
                        self.importResults[type] = ImportResult(
                            type: typeName,
                            recordCount: typeRecords.count,
                            success: success,
                            error: error?.localizedDescription
                        )
                        completedTypes += 1
                    }
                    continuation.resume()
                }
            }
        }

        await MainActor.run {
            isImporting = false
            currentStatus = "Import completed"
        }
    }
}

// MARK: - Import View

struct ImportView: View {
    @EnvironmentObject private var store: HealthDataStore

    @State private var selectedFileURL: URL?
    @State private var isFileImporterPresented = false
    @State private var availableDataTypes: [String: Int] = [:]
    @State private var selectedDataTypes: Set<String> = []
    @State private var isAnalyzing = false
    @State private var analyzeProgress: Double = 0
    @State private var showImportConfirmation = false
    @State private var showResults = false
    @State private var showSuccessAlert = false
    @State private var totalImportedRecords = 0
    @State private var errorMessage: String?

    @StateObject private var importManager = ImportManager()

    var groupedDataTypes: [String: [(type: String, name: String, count: Int)]] {
        var grouped: [String: [(type: String, name: String, count: Int)]] = [:]

        for (type, count) in availableDataTypes {
            if let info = HealthKitHelper.supportedTypes[type] {
                grouped[info.category, default: []].append((type, info.name, count))
            }
        }

        for key in grouped.keys {
            grouped[key]?.sort { $0.name < $1.name }
        }

        return grouped
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    fileSelectionSection

                    if selectedFileURL != nil {
                        analysisSection

                        if !availableDataTypes.isEmpty {
                            dataTypeSelectionSection
                            importSection
                        }
                    }

                    if importManager.isImporting {
                        importProgressSection
                    }

                    if showResults && !importManager.importResults.isEmpty {
                        importResultsSection
                    }
                }
                .padding()
            }
            .background(Theme.canvas)
            .navigationTitle("Import")
            .fileImporter(
                isPresented: $isFileImporterPresented,
                allowedContentTypes: [.xml],
                allowsMultipleSelection: false
            ) { result in
                handleFileSelection(result)
            }
            .alert("Confirm Import", isPresented: $showImportConfirmation) {
                Button("Cancel", role: .cancel) {}
                Button("Import") {
                    startImport()
                }
            } message: {
                Text("Import \(selectedDataTypes.count) data type(s) to Apple Health?\n\nThis will add \(totalSelectedRecords) records to your Health app.")
            }
            .alert("Import Complete", isPresented: $showSuccessAlert) {
                Button("OK") {
                    showResults = true
                }
            } message: {
                Text("Successfully imported \(totalImportedRecords) health records to Apple Health!")
            }
            .alert("Something Went Wrong", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var totalSelectedRecords: Int {
        var count = 0
        for type in selectedDataTypes {
            if type == "HKCategoryTypeIdentifierSleepAnalysis" {
                count += store.xmlSleep.count
            } else {
                count += store.xmlRecords[type]?.count ?? 0
            }
        }
        return count
    }

    // MARK: - View Sections

    private var fileSelectionSection: some View {
        VStack(spacing: 12) {
            Button(action: { isFileImporterPresented = true }) {
                HStack {
                    Image(systemName: "doc.badge.plus")
                        .font(.title3)
                    Text("Select Health Export XML")
                }
            }
            .buttonStyle(PrimaryButtonStyle())

            if let url = selectedFileURL {
                HStack {
                    Image(systemName: "doc.fill")
                        .foregroundStyle(Theme.teal)
                    Text(url.lastPathComponent)
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    Spacer()
                    Button(action: { selectedFileURL = nil; clearData() }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.subtleText)
                    }
                }
                .padding(.horizontal, 4)
            }
        }
        .card()
    }

    private var analysisSection: some View {
        VStack(spacing: 12) {
            Button(action: analyzeFile) {
                HStack {
                    if isAnalyzing {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "magnifyingglass")
                    }
                    Text(isAnalyzing ? "Analyzing..." : "Analyze File")
                }
            }
            .buttonStyle(PrimaryButtonStyle(color: isAnalyzing ? Theme.subtleText : Theme.teal))
            .disabled(isAnalyzing)

            if isAnalyzing {
                ProgressView(value: analyzeProgress)
                    .tint(Theme.teal)
                    .padding(.horizontal, 4)
            }

            if !availableDataTypes.isEmpty {
                Text("Analysis done — check the Analytics and Insights tabs for trends and an AI summary.")
                    .font(.caption)
                    .foregroundStyle(Theme.subtleText)
                    .multilineTextAlignment(.center)
            }
        }
        .card()
    }

    private var dataTypeSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeader(title: "Data Types to Import", symbol: "checklist")
                Button(selectedDataTypes.count == availableDataTypes.count ? "Deselect All" : "Select All") {
                    if selectedDataTypes.count == availableDataTypes.count {
                        selectedDataTypes.removeAll()
                    } else {
                        selectedDataTypes = Set(availableDataTypes.keys)
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.coral)
            }

            ForEach(groupedDataTypes.keys.sorted(), id: \.self) { category in
                if let types = groupedDataTypes[category] {
                    DisclosureGroup {
                        ForEach(types, id: \.type) { item in
                            Button(action: {
                                if selectedDataTypes.contains(item.type) {
                                    selectedDataTypes.remove(item.type)
                                } else {
                                    selectedDataTypes.insert(item.type)
                                }
                            }) {
                                HStack {
                                    Image(systemName: selectedDataTypes.contains(item.type) ? "checkmark.square.fill" : "square")
                                        .foregroundStyle(selectedDataTypes.contains(item.type) ? Theme.teal : Theme.subtleText)
                                    VStack(alignment: .leading) {
                                        Text(item.name)
                                            .font(.subheadline)
                                            .foregroundStyle(Theme.ink)
                                        Text("\(item.count) records")
                                            .font(.caption)
                                            .foregroundStyle(Theme.subtleText)
                                    }
                                    Spacer()
                                }
                            }
                            .buttonStyle(PlainButtonStyle())
                            .padding(.vertical, 4)
                        }
                    } label: {
                        Text(category)
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(Theme.ink)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .card()
    }

    private var importSection: some View {
        VStack(spacing: 12) {
            Button(action: { requestHealthKitAccess() }) {
                HStack {
                    Image(systemName: "heart.fill")
                    Text("Import to Health")
                }
            }
            .buttonStyle(PrimaryButtonStyle(color: selectedDataTypes.isEmpty ? Theme.subtleText : Theme.coral))
            .disabled(selectedDataTypes.isEmpty || importManager.isImporting)

            if !selectedDataTypes.isEmpty {
                Text("\(selectedDataTypes.count) type(s) selected • \(totalSelectedRecords) records")
                    .font(.caption)
                    .foregroundStyle(Theme.subtleText)
            }
        }
        .card()
    }

    private var importProgressSection: some View {
        VStack(spacing: 12) {
            HStack {
                ProgressView()
                    .scaleEffect(0.8)
                Text("Importing to Apple Health...")
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Theme.ink)
            }

            Text(importManager.currentStatus)
                .font(.subheadline)
                .foregroundStyle(Theme.subtleText)

            ProgressView(value: importManager.importProgress)
                .tint(Theme.teal)

            Text("\(Int(importManager.importProgress * 100))% Complete")
                .font(.caption)
                .foregroundStyle(Theme.subtleText)

            if importManager.importProgress > 0 {
                Text("Please wait while your health data is being saved...")
                    .font(.caption2)
                    .foregroundStyle(Theme.subtleText)
                    .multilineTextAlignment(.center)
            }
        }
        .card()
    }

    private var importResultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(Theme.positive)
                    .font(.title2)
                Text("Import Complete")
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.ink)
                Spacer()
                Button("Done") {
                    showResults = false
                    clearData()
                    selectedFileURL = nil
                }
                .font(.caption)
                .buttonStyle(.borderedProminent)
            }

            HStack(spacing: 10) {
                StatTile(label: "Total Records", value: "\(totalImportedRecords)")
                StatTile(label: "Data Types", value: "\(importManager.importResults.count)")
                let successCount = importManager.importResults.values.filter { $0.success }.count
                let successRate = importManager.importResults.isEmpty ? 0 : (successCount * 100) / importManager.importResults.count
                StatTile(
                    label: "Success Rate",
                    value: "\(successRate)%",
                    valueColor: successRate == 100 ? Theme.positive : Theme.coral
                )
            }

            Divider()

            Text("Imported Data Types")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)

            ForEach(Array(importManager.importResults.values).sorted(by: { $0.type < $1.type }), id: \.type) { result in
                HStack {
                    Image(systemName: result.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundStyle(result.success ? Theme.positive : Theme.coral)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.type)
                            .font(.subheadline)
                            .foregroundStyle(Theme.ink)
                        HStack {
                            Text("\(result.recordCount) records")
                                .font(.caption)
                                .foregroundStyle(Theme.subtleText)
                            if result.success {
                                Text("Saved to Health")
                                    .font(.caption)
                                    .foregroundStyle(Theme.positive)
                            }
                        }
                        if let error = result.error {
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(Theme.coral)
                        }
                    }

                    Spacer()
                }
                .padding(.vertical, 4)
            }

            HStack {
                Button(action: {
                    if let url = URL(string: "x-apple-health://") {
                        UIApplication.shared.open(url)
                    }
                }) {
                    Label("Open Health App", systemImage: "heart.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Button(action: {
                    showResults = false
                    clearData()
                    selectedFileURL = nil
                }) {
                    Label("Import Another File", systemImage: "doc.badge.plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.top)
        }
        .card()
    }

    // MARK: - Functions

    private func handleFileSelection(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            if let url = urls.first {
                // Copy file to app's documents directory for stable access
                do {
                    let documentsPath = FileManager.default.urls(for: .documentDirectory,
                                                                 in: .userDomainMask).first!
                    let destinationURL = documentsPath.appendingPathComponent(url.lastPathComponent)

                    try? FileManager.default.removeItem(at: destinationURL)

                    if url.startAccessingSecurityScopedResource() {
                        defer { url.stopAccessingSecurityScopedResource() }
                        try FileManager.default.copyItem(at: url, to: destinationURL)
                        selectedFileURL = destinationURL
                    } else {
                        try FileManager.default.copyItem(at: url, to: destinationURL)
                        selectedFileURL = destinationURL
                    }
                    clearData()
                } catch {
                    errorMessage = "Could not copy the file: \(error.localizedDescription)"
                    selectedFileURL = url
                    clearData()
                }
            }
        case .failure(let error):
            errorMessage = "File selection failed: \(error.localizedDescription)"
        }
    }

    private func clearData() {
        availableDataTypes = [:]
        selectedDataTypes = []
        importManager.importResults = [:]
        showResults = false
        store.clearXMLData()
    }

    private func analyzeFile() {
        guard let fileURL = selectedFileURL else { return }

        isAnalyzing = true
        analyzeProgress = 0
        let fileName = fileURL.lastPathComponent

        DispatchQueue.global(qos: .userInitiated).async {
            autoreleasepool {
                let parser = HealthDataXMLParser()
                do {
                    let result = try parser.parse(fileURL: fileURL) { progress in
                        DispatchQueue.main.async {
                            self.analyzeProgress = progress
                        }
                    }

                    DispatchQueue.main.async {
                        self.store.setParsedData(
                            records: result.records,
                            sleep: result.sleep,
                            workouts: result.workouts,
                            fileName: fileName
                        )

                        var counts: [String: Int] = [:]
                        for (type, records) in result.records {
                            if HealthKitHelper.supportedTypes[type] != nil {
                                counts[type] = records.count
                            }
                        }
                        if !result.sleep.isEmpty {
                            counts["HKCategoryTypeIdentifierSleepAnalysis"] = result.sleep.count
                        }

                        self.availableDataTypes = counts
                        self.isAnalyzing = false
                        self.selectedDataTypes = Set(counts.keys)
                    }
                } catch {
                    DispatchQueue.main.async {
                        self.isAnalyzing = false
                        self.errorMessage = error.localizedDescription
                    }
                }
            }
        }
    }

    private func requestHealthKitAccess() {
        guard !selectedDataTypes.isEmpty else { return }

        HealthKitHelper.shared.requestAuthorization(for: selectedDataTypes) { success, error in
            DispatchQueue.main.async {
                if success {
                    self.showImportConfirmation = true
                } else {
                    self.errorMessage = "Health access was not granted: \(error?.localizedDescription ?? "permission denied")"
                }
            }
        }
    }

    private func startImport() {
        Task {
            await importManager.importData(
                records: store.xmlRecords,
                sleep: store.xmlSleep,
                selectedTypes: selectedDataTypes
            )
            await MainActor.run {
                totalImportedRecords = importManager.importResults.values
                    .filter { $0.success }
                    .reduce(0) { $0 + $1.recordCount }

                showSuccessAlert = true
            }
        }
    }
}
