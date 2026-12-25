import SwiftUI
import SwiftData

struct TVDetailView: View {
    let id: PersistentIdentifier

    @Query private var medications: [Medication]
    @Environment(\.scenePhase) private var scenePhase
    @State private var today = Date()

    var body: some View {
        Group {
            // Über die ID gesucht, weil iCloud das Medikament währenddessen löschen kann
            if let medication = medications.first(where: { $0.persistentModelID == id }) {
                content(medication)
            } else {
                ContentUnavailableView("Medikament nicht mehr vorhanden", systemImage: "tray")
            }
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active { today = Date() }
        }
    }

    private func content(_ medication: Medication) -> some View {
        VStack(alignment: .leading, spacing: 40) {
            header(medication)

            HStack(alignment: .top, spacing: 30) {
                if !medication.isOnDemand && medication.dailyConsumption > 0 {
                    SupplyChart(medication: medication, today: today, height: nil)
                        .padding(30)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(.regularMaterial, in: .rect(cornerRadius: 24))
                }
                metrics(medication)
                    .frame(maxWidth: medication.isOnDemand ? .infinity : 760)
            }
            MedicationLinksView(medication: medication)
                .padding(24)
                .background(.regularMaterial, in: .rect(cornerRadius: 24))
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func header(_ medication: Medication) -> some View {
        HStack(spacing: 40) {
            ZStack {
                SupplyRing(medication: medication, lineWidth: 16)
                VStack(spacing: 0) {
                    Text("\(medication.isOnDemand ? Int(medication.remainingTablets) : medication.remainingDays)")
                        .font(.system(size: 60, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text(medication.isOnDemand ? "übrig" : (medication.remainingDays == 1 ? "Tag" : "Tage"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 28)
            }
            .frame(width: 200, height: 200)

            VStack(alignment: .leading, spacing: 10) {
                Text(medication.name)
                    .font(.title2.bold())
                    .lineLimit(2)
                Text(statusText(medication))
                    .font(.headline)
                    .foregroundStyle(medication.statusColor)
                if let expiry = medication.nextExpiry, medication.showsExpiryWarning {
                    Label(
                        "\(medication.isExpired ? "Verfallen" : "Verfällt") am \(expiry.germanText)",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.callout)
                    .foregroundStyle(.orange)
                }
            }
        }
    }

    private func metrics(_ medication: Medication) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 24), count: medication.isOnDemand ? 3 : 2)
        return LazyVGrid(columns: columns, spacing: 24) {
            metric("Vorrat", "\(Int(medication.remainingTablets)) von \(medication.totalSupply)")
            if medication.isOnDemand {
                metric("Genommen", medication.unit.text(medication.consumedTablets))
            } else {
                metric("Tagesdosis", medication.unit.text(medication.dailyConsumption))
                metric("Einnahme", medication.intakeTimes.displayText)
            }
            metric("Packungsgröße", medication.unit.text(medication.packageSize))
            if medication.bonusTablets > 0 {
                metric("Nachschub", "+\(medication.unit.text(medication.bonusTablets))")
            }
            metric("Erhalten am", medication.receivedDate.germanText)
            if let expiry = medication.nextExpiry, !medication.showsExpiryWarning {
                metric("Verwendbar bis", expiry.germanText)
            }
        }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(24)
        .background(.regularMaterial, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .combine)
    }

    private func statusText(_ medication: Medication) -> String {
        if medication.isOnDemand { return "Bei Bedarf" }
        return medication.remainingDays > 0 ? "Reicht bis \(medication.depletionDate.germanText)" : "Aufgebraucht"
    }
}
