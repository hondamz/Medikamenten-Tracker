import SwiftUI

struct WatchMedicationRow: View {
    let medication: Medication

    var body: some View {
        HStack {
            Circle()
                .fill(statusColor)
                .frame(width: 10, height: 10)

            VStack(alignment: .leading, spacing: 2) {
                Text(medication.name)
                    .font(.caption)
                    .lineLimit(1)

                if medication.isOnDemand {
                    Text("\(Int(medication.remainingTablets)) Stk.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text("\(medication.remainingDays) Tage")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if !medication.isOnDemand {
                Text("\(medication.remainingDays)")
                    .font(.headline)
                    .foregroundStyle(statusColor)
            }
        }
    }

    private var statusColor: Color {
        let days = medication.remainingDays
        if days <= 0 { return .red }
        if days <= 7 { return .orange }
        return .green
    }
}
