import SwiftUI

struct MacOverviewView: View {
    let medications: [Medication]
    let today: Date
    let onSelect: (Medication) -> Void

    private let horizonDays = 42

    private var regular: [Medication] { medications.regularByUrgency }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Übersicht")
                        .font(.largeTitle.bold())
                    Text(today.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "de_DE"))))
                        .foregroundStyle(.secondary)
                }

                if let first = regular.first {
                    if first.remainingDays < 14 {
                        banner(for: first)
                    }
                    HStack(spacing: 12) {
                        MacMetric(label: "Unter 7 Tagen", value: "\(regular.filter { $0.remainingDays < 7 }.count)")
                        MacMetric(label: "7 bis 13 Tage", value: "\(regular.filter { (7..<14).contains($0.remainingDays) }.count)")
                        MacMetric(label: "Ausreichend", value: "\(regular.filter { $0.remainingDays >= 14 }.count)")
                    }
                    timeline
                }
            }
            .padding(24)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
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
        .navigationTitle("Medi-Tracker")
    }

    private func banner(for first: Medication) -> some View {
        Button { onSelect(first) } label: {
            HStack(spacing: 14) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title)
                    .foregroundStyle(first.statusColor)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(first.name): \(first.remainingText)")
                        .font(.headline)
                    if regular.count > 1 {
                        Text("Als Nächstes: \(regular[1].name) (\(regular[1].remainingText))")
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .padding(16)
            .background(first.statusColor.opacity(0.14), in: .rect(cornerRadius: 12))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var timeline: some View {
        MacCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Reichweite der nächsten 6 Wochen")
                    .font(.headline)
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                    ForEach(regular) { medication in
                        GridRow {
                            Button { onSelect(medication) } label: {
                                Text(medication.name)
                                    .lineLimit(1)
                                    .frame(width: 190, alignment: .leading)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                            .help(medication.name)

                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(.quaternary)
                                    Capsule()
                                        .fill(medication.statusColor)
                                        .frame(width: max(8, geometry.size.width * barFraction(medication)))
                                }
                            }
                            .frame(height: 8)
                            .accessibilityLabel(medication.remainingText)

                            Text(medication.remainingDays > 0
                                 ? medication.depletionDate.formatted(.dateTime.day(.twoDigits).month(.twoDigits).locale(Locale(identifier: "de_DE")))
                                 : "leer")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                                .gridColumnAlignment(.trailing)
                        }
                        .frame(minHeight: 22)
                    }
                    GridRow {
                        Color.clear.frame(width: 1, height: 1)
                        HStack {
                            Text("Heute")
                            Spacer()
                            Text("3 Wochen")
                            Spacer()
                            Text("6 Wochen")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        Color.clear.frame(width: 1, height: 1)
                    }
                }
            }
        }
    }

    private func barFraction(_ medication: Medication) -> Double {
        min(1, Double(max(0, medication.remainingDays)) / Double(horizonDays))
    }
}
