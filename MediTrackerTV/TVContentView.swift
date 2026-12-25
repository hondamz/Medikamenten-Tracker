import SwiftUI
import SwiftData

struct TVContentView: View {
    @Query(sort: \Medication.name) private var medications: [Medication]

    var body: some View {
        NavigationStack {
            Group {
                if medications.isEmpty {
                    VStack(spacing: 24) {
                        Image(systemName: "pills.fill")
                            .font(.system(size: 80))
                            .foregroundColor(.secondary)
                        Text("Keine Medikamente")
                            .font(.title2)
                            .foregroundColor(.secondary)
                        Text("Erfasse Medikamente auf deinem iPhone oder iPad.")
                            .font(.callout)
                            .foregroundColor(.secondary)
                        versionLabel
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns: [
                            GridItem(.flexible(), spacing: 40),
                            GridItem(.flexible(), spacing: 40),
                            GridItem(.flexible(), spacing: 40)
                        ], spacing: 40) {
                            section("Regelmäßige Einnahme", "calendar.badge.clock", .cyan, medications.regularByUrgency)
                            section("Bei Bedarf", "hand.tap.fill", .orange, medications.onDemandByName)
                        }
                        .padding(60)

                        versionLabel
                            .padding(.bottom, 40)
                    }
                }
            }
            .navigationDestination(for: PersistentIdentifier.self) { TVDetailView(id: $0) }
        }
    }

    private var versionLabel: some View {
        Text("Version \(AppVersion.displayText)")
            .font(.caption)
            .foregroundColor(.secondary)
    }

    @ViewBuilder
    private func section(_ title: String, _ icon: String, _ color: Color, _ items: [Medication]) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { med in
                    NavigationLink(value: med.persistentModelID) {
                        TVMedicationCard(medication: med)
                    }
                    .buttonStyle(.card)
                }
            } header: {
                MedicationSectionHeader(title: title, systemImage: icon, color: color, count: items.count)
            }
        }
    }
}

struct TVMedicationCard: View {
    let medication: Medication

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                Circle()
                    .fill(medication.statusColor)
                    .frame(width: 16, height: 16)
                Text(medication.name)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            if medication.isOnDemand {
                Text("Bei Bedarf")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 16) {
                        Image(systemName: "pills.fill")
                            .foregroundColor(.secondary)
                        Text("\(Int(medication.remainingTablets)) von \(medication.totalSupply)")
                            .font(.subheadline)
                    }

                    HStack(spacing: 16) {
                        Image(systemName: "calendar")
                            .foregroundColor(.secondary)
                        Text(medication.remainingText)
                            .font(.subheadline)
                            .foregroundColor(medication.remainingDays <= 0 ? .red : .primary)
                    }
                }
            }

            if !medication.isOnDemand {
                ProgressView(value: medication.remainingFraction)
                    .tint(medication.statusColor)
            }
        }
        .padding(24)
        .frame(minHeight: 160)
    }
}
