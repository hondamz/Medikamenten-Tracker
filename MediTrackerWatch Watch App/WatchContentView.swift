import SwiftUI
import SwiftData

struct WatchContentView: View {
    @Query(sort: \Medication.name) private var medications: [Medication]

    var body: some View {
        NavigationStack {
            if medications.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "pills")
                        .font(.title)
                        .foregroundStyle(.secondary)
                    Text("Keine Medikamente")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    versionLabel
                }
            } else {
                List {
                    ForEach(sortedMedications) { med in
                        NavigationLink(destination: WatchDetailView(medication: med)) {
                            WatchMedicationRow(medication: med)
                        }
                    }
                    versionLabel
                        .frame(maxWidth: .infinity)
                        .listRowBackground(Color.clear)
                }
                .navigationTitle("Medi-Tracker")
            }
        }
    }

    private var versionLabel: some View {
        Text("Version \(AppVersion.displayText)")
            .font(.caption2)
            .foregroundStyle(.secondary)
    }

    private var sortedMedications: [Medication] {
        medications.sorted { $0.remainingDays < $1.remainingDays }
    }
}

#Preview {
    WatchContentView()
        .modelContainer(for: Medication.self, inMemory: true)
}
