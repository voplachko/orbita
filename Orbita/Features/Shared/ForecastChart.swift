import SwiftUI
import Charts
import OrbitaEngine

/// Free-money forecast: area + line, zero rule, lowest point marked.
struct ForecastChart: View {
    let points: [ProjectionPoint]
    var height: CGFloat = 120
    var showsAxis = true

    private var lowest: ProjectionPoint? {
        points.min { $0.free < $1.free }
    }

    var body: some View {
        Chart {
            ForEach(points, id: \.day) { point in
                AreaMark(
                    x: .value("Дата", point.day.date, unit: .day),
                    y: .value("Свободные", point.free.chartValue)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.orbitChart1.opacity(0.22), Color.orbitChart1.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Дата", point.day.date, unit: .day),
                    y: .value("Свободные", point.free.chartValue)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(Color.orbitChart1)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round))
            }

            RuleMark(y: .value("Ноль", 0))
                .foregroundStyle(Color.orbitSeparator)
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))

            if let lowest {
                PointMark(
                    x: .value("Дата", lowest.day.date, unit: .day),
                    y: .value("Свободные", lowest.free.chartValue)
                )
                .symbolSize(60)
                .foregroundStyle(lowest.free.isNegative ? Color.orbitCritical : Color.orbitChart1)
            }
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                AxisValueLabel(format: .dateTime.day().month(.abbreviated))
            }
        }
        .chartXAxis(showsAxis ? .automatic : .hidden)
        .environment(\.locale, OrbitCalendar.locale)
        .environment(\.timeZone, OrbitCalendar.timeZone)
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        guard let lowest else { return "Прогноз пуст" }
        return "Прогноз свободных денег на \(OrbitPlural.days(points.count)). Минимум \(MoneyFormat.spoken(lowest.free)) \(lowest.day.dayMonth)"
    }
}

#Preview {
    ForecastChart(points: ProjectionEngine().project(DemoData.snapshot(.default)).points)
        .padding()
}
