import SwiftUI

struct TVDetailView: View {
    let medication: Medication

    var body: some View {
        HStack(spacing: 80) {
            // Left: Status
            VStack(spacing: 32) {
                ZStack {
                    Circle()
                        .stroke(statusColor.opacity(0.3), lineWidth: 12)
                        .frame(width: 200, height: 200)
                    Circle()
                        .trim(from: 0, to: progressFraction)
                        .stroke(statusColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .frame(width: 200, height: 200)
                        .rotationEffect(.degrees(-90))

                    VStack(spacing: 4) {
                        if medication.isOnDemand {
                            Image(systemName: "hand.tap.fill")
                                .font(.system(size: 40))
                                .foregroundColor(statusColor)
                            Text("Bei Bedarf")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        } else {
                            Text("\(medication.remainingDays)")
                                .font(.system(size: 56, weight: .bold))
                                .foregroundColor(statusColor)
                            Text("Tage")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                Text(medication.name)
                    .font(.title)
                    .fontWeight(.bold)
            }

            // Right: Details
            VStack(alignment: .leading, spacing: 24) {
                DetailRow(icon: "pills.fill", label: "Packungsgroesse", value: "\(medication.packageSize) Tabletten")

                if medication.bonusTablets > 0 {
                    DetailRow(icon: "plus.square.fill", label: "Nachschub", value: "+\(medication.bonusTablets) Tabletten")
                    DetailRow(icon: "sum", label: "Gesamtvorrat", value: "\(medication.totalSupply) Tabletten")
                }

                if !medication.isOnDemand {
                    DetailRow(icon: "clock.fill", label: "Tagesdosis", value: dosageText)
                    DetailRow(icon: "pills.circle", label: "Verbleibend", value: "\(Int(medication.remainingTablets)) Tabletten")

                    DetailRow(icon: "calendar", label: "Erhalten am", value: formattedDate(medication.receivedDate))

                    if medication.remainingDays > 0 {
                        let endDate = Calendar.current.date(byAdding: .day, value: medication.remainingDays, to: Date()) ?? Date()
                        DetailRow(icon: "calendar.badge.exclamationmark", label: "Reicht bis", value: formattedDate(endDate))
                    }
                } else {
                    DetailRow(icon: "hand.tap.fill", label: "Genommen", value: "\(medication.manualConsumption) Tabletten")
                }

                DetailRow(icon: "sunrise.fill", label: "Einnahmezeit", value: medication.intakeTimes.label)
            }
            .padding(40)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 20))
        }
        .padding(60)
    }

    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .long
        formatter.locale = Locale(identifier: "de_DE")
        return formatter.string(from: date)
    }

    private var dosageText: String {
        if medication.dailyDosage == Double(Int(medication.dailyDosage)) {
            return "\(Int(medication.dailyDosage))x taeglich"
        }
        return String(format: "%.1fx taeglich", medication.dailyDosage)
    }

    private var progressFraction: Double {
        guard medication.totalSupply > 0 else { return 0 }
        return min(1, max(0, medication.remainingTablets / Double(medication.totalSupply)))
    }

    private var statusColor: Color {
        if medication.isOnDemand { return .blue }
        let days = medication.remainingDays
        if days <= 0 { return .red }
        if days <= 3 { return .orange }
        if days <= 7 { return .yellow }
        return .green
    }
}

struct DetailRow: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 30)
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
        .font(.body)
    }
}
