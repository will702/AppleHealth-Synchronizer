// Copyright 2025 Radim Simanek
// License: MIT

import Foundation
import HealthKit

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

    /// Whether a metric's daily value should be the sum or the average of its samples.
    static func aggregation(for dataType: String) -> MetricAggregation {
        switch dataType {
        case "HKQuantityTypeIdentifierStepCount",
             "HKQuantityTypeIdentifierDistanceWalkingRunning",
             "HKQuantityTypeIdentifierDistanceCycling",
             "HKQuantityTypeIdentifierDistanceSwimming",
             "HKQuantityTypeIdentifierActiveEnergyBurned",
             "HKQuantityTypeIdentifierBasalEnergyBurned",
             "HKQuantityTypeIdentifierFlightsClimbed",
             "HKQuantityTypeIdentifierAppleExerciseTime",
             "HKQuantityTypeIdentifierAppleStandTime",
             "HKQuantityTypeIdentifierAppleMoveTime",
             "HKQuantityTypeIdentifierTimeInDaylight",
             "HKQuantityTypeIdentifierDietaryEnergyConsumed",
             "HKQuantityTypeIdentifierDietaryProtein",
             "HKQuantityTypeIdentifierDietaryCarbohydrates",
             "HKQuantityTypeIdentifierDietaryFiber",
             "HKQuantityTypeIdentifierDietaryFatTotal",
             "HKQuantityTypeIdentifierDietarySugar",
             "HKQuantityTypeIdentifierDietarySodium",
             "HKQuantityTypeIdentifierDietaryCholesterol",
             "HKQuantityTypeIdentifierDietaryCaffeine",
             "HKQuantityTypeIdentifierDietaryWater",
             "HKQuantityTypeIdentifierNumberOfTimesFallen",
             "HKQuantityTypeIdentifierNumberOfAlcoholicBeverages",
             "HKQuantityTypeIdentifierInhalerUsage",
             "HKQuantityTypeIdentifierInsulinDelivery":
            return .sum
        default:
            return .average
        }
    }

    /// Short human label for the unit the metric is stored in.
    static func unitLabel(for dataType: String) -> String {
        switch dataType {
        case "HKQuantityTypeIdentifierActiveEnergyBurned",
             "HKQuantityTypeIdentifierBasalEnergyBurned",
             "HKQuantityTypeIdentifierDietaryEnergyConsumed":
            return "kcal"
        case "HKQuantityTypeIdentifierDistanceWalkingRunning",
             "HKQuantityTypeIdentifierDistanceCycling",
             "HKQuantityTypeIdentifierDistanceSwimming",
             "HKQuantityTypeIdentifierSixMinuteWalkTestDistance":
            return "m"
        case "HKQuantityTypeIdentifierWalkingStepLength":
            return "cm"
        case "HKQuantityTypeIdentifierStepCount":
            return "steps"
        case "HKQuantityTypeIdentifierFlightsClimbed":
            return "flights"
        case "HKQuantityTypeIdentifierAppleExerciseTime",
             "HKQuantityTypeIdentifierAppleStandTime",
             "HKQuantityTypeIdentifierAppleMoveTime",
             "HKQuantityTypeIdentifierTimeInDaylight":
            return "min"
        case "HKQuantityTypeIdentifierHeartRate",
             "HKQuantityTypeIdentifierRestingHeartRate",
             "HKQuantityTypeIdentifierWalkingHeartRateAverage":
            return "bpm"
        case "HKQuantityTypeIdentifierHeartRateVariabilitySDNN":
            return "ms"
        case "HKQuantityTypeIdentifierBloodPressureSystolic",
             "HKQuantityTypeIdentifierBloodPressureDiastolic":
            return "mmHg"
        case "HKQuantityTypeIdentifierRespiratoryRate":
            return "br/min"
        case "HKQuantityTypeIdentifierBodyTemperature",
             "HKQuantityTypeIdentifierBasalBodyTemperature":
            return "°C"
        case "HKQuantityTypeIdentifierBodyMass",
             "HKQuantityTypeIdentifierLeanBodyMass":
            return "kg"
        case "HKQuantityTypeIdentifierHeight",
             "HKQuantityTypeIdentifierWaistCircumference":
            return "cm"
        case "HKQuantityTypeIdentifierOxygenSaturation",
             "HKQuantityTypeIdentifierBodyFatPercentage",
             "HKQuantityTypeIdentifierWalkingAsymmetryPercentage",
             "HKQuantityTypeIdentifierWalkingDoubleSupportPercentage",
             "HKQuantityTypeIdentifierBloodAlcoholContent":
            return "%"
        case "HKQuantityTypeIdentifierDietaryProtein",
             "HKQuantityTypeIdentifierDietaryCarbohydrates",
             "HKQuantityTypeIdentifierDietaryFiber",
             "HKQuantityTypeIdentifierDietaryFatTotal",
             "HKQuantityTypeIdentifierDietarySugar":
            return "g"
        case "HKQuantityTypeIdentifierDietarySodium",
             "HKQuantityTypeIdentifierDietaryCholesterol",
             "HKQuantityTypeIdentifierDietaryCaffeine":
            return "mg"
        case "HKQuantityTypeIdentifierDietaryWater":
            return "ml"
        case "HKQuantityTypeIdentifierWalkingSpeed",
             "HKQuantityTypeIdentifierStairAscentSpeed",
             "HKQuantityTypeIdentifierStairDescentSpeed":
            return "m/s"
        case "HKQuantityTypeIdentifierEnvironmentalAudioExposure",
             "HKQuantityTypeIdentifierHeadphoneAudioExposure":
            return "dB"
        case "HKQuantityTypeIdentifierBloodGlucose":
            return "mg/dL"
        case "HKQuantityTypeIdentifierInsulinDelivery":
            return "IU"
        default:
            return ""
        }
    }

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
