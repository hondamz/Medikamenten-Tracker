import SwiftUI
import SwiftData
import UserNotifications
import CoreData

@main
struct Medikamenten_TrackerApp: App {
    @Environment(\.scenePhase) private var scenePhase

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Medication.self,
        ])
        let modelConfiguration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .automatic
        )

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            let urls = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            if let appSupportDir = urls.first {
                let storeFiles = ["default.store", "default.store-shm", "default.store-wal"]
                for file in storeFiles {
                    let url = appSupportDir.appendingPathComponent(file)
                    try? FileManager.default.removeItem(at: url)
                }
            }

            do {
                return try ModelContainer(for: schema, configurations: [modelConfiguration])
            } catch {
                fatalError("Could not create ModelContainer: \(error)")
            }
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .task {
                    WidgetDataExporter.export(from: sharedModelContainer.mainContext)
                    if UserDefaults.standard.bool(forKey: "notificationsEnabled") {
                        _ = await NotificationManager.shared.requestPermission()
                        NotificationManager.shared.rescheduleAll(from: sharedModelContainer.mainContext)
                    }
                    await HealthSync.run(in: sharedModelContainer.mainContext)
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSPersistentStoreRemoteChange)) { _ in
                    Task { @MainActor in
                        WidgetDataExporter.export(from: sharedModelContainer.mainContext)
                        NotificationManager.shared.rescheduleAll(from: sharedModelContainer.mainContext)
                    }
                }
        }
        .modelContainer(sharedModelContainer)
        .onChange(of: scenePhase) { _, newPhase in
            Task { @MainActor in
                WidgetDataExporter.export(from: sharedModelContainer.mainContext)
                if newPhase == .active {
                    await HealthSync.run(in: sharedModelContainer.mainContext)
                }
                if newPhase == .background || newPhase == .inactive {
                    NotificationManager.shared.rescheduleAll(from: sharedModelContainer.mainContext)
                }
            }
        }
    }
}
