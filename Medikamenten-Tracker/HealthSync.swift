import Foundation
import SwiftData

/// Überträgt die Einnahmen aus Health in den Vorrat der verknüpften Medikamente.
@MainActor
enum HealthSync {
    /// Nur Geräte, auf denen der Nutzer verknüpft hat, schreiben Werte. Die anderen erhalten sie über iCloud.
    static let enabledKey = "healthSyncEnabled"

    static func run(in context: ModelContext) async {
        guard UserDefaults.standard.bool(forKey: enabledKey), HealthMedicationReader.isAvailable,
              let linked = try? context.fetch(FetchDescriptor<Medication>(predicate: #Predicate { $0.healthName != "" })),
              let earliest = linked.map(\.receivedDate).min(),
              // Bei einem Lesefehler (z.B. gesperrtes Gerät) bleiben die bisherigen Werte stehen.
              let doses = try? await HealthMedicationReader().loadDoses(since: Calendar.current.startOfDay(for: earliest))
        else { return }

        var changed = false
        for medication in linked where !medication.isDeleted {
            guard let entries = doses[medication.healthName] else { continue }
            let value = medication.isOnDemand
                ? HealthConsumption.onDemandTotal(doses: entries, since: medication.receivedDate)
                : HealthConsumption.correction(
                    doses: entries, receivedDate: medication.receivedDate,
                    dosePerIntake: medication.dailyDosage, intakesPerDay: medication.intakesPerDay, now: Date()
                )
            // Nur echte Änderungen schreiben, sonst löst jeder Lauf einen iCloud-Abgleich aus.
            if abs(medication.healthCorrection - value) > 0.001 {
                medication.healthCorrection = value
                changed = true
            }
        }
        if changed { publish(context) }
    }

    static func link(_ healthName: String, to medication: Medication?, in context: ModelContext) async {
        let all = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        for other in all where other.healthName == healthName && other !== medication {
            other.healthName = ""
            other.healthCorrection = 0
        }
        if let medication, medication.healthName != healthName {
            medication.healthName = healthName
            medication.healthCorrection = 0
        }
        UserDefaults.standard.set(true, forKey: enabledKey)
        publish(context)
        await run(in: context)
    }

    private static func publish(_ context: ModelContext) {
        try? context.save()
        WidgetDataExporter.export(from: context)
        NotificationManager.shared.rescheduleAll(from: context)
    }
}
