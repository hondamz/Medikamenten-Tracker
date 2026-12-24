import SwiftUI
import SwiftData

@main
struct MediTrackerMacApp: App {
    static let mainWindowID = "main"
    static let showMenuBarKey = "showMenuBar"

    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var appDelegate
    @AppStorage(MediTrackerMacApp.showMenuBarKey) private var showMenuBar = true

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([Medication.self])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .automatic
        )
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        Window("Medi-Tracker", id: Self.mainWindowID) {
            MacContentView()
                .frame(minWidth: 760, minHeight: 480)
        }
        .modelContainer(sharedModelContainer)
        .defaultSize(width: 980, height: 680)

        MenuBarExtra(isInserted: $showMenuBar) {
            MacMenuBarView()
                .modelContainer(sharedModelContainer)
        } label: {
            MacMenuBarLabel()
                .modelContainer(sharedModelContainer)
        }
        .menuBarExtraStyle(.window)

        Settings {
            MacSettingsView()
        }
    }
}

final class MacAppDelegate: NSObject, NSApplicationDelegate {
    // A single `Window` scene would otherwise quit the app, and the menu bar item with it.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
