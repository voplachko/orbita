import SwiftUI
import Accessibility
import OrbitaEngine

/// The free-money forecast drawn column-aligned with the day lane: day `i`
/// sits at x = (i + 0.5) × dayWidth. Negative zone shaded, income days and
/// today marked, lowest point labelled (F04 AC1).
struct ForecastCanvas: View {
    let points: [ProjectionPoint]
    let dayWidth: CGFloat
    let incomeDays: Set<CalendarDay>
    var height: CGFloat = 160

    var body: some View {
        Canvas { context, size in
            guard points.count > 1 else { return }
            let values = points.map(\.free.chartValue)
            let minValue = min(values.min() ?? 0, 0)
            let maxValue = max(values.max() ?? 1, 1)
            let span = max(maxValue - minValue, 1)
            let top: CGFloat = 22
            let bottom: CGFloat = 8
            let plotHeight = size.height - top - bottom

            func x(_ index: Int) -> CGFloat { (CGFloat(index) + 0.5) * dayWidth }
            func y(_ value: Double) -> CGFloat { top + CGFloat((maxValue - value) / span) * plotHeight }

            // Negative zone
            if minValue < 0 {
                let zero = y(0)
                context.fill(
                    Path(CGRect(x: 0, y: zero, width: size.width, height: size.height - zero)),
                    with: .color(Color.orbitCriticalBackground)
                )
            }

            // Income days
            for (index, point) in points.enumerated() where incomeDays.contains(point.day) {
                var line = Path()
                line.move(to: CGPoint(x: x(index), y: top - 6))
                line.addLine(to: CGPoint(x: x(index), y: size.height))
                context.stroke(line, with: .color(Color.orbitPositive.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }

            // Zero line
            var zeroLine = Path()
            zeroLine.move(to: CGPoint(x: 0, y: y(0)))
            zeroLine.addLine(to: CGPoint(x: size.width, y: y(0)))
            context.stroke(zeroLine, with: .color(Color.orbitSeparator), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))

            // Area and line
            var line = Path()
            for (index, value) in values.enumerated() {
                let point = CGPoint(x: x(index), y: y(value))
                if index == 0 { line.move(to: point) } else { line.addLine(to: point) }
            }
            var area = line
            area.addLine(to: CGPoint(x: x(values.count - 1), y: size.height))
            area.addLine(to: CGPoint(x: x(0), y: size.height))
            area.closeSubpath()
            context.fill(
                area,
                with: .linearGradient(
                    Gradient(colors: [Color.orbitChart1.opacity(0.22), Color.orbitChart1.opacity(0.02)]),
                    startPoint: CGPoint(x: 0, y: top),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            context.stroke(line, with: .color(Color.orbitChart1), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            // Today
            let today = CGRect(x: x(0) - 4, y: y(values[0]) - 4, width: 8, height: 8)
            context.fill(Path(ellipseIn: today), with: .color(Color.orbitChart1))

            // Lowest point
            if let lowestIndex = values.indices.min(by: { values[$0] < values[$1] }) {
                let center = CGPoint(x: x(lowestIndex), y: y(values[lowestIndex]))
                let isNegative = values[lowestIndex] < 0
                let color = isNegative ? Color.orbitCritical : Color.orbitChart1
                context.fill(Path(ellipseIn: CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10)), with: .color(color))
                let label = Text("Минимум \(points[lowestIndex].free.formatted(wholeUnitsOnly: true))")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(color)
                let anchorX = min(max(center.x, 60), size.width - 60)
                context.draw(label, at: CGPoint(x: anchorX, y: max(center.y - 14, 8)), anchor: .center)
            }
        }
        .frame(width: dayWidth * CGFloat(points.count), height: height)
        .accessibilityElement()
        .accessibilityLabel("Прогноз свободных денег")
        .accessibilityChartDescriptor(ForecastChartDescriptor(points: points))
    }
}

/// VoiceOver audio graph for the forecast (F04 AC8).
struct ForecastChartDescriptor: AXChartDescriptorRepresentable {
    let points: [ProjectionPoint]

    func makeChartDescriptor() -> AXChartDescriptor {
        let values = points.map(\.free.chartValue)
        let lower = values.min() ?? 0
        let upper = max(values.max() ?? 1, lower + 1)
        let labels = points.map(\.day.dayMonth)

        let xAxis = AXNumericDataAxisDescriptor(
            title: "День",
            range: 0...Double(max(points.count - 1, 1)),
            gridlinePositions: []
        ) { value in
            let index = Int(value)
            return labels.indices.contains(index) ? labels[index] : ""
        }
        let yAxis = AXNumericDataAxisDescriptor(
            title: "Свободные деньги, тенге",
            range: lower...upper,
            gridlinePositions: [0]
        ) { value in
            "\(Int(value)) тенге"
        }
        let series = AXDataSeriesDescriptor(
            name: "Свободные деньги",
            isContinuous: true,
            dataPoints: values.enumerated().map { index, value in
                AXDataPoint(x: Double(index), y: value, label: labels[index])
            }
        )
        return AXChartDescriptor(
            title: "Прогноз свободных денег на \(OrbitPlural.days(points.count))",
            summary: nil,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }
}
