import SwiftUI
import SwiftData

/// Ordnet Health-Medikamente den Einträgen der App zu und zeigt die Einnahmen der letzten Tage.
struct HealthCheckView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Medication.name) private var medications: [Medication]

    @State private var summaries: [HealthMedicationSummary]?
    @State private var isLoading = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Verknüpfte Medikamente übernehmen ihre Einnahmen aus Health. Tage ohne Eintrag zählen als genommen, „Ausgelassen“ wird nicht abgezogen. Bei Bedarf zählen nur eingetragene Einnahmen.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button {
                        Task { await load() }
                    } label: {
                        HStack {
                            Label("Aus Health lesen", systemImage: "heart.text.square")
                            Spacer()
                            if isLoading { ProgressView() }
                        }
                    }
                    .disabled(isLoading || !HealthMedicationReader.isAvailable)
                    if !HealthMedicationReader.isAvailable {
                        Text("Health ist auf diesem Gerät nicht verfügbar.").foregroundStyle(.secondary)
                    }
                    if let errorText {
                        Text(errorText).foregroundStyle(.red)
                    }
                }

                if let summaries {
                    let proposals = suggestions(in: summaries)
                    if !proposals.isEmpty {
                        Section {
                            ForEach(proposals.sorted { $0.key < $1.key }, id: \.key) { proposal in
                                LabeledContent(proposal.key, value: proposal.value)
                            }
                            Button("Vorschläge übernehmen (\(proposals.count))") {
                                Task { await accept(proposals) }
                            }
                        } header: {
                            Text("Vorschläge: Health und App")
                        }
                    }
                    if summaries.isEmpty {
                        Text("Keine freigegebenen Medikamente gefunden. Die Freigabe änderst du in der Health-App unter deinem Profilbild > Apps.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(summaries) { summary in
                        section(for: summary)
                    }
                    let missing = unlinkedAppNames
                    if !summaries.isEmpty && !missing.isEmpty {
                        Section("Noch nicht verknüpft") {
                            ForEach(missing, id: \.self) { Text($0) }
                        }
                    }
                }
            }
            .navigationTitle("Apple Health")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func section(for summary: HealthMedicationSummary) -> some View {
        Section {
            Picker("Verknüpft mit", selection: linkBinding(for: summary)) {
                Text("Nicht verknüpft").tag(PersistentIdentifier?.none)
                ForEach(medications) { Text($0.name).tag(Optional($0.persistentModelID)) }
            }
            LabeledContent("Genommen", value: "\(summary.takenCount)× (Menge \(summary.takenQuantity.formatted()))")
            LabeledContent("Ausgelassen", value: "\(summary.skippedCount)×")
            LabeledContent("Tage ohne Eintrag", value: "\(summary.daysWithoutEntry)")
            if let lastTaken = summary.lastTaken {
                LabeledContent("Zuletzt", value: lastTaken.formatted(.dateTime.day().month().hour().minute().locale(Locale(identifier: "de_DE"))))
            }
        } header: {
            Text(summary.isArchived ? "\(summary.name) (archiviert)" : summary.name)
        } footer: {
            if summary.conceptName != summary.name { Text(summary.conceptName) }
        }
    }

    private func linkBinding(for summary: HealthMedicationSummary) -> Binding<PersistentIdentifier?> {
        Binding {
            medications.first { $0.healthName == summary.conceptName }?.persistentModelID
        } set: { id in
            let medication = medications.first { $0.persistentModelID == id }
            Task { await HealthSync.link(summary.conceptName, to: medication, in: modelContext) }
        }
    }

    /// Nur für noch nicht verknüpfte, aktive Medikamente.
    private func suggestions(in summaries: [HealthMedicationSummary]) -> [String: String] {
        let linked = Set(medications.map(\.healthName))
        let open = summaries.filter { !$0.isArchived && !linked.contains($0.conceptName) }
        return HealthNameMatcher.suggestions(
            health: open.map { (key: $0.conceptName, names: $0.searchNames) },
            appNames: medications.filter { $0.healthName.isEmpty }.map(\.name)
        )
    }

    private func accept(_ proposals: [String: String]) async {
        for (healthName, appName) in proposals {
            guard let medication = medications.first(where: { $0.name == appName }) else { continue }
            await HealthSync.link(healthName, to: medication, in: modelContext)
        }
    }

    private var unlinkedAppNames: [String] {
        medications.filter(\.healthName.isEmpty).map(\.name)
    }

    private func load() async {
        isLoading = true
        errorText = nil
        defer { isLoading = false }
        do {
            let reader = HealthMedicationReader()
            try await reader.requestAccess()
            summaries = try await reader.loadSummaries()
            await HealthSync.run(in: modelContext)
        } catch {
            errorText = "Lesen fehlgeschlagen: \(error.localizedDescription)"
        }
    }
}
