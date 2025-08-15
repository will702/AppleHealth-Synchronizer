// Copyright 2025 Radim Simanek
// License: MIT
// Enhanced Apple Health XML Importer

import SwiftUI
import UniformTypeIdentifiers
import Foundation
import HealthKit

// MARK: - Data Models

struct HealthRecord {
    let type: String
    let value: Double?
    let unit: String?
    let startDate: Date
    let endDate: Date
    let sourceName: String?
    let metadata: [String: String]
}

struct SleepRecord {
    let startDate: Date
    let endDate: Date
    let value: HKCategoryValueSleepAnalysis
    let sourceName: String?
}

struct WorkoutRecord {
    let activityType: HKWorkoutActivityType
    let startDate: Date
    let endDate: Date
    let duration: TimeInterval
    let totalEnergyBurned: Double?
    let totalDistance: Double?
    let sourceName: String?
}

// MARK: - HealthKit Helper

class HealthKitHelper {
    static let shared = HealthKitHelper()
    private let healthStore = HKHealthStore()
    
    // Extended mapping of data types
    static let supportedTypes: [String: (name: String, category: String)] = [
        // Activity
        "HKQuantityTypeIdentifierStepCount": ("Step Count", "Activity"),
        "HKQuantityTypeIdentifierDistanceWalkingRunning": ("Walking + Running Distance", "Activity"),
        "HKQuantityTypeIdentifierDistanceCycling": ("Cycling Distance", "Activity"),
        "HKQuantityTypeIdentifierDistanceSwimming": ("Swimming Distance", "Activity"),
        "HKQuantityTypeIdentifierActiveEnergyBurned": ("Active Energy", "Activity"),
        "HKQuantityTypeIdentifierBasalEnergyBurned": ("Resting Energy", "Activity"),
        "HKQuantityTypeIdentifierFlightsClimbed": ("Flights Climbed", "Activity"),
        "HKQuantityTypeIdentifierAppleExerciseTime": ("Exercise Minutes", "Activity"),
        "HKQuantityTypeIdentifierAppleStandTime": ("Stand Minutes", "Activity"),
        "HKQuantityTypeIdentifierAppleMoveTime": ("Move Minutes", "Activity"),
        
        // Vitals
        "HKQuantityTypeIdentifierHeartRate": ("Heart Rate", "Vitals"),
        "HKQuantityTypeIdentifierRestingHeartRate": ("Resting Heart Rate", "Vitals"),
        "HKQuantityTypeIdentifierWalkingHeartRateAverage": ("Walking Heart Rate Average", "Vitals"),
        "HKQuantityTypeIdentifierHeartRateVariabilitySDNN": ("Heart Rate Variability", "Vitals"),
        "HKQuantityTypeIdentifierBloodPressureSystolic": ("Blood Pressure Systolic", "Vitals"),
        "HKQuantityTypeIdentifierBloodPressureDiastolic": ("Blood Pressure Diastolic", "Vitals"),
        "HKQuantityTypeIdentifierRespiratoryRate": ("Respiratory Rate", "Vitals"),
        "HKQuantityTypeIdentifierOxygenSaturation": ("Blood Oxygen", "Vitals"),
        "HKQuantityTypeIdentifierBodyTemperature": ("Body Temperature", "Vitals"),
        
        // Body Measurements
        "HKQuantityTypeIdentifierBodyMass": ("Weight", "Body Measurements"),
        "HKQuantityTypeIdentifierHeight": ("Height", "Body Measurements"),
        "HKQuantityTypeIdentifierBodyMassIndex": ("BMI", "Body Measurements"),
        "HKQuantityTypeIdentifierBodyFatPercentage": ("Body Fat Percentage", "Body Measurements"),
        "HKQuantityTypeIdentifierLeanBodyMass": ("Lean Body Mass", "Body Measurements"),
        "HKQuantityTypeIdentifierWaistCircumference": ("Waist Circumference", "Body Measurements"),
        
        // Nutrition
        "HKQuantityTypeIdentifierDietaryEnergyConsumed": ("Dietary Calories", "Nutrition"),
        "HKQuantityTypeIdentifierDietaryProtein": ("Protein", "Nutrition"),
        "HKQuantityTypeIdentifierDietaryCarbohydrates": ("Carbohydrates", "Nutrition"),
        "HKQuantityTypeIdentifierDietaryFiber": ("Fiber", "Nutrition"),
        "HKQuantityTypeIdentifierDietaryFatTotal": ("Total Fat", "Nutrition"),
        "HKQuantityTypeIdentifierDietarySugar": ("Sugar", "Nutrition"),
        "HKQuantityTypeIdentifierDietarySodium": ("Sodium", "Nutrition"),
        "HKQuantityTypeIdentifierDietaryCholesterol": ("Cholesterol", "Nutrition"),
        "HKQuantityTypeIdentifierDietaryCaffeine": ("Caffeine", "Nutrition"),
        "HKQuantityTypeIdentifierDietaryWater": ("Water", "Nutrition"),
        
        // Sleep
        "HKCategoryTypeIdentifierSleepAnalysis": ("Sleep Analysis", "Sleep"),
        
        // Mindfulness
        "HKCategoryTypeIdentifierMindfulSession": ("Mindful Minutes", "Mindfulness"),
        
        // Reproductive Health
        "HKCategoryTypeIdentifierMenstrualFlow": ("Menstrual Flow", "Reproductive Health"),
        "HKQuantityTypeIdentifierBasalBodyTemperature": ("Basal Body Temperature", "Reproductive Health"),
        
        // Environmental
        "HKQuantityTypeIdentifierTimeInDaylight": ("Time in Daylight", "Environmental"),
        "HKQuantityTypeIdentifierUVExposure": ("UV Exposure", "Environmental"),
        
        // Hearing
        "HKQuantityTypeIdentifierEnvironmentalAudioExposure": ("Environmental Sound Exposure", "Hearing"),
        "HKQuantityTypeIdentifierHeadphoneAudioExposure": ("Headphone Audio Exposure", "Hearing"),
        
        // Mobility
        "HKQuantityTypeIdentifierWalkingSpeed": ("Walking Speed", "Mobility"),
        "HKQuantityTypeIdentifierWalkingStepLength": ("Walking Step Length", "Mobility"),
        "HKQuantityTypeIdentifierWalkingAsymmetryPercentage": ("Walking Asymmetry", "Mobility"),
        "HKQuantityTypeIdentifierWalkingDoubleSupportPercentage": ("Walking Double Support", "Mobility"),
        "HKQuantityTypeIdentifierSixMinuteWalkTestDistance": ("Six-Minute Walk Distance", "Mobility"),
        "HKQuantityTypeIdentifierStairAscentSpeed": ("Stair Speed Up", "Mobility"),
        "HKQuantityTypeIdentifierStairDescentSpeed": ("Stair Speed Down", "Mobility"),
        
        // Other
        "HKQuantityTypeIdentifierNumberOfTimesFallen": ("Number of Falls", "Other"),
        "HKQuantityTypeIdentifierNumberOfAlcoholicBeverages": ("Alcoholic Beverages", "Other"),
        "HKQuantityTypeIdentifierInhalerUsage": ("Inhaler Usage", "Other"),
        "HKQuantityTypeIdentifierBloodAlcoholContent": ("Blood Alcohol Content", "Other"),
        "HKQuantityTypeIdentifierBloodGlucose": ("Blood Glucose", "Other"),
        "HKQuantityTypeIdentifierInsulinDelivery": ("Insulin Delivery", "Other")
    ]
    
