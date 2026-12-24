import SwiftUI
import SwiftData

struct MacContentView: View {
    @Query(sort: \Medication.name) private var medications: [Medication]
    @State private var selectedMedication: Medication?

    var body: some View {
        NavigationSplitView {
            List(sortedMedications, selection: $selectedMedication) { med in
                MacMedicationRow(medication: med)
                    .tag(med)
            }
            .navigationTitle("Medikamente")
            .safeAreaInset(edge: .bottom) {
                Text("Version \(AppVersion.displayText)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(8)
            }
            .overlay {
                if medications.isEmpty {
                    ContentUnavailableView {
                        Label("Keine Medikamente", systemImage: "pills.fill")
                    } description: {
                        Text("Erfasse Medikamente auf deinem iPhone oder iPad.")
                    }
                }
            }
        } detail: {
            if let medication = selectedMedication {
                MacDetailView(medication: medication)
            } else {
                ContentUnavailableView {
                    Label("Medikament auswaehlen", systemImage: "hand.point.left.fill")
                } description: {
                    Text("Waehle ein Medikament aus der Liste.")
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var sortedMedications: [Medication] {
        medications.sorted { med1, med2 in
            let days1 = med1.isOnDemand ? 999 : med1.remainingDays
            let days2 = med2.isOnDemand ? 999 : med2.remainingDays
            return days1 < days2
        }
    }
}

struct MacMedicationRow: View {
    let medication: Medication

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(statusColor)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(medication.name)
                    .font(.body)
                    .fontWeight(.medium)

                if medication.isOnDemand {
                    Text("Bei Bedarf")
                        .font(.caption)
                        .foregroundColor(.secondary)
                } else {
                    Text("\(Int(medication.remainingTablets)) von \(medication.totalSupply) — noch \(medication.remainingDays) Tage")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if !medication.isOnDemand {
                Text("\(medication.remainingDays)d")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(statusColor)
                    .monospacedDigit()
            }
        }
        .padding(.vertical, 4)
    }

    private var statusColor: Color {
        if medication.isOnDemand { return .blue }
        let days = medication.remainingDays
        if days < 7 { return .red }
        if days < 14 { return .orange }
        return .green
    }
}
