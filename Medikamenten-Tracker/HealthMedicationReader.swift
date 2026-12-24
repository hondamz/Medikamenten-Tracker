import Foundation
import HealthKit

/// Ordnet Medikamente aus Health über den Namen den Einträgen der App zu.
enum HealthNameMatcher {
    /// Vorschläge als [Health-Name: App-Name]. Jeder App-Eintrag wird höchstens einmal vorgeschlagen.
    static func suggestions(health: [(key: String, names: [String])], appNames: [String]) -> [String: String] {
        var result: [String: String] = [:]
        let matches = health.compactMap { item in
            bestMatch(for: item.names, in: appNames).map { app in
                (key: item.key, app: app, score: item.names.map { score($0, app) }.max() ?? 0)
            }
        }
        for (app, candidates) in Dictionary(grouping: matches, by: \.app) {
            let top = candidates.map(\.score).max()
            let best = candidates.filter { $0.score == top }
            if best.count == 1 { result[best[0].key] = app }
        }
        return result
    }

    static func bestMatch(for healthNames: [String], in appNames: [String]) -> String? {
        let ranked = appNames
            .map { name in (name: name, score: healthNames.map { score($0, name) }.max() ?? 0) }
            .filter { $0.score > 0 }
            .sorted { $0.score > $1.score }
        guard let best = ranked.first else { return nil }
        // Bei Gleichstand lieber keine Zuordnung als eine falsche.
        if ranked.count > 1 && ranked[1].score == best.score { return nil }
        return best.name
    }

    /// 0 = passt nicht. Ein gemeinsames Wort ist Pflicht, gleiche Zahlen (Stärke) erhöhen den Wert.
    static func score(_ first: String, _ second: String) -> Int {
        let a = tokens(first), b = tokens(second)
        let sharedWords = a.words.intersection(b.words).count
        guard sharedWords > 0 else { return 0 }
        if !a.numbers.isEmpty && !b.numbers.isEmpty && a.numbers.isDisjoint(with: b.numbers) { return 0 }
        return sharedWords * 10 + a.numbers.intersection(b.numbers).count
    }

    private static let genericWords: Set<String> = [
        "tablette", "tabletten", "filmtablette", "filmtabletten", "kapsel", "kapseln", "spray", "tropfen",
        "tablet", "tablets", "capsule", "capsules", "mikrogramm", "milligramm", "ratiopharm", "hexal", "stada", "heumann"
    ]

    private static func tokens(_ text: String) -> (words: Set<String>, numbers: Set<String>) {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
        let words = folded.split { !$0.isLetter }.map(String.init).filter { ($0.count >= 4 || $0 == "ol") && !genericWords.contains($0) }
        let numbers = folded.split { !$0.isNumber }.map(String.init)
        return (Set(words), Set(numbers))
    }
}

struct HealthDose {
    let date: Date
    /// 0 = ausgelassen
    let quantity: Double
}

/// Rechnet Health-Einträge in eine Korrektur des Vorrats um.
enum HealthConsumption {
    /// Abweichung vom Plan. Fehlende Einträge zählen als genommen, nur „Ausgelassen“ wird nicht abgezogen.
    static func correction(doses: [HealthDose], receivedDate: Date, dosePerIntake: Double, intakesPerDay: Int,
                           now: Date, calendar: Calendar = .current) -> Double {
        // Wie die Tageszählung der App: Der Tag des Erhalts zählt noch nicht mit.
        let received = calendar.startOfDay(for: receivedDate)
        let today = calendar.startOfDay(for: now)
        let byDay = Dictionary(grouping: doses) { calendar.startOfDay(for: $0.date) }
        return byDay.filter { $0.key > received && $0.key <= today }.values.reduce(0) { sum, entries in
            let unlogged = Double(max(0, intakesPerDay - entries.count))
            let actual = entries.reduce(0) { $0 + $1.quantity } + unlogged * dosePerIntake
            return sum + actual - Double(intakesPerDay) * dosePerIntake
        }
    }

    static func onDemandTotal(doses: [HealthDose], since receivedDate: Date) -> Double {
        doses.filter { $0.date >= receivedDate }.reduce(0) { $0 + $1.quantity }
    }
}

