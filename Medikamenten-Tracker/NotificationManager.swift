import Foundation
import UserNotifications
import SwiftData

class NotificationManager {
    static let shared = NotificationManager()

    private let center = UNUserNotificationCenter.current()

    func requestPermission() async -> Bool {
        do {
            return try await center.requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            return false
        }
    }

    func scheduleNotifications(for medications: [Medication]) {
        center.removeAllPendingNotificationRequests()

        let enabled = UserDefaults.standard.bool(forKey: "notificationsEnabled")
        guard enabled else { return }

        for med in medications {
            guard let expiry = med.nextExpiry,
                  let notifyDate = Calendar.current.date(byAdding: .day, value: -30, to: expiry), notifyDate > Date() else { continue }
            let content = UNMutableNotificationContent()
            content.sound = .default
            content.title = "Verfalldatum naht"
            content.body = "\(med.name) verfällt in 30 Tagen."
            var components = Calendar.current.dateComponents([.year, .month, .day], from: notifyDate)
            components.hour = 9
            center.add(UNNotificationRequest(
                identifier: "expiry-\(med.name)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            ))
        }

        let thresholds = activeThresholds()
        guard !thresholds.isEmpty else { return }

        let regularMeds = medications
            .filter { !$0.isOnDemand && $0.dailyConsumption > 0 }
            .sorted { $0.remainingDays < $1.remainingDays }

        // iOS erlaubt 64, ein Teil bleibt für Verfallshinweise frei.
        let maxNotifications = 48
        var scheduled = 0

        for med in regularMeds {
            for days in thresholds {
                guard scheduled < maxNotifications else { return }

                let notifyDate = Calendar.current.date(byAdding: .day, value: -days, to: med.depletionDate)
                guard let notifyDate, notifyDate > Date() else { continue }

                let content = UNMutableNotificationContent()
                content.sound = .default

                if days == 0 {
                    content.title = "Medikament aufgebraucht"
                    content.body = "\(med.name) ist heute aufgebraucht!"
                } else {
                    content.title = "Medikament wird knapp"
                    content.body = "\(med.name) reicht nur noch \(days) Tage."
                }

                let components = Calendar.current.dateComponents([.year, .month, .day, .hour], from: notifyDate)
                var triggerComponents = components
                triggerComponents.hour = 9

                let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComponents, repeats: false)
                let identifier = "med-\(med.name.hashValue)-\(days)"
                let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

                center.add(request)
                scheduled += 1
            }
        }
    }

    @MainActor
    func rescheduleAll(from context: ModelContext) {
        let descriptor = FetchDescriptor<Medication>()
        guard let medications = try? context.fetch(descriptor) else { return }
        scheduleNotifications(for: medications)
    }

    func cancelAll() {
        center.removeAllPendingNotificationRequests()
    }

    private func activeThresholds() -> [Int] {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "notificationThreshold7") == nil {
            defaults.set(true, forKey: "notificationThreshold7")
            defaults.set(true, forKey: "notificationThreshold3")
            defaults.set(true, forKey: "notificationThreshold1")
            defaults.set(true, forKey: "notificationThreshold0")
        }

        var thresholds: [Int] = []
        if defaults.bool(forKey: "notificationThreshold7") { thresholds.append(7) }
        if defaults.bool(forKey: "notificationThreshold3") { thresholds.append(3) }
        if defaults.bool(forKey: "notificationThreshold1") { thresholds.append(1) }
        if defaults.bool(forKey: "notificationThreshold0") { thresholds.append(0) }
        return thresholds
    }
}
