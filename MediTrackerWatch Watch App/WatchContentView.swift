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
                    section("Regelmäßig", "calendar.badge.clock", .cyan, medications.regularByUrgency)
                    section("Bei Bedarf", "hand.tap.fill", .orange, medications.onDemandByName)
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

    @ViewBuilder
    private func section(_ title: String, _ icon: String, _ color: Color, _ items: [Medication]) -> some View {
        if !items.isEmpty {
            Section {
                ForEach(items) { med in
                    NavigationLink(destination: WatchDetailView(medication: med)) {
                        WatchMedicationRow(medication: med)
                    }
                }
            } header: {
                VStack(alignment: .leading, spacing: 4) {
                    Label(title, systemImage: icon)
                        .font(.headline)
                        .foregroundStyle(color)
                    Capsule()
                        .fill(color.opacity(0.6))
                        .frame(height: 2)
                }
                .padding(.bottom, 4)
            }
        }
    }
}

#Preview {
    WatchContentView()
        .modelContainer(for: Medication.self, inMemory: true)
}
