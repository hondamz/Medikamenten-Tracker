import SwiftUI

struct MacDetailView: View {
    let medication: Medication
    let today: Date

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if !medication.isOnDemand && medication.dailyConsumption > 0 {
                    MacCard { SupplyChart(medication: medication, today: today) }
                }
                MacCard { MedicationLinksView(medication: medication) }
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
                    MacMetric(label: "Erhalten am", value: medication.receivedDate.germanText)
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
        return medication.remainingDays > 0 ? "Reicht bis \(medication.depletionDate.germanText)" : "Aufgebraucht"
    }
}
