import SwiftUI
import SwiftData

@main
struct MediTrackerMacApp: App {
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
        WindowGroup {
            MacContentView()
        }
        .modelContainer(sharedModelContainer)
        .defaultSize(width: 800, height: 600)
    }
}
