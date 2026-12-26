import Charts
import DesignSystem
import Domain
import Persistence
import SwiftData
import SwiftUI

/// The weight trend: the 7-day average up front, single mornings as quiet dots.
struct WeightSection: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WeighIn.date) private var weighIns: [WeighIn]
    @State private var adding = false

    private struct Average: Identifiable {
        let date: Date
        let kg: Double
        var id: Date { date }
    }

    var body: some View {
        let points = weighIns.map { WeightPoint(date: $0.date, kg: $0.weightKg) }
        let recent = weighIns.filter { $0.date > .now.addingTimeInterval(-84 * 86_400) }
        let averages = recent.compactMap { w in
            WeightTrend(points, now: w.date.addingTimeInterval(1)).current.map { Average(date: w.date, kg: $0) }
        }
        SectionHeader(String(localized: "Weight"))
        Card {
            HStack(alignment: .firstTextBaseline) {
                if let current = WeightTrend(points, now: .now).current {
                    Text(Measure.weight(current)).font(.metricMD).foregroundStyle(Theme.ink)
                    Text("7-day average").font(.footnote).foregroundStyle(Theme.ink2)
                } else if let last = weighIns.last {
                    Text(Measure.weight(last.weightKg)).font(.metricMD).foregroundStyle(Theme.ink)
                    Text("last weigh-in").font(.footnote).foregroundStyle(Theme.ink2)
                } else {
                    Text("No weigh-ins yet.").font(.subheadline).foregroundStyle(Theme.ink2)
                }
                Spacer()
            }
            if averages.count >= 2 {
                Chart {
                    ForEach(recent) { w in
                        PointMark(x: .value("Day", w.date), y: .value("Weight", shown(w.weightKg)))
                            .foregroundStyle(Theme.ink3).symbolSize(14)
                    }
                    ForEach(averages) { a in
                        LineMark(x: .value("Day", a.date), y: .value("Average", shown(a.kg)))
                            .foregroundStyle(Theme.ink)
                            .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .interpolationMethod(.monotone)
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
                .frame(height: 150)
            }
            Button("Add Weigh-In") { adding = true }.buttonStyle(.gray)
        }
        .sheet(isPresented: $adding) { WeighInSheet(last: weighIns.last?.weightKg) }
    }

    private func shown(_ kg: Double) -> Double { Locale.current.measurementSystem == .us ? kg * NumberEntry.poundsPerKg : kg }
}

/// Types today's weight.
struct WeighInSheet: View {
    let last: Double?
    @Environment(\.modelContext) private var context

    var body: some View {
        NumberPadSheet(title: String(localized: "Weight"), value: last, units: NumberEntry.Unit.weight, range: 30...300) { weight in
            try? PlanKeeper.log(weight, in: context)
        }
    }
}
