import SwiftUI

extension Medication {
    var statusColor: Color {
        if isOnDemand { return .blue }
        if remainingDays < 7 { return .red }
        if remainingDays < 14 { return .orange }
        return .green
    }

    var remainingFraction: Double {
        guard totalSupply > 0 else { return 0 }
        return min(1, max(0, remainingTablets / Double(totalSupply)))
    }

    var remainingText: String {
        if isOnDemand { return "\(Int(remainingTablets)) übrig" }
        switch remainingDays {
        case ...0: return "Aufgebraucht"
        case 1: return "Noch 1 Tag"
        default: return "Noch \(remainingDays) Tage"
        }
    }
}

extension Collection where Element == Medication {
    var regularByUrgency: [Medication] {
        filter { !$0.isOnDemand }.sorted {
            ($0.remainingDays, $0.name) < ($1.remainingDays, $1.name)
        }
    }
}

struct SupplyRing: View {
    let medication: Medication
    var lineWidth: CGFloat = 3

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: medication.remainingFraction)
                .stroke(medication.statusColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
    }
}

struct MacCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(.background.secondary, in: .rect(cornerRadius: 12))
    }
}

struct MacMetric: View {
    let label: String
    let value: String

    var body: some View {
        MacCard {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.title2.weight(.medium))
                    .monospacedDigit()
            }
        }
    }
}
