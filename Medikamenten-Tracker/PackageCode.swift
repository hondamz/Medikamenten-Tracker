import Foundation

/// Inhalt eines Packungscodes: Data Matrix (securPharm), PZN-Strichcode oder EAN.
nonisolated struct PackageCode: Equatable {
    /// "PZN:12345678" oder "EAN:4012345678901"
    let id: String
    var serial: String?
    var expiry: Date?

    var displayText: String { id.replacingOccurrences(of: ":", with: " ") }

    init?(pzn: String, serial: String? = nil, expiry: Date? = nil) {
        let digits = pzn.filter(\.isNumber)
        guard (7...8).contains(digits.count) else { return nil }
        let padded = String(repeating: "0", count: 8 - digits.count) + digits
        guard Self.isValidPZN(padded) else { return nil }
        id = "PZN:" + padded
        self.serial = serial
        self.expiry = expiry
    }

    /// Liest die gedruckte Zeile unter dem Strichcode, z.B. "PZN-19378600". Lesefehler fängt die Prüfziffer ab.
    init?(printed line: String) {
        guard let range = line.range(of: "PZN[^0-9A-Z]{0,4}([0-9] ?){8}(?![0-9])", options: [.regularExpression, .caseInsensitive]) else { return nil }
        self.init(pzn: String(line[range]))
    }

    /// Liest den Rohtext eines gescannten Codes.
    init?(payload: String) {
        let separators = CharacterSet(charactersIn: "\u{1D}\u{1E}\u{04}*")
        var text = payload.trimmingCharacters(in: separators.union(.whitespacesAndNewlines))
        if text.hasPrefix("]d2") { text = String(text.dropFirst(3)).trimmingCharacters(in: separators) }

        if let code = Self.parseASC(text) ?? Self.parseGS1(text) {
            self = code
            return
        }
        // PZN-Strichcode (Code 39): "-12345678"
        if text.hasPrefix("-") || text.uppercased().hasPrefix("PZN") {
            guard let code = PackageCode(pzn: text) else { return nil }
            self = code
            return
        }
        // Manche Leser lassen das Minus weg.
        if text.count == 8, text.allSatisfy(\.isNumber), let code = PackageCode(pzn: text) {
            self = code
            return
        }
        guard text.count == 13, text.allSatisfy(\.isNumber), Self.isValidGTIN(text) else { return nil }
        if text.hasPrefix("4150"), let code = PackageCode(pzn: String(text.dropFirst(4).prefix(8))) {
            self = code
        } else {
            id = "EAN:" + text
        }
    }

    // MARK: Formate

    /// ASC MH10: 9N = PPN, D = Verfall, S = Seriennummer
    private static func parseASC(_ text: String) -> PackageCode? {
        let fields = text.components(separatedBy: CharacterSet(charactersIn: "\u{1D}\u{1E}"))
        if let ppn = fields.first(where: { $0.hasPrefix("9N") }) {
            guard let pzn = pzn(fromPPN: String(ppn.dropFirst(2))) else { return nil }
            let serial = fields.first { $0.hasPrefix("S") }.map { String($0.dropFirst()) }
            let expiry = fields.first { $0.range(of: "^D[0-9]{6}$", options: .regularExpression) != nil }
                .flatMap { date(from: String($0.dropFirst())) }
            return PackageCode(pzn: pzn, serial: serial, expiry: expiry)
        }
        // Manche Leser verschlucken die Trennzeichen, dann ist nur die PZN sicher lesbar.
        guard let range = text.range(of: "9N11[0-9]{10}", options: .regularExpression),
              let pzn = pzn(fromPPN: String(text[range].dropFirst(2))) else { return nil }
        return PackageCode(pzn: pzn)
    }

    /// PPN = "11" + PZN + zwei Prüfziffern (Modulo 97)
    private static func pzn(fromPPN ppn: String) -> String? {
        guard ppn.count == 12, ppn.hasPrefix("11"), ppn.allSatisfy(\.isNumber) else { return nil }
        let sum = ppn.prefix(10).utf8.enumerated().reduce(0) { $0 + Int($1.element) * ($1.offset + 2) }
        guard sum % 97 == Int(ppn.suffix(2)) else { return nil }
        return String(ppn.dropFirst(2).prefix(8))
    }

    /// GS1: 01 = NTIN (04150 + PZN + Prüfziffer) oder GTIN, 17 = Verfall, 21 = Seriennummer
    private static func parseGS1(_ text: String) -> PackageCode? {
        var rest = Substring(text)
        var values: [String: String] = [:]
        while !rest.isEmpty {
            if rest.first == "\u{1D}" { rest = rest.dropFirst(); continue }
            let ai = String(rest.prefix(2))
            rest = rest.dropFirst(2)
            switch ai {
            case "01", "11", "17":
                let length = ai == "01" ? 14 : 6
                let value = rest.prefix(length)
                guard value.count == length, value.allSatisfy(\.isNumber) else { return nil }
                values[ai] = String(value)
                rest = rest.dropFirst(length)
            case "10", "21":
                let value = rest.prefix { $0 != "\u{1D}" }
                values[ai] = String(value)
                rest = rest.dropFirst(value.count)
            default:
                // Unbekanntes Feld bis zum nächsten Trennzeichen überspringen
                rest = rest.drop { $0 != "\u{1D}" }
            }
        }
        guard let gtin = values["01"], isValidGTIN(gtin) else { return nil }
        let expiry = values["17"].flatMap(date(from:))
        if gtin.hasPrefix("04150") {
            return PackageCode(pzn: String(gtin.dropFirst(5).prefix(8)), serial: values["21"], expiry: expiry)
        }
        var code = PackageCode(ean: gtin.hasPrefix("0") ? String(gtin.dropFirst()) : gtin)
        code.serial = values["21"]
        code.expiry = expiry
        return code
    }

    private init(ean: String) { id = "EAN:" + ean }

    // MARK: Prüfungen

    static func isValidPZN(_ pzn: String) -> Bool {
        let digits = pzn.compactMap(\.wholeNumberValue)
        guard digits.count == 8, pzn != "00000000" else { return false }
        return (0..<7).reduce(0) { $0 + digits[$1] * ($1 + 1) } % 11 == digits[7]
    }

    private static func isValidGTIN(_ gtin: String) -> Bool {
        let digits = gtin.compactMap(\.wholeNumberValue)
        guard let check = digits.last else { return false }
        let sum = digits.dropLast().reversed().enumerated().reduce(0) { $0 + $1.element * ($1.offset % 2 == 0 ? 3 : 1) }
        return (10 - sum % 10) % 10 == check
    }

    /// JJMMTT, Tag 00 bedeutet Monatsende
    private static func date(from text: String) -> Date? {
        let digits = text.compactMap(\.wholeNumberValue)
        guard digits.count == 6 else { return nil }
        let year = 2000 + digits[0] * 10 + digits[1], month = digits[2] * 10 + digits[3], day = digits[4] * 10 + digits[5]
        guard (1...12).contains(month), (0...31).contains(day) else { return nil }
        let calendar = Calendar(identifier: .gregorian)
        return day == 0
            ? calendar.date(from: DateComponents(year: year, month: month + 1, day: 0, hour: 12))
            : calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
    }
}

