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

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) throws -> Date {
        try #require(Calendar.current.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute
        )))
    }
}
