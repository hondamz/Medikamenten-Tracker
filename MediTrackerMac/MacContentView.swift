import Combine
import SwiftUI
import SwiftData

enum MacSelection: Hashable {
    case overview
    case medication(PersistentIdentifier)
}

struct MacContentView: View {
    @Query(sort: \Medication.name) private var medications: [Medication]
    @State private var selection: MacSelection? = .overview
    @State private var searchText = ""
    @State private var today = Date()

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                if searchText.isEmpty {
                    Label("Übersicht", systemImage: "square.grid.2x2")
                        .tag(MacSelection.overview)
                }
                group("Bald leer", filtered.regularByUrgency.filter { $0.remainingDays < 14 })
                group("Ausreichend", filtered.regularByUrgency.filter { $0.remainingDays >= 14 })
                group("Bei Bedarf", filtered.filter(\.isOnDemand))
            }
            .searchable(text: $searchText, placement: .sidebar, prompt: "Suchen")
            .overlay {
                if !searchText.isEmpty && filtered.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Text("Version \(AppVersion.displayText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(8)
            }
            .navigationSplitViewColumnWidth(min: 260, ideal: 280, max: 380)
        } detail: {
            if let medication = selectedMedication {
                MacDetailView(medication: medication, today: today)
            } else {
                MacOverviewView(medications: medications, today: today) { medication in
                    searchText = ""
                    selection = .medication(medication.persistentModelID)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            today = Date()
        }
    }

    private var filtered: [Medication] {
        guard !searchText.isEmpty else { return medications }
        return medications.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    private var selectedMedication: Medication? {
        guard case .medication(let id) = selection else { return nil }
        return medications.first { $0.persistentModelID == id }
    }

    @ViewBuilder
    private func group(_ title: String, _ items: [Medication]) -> some View {
        if !items.isEmpty {
            Section(title) {
                ForEach(items) { medication in
                    MacMedicationRow(medication: medication, today: today)
                        .tag(MacSelection.medication(medication.persistentModelID))
                }
            }
        }
    }
}

struct MacMedicationRow: View {
    let medication: Medication
    let today: Date

    var body: some View {
        HStack(spacing: 10) {
            SupplyRing(medication: medication)
                .frame(width: 20, height: 20)
            Text(medication.name)
                .lineLimit(1)
                .help(medication.name)
            Spacer()
            Text("\(medication.remainingDays)")
                .foregroundStyle(medication.statusColor)
                .fontWeight(.medium)
                .monospacedDigit()
                .accessibilityLabel(medication.remainingText)
        }
        .padding(.vertical, 2)
    }
}
