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

    @Test func readsSecurPharmCodes() throws {
        let gs = "\u{1D}", rs = "\u{1E}"
        let asc = try #require(PackageCode(payload: "[)>\(rs)06\(gs)9N110375286414\(gs)1T12345ABCD\(gs)D270600\(gs)S12345ABCDEF98765\(rs)\u{04}"))
        #expect(asc.id == "PZN:03752864")
        #expect(asc.serial == "12345ABCDEF98765")
        #expect(Calendar.current.isDate(try #require(asc.expiry), inSameDayAs: try date(2027, 6, 30, 12, 0)))

        let gs1 = try #require(PackageCode(payload: "010415003752864\(gtinCheck("0415003752864"))17270615" + "10ABC\(gs)21SER1"))
        #expect(gs1.id == "PZN:03752864")
        #expect(gs1.serial == "SER1")
        #expect(Calendar.current.isDate(try #require(gs1.expiry), inSameDayAs: try date(2027, 6, 15, 12, 0)))
        #expect(PackageCode(payload: "[)>069N1103752864141T1D270600")?.id == "PZN:03752864")
    }

    @Test func readsBarcodesAndRejectsWrongCheckDigits() {
        #expect(PackageCode(payload: "-11360196")?.id == "PZN:11360196")
        #expect(PackageCode(pzn: "3752864")?.id == "PZN:03752864")
        #expect(PackageCode(pzn: "11360197") == nil)
        #expect(PackageCode(payload: "4006381333931")?.id == "EAN:4006381333931")
        #expect(PackageCode(payload: "4006381333932") == nil)
        #expect(PackageCode(payload: "https://example.com") == nil)
    }

    @Test func suggestsAmountAndNameFromPrint() {
        #expect(PackageTextParser.amount(in: ["Allopurinol AL 300", "100 Tabletten N3"])?.count == 100)
        #expect(PackageTextParser.amount(in: ["1 Tablette täglich", "98 Filmtabletten"])?.count == 98)
        #expect(PackageTextParser.amount(in: ["300 mg"]) == nil)
        let lines = [
            PackageTextParser.Line(text: "100 Tabletten", height: 40), PackageTextParser.Line(text: "Allopurinol AL 300", height: 30),
            PackageTextParser.Line(text: "Zum Einnehmen", height: 10)
        ]
        #expect(PackageTextParser.name(in: lines) == "Allopurinol AL 300")
    }

    @Test func expiryIgnoresPackagesThatAreUsedUp() throws {
        let old = PackageRecord(code: "PZN:1", serial: "A", size: 100, expiry: try date(2027, 1, 31, 12, 0), booked: try date(2026, 6, 1, 9, 0))
        let new = PackageRecord(code: "PZN:1", serial: "B", size: 98, expiry: try date(2029, 1, 31, 12, 0), booked: try date(2026, 12, 24, 9, 0))
        let records = [PackageRecord](json: [old, new].json)
        #expect(records == [old, new])
        #expect(records.nextExpiry(remaining: 120) == old.expiry)
        #expect(records.nextExpiry(remaining: 90) == new.expiry)
        #expect(records.nextExpiry(remaining: 0) == nil)
        #expect(records.lastSize(for: "PZN:1") == 98)
        #expect(records.alreadyBooked(code: "PZN:1", serial: "A") == old)
    }

    @Test func relinkingMovesPackagesWithoutDuplicates() throws {
        let day = try date(2026, 12, 24, 9, 0)
        let a = PackageRecord(code: "PZN:1", serial: "A", size: 100, expiry: nil, booked: day)
        let other = PackageRecord(code: "PZN:2", serial: "A", size: 50, expiry: nil, booked: day)
        var wrong = [a, other]
        var right = wrong.detach(code: "PZN:1")
        #expect(wrong == [other])
        #expect(right == [a])
        let rescanned = PackageRecord(code: "PZN:1", serial: "A", size: 98, expiry: day, booked: day)
        right.add(rescanned)
        #expect(right == [rescanned])
        let withoutSerial = PackageRecord(code: "PZN:1", serial: nil, size: 98, expiry: nil, booked: day)
        right.add(withoutSerial)
        right.add(withoutSerial)
        #expect(right.count == 3)
        #expect((right + [other]).codeTexts == ["1", "2"])
    }

    @Test func findsPurposeFromPrintedIngredient() {
        let lookup = PurposeLookup.shared
        #expect(lookup.match(in: ["Allopurinol AL 300"])?.keywords == ["Gicht"])
        #expect(lookup.match(in: ["Thyronajod 75", "Levothyroxin-Natrium"])?.keywords == ["Schilddrüse"])
        #expect(lookup.match(in: ["Candesartancilexetil 32 mg"])?.keywords == ["Blutdruck"])
        #expect(lookup.match(in: ["Foster 100/6", "Beclometasondipropionat"])?.keywords == ["Asthma"])
        #expect(lookup.match(in: ["Citalopram 10 mg"])?.keywords == ["Depression"])
        #expect(lookup.match(in: ["ASS 100", "Acetylsalicylsäure"])?.keywords == ["Schmerzen", "Blutverdünnung"])
        #expect(lookup.match(in: ["100 Filmtabletten", "Zum Einnehmen", "Lactose"]) == nil)
    }

    @Test func readsPrintedPZN() {
        #expect(PackageCode(printed: "PZN-19378600")?.id == "PZN:19378600")
        #expect(PackageCode(printed: "PZN: 1937 8600")?.id == "PZN:19378600")
        #expect(PackageCode(printed: "PZN-19378601") == nil)
        #expect(PackageCode(printed: "Ch.-B. 19378600") == nil)
        #expect(PackageCode(payload: "*-19378600*")?.id == "PZN:19378600")
        #expect(PackageCode(payload: "19378600")?.id == "PZN:19378600")
    }

    @Test func scanStartsOverForAnotherPackage() throws {
        func line(_ text: String) -> PackageTextParser.Line { .init(text: text, height: 20) }
        let known = { (id: String) -> String? in id == "PZN:02507447" ? "Citalopram 10mg Psych" : nil }
        let citalopram = try #require(PackageCode(pzn: "02507447"))
        let atorvastatin = try #require(PackageCode(printed: "PZN-19378600"))

        // Andere Packung ohne sichtbare PZN: Die alte Nummer darf nicht stehen bleiben.
        var scan = PackageScanState()
        scan.update(codes: [citalopram], lines: [line("Citalopram AL 10 mg")], knownName: known)
        scan.update(codes: [], lines: [line("100 Filmtabletten")], knownName: known)
        #expect(scan.code == citalopram)
        scan.update(codes: [], lines: [line("Atorvastatin Micro Labs")], knownName: known)
        #expect(scan.code == nil)
        scan.update(codes: [atorvastatin], lines: [], knownName: known)
        #expect(scan.code == atorvastatin)
        #expect(PackageTextParser.name(in: scan.lines) == "Atorvastatin Micro Labs")

        // Direkter Wechsel per PZN verwirft den alten Aufdruck.
        scan.update(codes: [citalopram], lines: [], knownName: known)
        #expect(scan.code == citalopram)
        #expect(scan.lines.isEmpty)

        // Seriennummer ergänzt, zweite Packung derselben PZN ersetzt
        let first = try #require(PackageCode(pzn: "02507447", serial: "A")), second = try #require(PackageCode(pzn: "02507447", serial: "B"))
        scan.update(codes: [citalopram, first], lines: [], knownName: known)
        #expect(scan.code == first)
        scan.update(codes: [citalopram], lines: [], knownName: known)
        #expect(scan.code == first)
        scan.update(codes: [second], lines: [], knownName: known)
        #expect(scan.code == second)
    }

    private func gtinCheck(_ digits: String) -> Int {
        let sum = digits.compactMap(\.wholeNumberValue).reversed().enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 0 ? 3 : 1) }
        return (10 - sum % 10) % 10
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
