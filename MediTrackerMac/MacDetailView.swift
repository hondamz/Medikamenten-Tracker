import SwiftUI

struct MacDetailView: View {
    let medication: Medication

    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                // Header
                HStack(spacing: 24) {
                    ZStack {
                        Circle()
                            .stroke(statusColor.opacity(0.3), lineWidth: 8)
                            .frame(width: 120, height: 120)
                        Circle()
                            .trim(from: 0, to: progressFraction)
                            .stroke(statusColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .frame(width: 120, height: 120)
                            .rotationEffect(.degrees(-90))

                        VStack(spacing: 2) {
                            if medication.isOnDemand {
                                Image(systemName: "hand.tap.fill")
                                    .font(.title2)
                                    .foregroundColor(statusColor)
                            } else {
                                Text("\(medication.remainingDays)")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundColor(statusColor)
                                Text("Tage")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(medication.name)
                            .font(.largeTitle)
                            .fontWeight(.bold)

                        if medication.isOnDemand {
                            Text("Bei Bedarf")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        } else {
                            Text("\(Int(medication.remainingTablets)) von \(medication.totalSupply) Tabletten verbleibend")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }

                    Spacer()
                }

                Divider()

                // Details Grid
                LazyVGrid(columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible())
                ], spacing: 20) {
                    MacInfoCard(icon: "pills.fill", label: "Packungsgroesse", value: "\(medication.packageSize) Tabletten")

                    if medication.bonusTablets > 0 {
                        MacInfoCard(icon: "plus.square.fill", label: "Nachschub", value: "+\(medication.bonusTablets) Tabletten")
                    }

                    if !medication.isOnDemand {
                        MacInfoCard(icon: "clock.fill", label: "Tagesdosis", value: dosageText)
                        MacInfoCard(icon: "pills.circle", label: "Verbleibend", value: "\(Int(medication.remainingTablets)) Tabletten")
                        MacInfoCard(icon: "calendar", label: "Erhalten am", value: formattedDate(medication.receivedDate))

                        if medication.remainingDays > 0 {
                            let endDate = Calendar.current.date(byAdding: .day, value: medication.remainingDays, to: Date()) ?? Date()
                            MacInfoCard(icon: "calendar.badge.exclamationmark", label: "Reicht bis", value: formattedDate(endDate))
                        }
                    } else {
                        MacInfoCard(icon: "hand.tap.fill", label: "Genommen", value: "\(medication.manualConsumption) Tabletten")
                    }

                    MacInfoCard(icon: "sunrise.fill", label: "Einnahmezeit", value: medication.intakeTimes.label)
                }
            }
            .padding(32)
        }
        .navigationTitle(medication.name)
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

struct MacInfoCard: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.blue)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.body)
                    .fontWeight(.medium)
            }
            Spacer()
        }
        .padding(12)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
