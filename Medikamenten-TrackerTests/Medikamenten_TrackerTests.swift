//
//  Medikamenten_TrackerTests.swift
//  Medikamenten-TrackerTests
//
//  Created by Andreas Liedke on 02.04.26.
//

import Foundation
import Testing

struct Medikamenten_TrackerTests {

    @Test func supplyStaysConstantWithinADayAndDropsAtMidnight() throws {
        let received = try date(2026, 9, 11, 17, 34)
        let medication = MedicationSnapshot(
            id: UUID(), name: "Test", packageSize: 108, receivedDate: received,
            dailyDosage: 1, isOnDemand: false, manualConsumption: 0,
            intakeTimeRawValue: 1, bonusTablets: 0
        )
        let morning = try date(2026, 12, 24, 8, 0)
        let night = try date(2026, 12, 24, 23, 59)
        let nextDay = try date(2026, 12, 25, 0, 1)

        #expect(medication.remainingTablets(at: morning) == 4)
        #expect(medication.remainingTablets(at: night) == 4)
        #expect(medication.remainingTablets(at: nextDay) == 3)

        let expected = try date(2026, 12, 28, 12, 0)
        for reference in [morning, night, nextDay] {
            #expect(Calendar.current.isDate(medication.depletionDate(from: reference), inSameDayAs: expected))
        }
    }

    private let appNames = [
        "Foster 100/6 Spray Astma", "Allopurinol 300mg Gicht", "Citalopram 10mg Psych",
        "Thyronajod 75 Schilddrüse", "Atorvastin 20mg Cholesterin", "Candesartan 32mg Blutdruck"
    ]

    @Test func matchesHealthNamesToAppEntries() {
        #expect(HealthNameMatcher.bestMatch(for: ["Allopurinol AL 300 Tabletten"], in: appNames) == "Allopurinol 300mg Gicht")
        #expect(HealthNameMatcher.bestMatch(for: ["Schilddrüse", "Thyronajod 75 Mikrogramm"], in: appNames) == "Thyronajod 75 Schilddrüse")
        #expect(HealthNameMatcher.bestMatch(for: ["foster 100/6"], in: appNames) == "Foster 100/6 Spray Astma")
    }

    @Test func doesNotGuessWrongMatches() {
        #expect(HealthNameMatcher.bestMatch(for: ["Citalopram 20 mg"], in: appNames) == nil)
        #expect(HealthNameMatcher.bestMatch(for: ["Salbutamol Spray"], in: appNames) == nil)
        #expect(HealthNameMatcher.bestMatch(for: ["Ibuprofen"], in: ["Ibuprofen 400", "Ibuprofen 600"]) == nil)
    }

    @Test func suggestsOnlyOneHealthEntryPerMedication() {
        let result = HealthNameMatcher.suggestions(
            health: [("Dekristol", ["DEKRISTOL Vitamin D", "Dekristol"]), ("Öl", ["Vitamin-D Öl", "Vitamin D - flüssig 2 Tropfen"])],
            appNames: ["Vitamin D3 K2 Öl"] + appNames
        )
        #expect(result == ["Öl": "Vitamin D3 K2 Öl"])
    }

    @Test func missingEntriesCountAsTakenAndSkippedDoNot() throws {
        let received = try date(2026, 12, 20, 17, 0), now = try date(2026, 12, 24, 9, 0)
        func value(_ doses: [HealthDose], intakes: Int = 1) -> Double {
            HealthConsumption.correction(doses: doses, receivedDate: received, dosePerIntake: 1, intakesPerDay: intakes, now: now)
        }
        let taken = HealthDose(date: try date(2026, 12, 21, 8, 0), quantity: 1)
        let skipped = HealthDose(date: try date(2026, 12, 22, 8, 0), quantity: 0)
        #expect(value([]) == 0)
        #expect(value([taken]) == 0)
        #expect(value([taken, skipped]) == -1)
        #expect(value([HealthDose(date: taken.date, quantity: 2)]) == 1)
        #expect(value([taken, skipped], intakes: 2) == -1)
        #expect(value([HealthDose(date: try date(2026, 12, 20, 8, 0), quantity: 0)]) == 0)
    }

    @Test func onDemandCountsOnlyLoggedDosesSinceReceipt() throws {
        let received = try date(2026, 12, 20, 12, 0)
        let doses = [
            HealthDose(date: try date(2026, 12, 20, 8, 0), quantity: 2),
            HealthDose(date: try date(2026, 12, 21, 8, 0), quantity: 2),
            HealthDose(date: try date(2026, 12, 22, 8, 0), quantity: 0)
        ]
        #expect(HealthConsumption.onDemandTotal(doses: doses, since: received) == 2)
        let foster = MedicationSnapshot(
            id: UUID(), name: "Test", packageSize: 120, receivedDate: received, dailyDosage: 1, isOnDemand: true,
            manualConsumption: 3, intakeTimeRawValue: 0, bonusTablets: 0, healthCorrection: 2
        )
        #expect(foster.remainingTablets(at: Date()) == 115)
    }

    @Test func countsOnlyFullDaysWithoutEntry() throws {
        let now = try date(2026, 12, 24, 9, 0)
        let logged = [try date(2026, 12, 20, 8, 0), try date(2026, 12, 20, 20, 0), try date(2026, 12, 22, 8, 0)]
        #expect(HealthMedicationReader.daysWithoutEntry(logged, until: now, calendar: .current) == 2)
        #expect(HealthMedicationReader.daysWithoutEntry([], until: now, calendar: .current) == 0)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) throws -> Date {
        try #require(Calendar.current.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute
        )))
    }
}
