import SwiftUI
import SwiftData
import AVFoundation
import VisionKit
import Vision

/// Scannt eine Packung und bucht sie nach Bestätigung als Nachschub.
struct PackageScanView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Medication.name) private var medications: [Medication]

    @State private var code: PackageCode?
    @State private var lines: [PackageTextParser.Line] = []
    @State private var isCameraReady: Bool?
    @State private var manualPZN = ""
    @State private var showInvalidPZN = false
    @State private var showManualEntry = false
    @State private var showConfirm = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                camera
                panel
            }
            .background(AppTheme.background)
            .navigationTitle("Packung scannen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $showConfirm) {
                if let code {
                    PackageConfirmView(code: code, lines: lines) { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
        .alert("PZN eingeben", isPresented: $showManualEntry) {
            TextField("8 Ziffern", text: $manualPZN)
                .keyboardType(.numberPad)
            Button("Abbrechen", role: .cancel) {}
            Button("Übernehmen") {
                if let entered = PackageCode(pzn: manualPZN) {
                    code = entered
                    showConfirm = true
                } else {
                    showInvalidPZN = true
                }
            }
        } message: {
            Text("Sie steht auf der Packung neben dem Strichcode.")
        }
        .task {
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            isCameraReady = allowed && DataScannerViewController.isSupported && DataScannerViewController.isAvailable
        }
    }

    @ViewBuilder
    private var camera: some View {
        if isCameraReady == true {
            PackageScanner(isActive: !showConfirm, onCode: receive, onText: collect)
        } else {
            ContentUnavailableView {
                Label(isCameraReady == nil ? "Kamera wird gestartet" : "Kamera nicht verfügbar", systemImage: "camera")
            } description: {
                if isCameraReady == false {
                    Text("Erlaube den Zugriff in den iPhone-Einstellungen unter Apps > Medi-Tracker oder gib die PZN von Hand ein.")
                }
            }
        }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let code {
                Label(code.displayText, systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(AppTheme.success)
                if let known = medications.linked(to: code.id) {
                    Label(known.name, systemImage: known.unit.icon)
                        .font(.title3.bold())
                        .foregroundStyle(AppTheme.textPrimary)
                } else if let name = PackageTextParser.name(in: lines) {
                    Label("Erkannt: \(name)", systemImage: "text.viewfinder")
                        .font(.headline)
                        .foregroundStyle(AppTheme.textPrimary)
                }
                Text(hint(for: code))
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
                Button("Weiter") { showConfirm = true }
                    .buttonStyle(.borderedProminent)
                    .frame(maxWidth: .infinity)
            } else {
                Text("Halte den quadratischen Code auf der Packung in die Kamera.")
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.textSecondary)
            }
            Button("PZN von Hand eingeben") {
                manualPZN = ""
                showInvalidPZN = false
                showManualEntry = true
            }
            if showInvalidPZN {
                Text("Diese PZN ist ungültig. Bitte prüfe die 8 Ziffern.")
                    .font(.caption)
                    .foregroundStyle(AppTheme.danger)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(AppTheme.cardBackground)
    }

    private func receive(_ scanned: PackageCode) {
        // Ein Code mit Verfalldatum und Seriennummer ersetzt einen einfachen Strichcode, nie umgekehrt.
        if let code, code.id == scanned.id || scanned.id.hasPrefix("EAN"), code.serial != nil || scanned.serial == nil { return }
        guard !showConfirm else { return }
        code = scanned
    }

    private func hint(for code: PackageCode) -> String {
        guard medications.linked(to: code.id) != nil else {
            return "Diese PZN ist noch keinem Medikament zugeordnet. Halte jetzt die Seite mit Name und Menge in die Kamera und tippe dann auf Weiter."
        }
        if let booked = medications.booked(code)?.booked {
            return "Diese Packung wurde am \(booked.germanText) schon erfasst."
        }
        return code.serial == nil
            ? "Halte noch den quadratischen Code in die Kamera, damit das Verfalldatum übernommen wird, oder tippe auf Weiter."
            : "Stimmt das Medikament? Dann tippe auf Weiter. Ändern kannst du es im nächsten Schritt."
    }

    /// Sammelt den Aufdruck über mehrere Seiten der Packung.
    private func collect(_ new: [PackageTextParser.Line]) {
        guard !showConfirm else { return }
        for line in new {
            if let index = lines.firstIndex(where: { $0.text == line.text }) {
                if lines[index].height < line.height { lines[index] = line }
            } else {
                lines.append(line)
            }
        }
        lines = Array(lines.suffix(80))
    }
}

private extension Array where Element == Medication {
    /// Das Medikament, dem der Code zuletzt zugeordnet wurde
    func linked(to code: String) -> Medication? {
        func latest(_ medication: Medication) -> Date? {
            medication.packages.filter { $0.code == code }.map(\.booked).max()
        }
        return filter { latest($0) != nil }.max { latest($0)! < latest($1)! }
    }

    func booked(_ code: PackageCode) -> PackageRecord? {
        lazy.compactMap { $0.packages.alreadyBooked(code: code.id, serial: code.serial) }.first
    }
}

/// Zuordnung, Menge und Verfall prüfen, dann buchen
struct PackageConfirmView: View {
    let code: PackageCode
    let lines: [PackageTextParser.Line]
    let onFinish: () -> Void

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Medication.name) private var medications: [Medication]
    @State private var selection: PersistentIdentifier?
    @State private var amount = ""
    @State private var addsSupply = true
    @State private var hasExpiry = false
    @State private var expiry = Date()
    @State private var isPrepared = false
    @State private var showNewForm = false
    @State private var isNew = false
    @State private var transfersSupply = false
    @State private var newName = ""
    @State private var newUnit = DoseUnit.tablet
    @State private var newIsOnDemand = false
    @FocusState private var focus: Field?

    private enum Field { case name, amount }

    private var medication: Medication? {
        isNew ? nil : medications.first { $0.persistentModelID == selection }
    }
    /// Vorschlag aus dem Aufdruck. Verglichen wird nur der groß gedruckte Name, denn Wörter wie
    /// "Blutdruck" aus dem übrigen Text stehen oft auch in anderen Medikamentennamen.
    private var suggestion: Medication? {
        guard let name = PackageTextParser.name(in: lines),
              let match = HealthNameMatcher.bestMatch(for: [name], in: medications.map(\.name)) else { return nil }
        return medications.first { $0.name == match }
    }
    /// Wofür das neue Medikament üblicherweise ist. Der eingetippte Name zählt vor dem Aufdruck.
    private var purpose: PurposeLookup.Match? {
        PurposeLookup.shared.match(in: [newName] + lines.sorted { $0.height > $1.height }.map(\.text))
    }
    /// Überträgt nur die Nummer der Packung, und erst beim Antippen.
    private var webSearch: URL? {
        guard isNew || selection == nil else { return nil }
        var components = URLComponents(string: "https://duckduckgo.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: "\(code.displayText) Anwendungsgebiet")]
        return components?.url
    }
    private var trimmedName: String { newName.trimmingCharacters(in: .whitespaces) }
    private var duplicate: PackageRecord? { medications.booked(code) }
    /// Medikamente mit einer bisherigen Verknüpfung, die durch die neue Auswahl ersetzt wird
    private var replaced: [Medication] {
        guard isNew || medication != nil else { return [] }
        return medications.filter { $0.persistentModelID != medication?.persistentModelID && $0.packages.lastSize(for: code.id) != nil }
    }
    private var transferable: Int { replaced.reduce(0) { $0 + bookedSupply(of: $1) } }

    private func bookedSupply(of medication: Medication) -> Int {
        min(medication.bonusTablets, medication.packages.filter { $0.code == code.id }.reduce(0) { $0 + $1.size })
    }
    private var size: Int { Int(amount) ?? 0 }

    var body: some View {
        Form {
            Section(code.displayText) {
                Picker("Art", selection: $isNew) {
                    Text("Vorhandenes").tag(false)
                    Text("Neues Medikament").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                if isNew {
                    LabeledContent("Name") {
                        TextField("z.B. Ibuprofen", text: $newName)
                            .multilineTextAlignment(.trailing)
                            .focused($focus, equals: .name)
                    }
                    if let purpose {
                        ForEach(purpose.keywords.filter { !newName.localizedCaseInsensitiveContains($0) }, id: \.self) { keyword in
                            Button {
                                newName = "\(trimmedName) \(keyword)"
                            } label: {
                                Label {
                                    VStack(alignment: .leading) {
                                        Text("„\(keyword)“ an Namen anhängen")
                                        Text("Üblich bei Wirkstoff \(purpose.ingredient)")
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                } icon: {
                                    Image(systemName: "text.badge.plus")
                                }
                            }
                        }
                    }
                    Toggle("Nur bei Bedarf", isOn: $newIsOnDemand)
                    Picker("Einheit", selection: $newUnit) {
                        ForEach(DoseUnit.allCases) { Text($0.plural).tag($0) }
                    }
                } else {
                    Picker("Medikament", selection: $selection) {
                        Text("Bitte wählen").tag(PersistentIdentifier?.none)
                        ForEach(medications) { Text($0.name).tag(Optional($0.persistentModelID)) }
                    }
                    if selection == nil, let suggestion {
                        Button("Vorschlag übernehmen: \(suggestion.name)", systemImage: "text.viewfinder") {
                            selection = suggestion.persistentModelID
                        }
                    }
                }
                if let webSearch {
                    Link(destination: webSearch) {
                        Label("Im Web nachsehen, wofür es ist", systemImage: "safari")
                    }
                }
                LabeledContent("Inhalt") {
                    HStack {
                        TextField("z.B. 100", text: $amount)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .focused($focus, equals: .amount)
                        if let unit = isNew ? newUnit : medication?.unit {
                            Text(unit.plural).foregroundStyle(.secondary)
                        }
                    }
                }
                Toggle("Verfalldatum", isOn: $hasExpiry)
                if hasExpiry {
                    DatePicker("Verwendbar bis", selection: $expiry, displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "de_DE"))
                }
            }

            if !replaced.isEmpty {
                Section("Zuordnung ändern") {
                    if transferable > 0 {
                        Toggle("\(transferable) vom Vorrat übertragen", isOn: $transfersSupply)
                    }
                    Text("Bisher gehört diese PZN zu \(replaced.map(\.name).joined(separator: ", ")). Diese Verknüpfung wird ersetzt."
                        + (transferable > 0 ? " Schalte die Übertragung ein, wenn der Vorrat dort versehentlich gebucht wurde." : ""))
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(.orange)
                }
            }

            if isNew {
                Section {
                    // Bei Bedarf fehlt nichts mehr, sonst werden noch Einnahmezeit und Dosis abgefragt.
                    Button(newIsOnDemand ? "Medikament anlegen" : "Weiter zu Einnahmezeit und Dosis") {
                        if newIsOnDemand {
                            create(name: trimmedName, packageSize: size, isOnDemand: true, unit: newUnit)
                        } else {
                            showNewForm = true
                        }
                    }
                    .disabled(trimmedName.isEmpty || size <= 0)
                }
            } else {
                Section {
                    Toggle("Zum Vorrat hinzufügen", isOn: $addsSupply)
                } footer: {
                    if let duplicate {
                        Text("Diese Packung wurde am \(duplicate.booked.germanText) schon erfasst.")
                            .foregroundStyle(.orange)
                    } else {
                        Text("Schalte das aus, wenn die Packung schon im Vorrat steht. Die App merkt sie sich dann nur.")
                    }
                }

                Section {
                    Button(addsSupply ? "Nachschub buchen" : (replaced.isEmpty ? "Packung merken" : "Zuordnung ändern"), action: save)
                        .disabled(medication == nil || size <= 0 || (duplicate != nil && !addsSupply && replaced.isEmpty))
                }
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") { focus = nil }
            }
        }
        .navigationTitle("Packung prüfen")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: prepare)
        .onChange(of: selection) {
            // Ohne Seriennummer ist beim Korrigieren unklar, ob es eine neue Packung ist.
            addsSupply = duplicate == nil && (replaced.isEmpty || code.serial != nil)
        }
        .sheet(isPresented: $showNewForm) {
            MedicationFormSheet(
                medication: nil,
                prefill: .init(name: trimmedName, packageSize: size, unit: newUnit)
            ) { name, packageSize, receivedDate, dailyDosage, isOnDemand, intakeTimes, unit in
                create(
                    name: name, packageSize: packageSize, receivedDate: receivedDate, dailyDosage: dailyDosage,
                    isOnDemand: isOnDemand, intakeTimes: intakeTimes, unit: unit
                )
            }
        }
    }

    private func create(
        name: String, packageSize: Int, receivedDate: Date = Date(), dailyDosage: Double = 1,
        isOnDemand: Bool, intakeTimes: IntakeTime = [], unit: DoseUnit
    ) {
        let new = Medication(
            name: name, packageSize: packageSize, receivedDate: receivedDate,
            dailyDosage: dailyDosage, isOnDemand: isOnDemand, intakeTimes: intakeTimes
        )
        new.unit = unit
        // Die gescannte Packung steckt schon in der Packungsgröße.
        let transferred = transfersSupply ? max(0, transferable - (duplicate == nil ? 0 : packageSize)) : 0
        var packages = detachReplaced()
        packages.add(record(size: packageSize))
        new.packages = packages
        new.bonusTablets = transferred
        modelContext.insert(new)
        finish()
    }

    private var suggestedUnit: DoseUnit {
        switch PackageTextParser.amount(in: lines.map(\.text))?.unit {
        case "kapseln": return .capsule
        case "tropfen": return .drop
        case "hübe", "sprühstöße", "einzeldosen": return .puff
        case "stück": return .piece
        default: return .tablet
        }
    }

    private func prepare() {
        guard !isPrepared else { return }
        isPrepared = true
        let texts = lines.map(\.text)
        if let known = medications.linked(to: code.id) {
            selection = known.persistentModelID
            amount = known.packages.lastSize(for: code.id).map(String.init) ?? ""
        } else {
            // Bewusst keine Vorauswahl: Eine falsche Zuordnung würde den falschen Vorrat erhöhen.
            amount = PackageTextParser.amount(in: texts).map { String($0.count) } ?? ""
        }
        isNew = medications.isEmpty
        newName = PackageTextParser.name(in: lines) ?? ""
        newUnit = suggestedUnit
        if let date = code.expiry {
            hasExpiry = true
            expiry = date
        }
        addsSupply = duplicate == nil
    }

    private func record(size: Int) -> PackageRecord {
        PackageRecord(code: code.id, serial: code.serial, size: size, expiry: hasExpiry ? expiry : nil, booked: Date())
    }

    private func save() {
        guard let medication, size > 0 else { return }
        let transferred = transfersSupply ? transferable : 0
        let onlyRelink = !replaced.isEmpty && !addsSupply && duplicate == nil
        var packages = medication.packages + detachReplaced()
        if !onlyRelink { packages.add(record(size: size)) }
        medication.packages = packages
        medication.bonusTablets += transferred + (addsSupply ? size : 0)
        finish()
    }

    /// Löst die alten Verknüpfungen und nimmt bei Bedarf den dort gebuchten Vorrat zurück.
    private func detachReplaced() -> [PackageRecord] {
        replaced.flatMap { old in
            if transfersSupply { old.bonusTablets -= bookedSupply(of: old) }
            return old.packages.detach(code: code.id)
        }
    }

    private func finish() {
        try? modelContext.save()
        WidgetDataExporter.export(from: modelContext)
        NotificationManager.shared.rescheduleAll(from: modelContext)
        onFinish()
    }
}

private struct PackageScanner: UIViewControllerRepresentable {
    let isActive: Bool
    let onCode: (PackageCode) -> Void
    let onText: ([PackageTextParser.Line]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.dataMatrix, .code39, .ean13]), .text(languages: ["de-DE"])],
            qualityLevel: .accurate,
            recognizesMultipleItems: true,
            isHighlightingEnabled: true
        )
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        context.coordinator.parent = self
        if isActive {
            try? controller.startScanning()
        } else {
            controller.stopScanning()
        }
    }

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var parent: PackageScanner

        init(_ parent: PackageScanner) { self.parent = parent }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            handle(allItems)
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            handle(allItems)
        }

        private func handle(_ items: [RecognizedItem]) {
            var lines: [PackageTextParser.Line] = []
            for item in items {
                switch item {
                case .barcode(let barcode):
                    if let code = barcode.payloadStringValue.flatMap(PackageCode.init(payload:)) { parent.onCode(code) }
                case .text(let text):
                    let parts = text.transcript.split(separator: "\n").map(String.init)
                    let height = abs(item.bounds.bottomLeft.y - item.bounds.topLeft.y) / Double(max(1, parts.count))
                    lines += parts.map { PackageTextParser.Line(text: $0, height: height) }
                @unknown default:
                    break
                }
            }
            if !lines.isEmpty { parent.onText(lines) }
        }
    }
}
