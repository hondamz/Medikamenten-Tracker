import Combine
import SwiftUI
import SwiftData

struct MacMenuBarLabel: View {
    @Query private var medications: [Medication]
    @State private var today = Date()

    var body: some View {
        let first = medications.regularByUrgency.first
        HStack {
            Image(systemName: "pills.fill")
            if let first {
                Text(first.remainingDays > 0 ? "\(first.remainingDays) T" : "leer")
            }
        }
        .accessibilityLabel(first.map { "\($0.name), \($0.remainingText)" } ?? "Medi-Tracker")
        .id(today)
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            today = Date()
        }
    }
}

struct MacMenuBarView: View {
    @Query private var medications: [Medication]
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Nächste Engpässe")
                .font(.headline)

            if medications.regularByUrgency.isEmpty {
                Text("Keine Medikamente")
                    .foregroundStyle(.secondary)
            }
            ForEach(medications.regularByUrgency.prefix(5)) { medication in
                HStack(spacing: 10) {
                    SupplyRing(medication: medication)
                        .frame(width: 18, height: 18)
                    Text(medication.name)
                        .lineLimit(1)
                    Spacer()
                    Text(medication.remainingText)
                        .foregroundStyle(medication.statusColor)
                        .monospacedDigit()
                        .fixedSize()
                }
            }

            Divider()

            HStack {
                Button("Medi-Tracker öffnen") {
                    openWindow(id: MediTrackerMacApp.mainWindowID)
                    NSApp.activate()
                }
                Spacer()
                SettingsLink { Image(systemName: "gearshape") }
                    .help("Einstellungen")
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .help("Beenden")
            }
        }
        .padding(14)
        .frame(width: 340)
    }
}

struct MacSettingsView: View {
    @AppStorage(MediTrackerMacApp.showMenuBarKey) private var showMenuBar = true

    var body: some View {
        Form {
            Toggle("Symbol in der Menüleiste anzeigen", isOn: $showMenuBar)
        }
        .formStyle(.grouped)
        .frame(width: 400)
        .fixedSize()
    }
}