    static func unit(for dataType: String) -> HKUnit {
        switch dataType {
        // Energy
        case "HKQuantityTypeIdentifierActiveEnergyBurned",
             "HKQuantityTypeIdentifierBasalEnergyBurned",
             "HKQuantityTypeIdentifierDietaryEnergyConsumed":
            return .kilocalorie()
            
        // Distance
        case "HKQuantityTypeIdentifierDistanceWalkingRunning",
             "HKQuantityTypeIdentifierDistanceCycling",
             "HKQuantityTypeIdentifierDistanceSwimming",
             "HKQuantityTypeIdentifierSixMinuteWalkTestDistance",
             "HKQuantityTypeIdentifierWalkingStepLength":
            return .meter()
            
        // Count
        case "HKQuantityTypeIdentifierStepCount",
             "HKQuantityTypeIdentifierFlightsClimbed",
             "HKQuantityTypeIdentifierNumberOfTimesFallen",
             "HKQuantityTypeIdentifierNumberOfAlcoholicBeverages",
             "HKQuantityTypeIdentifierInhalerUsage":
            return .count()
            
        // Time
        case "HKQuantityTypeIdentifierAppleExerciseTime",
             "HKQuantityTypeIdentifierAppleStandTime",
             "HKQuantityTypeIdentifierAppleMoveTime",
             "HKQuantityTypeIdentifierTimeInDaylight":
            return .minute()
            
        // Heart Rate
        case "HKQuantityTypeIdentifierHeartRate",
             "HKQuantityTypeIdentifierRestingHeartRate",
             "HKQuantityTypeIdentifierWalkingHeartRateAverage":
            return .count().unitDivided(by: .minute())
            
        // HRV
        case "HKQuantityTypeIdentifierHeartRateVariabilitySDNN":
            return .secondUnit(with: .milli)
            
        // Blood Pressure
        case "HKQuantityTypeIdentifierBloodPressureSystolic",
             "HKQuantityTypeIdentifierBloodPressureDiastolic":
            return .millimeterOfMercury()
            
        // Respiratory Rate
        case "HKQuantityTypeIdentifierRespiratoryRate":
            return .count().unitDivided(by: .minute())
            
        // Temperature
        case "HKQuantityTypeIdentifierBodyTemperature",
             "HKQuantityTypeIdentifierBasalBodyTemperature":
            return .degreeCelsius()
            
        // Mass
        case "HKQuantityTypeIdentifierBodyMass",
             "HKQuantityTypeIdentifierLeanBodyMass":
            return .gramUnit(with: .kilo)
            
        // Length
        case "HKQuantityTypeIdentifierHeight",
             "HKQuantityTypeIdentifierWaistCircumference":
            return .meterUnit(with: .centi)
            
        // Percentage
        case "HKQuantityTypeIdentifierOxygenSaturation",
             "HKQuantityTypeIdentifierBodyFatPercentage",
             "HKQuantityTypeIdentifierWalkingAsymmetryPercentage",
             "HKQuantityTypeIdentifierWalkingDoubleSupportPercentage",
             "HKQuantityTypeIdentifierBloodAlcoholContent":
            return .percent()
            
        // BMI
        case "HKQuantityTypeIdentifierBodyMassIndex":
            return .count()
            
        // Nutrition (grams)
        case "HKQuantityTypeIdentifierDietaryProtein",
             "HKQuantityTypeIdentifierDietaryCarbohydrates",
             "HKQuantityTypeIdentifierDietaryFiber",
             "HKQuantityTypeIdentifierDietaryFatTotal",
             "HKQuantityTypeIdentifierDietarySugar":
            return .gram()
            
        // Nutrition (milligrams)
        case "HKQuantityTypeIdentifierDietarySodium",
             "HKQuantityTypeIdentifierDietaryCholesterol",
             "HKQuantityTypeIdentifierDietaryCaffeine":
            return .gramUnit(with: .milli)
            
        // Water
        case "HKQuantityTypeIdentifierDietaryWater":
            return .literUnit(with: .milli)
            
        // Speed
        case "HKQuantityTypeIdentifierWalkingSpeed",
             "HKQuantityTypeIdentifierStairAscentSpeed",
             "HKQuantityTypeIdentifierStairDescentSpeed":
            return .meter().unitDivided(by: .second())
            
        // Sound
        case "HKQuantityTypeIdentifierEnvironmentalAudioExposure",
             "HKQuantityTypeIdentifierHeadphoneAudioExposure":
            return .decibelAWeightedSoundPressureLevel()
            
        // Blood Glucose
        case "HKQuantityTypeIdentifierBloodGlucose":
            return .gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci))
            
