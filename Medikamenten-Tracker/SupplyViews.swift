import SwiftUI
import Charts

// Gemeinsame Bausteine der Detailansicht für iPhone, iPad, Mac und Apple TV

extension Medication {
    var statusColor: Color {
        if isOnDemand { return .blue }
        if remainingDays < 7 { return .red }
        if remainingDays < 14 { return .orange }
        return .green
    }

    var remainingFraction: Double {
        guard totalSupply > 0 else { return 0 }
        return min(1, max(0, remainingTablets / Double(totalSupply)))
    }

    var remainingText: String {
        if isOnDemand { return "\(remainingAmountText) übrig" }
        switch remainingDays {
        case ...0: return "Aufgebraucht"
        case 1: return "Noch 1 Tag"
        default: return "Noch \(remainingDays) Tage"
        }
    }
}

extension Date {
    var germanText: String {
        formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().locale(Locale(identifier: "de_DE")))
    }
}

struct SupplyRing: View {
    let medication: Medication
    var lineWidth: CGFloat = 3

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: medication.remainingFraction)
                .stroke(medication.statusColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
    }
}

struct SupplyChart: View {
    let medication: Medication
    let today: Date
    /// nil füllt die verfügbare Höhe
    var height: CGFloat? = 200

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Vorratsverlauf")
                    .font(.headline)
                Text("Berechnet aus Vorrat und Tagesdosis")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Chart {
                ForEach(pastPoints) { point in
                    LineMark(x: .value("Datum", point.date), y: .value("Tabletten", point.tablets), series: .value("Reihe", "Bisher"))
                        .foregroundStyle(Color.blue)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                }
                if medication.remainingDays > 0 {
                    ForEach(forecastPoints) { point in
                        LineMark(x: .value("Datum", point.date), y: .value("Tabletten", point.tablets), series: .value("Reihe", "Prognose"))
                            .foregroundStyle(medication.statusColor)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, dash: [5, 4]))
                    }
                }
                PointMark(x: .value("Datum", startOfToday), y: .value("Tabletten", medication.remainingTablets))
                    .foregroundStyle(medication.statusColor)
                    .symbolSize(80)
                    .annotation(position: .top) {
                        Text("Heute").font(.caption).foregroundStyle(.secondary)
                    }
            }
            // Oben Platz für die Beschriftung "Heute" bei vollem Vorrat
            .chartYScale(domain: 0...Double(max(1, medication.totalSupply)) * 1.15)
            .environment(\.locale, Locale(identifier: "de_DE"))
            .frame(height: height)
        }
    }

    private struct SupplyPoint: Identifiable {
        let date: Date
        let tablets: Double
        var id: Date { date }
    }

    private var startOfToday: Date { Calendar.current.startOfDay(for: today) }

    private var pastPoints: [SupplyPoint] {
        let received = Calendar.current.startOfDay(for: medication.receivedDate)
        guard received < startOfToday else { return [] }

        let start = SupplyPoint(date: received, tablets: Double(medication.totalSupply))
        let now = SupplyPoint(date: startOfToday, tablets: medication.remainingTablets)
        guard medication.remainingTablets == 0 else { return [start, now] }

        let supply = max(0, Double(medication.totalSupply - medication.manualConsumption) - medication.healthCorrection)
        let daysUntilEmpty = Int((supply / medication.dailyConsumption).rounded(.up))
        guard daysUntilEmpty > 0,
              let empty = Calendar.current.date(byAdding: .day, value: daysUntilEmpty, to: received),
              empty < startOfToday else { return [start, now] }
        return [start, SupplyPoint(date: empty, tablets: 0), now]
    }

    private var forecastPoints: [SupplyPoint] {
        [
            SupplyPoint(date: startOfToday, tablets: medication.remainingTablets),
            SupplyPoint(date: Calendar.current.startOfDay(for: medication.depletionDate), tablets: 0)
        ]
    }
}

/// Farbiger Rubrikkopf mit Trennlinie
struct MedicationSectionHeader: View {
    let title: String
    let systemImage: String
    let color: Color
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: systemImage)
                Spacer()
                Text("\(count)")
                    .monospacedDigit()
                    .accessibilityLabel("\(count) Medikamente")
            }
            .font(.title3.bold())
            .foregroundStyle(color)

            Capsule()
                .fill(color.opacity(0.6))
                .frame(height: 2)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// Zeigt, welche Packungsnummern und welcher Health-Eintrag zum Medikament gehören
struct MedicationLinksView: View {
    let medication: Medication

    var body: some View {
        let codes = medication.packages.codeTexts
        VStack(alignment: .leading, spacing: 12) {
            row("PZN", icon: "barcode", color: .blue, value: codes.isEmpty ? nil : codes.joined(separator: ", "), missing: "Noch keine Packung gescannt")
            Divider()
            row("Apple Health", icon: "heart.fill", color: .pink, value: medication.healthName.isEmpty ? nil : medication.healthName, missing: "Nicht verknüpft")
        }
    }

    private func row(_ title: String, icon: String, color: Color, value: String?, missing: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Label(title, systemImage: icon)
                .foregroundStyle(value == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(color))
                .fixedSize()
            Spacer()
            Text(value ?? missing)
                .fontWeight(value == nil ? .regular : .semibold)
                .foregroundStyle(value == nil ? .secondary : .primary)
                .multilineTextAlignment(.trailing)
            if value != nil {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .accessibilityLabel("Verknüpft")
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}
