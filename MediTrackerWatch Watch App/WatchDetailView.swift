import SwiftUI

struct WatchDetailView: View {
    let medication: Medication

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 12, height: 12)
                    Text(medication.name)
                        .font(.headline)
                }

                if medication.isOnDemand {
                    InfoItem(label: "Typ", value: "Bei Bedarf")
                    InfoItem(label: "Verfügbar", value: "\(Int(medication.remainingTablets)) von \(medication.unit.text(medication.totalSupply))")
                } else {
                    InfoItem(label: "Verbleibend", value: "\(medication.remainingDays) Tage")
                    InfoItem(label: "Vorrat", value: "\(Int(medication.remainingTablets)) von \(medication.unit.text(medication.totalSupply))")
                    InfoItem(label: "Dosis", value: medication.dosageShortDescription)
                    InfoItem(label: "Reicht bis", value: formattedDate(medication.depletionDate))

                    if medication.intakeTimeRawValue > 0 {
                        InfoItem(label: "Einnahme", value: medication.intakeTimes.displayText)
                    }
                }
            }
            .padding(.horizontal)
        }
        .navigationTitle("Details")
    }

    private var statusColor: Color {
        let days = medication.remainingDays
        if days < 7 { return .red }
        if days < 14 { return .orange }
        return .green
    }

    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }
}

struct InfoItem: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption)
        }
    }
}
