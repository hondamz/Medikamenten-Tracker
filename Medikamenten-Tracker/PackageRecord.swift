import Foundation

/// Eine gescannte Packung. Wird als JSON am Medikament gespeichert.
struct PackageRecord: Codable, Hashable {
    let code: String
    let serial: String?
    let size: Int
    let expiry: Date?
    let booked: Date
}

extension Array where Element == PackageRecord {
    init(json: String) {
        self = (try? JSONDecoder().decode([PackageRecord].self, from: Data(json.utf8))) ?? []
    }

    var json: String {
        guard !isEmpty, let data = try? JSONEncoder().encode(self) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    func lastSize(for code: String) -> Int? {
        filter { $0.code == code }.max { $0.booked < $1.booked }?.size
    }

    /// Alle erfassten Nummern ohne Wiederholung, die zuletzt gebuchte zuerst
    var codeTexts: [String] {
        var seen = Set<String>()
        return sorted { $0.booked > $1.booked }.map(\.code).filter { seen.insert($0).inserted }.map {
            $0.hasPrefix("PZN:") ? String($0.dropFirst(4)) : $0.replacingOccurrences(of: ":", with: " ")
        }
    }

    func alreadyBooked(code: String, serial: String?) -> PackageRecord? {
        guard let serial else { return nil }
        return first { $0.code == code && $0.serial == serial }
    }

    /// Ersetzt einen vorhandenen Eintrag derselben Packung, statt sie doppelt zu führen.
    mutating func add(_ record: PackageRecord) {
        if let serial = record.serial {
            removeAll { $0.code == record.code && $0.serial == serial }
        }
        append(record)
    }

    /// Entfernt alle Packungen mit diesem Code und gibt sie zurück.
    mutating func detach(code: String) -> [PackageRecord] {
        let detached = filter { $0.code == code }
        removeAll { $0.code == code }
        return detached
    }

    /// Frühestes Verfalldatum der Packungen, die noch im Vorrat sein können.
    /// Ältere Packungen gelten als zuerst verbraucht.
    func nextExpiry(remaining: Double) -> Date? {
        var covered = 0.0
        var dates: [Date] = []
        for record in sorted(by: { $0.booked > $1.booked }) where covered < remaining {
            covered += Double(record.size)
            if let expiry = record.expiry { dates.append(expiry) }
        }
        return dates.min()
    }
}
