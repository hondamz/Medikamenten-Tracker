import SwiftUI
import SwiftData

struct MedicationDetailView: View {
    let id: PersistentIdentifier

    @Query private var medications: [Medication]
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var today = Date()

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            // Über die ID gesucht, weil das Medikament währenddessen gelöscht werden kann
            if let medication = medications.first(where: { $0.persistentModelID == id }) {
                content(medication)
            } else {
                ContentUnavailableView("Medikament nicht mehr vorhanden", systemImage: "tray")
            }
        }
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: scenePhase) {
            if scenePhase == .active { today = Date() }
        }
    }

    private func content(_ medication: Medication) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                header(medication)
                    .padding(.bottom, 4)

                if let expiry = medication.nextExpiry, medication.showsExpiryWarning {
                    card {
                        Label(
                            "\(medication.isExpired ? "Verfallen" : "Verfällt") am \(expiry.germanText)",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .foregroundStyle(AppTheme.warning)
                    }
                }

                if medication.isOnDemand {
                    card { OnDemandIntakeRow(medication: medication) }
                } else if medication.dailyConsumption > 0 {
                    card { SupplyChart(medication: medication, today: today) }
                }

                card { MedicationLinksView(medication: medication) }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .regular ? 220 : 150), spacing: 12)], spacing: 12) {
                    metric("Vorrat", "\(Int(medication.remainingTablets)) von \(medication.totalSupply)")
                    if !medication.isOnDemand {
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
            .padding()
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
    }

    private func header(_ medication: Medication) -> some View {
        HStack(spacing: 18) {
            ZStack {
                SupplyRing(medication: medication, lineWidth: 9)
                VStack(spacing: 0) {
                    Text("\(medication.isOnDemand ? Int(medication.remainingTablets) : medication.remainingDays)")
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text(medication.isOnDemand ? "übrig" : (medication.remainingDays == 1 ? "Tag" : "Tage"))
                        .font(.caption)
                        .foregroundStyle(AppTheme.textSecondary)
                }
                .padding(.horizontal, 14)
            }
            .frame(width: 100, height: 100)
            .accessibilityElement(children: .combine)

            VStack(alignment: .leading, spacing: 6) {
                Text(medication.name)
                    .font(.title2.bold())
                Text(statusText(medication))
                    .font(.headline)
                    .foregroundStyle(medication.statusColor)
            }
        }
        .foregroundStyle(AppTheme.textPrimary)
    }

    private func statusText(_ medication: Medication) -> String {
        if medication.isOnDemand { return "Bei Bedarf" }
        return medication.remainingDays > 0 ? "Reicht bis \(medication.depletionDate.germanText)" : "Aufgebraucht"
    }

    private func metric(_ label: String, _ value: String) -> some View {
        card {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                Text(value)
                    .font(.headline)
                    .foregroundStyle(AppTheme.textPrimary)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(AppTheme.cardBackground, in: .rect(cornerRadius: 14))
    }
}
