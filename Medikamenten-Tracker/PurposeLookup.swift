import Foundation

/// Findet zum aufgedruckten Wirkstoff ein Stichwort, wofür das Medikament ist. Arbeitet ohne Internet.
nonisolated struct PurposeLookup {
    struct Match: Equatable {
        let ingredient: String
        let keywords: [String]
    }

    static let shared = PurposeLookup(
        table: Bundle.main.url(forResource: "Wirkstoffe", withExtension: "txt")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    )

    private let entries: [String: [String]]

    init(table: String) {
        var entries: [String: [String]] = [:]
        for line in table.split(separator: "\n") where !line.hasPrefix("#") {
            let parts = line.split(separator: "\t")
            if parts.count == 2 { entries[String(parts[0])] = parts[1].split(separator: "|").map(String.init) }
        }
        self.entries = entries
    }

    /// Der erste Text mit einem bekannten Wirkstoff gewinnt, darum gehört der Name nach vorn.
    func match(in texts: [String]) -> Match? {
        for text in texts {
            for word in Self.words(text) {
                if let keywords = entries[word] { return Match(ingredient: word.capitalized, keywords: keywords) }
                // Salze hängen am Namen, z.B. "Candesartancilexetil"
                for length in stride(from: word.count - 1, through: 7, by: -1) {
                    let stem = String(word.prefix(length))
                    if let keywords = entries[stem] { return Match(ingredient: stem.capitalized, keywords: keywords) }
                }
            }
        }
        return nil
    }

    private static func words(_ text: String) -> [String] {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            .split { !$0.isLetter }.map(String.init).filter { $0.count >= 6 }
    }
}
