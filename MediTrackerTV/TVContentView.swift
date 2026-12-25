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
                            ForEach(sortedMedications) { med in
                                NavigationLink(value: med.persistentModelID) {
                                    TVMedicationCard(medication: med)
                                }
                                .buttonStyle(.card)
                            }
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

    private var sortedMedications: [Medication] {
        medications.sorted { med1, med2 in
            let days1 = med1.isOnDemand ? 999 : med1.remainingDays
            let days2 = med2.isOnDemand ? 999 : med2.remainingDays
            return days1 < days2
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