struct HealthMedicationSummary: Identifiable {
    let id: HKHealthConceptIdentifier
    let name: String
    let conceptName: String
    let isArchived: Bool
    let takenCount: Int
    let takenQuantity: Double
    let skippedCount: Int
    let daysWithoutEntry: Int
    let lastTaken: Date?

    var searchNames: [String] { name == conceptName ? [name] : [name, conceptName] }
}

/// Liest Medikamente und Einnahmen aus Health. Schreibt nichts.
@MainActor
struct HealthMedicationReader {
    static let periodDays = 30
    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private let store = HKHealthStore()

    func requestAccess() async throws {
        try await store.requestPerObjectReadAuthorization(for: HKObjectType.userAnnotatedMedicationType(), predicate: nil)
    }

    /// Einträge je Health-Name. Nicht freigegebene Medikamente fehlen im Ergebnis.
    func loadDoses(since start: Date) async throws -> [String: [HealthDose]] {
        let medications = try await HKUserAnnotatedMedicationQueryDescriptor().result(for: store)
        let events = try await loadEvents(since: start)
        var result: [String: [HealthDose]] = [:]
        for item in medications {
            let doses = (events[item.medication.identifier] ?? []).compactMap { event -> HealthDose? in
                // Nachträglich protokollierte Einnahmen gehören zum geplanten Tag.
                let date = event.scheduledDate ?? event.startDate
                switch event.logStatus {
                case .taken: return HealthDose(date: date, quantity: event.doseQuantity ?? event.scheduledDoseQuantity ?? 1)
                case .skipped: return HealthDose(date: date, quantity: 0)
                default: return nil
                }
            }
            result[item.medication.displayText, default: []] += doses
        }
        return result
    }

    private func loadEvents(since start: Date) async throws -> [HKHealthConceptIdentifier: [HKMedicationDoseEvent]] {
        let samples = try await HKSampleQueryDescriptor(
            predicates: [.sample(
                type: HKObjectType.medicationDoseEventType(),
                predicate: HKQuery.predicateForSamples(withStart: start, end: Date())
            )],
            sortDescriptors: [SortDescriptor(\.startDate)]
        ).result(for: store)
        return Dictionary(grouping: samples.compactMap { $0 as? HKMedicationDoseEvent }, by: \.medicationConceptIdentifier)
    }

    func loadSummaries() async throws -> [HealthMedicationSummary] {
        let medications = try await HKUserAnnotatedMedicationQueryDescriptor().result(for: store)

        let calendar = Calendar.current
        let now = Date()
        let start = calendar.date(byAdding: .day, value: -Self.periodDays, to: calendar.startOfDay(for: now)) ?? now
        let events = try await loadEvents(since: start)

        return medications.map { item in
            let doses = events[item.medication.identifier] ?? []
            let taken = doses.filter { $0.logStatus == .taken }
            let skipped = doses.filter { $0.logStatus == .skipped }
            return HealthMedicationSummary(
                id: item.medication.identifier,
                name: item.nickname.flatMap { $0.isEmpty ? nil : $0 } ?? item.medication.displayText,
                conceptName: item.medication.displayText,
                isArchived: item.isArchived,
                takenCount: taken.count,
                takenQuantity: taken.reduce(0) { $0 + ($1.doseQuantity ?? 1) },
                skippedCount: skipped.count,
                daysWithoutEntry: Self.daysWithoutEntry((taken + skipped).map(\.startDate), until: now, calendar: calendar),
                lastTaken: taken.map(\.startDate).max()
            )
        }
        .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    /// Volle Tage ohne Eintrag zwischen dem ersten Eintrag im Zeitraum und gestern.
    nonisolated static func daysWithoutEntry(_ dates: [Date], until now: Date, calendar: Calendar) -> Int {
        guard let first = dates.min() else { return 0 }
        let today = calendar.startOfDay(for: now)
        let firstDay = calendar.startOfDay(for: first)
        let total = calendar.dateComponents([.day], from: firstDay, to: today).day ?? 0
        let logged = Set(dates.map { calendar.startOfDay(for: $0) }.filter { $0 < today })
        return max(0, total - logged.count)
    }
}