/// Vorschläge aus dem gelesenen Aufdruck. Der Nutzer bestätigt sie immer.
/// Was bisher von der Packung gelesen wurde. Beginnt von vorn, sobald eine andere Packung im Bild ist.
nonisolated struct PackageScanState {
    var code: PackageCode?
    var lines: [PackageTextParser.Line] = []

    /// `knownName` liefert das Medikament, dem eine Nummer bereits zugeordnet ist.
    mutating func update(codes: [PackageCode], lines new: [PackageTextParser.Line], knownName: (String) -> String?) {
        if codes.isEmpty, showsOtherMedication(new, knownName: knownName) {
            code = nil
            lines = []
        }
        if let next = nextCode(from: codes) {
            if let code, code.id != next.id { lines = [] }
            code = next
        }
        for line in new {
            if let index = lines.firstIndex(where: { $0.text == line.text }) {
                if lines[index].height < line.height { lines[index] = line }
            } else {
                lines.append(line)
            }
        }
        lines = Array(lines.suffix(80))
    }

    private func nextCode(from codes: [PackageCode]) -> PackageCode? {
        if let code {
            // Data Matrix mit Seriennummer geht vor, auch wenn es eine weitere Packung derselben PZN ist.
            let same = codes.filter { $0.id == code.id }
            if let better = same.first(where: { $0.serial != nil }) { return better }
            if !same.isEmpty { return code }
        }
        let pzns = codes.filter { $0.id.hasPrefix("PZN") }
        if let pzn = pzns.first(where: { $0.serial != nil }) ?? pzns.first { return pzn }
        // Eine EAN steht oft zusätzlich auf der Packung und ersetzt keine PZN.
        return code?.id.hasPrefix("PZN") == true ? nil : codes.first
    }

    /// Verglichen wird der Zweck, denn Kombipräparate zeigen je nach Seite verschiedene Wirkstoffe.
    private func showsOtherMedication(_ new: [PackageTextParser.Line], knownName: (String) -> String?) -> Bool {
        let lookup = PurposeLookup.shared
        guard let seen = lookup.match(in: new.map(\.text)) else { return false }
        let known = code.flatMap { knownName($0.id) }.flatMap { lookup.match(in: [$0]) }
        guard let current = known ?? lookup.match(in: lines.map(\.text)) else { return false }
        return Set(seen.keywords).isDisjoint(with: current.keywords)
    }
}

nonisolated enum PackageTextParser {
    struct Line: Hashable {
        let text: String
        let height: Double
    }

    static func amount(in lines: [String]) -> (count: Int, unit: String)? {
        let pattern = "(?<![0-9.,])([0-9]{1,4}) ?(film|retard|hart|weich|schmelz|kau|brause|magensaftresistente )*(tabletten|kapseln|tropfen|hübe|sprühstöße|einzeldosen|stück|st\\b)"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return nil }
        var found: [(count: Int, unit: String)] = []
        for line in lines {
            for match in regex.matches(in: line, range: NSRange(line.startIndex..., in: line)) {
                guard let number = Range(match.range(at: 1), in: line).flatMap({ Int(line[$0]) }), number > 1,
                      let unit = Range(match.range(at: 3), in: line) else { continue }
                found.append((number, String(line[unit]).lowercased()))
            }
        }
        // Der Packungsinhalt ist größer als eine Dosisangabe wie "2 Tabletten täglich".
        return found.max { $0.count < $1.count }
    }

    /// Die am größten gedruckte Zeile mit einem echten Wort
    static func name(in lines: [Line]) -> String? {
        lines.filter { line in
            line.text.count <= 40
                && line.text.range(of: "\\p{L}{4,}", options: .regularExpression) != nil
                && amount(in: [line.text]) == nil
        }
        .max { $0.height < $1.height }?.text
    }
}