        // Insulin
        case "HKQuantityTypeIdentifierInsulinDelivery":
            return .internationalUnit()
            
        // UV Index
        case "HKQuantityTypeIdentifierUVExposure":
            return .count()

        default:
            return .count()
        }
    }
    
    func requestAuthorization(for types: Set<String>, completion: @escaping (Bool, Error?) -> Void) {
        var shareTypes = Set<HKSampleType>()
        
        for type in types {
            if type == "HKCategoryTypeIdentifierSleepAnalysis" {
                if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
                    shareTypes.insert(sleepType)
                }
            } else if type == "HKCategoryTypeIdentifierMindfulSession" {
                if let mindfulType = HKObjectType.categoryType(forIdentifier: .mindfulSession) {
                    shareTypes.insert(mindfulType)
                }
            } else if type.starts(with: "HKQuantityTypeIdentifier") {
                if let quantityType = HKObjectType.quantityType(forIdentifier: HKQuantityTypeIdentifier(rawValue: type)) {
                    shareTypes.insert(quantityType)
                }
            }
        }
        
        guard !shareTypes.isEmpty else {
            completion(false, nil)
            return
        }
        
        healthStore.requestAuthorization(toShare: shareTypes, read: []) { success, error in
            completion(success, error)
        }
    }
    
    func saveRecords(_ records: [HealthRecord], type: String, progress: @escaping (Double) -> Void, completion: @escaping (Bool, Error?) -> Void) {
        guard let sampleType = HKObjectType.quantityType(forIdentifier: HKQuantityTypeIdentifier(rawValue: type)) else {
            completion(false, NSError(domain: "HealthKit", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid sample type"]))
            return
        }
        
        let unit = HealthKitHelper.unit(for: type)
        var samples: [HKQuantitySample] = []
        
        for record in records {
            if let value = record.value {
                let quantity = HKQuantity(unit: unit, doubleValue: value)
                let sample = HKQuantitySample(
                    type: sampleType,
                    quantity: quantity,
                    start: record.startDate,
                    end: record.endDate,
                    metadata: record.metadata.isEmpty ? nil : record.metadata
                )
                samples.append(sample)
            }
        }
        
        // Save in batches to avoid memory issues
        let batchSize = 1000
        var savedCount = 0
        let totalBatches = (samples.count + batchSize - 1) / batchSize
        
        let group = DispatchGroup()
        var lastError: Error?
        
        for i in stride(from: 0, to: samples.count, by: batchSize) {
            let endIndex = min(i + batchSize, samples.count)
            let batch = Array(samples[i..<endIndex])
            
            group.enter()
            healthStore.save(batch) { success, error in
                if !success {
                    lastError = error
                } else {
                    savedCount += batch.count
                }
                DispatchQueue.main.async {
                    progress(Double(savedCount) / Double(samples.count))
                }
                group.leave()
            }
        }
        
        group.notify(queue: .main) {
            completion(lastError == nil, lastError)
        }
    }
    
    func saveSleepRecords(_ records: [SleepRecord], progress: @escaping (Double) -> Void, completion: @escaping (Bool, Error?) -> Void) {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else {
            completion(false, NSError(domain: "HealthKit", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid sleep type"]))
            return
        }
        
        let samples = records.map { record in
            var metadata: [String: Any]? = nil
            if let sourceName = record.sourceName {
                metadata = ["SourceName": sourceName]
            }
            
            return HKCategorySample(
                type: sleepType,
                value: record.value.rawValue,
                start: record.startDate,
                end: record.endDate,
                metadata: metadata
            )
        }
        
        // Save in batches
        let batchSize = 500
        var savedCount = 0
        
        let group = DispatchGroup()
        var lastError: Error?
        
        for i in stride(from: 0, to: samples.count, by: batchSize) {
            let endIndex = min(i + batchSize, samples.count)
            let batch = Array(samples[i..<endIndex])
            
            group.enter()
            healthStore.save(batch) { success, error in
                if !success {
                    lastError = error
                } else {
                    savedCount += batch.count
                }
                DispatchQueue.main.async {
                    progress(Double(savedCount) / Double(samples.count))
                }
                group.leave()
            }
        }
        
        group.notify(queue: .main) {
            completion(lastError == nil, lastError)
        }
    }
}

// MARK: - XML Parser

class HealthDataXMLParser: NSObject, XMLParserDelegate {
    private var healthRecords: [String: [HealthRecord]] = [:]
    private var sleepRecords: [SleepRecord] = []
    private var workoutRecords: [WorkoutRecord] = []
    private var dataTypes: Set<String> = []
    private var parseProgress: ((Double) -> Void)?
    private var totalBytes: Int64 = 0
    private var currentBytes: Int64 = 0
    
    func parse(fileURL: URL, progress: @escaping (Double) -> Void) -> (records: [String: [HealthRecord]], sleep: [SleepRecord], workouts: [WorkoutRecord], types: Set<String>) {
        parseProgress = progress
        
        // Ensure the file exists before attempting to parse it. Without this check the
        // attempt to load the XML would throw an error that repeats in the console,
        // which can be confusing when the file simply is not present.
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            print("Error parsing XML: file not found at \(fileURL.path)")
            return ([:], [], [], Set())
        }

        do {
            let fileAttributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
            totalBytes = fileAttributes[.size] as? Int64 ?? 0

            let xmlData = try Data(contentsOf: fileURL)
            let parser = XMLParser(data: xmlData)
            parser.delegate = self

            if parser.parse() {
                return (healthRecords, sleepRecords, workoutRecords, dataTypes)
            }
        } catch {
            print("Error parsing XML: \(error)")
        }
        
        return ([:], [], [], Set())
    }
    
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String : String] = [:]) {
        currentBytes = Int64(parser.lineNumber * 100) // Approximate progress
        if totalBytes > 0 {
            parseProgress?(min(Double(currentBytes) / Double(totalBytes), 0.99))
        }
        
        if elementName == "Record" {
            guard let type = attributeDict["type"] else { return }
            
            dataTypes.insert(type)
            
            // Parse dates
            let dateFormatter = ISO8601DateFormatter()
            dateFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            
            guard let startDateString = attributeDict["startDate"],
                  let startDate = dateFormatter.date(from: startDateString),
                  let endDateString = attributeDict["endDate"],
                  let endDate = dateFormatter.date(from: endDateString) else { return }
            
            // Handle sleep records
            if type == "HKCategoryTypeIdentifierSleepAnalysis" {
                if let valueString = attributeDict["value"] {
                    let sleepValue: HKCategoryValueSleepAnalysis
                    
                    // Map string values to HKCategoryValueSleepAnalysis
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
            }
            // Handle quantity records
            else if let valueString = attributeDict["value"],
                    let value = Double(valueString) {
                
                var metadata: [String: String] = [:]
                if let device = attributeDict["device"] {
                    metadata[HKMetadataKeyDeviceName] = device
                }
                if let sourceName = attributeDict["sourceName"] {
                    metadata["SourceName"] = sourceName  // Custom key for source name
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
                
                if healthRecords[type] == nil {
                    healthRecords[type] = []
                }
                healthRecords[type]?.append(record)
            }
        }
        else if elementName == "Workout" {
            // Parse workout records
            let dateFormatter = ISO8601DateFormatter()
            dateFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            
            guard let workoutActivityTypeString = attributeDict["workoutActivityType"],
                  let startDateString = attributeDict["startDate"],
                  let startDate = dateFormatter.date(from: startDateString),
                  let endDateString = attributeDict["endDate"],
                  let endDate = dateFormatter.date(from: endDateString) else { return }
            
            // Map workout type string to HKWorkoutActivityType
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
        // Remove HKWorkoutActivityType prefix if present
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

// MARK: - Main View

struct ContentView: View {
    @State private var selectedFileURL: URL?
    @State private var isFileImporterPresented = false
    @State private var availableDataTypes: [String: Int] = [:]
    @State private var selectedDataTypes: Set<String> = []
    @State private var isAnalyzing = false
    @State private var analyzeProgress: Double = 0
    @State private var parsedRecords: [String: [HealthRecord]] = [:]
    @State private var parsedSleepRecords: [SleepRecord] = []
    @State private var parsedWorkoutRecords: [WorkoutRecord] = []
    @State private var showImportConfirmation = false
    @State private var showResults = false
    @State private var showSuccessAlert = false
    @State private var totalImportedRecords = 0
    
    @StateObject private var importManager = ImportManager()
    
    var groupedDataTypes: [String: [(type: String, name: String, count: Int)]] {
        var grouped: [String: [(type: String, name: String, count: Int)]] = [:]
        
        for (type, count) in availableDataTypes {
            if let info = HealthKitHelper.supportedTypes[type] {
                if grouped[info.category] == nil {
                    grouped[info.category] = []
                }
                grouped[info.category]?.append((type, info.name, count))
            }
        }
        
        // Sort each category by name
        for key in grouped.keys {
            grouped[key]?.sort { $0.name < $1.name }
        }
        
        return grouped
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    // File Selection Section
                    fileSelectionSection
                    
                    if selectedFileURL != nil {
                        // Analysis Section
                        analysisSection
                        
                        if !availableDataTypes.isEmpty {
                            // Data Type Selection
                            dataTypeSelectionSection
                            
                            // Import Section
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
            .navigationTitle("Health Data Importer")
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
            .alert("Import Complete! 🎉", isPresented: $showSuccessAlert) {
                Button("OK") {
                    showResults = true
                }
            } message: {
                Text("Successfully imported \(totalImportedRecords) health records to Apple Health!")
            }
        }
    }
    
    private var totalSelectedRecords: Int {
        var count = 0
        for type in selectedDataTypes {
            if type == "HKCategoryTypeIdentifierSleepAnalysis" {
                count += parsedSleepRecords.count
            } else {
                count += parsedRecords[type]?.count ?? 0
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
                        .font(.title2)
                    Text("Select Health Export XML")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            
            if let url = selectedFileURL {
                HStack {
                    Image(systemName: "doc.fill")
                        .foregroundColor(.green)
                    Text(url.lastPathComponent)
                        .font(.caption)
                        .lineLimit(1)
                    Spacer()
                    Button(action: { selectedFileURL = nil; clearData() }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.gray)
                    }
                }
                .padding(.horizontal)
            }
        }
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
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(isAnalyzing ? Color.gray : Color.green)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .disabled(isAnalyzing)
            
            if isAnalyzing {
                ProgressView(value: analyzeProgress)
                    .progressViewStyle(LinearProgressViewStyle())
                    .padding(.horizontal)
            }
        }
    }
    
    private var dataTypeSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Select Data Types to Import")
                    .font(.headline)
                Spacer()
                Button(selectedDataTypes.count == availableDataTypes.count ? "Deselect All" : "Select All") {
                    if selectedDataTypes.count == availableDataTypes.count {
                        selectedDataTypes.removeAll()
                    } else {
                        selectedDataTypes = Set(availableDataTypes.keys)
                    }
                }
                .font(.caption)
            }
            
            ForEach(groupedDataTypes.keys.sorted(), id: \.self) { category in
                if let types = groupedDataTypes[category] {
                    DisclosureGroup(category) {
                        ForEach(types, id: \.type) { item in
                            HStack {
                                Button(action: {
                                    if selectedDataTypes.contains(item.type) {
                                        selectedDataTypes.remove(item.type)
                                    } else {
                                        selectedDataTypes.insert(item.type)
                                    }
                                }) {
                                    HStack {
                                        Image(systemName: selectedDataTypes.contains(item.type) ? "checkmark.square.fill" : "square")
                                            .foregroundColor(selectedDataTypes.contains(item.type) ? .blue : .gray)
                                        VStack(alignment: .leading) {
                                            Text(item.name)
                                                .font(.subheadline)
                                                .foregroundColor(.primary)
                                            Text("\(item.count) records")
                                                .font(.caption)
                                                .foregroundColor(.secondary)
                                        }
                                        Spacer()
                                    }
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
    }
    
    private var importSection: some View {
        VStack(spacing: 12) {
            Button(action: { requestHealthKitAccess() }) {
                HStack {
                    Image(systemName: "heart.fill")
                    Text("Import to Health")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(selectedDataTypes.isEmpty ? Color.gray : Color.orange)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .disabled(selectedDataTypes.isEmpty || importManager.isImporting)
            
            if !selectedDataTypes.isEmpty {
                Text("\(selectedDataTypes.count) type(s) selected • \(totalSelectedRecords) records")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private var importProgressSection: some View {
        VStack(spacing: 12) {
            HStack {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle())
                    .scaleEffect(0.8)
                Text("Importing to Apple Health...")
                    .font(.headline)
            }
            
            Text(importManager.currentStatus)
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            ProgressView(value: importManager.importProgress)
                .progressViewStyle(LinearProgressViewStyle(tint: .blue))
            
            Text("\(Int(importManager.importProgress * 100))% Complete")
                .font(.caption)
                .foregroundColor(.secondary)
            
            // Show live count of records being imported
            if importManager.importProgress > 0 {
                Text("Please wait while your health data is being saved...")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .background(Color.blue.opacity(0.1))
        .cornerRadius(10)
    }
    
    private var importResultsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundColor(.green)
                    .font(.title2)
                Text("Import Complete")
                    .font(.headline)
                Spacer()
                Button("Done") {
                    showResults = false
                    clearData()
                    selectedFileURL = nil
                }
                .font(.caption)
                .buttonStyle(.borderedProminent)
            }
            
            // Summary stats
            HStack {
                VStack(alignment: .leading) {
                    Text("Total Records")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(totalImportedRecords)")
                        .font(.title2)
                        .fontWeight(.bold)
                }
                Spacer()
                VStack(alignment: .leading) {
                    Text("Data Types")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(importManager.importResults.count)")
                        .font(.title2)
                        .fontWeight(.bold)
                }
                Spacer()
                VStack(alignment: .leading) {
                    Text("Success Rate")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    let successCount = importManager.importResults.values.filter { $0.success }.count
                    let successRate = importManager.importResults.isEmpty ? 0 : (successCount * 100) / importManager.importResults.count
                    Text("\(successRate)%")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(successRate == 100 ? .green : .orange)
                }
            }
            .padding()
            .background(Color.green.opacity(0.1))
            .cornerRadius(8)
            
            Divider()
            
            Text("Imported Data Types:")
                .font(.subheadline)
                .fontWeight(.semibold)
            
            ForEach(Array(importManager.importResults.values).sorted(by: { $0.type < $1.type }), id: \.type) { result in
                HStack {
                    Image(systemName: result.success ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .foregroundColor(result.success ? .green : .red)
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text(result.type)
                            .font(.subheadline)
                        HStack {
                            Text("\(result.recordCount) records")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            if result.success {
                                Text("✓ Saved to Health")
                                    .font(.caption)
                                    .foregroundColor(.green)
                            }
                        }
                        if let error = result.error {
                            Text(error)
                                .font(.caption)
                                .foregroundColor(.red)
                        }
                    }
                    
                    Spacer()
                }
                .padding(.vertical, 4)
            }
            
            // Action buttons
            HStack {
                Button(action: {
                    // Open Health app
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
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(10)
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
                    
                    // Remove existing file if present
                    try? FileManager.default.removeItem(at: destinationURL)
                    
                    // Copy file with security scoped access
                    if url.startAccessingSecurityScopedResource() {
                        defer { url.stopAccessingSecurityScopedResource() }
                        try FileManager.default.copyItem(at: url, to: destinationURL)
                        selectedFileURL = destinationURL
                    } else {
                        // Try direct copy if not security scoped
                        try FileManager.default.copyItem(at: url, to: destinationURL)
                        selectedFileURL = destinationURL
                    }
                    clearData()
                } catch {
                    print("Error copying file: \(error)")
                    // Fall back to using the original URL
                    selectedFileURL = url
                    clearData()
                }
            }
        case .failure(let error):
            print("File selection error: \(error)")
        }
    }
    
    private func clearData() {
        availableDataTypes = [:]
        selectedDataTypes = []
        parsedRecords = [:]
        parsedSleepRecords = []
        parsedWorkoutRecords = []
        importManager.importResults = [:]
        showResults = false
    }
    
    private func analyzeFile() {
        guard let fileURL = selectedFileURL else { return }
        
        isAnalyzing = true
        analyzeProgress = 0
        
        DispatchQueue.global(qos: .userInitiated).async {
            // Use autoreleasepool for better memory management with large files
            autoreleasepool {
                let parser = HealthDataXMLParser()
                let result = parser.parse(fileURL: fileURL) { progress in
                    DispatchQueue.main.async {
                        self.analyzeProgress = progress
                    }
                }
                
                DispatchQueue.main.async {
                    self.parsedRecords = result.records
                    self.parsedSleepRecords = result.sleep
                    self.parsedWorkoutRecords = result.workouts
                    
                    // Calculate counts for each type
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
                    
                    // Auto-select types with data
                    self.selectedDataTypes = Set(counts.keys)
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
                    print("Authorization failed: \(error?.localizedDescription ?? "Unknown error")")
                }
            }
        }
    }
    
    private func startImport() {
        Task {
            await importManager.importData(
                records: parsedRecords,
                sleep: parsedSleepRecords,
                selectedTypes: selectedDataTypes
            )
            await MainActor.run {
                // Calculate total imported records
                totalImportedRecords = importManager.importResults.values
                    .filter { $0.success }
                    .reduce(0) { $0 + $1.recordCount }
                
                showSuccessAlert = true
            }
        }
    }
}

// MARK: - App Entry Point

@main
struct HealthImporterApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
