import SwiftUI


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
