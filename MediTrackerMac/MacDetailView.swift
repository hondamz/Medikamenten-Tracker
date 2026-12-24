import SwiftUI
import Charts

struct MacDetailView: View {
    let medication: Medication
    let today: Date

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if !medication.isOnDemand && medication.dailyConsumption > 0 {
                    supplyChart
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 12)], spacing: 12) {
                    MacMetric(label: "Vorrat", value: "\(Int(medication.remainingTablets)) von \(medication.unit.text(medication.totalSupply))")
                    if medication.isOnDemand {
                        MacMetric(label: "Genommen", value: medication.unit.text(medication.consumedTablets))
                    } else {
                        MacMetric(label: "Tagesdosis", value: medication.unit.text(medication.dailyConsumption))
                        MacMetric(label: "Einnahme", value: medication.intakeTimes.displayText)
                    }
                    MacMetric(label: "Packungsgröße", value: medication.unit.text(medication.packageSize))
                    if medication.bonusTablets > 0 {
                        MacMetric(label: "Nachschub", value: "+\(medication.unit.text(medication.bonusTablets))")
                    }
                    MacMetric(label: "Erhalten am", value: dateText(medication.receivedDate))
                }
            }
            .padding(24)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(medication.name)
    }

    private var header: some View {
        HStack(spacing: 22) {
            ZStack {
                SupplyRing(medication: medication, lineWidth: 10)
                VStack(spacing: 0) {
                    Text("\(medication.remainingDays)")
                        .font(.system(size: 32, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text(medication.isOnDemand ? "übrig" : (medication.remainingDays == 1 ? "Tag" : "Tage"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 116, height: 116)

            VStack(alignment: .leading, spacing: 6) {
                Text(medication.name)
                    .font(.largeTitle.bold())
                Text(statusText)
                    .font(.title3)
                    .foregroundStyle(medication.statusColor)
            }
        }
    }

    private var statusText: String {
        if medication.isOnDemand { return "Bei Bedarf" }
        return medication.remainingDays > 0 ? "Reicht bis \(dateText(medication.depletionDate))" : "Aufgebraucht"
    }

    private var supplyChart: some View {
        MacCard {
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
                            .foregroundStyle(Color.accentColor)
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
                .chartYScale(domain: 0...Double(max(1, medication.totalSupply)))
                .environment(\.locale, Locale(identifier: "de_DE"))
                .frame(height: 200)
            }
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

    private func dateText(_ date: Date) -> String {
        date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year().locale(Locale(identifier: "de_DE")))
    }
}
