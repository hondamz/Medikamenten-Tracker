import SwiftUI
import SwiftData

struct MedicationListView: View {
    @Query(sort: \Medication.name) private var medications: [Medication]
    @Environment(\.scenePhase) private var scenePhase
    @State private var day = Calendar.current.startOfDay(for: Date())

    var body: some View {
        Group {
            if medications.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "tray")
                        .font(.system(size: 50))
                        .foregroundColor(AppTheme.textSecondary)
                    Text("Keine Medikamente vorhanden")
                        .font(.headline)
                        .foregroundColor(AppTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        section("Regelmäßige Einnahme", "calendar.badge.clock", AppTheme.accent, medications.regularByUrgency)
                        section("Bei Bedarf", "hand.tap.fill", AppTheme.warning, medications.onDemandByName)
                    }
                    .padding()
                }
            }
        }
        // Neu berechnen, sobald ein neuer Tag beginnt. Sonst bleibt die Scrollposition erhalten.
        .id(day)
        .onAppear(perform: updateDay)
        .onChange(of: scenePhase) {
            if scenePhase == .active { updateDay() }
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ icon: String, _ color: Color, _ items: [Medication]) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { medication in
                    NavigationLink(value: medication.persistentModelID) {
                        MedicationStatusCard(medication: medication)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                MedicationSectionHeader(title: title, systemImage: icon, color: color, count: items.count)
                    .padding(.bottom, 4)
            } footer: {
                Color.clear.frame(height: 20)
            }
        }
    }

    private func updateDay() {
        day = Calendar.current.startOfDay(for: Date())
    }
}

struct MedicationStatusCard: View {
    let medication: Medication

    private var isLow: Bool {
        medication.remainingDays < 7
    }

    private var dateFormatter: DateFormatter {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = Locale(identifier: "de_DE")
        return formatter
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(medication.name)
                    .font(.headline)
                    .foregroundColor(AppTheme.textPrimary)

                Spacer()

                if medication.isOnDemand {
                    Text("Bei Bedarf")
                        .font(.caption)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(AppTheme.warning.opacity(0.2))
                        .foregroundColor(AppTheme.warning)
                        .clipShape(Capsule())
                }
            }

            // Einnahmezeiten
            if medication.intakeTimeRawValue > 0 {
                IntakeTimeBadges(intakeTimes: medication.intakeTimes)
            }

            HStack(spacing: 20) {
                // Restliche Tabletten
                HStack(spacing: 6) {
                    Image(systemName: medication.unit.icon)
                        .foregroundColor(AppTheme.accent)
                    Text("\(medication.remainingAmountText) übrig")
                        .font(.subheadline)
                        .foregroundColor(AppTheme.textSecondary)
                }

                Spacer()

                // Datum bis zu dem sie reichen
                if !medication.isOnDemand {
                    HStack(spacing: 6) {
                        Image(systemName: "calendar")
                            .foregroundColor(isLow ? AppTheme.danger : AppTheme.accent)
                        Text("bis \(dateFormatter.string(from: medication.depletionDate))")
                            .font(.subheadline)
                            .foregroundColor(isLow ? AppTheme.danger : AppTheme.textSecondary)
                            .fontWeight(isLow ? .bold : .regular)
                    }
                }
            }

            if medication.isOnDemand {
                OnDemandIntakeRow(medication: medication)
            }

            if let expiry = medication.nextExpiry, medication.showsExpiryWarning {
                Label(
                    medication.isExpired ? "Verfallen am \(dateFormatter.string(from: expiry))" : "Verfällt am \(dateFormatter.string(from: expiry))",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.subheadline)
                .foregroundColor(AppTheme.warning)
            }

            // Fortschrittsbalken
            if !medication.isOnDemand {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(AppTheme.background)
                            .frame(height: 6)

                        RoundedRectangle(cornerRadius: 4)
                            .fill(progressColor)
                            .frame(width: geo.size.width * progressFraction, height: 6)
                    }
                }
                .frame(height: 6)
            }
        }
        .padding()
        .background(AppTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var progressFraction: CGFloat {
        guard medication.totalSupply > 0 else { return 0 }
        return CGFloat(medication.remainingTablets / Double(medication.totalSupply))
    }

    private var progressColor: Color {
        if medication.remainingDays < 7 {
            return AppTheme.danger
        } else if medication.remainingDays < 14 {
            return AppTheme.warning
        }
        return AppTheme.success
    }
}

#Preview {
    MedicationListView()
        .background(AppTheme.background)
        .modelContainer(for: Medication.self, inMemory: true)
}

/// Erfasst Einnahmen bei Bedarf. Bei Verknüpfung mit Health kommen sie von dort, sonst würden sie doppelt zählen.
struct OnDemandIntakeRow: View {
    let medication: Medication
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        HStack(spacing: 14) {
            Text("Genommen: \(medication.unit.text(medication.consumedTablets))")
                .font(.subheadline)
                .foregroundColor(AppTheme.textSecondary)

            Spacer()

            if medication.healthName.isEmpty {
                button("minus.circle.fill", label: "Einnahme zurücknehmen", enabled: medication.manualConsumption > 0) {
                    medication.manualConsumption -= 1
                }
                button("plus.circle.fill", label: "Einnahme erfassen", enabled: medication.remainingTablets >= 1) {
                    medication.manualConsumption += 1
                }
            } else {
                Label("aus Health", systemImage: "heart.fill")
                    .font(.caption)
                    .foregroundColor(AppTheme.textSecondary)
            }
        }
    }

    private func button(_ icon: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            WidgetDataExporter.export(from: modelContext)
        } label: {
            Image(systemName: icon)
                .font(.title)
                .foregroundColor(enabled ? AppTheme.accentLight : AppTheme.textSecondary.opacity(0.4))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }
}
