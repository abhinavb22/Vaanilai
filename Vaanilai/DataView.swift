import SwiftUI
import Charts

/// The Data tab: alerts, current readings, air quality, the next 24 hours and the next 7 days.
struct DataView: View {
    @State private var model = WeatherDataModel()

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !Location.isSet && !model.loading {
                        ContentUnavailableView("Choose a location",
                                               systemImage: "location.magnifyingglass",
                                               description: Text("Search for your city in the Customize tab."))
                            .padding(.top, 60)
                    }
                    if let place = model.placeName {
                        Label(place, systemImage: "mappin.and.ellipse").font(.headline).foregroundStyle(.secondary)
                    }
                    if !model.alerts.isEmpty { alertsSection }
                    if Location.isSet {
                        nowSection.card()
                        airSection.card()
                        hoursSection.card()
                        daysSection.card()
                    }
                    if !model.problems.isEmpty { problemsSection.card() }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // A backdrop that the cards stand out from (darker than the cards in both modes).
            .background(CardColors.backdrop)
            Divider()
            HStack {
                if model.loading {
                    ProgressView().controlSize(.small)
                    Text("Loading…").foregroundStyle(.secondary)
                } else if let updated = model.updated {
                    Text("Updated \(Fmt.time(updated, zone: TimeZone.current.identifier))").foregroundStyle(.secondary)
                }
                Spacer()
                Text("Sources: US National Weather Service, Open-Meteo")
                    .font(.caption).foregroundStyle(.tertiary)
                Button("Refresh") { Task { await model.load() } }
                    .disabled(model.loading)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .task { await model.load() }
        .onReceive(NotificationCenter.default.publisher(for: .vaanilaiLocationChanged)) { _ in
            Task { await model.load() }
        }
    }

    private var zone: String? { model.forecast?.timezone }

    // MARK: Alerts

    private var alertsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(model.alerts) { alert in
                VStack(alignment: .leading, spacing: 6) {
                    Label(alert.event, systemImage: "exclamationmark.triangle.fill")
                        .font(.title3.bold())
                    if !alert.headline.isEmpty { Text(alert.headline).font(.callout) }
                    DisclosureGroup("Details") {
                        Text(alert.description + (alert.instruction.map { "\n\n" + $0 } ?? ""))
                            .font(.callout)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(14)
                .background(.orange.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    // MARK: Right now

    private var nowSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Today").font(.title2.bold())
            if let today = model.today, let rise = today.sunrise, let set = today.sunset {
                SunArcView(sunrise: rise, sunset: set,
                           zone: zone.flatMap(TimeZone.init(identifier:)) ?? .current)
                    .frame(maxWidth: 640, minHeight: 220, maxHeight: 220)
                    .frame(maxWidth: .infinity)   // centred in its card
                    .padding(.vertical, 4)
            } else {
                Text(model.loading ? "Loading…" : "Not available").foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Air quality

    private var airSection: some View {
        let a = model.air
        let (category, color) = AQI.category(a?.us_aqi)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Air quality").font(.title2.bold())
            HStack(spacing: 14) {
                Text(Fmt.num(a?.us_aqi))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .frame(minWidth: 64, minHeight: 52)
                    .background(color.opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading) {
                    Text("US AQI").font(.caption).foregroundStyle(.secondary)
                    Text(category).font(.headline)
                }
            }
            HStack(spacing: 22) {
                pollutant("PM2.5", a?.pm2_5)
                pollutant("PM10", a?.pm10)
                pollutant("Ozone", a?.ozone)
                pollutant("NO₂", a?.nitrogen_dioxide)
                pollutant("CO", a?.carbon_monoxide)
                pollutant("SO₂", a?.sulphur_dioxide)
            }
            Text("Pollutants in μg/m³. Open-Meteo model estimate.").font(.caption).foregroundStyle(.tertiary)
        }
    }

    private func pollutant(_ name: String, _ value: Double?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.caption).foregroundStyle(.secondary)
            Text(Fmt.num(value, digits: 1)).monospacedDigit()
        }
    }

    // MARK: Hourly charts + next 24 hours table

    private var hoursSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Hour by hour").font(.title2.bold())
            if model.chartHours.isEmpty {
                Text(model.loading ? "Loading…" : "Not available").foregroundStyle(.secondary)
            } else {
                HourlyCharts(hours: model.chartHours, start: model.chartStart ?? model.chartHours[0].date)
            }
        }
    }

    // MARK: Next 7 days

    private var daysSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Next 7 days").font(.title2.bold())
            if model.days.isEmpty {
                Text(model.loading ? "Loading…" : "Not available").foregroundStyle(.secondary)
            } else {
                DailyCharts(days: model.days)
                    .padding(.bottom, 8)
            }
        }
    }

    // MARK: Problems

    private var problemsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Some data couldn't be loaded").font(.headline)
            ForEach(model.problems, id: \.self) { Text($0).font(.callout).foregroundStyle(.secondary) }
        }
    }
}


/// Today's hourly charts (12 AM to 12 AM), one at a time, picked with a toggle bar.
/// Each marks "now" with a line and a dot showing the current value read off the chart.
enum HourlyMetric: String, CaseIterable, Identifiable {
    case temperature = "Temperature"
    case rain = "Rain & humidity"
    case wind = "Wind & gusts"
    case clouds = "Clouds"
    case uv = "UV"
    var id: String { rawValue }
}

struct HourlyCharts: View {
    let hours: [HourRow]
    let start: Date
    @State var metric: HourlyMetric = .temperature
    private let now = Date.now
    private var end: Date { start.addingTimeInterval(24 * 3600) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Picker("Chart", selection: $metric) {
                    ForEach(HourlyMetric.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 520)
                Spacer()
                legend
            }
            readout
            Group {
                switch metric {
                case .temperature: temperatureChart
                case .rain:        rainChart
                case .wind:        windChart
                case .clouds:      cloudsChart
                case .uv:          uvChart
                }
            }
            .chartXScale(domain: start...end)
            .chartXAxis {
                AxisMarks(values: (0...8).map { start.addingTimeInterval(Double($0) * 3 * 3600) }) { value in
                    AxisGridLine()
                    AxisValueLabel { if let d = value.as(Date.self) { Text(Fmt.hour(d)) } }
                }
            }
            .frame(height: 230)
        }
    }

    // MARK: Current reading (shown above the chart)

    private var readout: some View {
        let (title, detail, color) = currentReading
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(color).frame(width: 10, height: 10).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            Text("Now · \(Fmt.time(now))").foregroundStyle(.secondary)
            Text(title).font(.title2.bold()).monospacedDigit()
            if !detail.isEmpty { Text(detail).foregroundStyle(.secondary).monospacedDigit() }
        }
    }

    private var currentReading: (String, String, Color) {
        switch metric {
        case .temperature:
            let feels = value(\.feelsC, at: now)
            return (Fmt.temp(value(\.tempC, at: now)),
                    feels.map { "Feels like \(Fmt.tempShort($0))" } ?? "", .orange)
        case .rain:
            return ("Humidity \(Fmt.num(value(\.humidity, at: now), "%"))",
                    "Chance of rain \(Fmt.num(currentHour?.rainChance, "%")) · Rain \(Fmt.num(currentHour?.rainMM, " mm", digits: 1))",
                    .teal)
        case .wind:
            return (Fmt.wind(value(\.windKmh, at: now), currentHour?.windDir),
                    "Gusts \(Fmt.num(value(\.gustKmh, at: now), " km/h"))", .mint)
        case .clouds:
            return ("Cloud cover \(Fmt.num(value(\.cloud, at: now), "%"))", "", .gray)
        case .uv:
            let uv = value(\.uv, at: now)
            return ("UV \(Fmt.num(uv, digits: 1))", uvLevel(uv), uv.map(uvColor) ?? .orange)
        }
    }

    // MARK: Legend

    private var legend: some View {
        HStack(spacing: 14) {
            switch metric {
            case .temperature:
                key("Temperature", .orange); key("Feels like", .secondary, dashed: true)
            case .rain:
                key("Chance of rain", .blue, bar: true); key("Humidity", .teal)
            case .wind:
                key("Wind", .mint); key("Gusts", .secondary, dashed: true)
            case .clouds:
                key("Cloud cover", .gray, bar: true)
            case .uv:
                key("UV index", .orange, bar: true)
            }
        }
        .font(.caption)
    }

    private func key(_ name: String, _ color: Color, dashed: Bool = false, bar: Bool = false) -> some View {
        HStack(spacing: 5) {
            if bar {
                RoundedRectangle(cornerRadius: 2).fill(color.opacity(0.7)).frame(width: 10, height: 10)
            } else {
                Capsule().fill(color).frame(width: 16, height: dashed ? 1.5 : 2.5)
                    .mask { if dashed { HStack(spacing: 2) { ForEach(0..<4, id: \.self) { _ in Rectangle() } } } else { Rectangle() } }
            }
            Text(name).foregroundStyle(color == .secondary ? Color.secondary : color)
        }
    }

    // MARK: Shared pieces

    /// A value at any moment, read off the line (straight between the hourly points).
    private func value(_ key: KeyPath<HourRow, Double?>, at date: Date) -> Double? {
        let pts = hours.compactMap { h in h[keyPath: key].map { (h.date, $0) } }
        guard let after = pts.firstIndex(where: { $0.0 >= date }) else { return pts.last?.1 }
        guard after > 0 else { return pts.first?.1 }
        let (d0, v0) = pts[after - 1], (d1, v1) = pts[after]
        return v0 + (v1 - v0) * date.timeIntervalSince(d0) / d1.timeIntervalSince(d0)
    }

    /// The hour row we're in right now (for things that don't interpolate, like wind direction).
    private var currentHour: HourRow? { hours.last { $0.date <= now } }

    @ChartContentBuilder
    private var pastShade: some ChartContent {
        if now > start {
            RectangleMark(xStart: .value("Start", start), xEnd: .value("Now", min(now, end)))
                .foregroundStyle(.gray.opacity(0.08))
        }
    }

    /// Just a dot on the line at the current time; the reading itself is shown above the chart.
    @ChartContentBuilder
    private func nowMarker(_ y: Double?, color: Color) -> some ChartContent {
        if now >= start && now <= end, let y {
            PointMark(x: .value("Now", now), y: .value("Now value", y))
                .symbolSize(150)
                .foregroundStyle(color)
            PointMark(x: .value("Now", now), y: .value("Now value", y))
                .symbolSize(40)
                .foregroundStyle(.white)
        }
    }

    /// A solid line at zero for the charts that start at 0.
    private var zeroLine: some ChartContent {
        RuleMark(y: .value("Zero", 0)).foregroundStyle(Color.gray).lineStyle(StrokeStyle(lineWidth: 1))
    }

    /// Bars at least this tall, so a value of 0 still shows as a thin sliver on the zero line.
    private func visible(_ v: Double, minimum: Double) -> Double { max(v, minimum) }

    private func percentAxis() -> some AxisContent {
        AxisMarks(position: .trailing, values: [0, 25, 50, 75, 100]) { value in
            AxisGridLine()
            AxisValueLabel { if let v = value.as(Double.self) { Text("\(Int(v))%") } }
        }
    }

    // MARK: Temperature (°F left, °C right)

    private var tempLow: Double {
        ((hours.flatMap { [$0.tempC, $0.feelsC] }.compactMap { $0 }.min() ?? 0) - 2).rounded(.down)
    }
    private var tempHigh: Double {
        ((hours.flatMap { [$0.tempC, $0.feelsC] }.compactMap { $0 }.max() ?? 20) + 5).rounded(.up)
    }
    private var fahrenheitTicks: [Double] {
        let lowF = tempLow * 9 / 5 + 32, highF = tempHigh * 9 / 5 + 32
        return stride(from: (lowF / 10).rounded(.up) * 10, through: highF, by: 10).map { ($0 - 32) * 5 / 9 }
    }

    private var temperatureChart: some View {
        let t = value(\.tempC, at: now)
        return Chart {
            pastShade
            ForEach(hours) { h in
                if let v = h.tempC {
                    AreaMark(x: .value("Time", h.date), yStart: .value("Base", tempLow), yEnd: .value("Temperature", v))
                        .foregroundStyle(.linearGradient(colors: [.orange.opacity(0.3), .orange.opacity(0.02)],
                                                         startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Time", h.date), y: .value("Temperature", v))
                        .foregroundStyle(.orange)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                }
                if let f = h.feelsC {
                    LineMark(x: .value("Time", h.date), y: .value("Feels like", f), series: .value("Series", "Feels like"))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
            nowMarker(t, color: .orange)
        }
        .chartYScale(domain: tempLow...tempHigh)
        .chartYAxis {
            AxisMarks(position: .leading, values: fahrenheitTicks) { value in
                AxisTick()
                AxisValueLabel { if let c = value.as(Double.self) { Text("\(Int((c * 9 / 5 + 32).rounded()))°F") } }
            }
            AxisMarks(position: .trailing) { value in
                AxisGridLine()
                AxisValueLabel { if let c = value.as(Double.self) { Text("\(Int(c.rounded()))°C") } }
            }
        }
    }

    // MARK: Rain & humidity (both in %)

    private var rainChart: some View {
        let humidity = value(\.humidity, at: now)
        return Chart {
            pastShade
            zeroLine
            ForEach(hours) { h in
                if let c = h.rainChance , h.date < end {
                    BarMark(x: .value("Time", h.date, unit: .hour), y: .value("Chance of rain", visible(c, minimum: 1.5)), width: .ratio(0.7))
                        .foregroundStyle(.blue.opacity(0.55))
                        .annotation(position: .top, spacing: 2) {
                            if let mm = h.rainMM, mm >= 0.1 {
                                Text(Fmt.num(mm, digits: 1)).font(.system(size: 9)).foregroundStyle(.blue)
                            }
                        }
                }
                if let v = h.humidity {
                    LineMark(x: .value("Time", h.date), y: .value("Humidity", v), series: .value("Series", "Humidity"))
                        .foregroundStyle(.teal)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                }
            }
            nowMarker(humidity, color: .teal)
        }
        .chartYScale(domain: -6...105)
        .chartYAxis { percentAxis() }
        .overlay(alignment: .bottomLeading) {
            Text("Numbers above bars: expected rain in mm")
                .font(.caption2).foregroundStyle(.tertiary).offset(y: 30)
        }
    }

    // MARK: Wind & gusts (km/h)

    private var windChart: some View {
        let wind = value(\.windKmh, at: now)
        let top = max(((hours.compactMap { $0.gustKmh ?? $0.windKmh }.max() ?? 30) * 1.25 / 10).rounded(.up) * 10, 10)
        // Round mph values (every 5 mph), placed at their km/h positions.
        let mphTicks = stride(from: 0.0, through: top / 1.609, by: 5).map { $0 * 1.609 }
        let kmhTicks = Array(stride(from: 0.0, through: top, by: 10))
        return Chart {
            pastShade
            zeroLine
            ForEach(hours) { h in
                if let v = h.windKmh {
                    AreaMark(x: .value("Time", h.date), y: .value("Wind", v))
                        .foregroundStyle(.linearGradient(colors: [.mint.opacity(0.3), .mint.opacity(0.02)],
                                                         startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Time", h.date), y: .value("Wind", v), series: .value("Series", "Wind"))
                        .foregroundStyle(.mint)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                }
                if let g = h.gustKmh {
                    LineMark(x: .value("Time", h.date), y: .value("Gusts", g), series: .value("Series", "Gusts"))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
            nowMarker(wind, color: .mint)
        }
        .chartYScale(domain: -top * 0.05...top)
        .chartYAxis {
            AxisMarks(position: .leading, values: mphTicks) { value in
                AxisTick()
                AxisValueLabel { if let v = value.as(Double.self) { Text("\(Int((v / 1.609).rounded())) mph") } }
            }
            AxisMarks(position: .trailing, values: kmhTicks) { value in
                AxisGridLine()
                AxisValueLabel { if let v = value.as(Double.self) { Text("\(Int(v)) km/h") } }
            }
        }
    }

    // MARK: Clouds (%)

    private var cloudsChart: some View {
        let cover = value(\.cloud, at: now)
        return Chart {
            pastShade
            zeroLine
            ForEach(hours) { h in
                if let v = h.cloud , h.date < end {
                    BarMark(x: .value("Time", h.date, unit: .hour), y: .value("Cloud cover", visible(v, minimum: 1.5)), width: .ratio(0.7))
                        .foregroundStyle(.gray.opacity(0.5))
                }
            }
            nowMarker(cover, color: .gray)
        }
        .chartYScale(domain: -6...105)
        .chartYAxis { percentAxis() }
    }

    // MARK: UV index

    private var uvChart: some View {
        let uv = value(\.uv, at: now)
        let top = max(8, (hours.compactMap(\.uv).max() ?? 0) + 2).rounded(.up)
        return Chart {
            pastShade
            zeroLine
            ForEach(hours) { h in
                if let v = h.uv , h.date < end {
                    BarMark(x: .value("Time", h.date, unit: .hour), y: .value("UV", visible(v, minimum: top * 0.015)), width: .ratio(0.7))
                        .foregroundStyle(uvColor(v).opacity(0.75))
                }
            }
            nowMarker(uv, color: uv.map(uvColor) ?? .orange)
        }
        .chartYScale(domain: -top * 0.06...top)
        .chartYAxis {
            AxisMarks(position: .trailing, values: Array(stride(from: 0.0, through: top, by: 2))) { value in
                AxisGridLine()
                AxisValueLabel { if let v = value.as(Double.self) { Text("\(Int(v))") } }
            }
        }
    }
}

/// The next 7 days as charts, one at a time, picked with a toggle bar (same choices as the hourly charts).
/// Ranges (low to high) are drawn like error bars; today's column is shaded.
struct DailyCharts: View {
    let days: [DayRow]
    @State var metric: HourlyMetric = .temperature

    private func label(_ i: Int) -> String { Fmt.weekday(days[i].date, isFirst: i == 0) }
    private var indexed: [(Int, DayRow)] { Array(days.enumerated()) }
    private var today: DayRow { days[0] }
    private var dayByLabel: [String: DayRow] {
        Dictionary(uniqueKeysWithValues: indexed.map { (label($0.0), $0.1) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Picker("Chart", selection: $metric) {
                    ForEach(HourlyMetric.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 520)
                Spacer()
                legend
            }
            readout
            Group {
                switch metric {
                case .temperature: temperatureChart
                case .rain:        rainChart
                case .wind:        windChart
                case .clouds:      cloudsChart
                case .uv:          uvChart
                }
            }
            .chartXAxis {
                AxisMarks { _ in AxisValueLabel() }
            }
            // An icon summing up each day (sunny, cloudy, rain...), placed over its column.
            .chartOverlay { proxy in
                GeometryReader { geo in
                    if let plot = proxy.plotFrame {
                        let frame = geo[plot]
                        ForEach(indexed, id: \.1.id) { i, d in
                            if let x = proxy.position(forX: label(i)) {
                                VStack(spacing: 2) {
                                    WeatherIcon(code: d.code, isDay: true).font(.title2)
                                    Text(WeatherCode.text(d.code)).font(.caption2).foregroundStyle(.secondary)
                                        .lineLimit(1).fixedSize()
                                }
                                .help(WeatherCode.text(d.code))
                                .position(x: frame.minX + x, y: frame.minY - 36)
                            }
                        }
                    }
                }
            }
            .padding(.top, 62)
            .frame(height: 320)
        }
    }

    // MARK: Today's values (above the chart)

    private var readout: some View {
        let (title, detail, color) = todayReading
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            Circle().fill(color).frame(width: 10, height: 10).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 1 }
            Text("Today").foregroundStyle(.secondary)
            Text(title).font(.title2.bold()).monospacedDigit()
            if !detail.isEmpty { Text(detail).foregroundStyle(.secondary).monospacedDigit() }
        }
    }

    private var todayReading: (String, String, Color) {
        let d = today
        switch metric {
        case .temperature:
            return ("\(Fmt.tempShort(d.lowC)) – \(Fmt.tempShort(d.highC))",
                    "Feels like \(Fmt.tempShort(d.feelsLowC)) – \(Fmt.tempShort(d.feelsHighC))", .orange)
        case .rain:
            return ("Chance of rain \(Fmt.num(d.rainChance, "%"))",
                    "Rain \(Fmt.num(d.rainMM, " mm", digits: 1)) · Humidity \(Fmt.num(d.humidityMin, "%")) – \(Fmt.num(d.humidityMax, "%"))", .blue)
        case .wind:
            return ("Wind up to \(Fmt.num(d.windKmh, " km/h")) \(Fmt.compass(d.windDir))",
                    "Average \(Fmt.num(d.windMeanKmh, " km/h")) · Gusts up to \(Fmt.num(d.gustKmh, " km/h"))", .mint)
        case .clouds:
            return ("Cloud cover \(Fmt.num(d.cloudMean, "%")) average",
                    "Range \(Fmt.num(d.cloudMin, "%")) – \(Fmt.num(d.cloudMax, "%"))", .gray)
        case .uv:
            return ("UV up to \(Fmt.num(d.uvMax, digits: 1))", uvLevel(d.uvMax), d.uvMax.map(uvColor) ?? .orange)
        }
    }

    // MARK: Legend

    private var legend: some View {
        HStack(spacing: 14) {
            switch metric {
            case .temperature:
                key("Low – high", .orange, range: true); key("Feels like", .gray, range: true)
            case .rain:
                key("Chance of rain", .blue, bar: true); key("Humidity low – high", .teal, range: true)
            case .wind:
                key("Average – max wind", .mint, range: true); key("Max gust", .gray, dot: true)
            case .clouds:
                key("Average cover", .gray, bar: true); key("Low – high", .secondary, range: true)
            case .uv:
                key("Max UV", .orange, bar: true)
            }
        }
        .font(.caption)
    }

    private func key(_ name: String, _ color: Color, bar: Bool = false, range: Bool = false, dot: Bool = false) -> some View {
        HStack(spacing: 5) {
            if bar { RoundedRectangle(cornerRadius: 2).fill(color.opacity(0.7)).frame(width: 10, height: 10) }
            else if dot { Circle().fill(color).frame(width: 8, height: 8) }
            else { Capsule().fill(color).frame(width: 5, height: 14) }
            Text(name).foregroundStyle(color == .secondary || color == .gray ? Color.secondary : color)
        }
    }

    // MARK: Shared pieces

    @ChartContentBuilder
    private var todayShade: some ChartContent {
        RectangleMark(x: .value("Day", label(0)))
            .foregroundStyle(.gray.opacity(0.1))
    }

    private var zeroLine: some ChartContent {
        RuleMark(y: .value("Zero", 0)).foregroundStyle(Color.gray)
    }

    /// An error-bar style range: a thick rounded line from low to high with end caps.
    @ChartContentBuilder
    private func range(_ x: String, _ low: Double?, _ high: Double?, color: Color, width: CGFloat) -> some ChartContent {
        if let low, let high {
            RuleMark(x: .value("Day", x), yStart: .value("Low", low), yEnd: .value("High", high))
                .foregroundStyle(color)
                .lineStyle(StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }

    private func percentAxis() -> some AxisContent {
        AxisMarks(position: .trailing, values: [0, 25, 50, 75, 100]) { value in
            AxisGridLine()
            AxisValueLabel { if let v = value.as(Double.self) { Text("\(Int(v))%") } }
        }
    }

    // MARK: Temperature

    private var tempLow: Double {
        ((days.flatMap { [$0.lowC, $0.feelsLowC] }.compactMap { $0 }.min() ?? 0) - 4).rounded(.down)
    }
    private var tempHigh: Double {
        ((days.flatMap { [$0.highC, $0.feelsHighC] }.compactMap { $0 }.max() ?? 20) + 4).rounded(.up)
    }
    private var fahrenheitTicks: [Double] {
        let lowF = tempLow * 9 / 5 + 32, highF = tempHigh * 9 / 5 + 32
        return stride(from: (lowF / 10).rounded(.up) * 10, through: highF, by: 10).map { ($0 - 32) * 5 / 9 }
    }

    private var temperatureChart: some View {
        Chart {
            todayShade
            ForEach(indexed, id: \.1.id) { i, d in
                // Feels-like range, thin and grey, behind the real range.
                range(label(i), d.feelsLowC, d.feelsHighC, color: .gray.opacity(0.35), width: 4)
                range(label(i), d.lowC, d.highC, color: .orange, width: 12)
                // Labels sit just beyond whichever bar reaches further, so they never sit on a line.
                if let hi = d.highC {
                    PointMark(x: .value("Day", label(i)), y: .value("High", max(hi, d.feelsHighC ?? hi)))
                        .symbolSize(0)
                        .annotation(position: .top, spacing: 8) {
                            Text(Fmt.tempShort(hi)).font(.caption.bold()).monospacedDigit()
                        }
                }
                if let lo = d.lowC {
                    PointMark(x: .value("Day", label(i)), y: .value("Low", min(lo, d.feelsLowC ?? lo)))
                        .symbolSize(0)
                        .annotation(position: .bottom, spacing: 8) {
                            Text(Fmt.tempShort(lo)).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                        }
                }
            }
        }
        .chartYScale(domain: tempLow...tempHigh)
        .chartYAxis {
            AxisMarks(position: .leading, values: fahrenheitTicks) { value in
                AxisTick()
                AxisValueLabel { if let c = value.as(Double.self) { Text("\(Int((c * 9 / 5 + 32).rounded()))°F") } }
            }
            AxisMarks(position: .trailing) { value in
                AxisGridLine()
                AxisValueLabel { if let c = value.as(Double.self) { Text("\(Int(c.rounded()))°C") } }
            }
        }
    }

    // MARK: Rain & humidity

    private var rainChart: some View {
        Chart {
            todayShade
            zeroLine
            ForEach(indexed, id: \.1.id) { i, d in
                if let c = d.rainChance {
                    BarMark(x: .value("Day", label(i)), y: .value("Chance of rain", max(c, 1.5)), width: .ratio(0.45))
                        .foregroundStyle(.blue.opacity(0.55))
                        .annotation(position: .top, spacing: 2) {
                            if let mm = d.rainMM, mm >= 0.1 {
                                Text("\(Fmt.num(mm, digits: 1)) mm").font(.caption2).foregroundStyle(.blue)
                            }
                        }
                }
                range(label(i), d.humidityMin, d.humidityMax, color: .teal.opacity(0.8), width: 5)
                if let m = d.humidityMean {
                    PointMark(x: .value("Day", label(i)), y: .value("Humidity", m))
                        .symbolSize(40).foregroundStyle(.teal)
                }
            }
        }
        .chartYScale(domain: -6...105)
        .chartYAxis { percentAxis() }
    }

    // MARK: Wind & gusts

    private var windChart: some View {
        let top = max(((days.compactMap { $0.gustKmh ?? $0.windKmh }.max() ?? 30) * 1.2 / 10).rounded(.up) * 10, 10)
        let mphTicks = stride(from: 0.0, through: top / 1.609, by: 10).map { $0 * 1.609 }
        let kmhTicks = Array(stride(from: 0.0, through: top, by: 10))
        return Chart {
            todayShade
            zeroLine
            ForEach(indexed, id: \.1.id) { i, d in
                range(label(i), d.windMeanKmh ?? 0, d.windKmh, color: .mint, width: 12)
                if let g = d.gustKmh {
                    PointMark(x: .value("Day", label(i)), y: .value("Gust", g))
                        .symbolSize(50).foregroundStyle(.gray)
                        .annotation(position: .top, spacing: 4) {
                            Text("\(Int(g.rounded()))").font(.caption2).foregroundStyle(.secondary)
                        }
                }
                if let w = d.windKmh {
                    PointMark(x: .value("Day", label(i)), y: .value("Max", w))
                        .symbolSize(0)
                        .annotation(position: .trailing, spacing: 8) {
                            Text("\(Int(w.rounded())) \(Fmt.compass(d.windDir))").font(.caption2).monospacedDigit()
                        }
                }
            }
        }
        .chartYScale(domain: -top * 0.05...top)
        .chartYAxis {
            AxisMarks(position: .leading, values: mphTicks) { value in
                AxisTick()
                AxisValueLabel { if let v = value.as(Double.self) { Text("\(Int((v / 1.609).rounded())) mph") } }
            }
            AxisMarks(position: .trailing, values: kmhTicks) { value in
                AxisGridLine()
                AxisValueLabel { if let v = value.as(Double.self) { Text("\(Int(v)) km/h") } }
            }
        }
    }

    // MARK: Clouds

    private var cloudsChart: some View {
        Chart {
            todayShade
            zeroLine
            ForEach(indexed, id: \.1.id) { i, d in
                if let m = d.cloudMean {
                    BarMark(x: .value("Day", label(i)), y: .value("Average", max(m, 1.5)), width: .ratio(0.45))
                        .foregroundStyle(.gray.opacity(0.45))
                        .annotation(position: .top, spacing: 2) {
                            Text(Fmt.num(m, "%")).font(.caption2).foregroundStyle(.secondary)
                                .padding(.horizontal, 3)
                                .background(.background, in: RoundedRectangle(cornerRadius: 3))
                        }
                }
                range(label(i), d.cloudMin, d.cloudMax, color: .gray.opacity(0.8), width: 3)
            }
        }
        .chartYScale(domain: -6...105)
        .chartYAxis { percentAxis() }
    }

    // MARK: UV

    private var uvChart: some View {
        let top = max(8, (days.compactMap(\.uvMax).max() ?? 0) + 2).rounded(.up)
        return Chart {
            todayShade
            zeroLine
            ForEach(indexed, id: \.1.id) { i, d in
                if let v = d.uvMax {
                    BarMark(x: .value("Day", label(i)), y: .value("UV", max(v, top * 0.015)), width: .ratio(0.45))
                        .foregroundStyle(uvColor(v).opacity(0.75))
                        .annotation(position: .top, spacing: 2) {
                            Text(Fmt.num(v, digits: 0)).font(.caption2).foregroundStyle(.secondary)
                        }
                }
            }
        }
        .chartYScale(domain: -top * 0.06...top)
        .chartYAxis {
            AxisMarks(position: .trailing, values: Array(stride(from: 0.0, through: top, by: 2))) { value in
                AxisGridLine()
                AxisValueLabel { if let v = value.as(Double.self) { Text("\(Int(v))") } }
            }
        }
    }
}

/// UV colour and level names (shared by the hourly and daily charts).
func uvColor(_ v: Double) -> Color {
    switch v {
    case ..<3:  return .green
    case ..<6:  return .yellow
    case ..<8:  return .orange
    case ..<11: return .red
    default:    return .purple
    }
}

func uvLevel(_ v: Double?) -> String {
    guard let v else { return "" }
    switch v {
    case ..<3:  return "Low"
    case ..<6:  return "Moderate"
    case ..<8:  return "High"
    case ..<11: return "Very high"
    default:    return "Extreme"
    }
}

/// The day (12 AM to 12 AM) as the sun's height above the horizon, like the sunrise/sunset widget.
/// The horizontal line is the horizon: the curve crosses it at sunrise and sunset; the dot is the sun now.
struct SunArcView: View {
    let sunrise: Date
    let sunset: Date
    let zone: TimeZone
    var now: Date = .now

    var body: some View {
        GeometryReader { geo in
            let g = Layout(size: geo.size, sun: sunPath)
            let horizonY = g.y(0)
            ZStack(alignment: .topLeading) {
                g.fill(sunPath).fill(.linearGradient(colors: [.orange.opacity(0.35), .yellow.opacity(0.08)],
                                                     startPoint: .top, endPoint: .bottom))
                g.curve(sunPath, from: 0, to: 24, above: false)
                    .stroke(.secondary.opacity(0.6), style: .init(lineWidth: 2, lineCap: .round))
                g.curve(sunPath, from: 0, to: 24, above: true)
                    .stroke(.orange, style: .init(lineWidth: 3, lineCap: .round))

                // Horizon
                Path { p in
                    p.move(to: CGPoint(x: 0, y: horizonY))
                    p.addLine(to: CGPoint(x: geo.size.width, y: horizonY))
                }
                .stroke(.secondary, lineWidth: 1)

                // Rise/set points on the horizon
                ForEach([hours(sunrise), hours(sunset)], id: \.self) { h in
                    Circle().fill(.orange).frame(width: 9, height: 9).position(x: g.x(h), y: horizonY)
                }

                // Where they are now
                let t = hours(now)
                if (0...24).contains(t) {
                    let isDay = now > sunrise && now < sunset
                    Circle()
                        .fill(isDay ? Color.yellow : Color.orange.opacity(0.5))
                        .frame(width: 16, height: 16)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                        .shadow(color: .orange.opacity(isDay ? 0.6 : 0), radius: 6)
                        .position(x: g.x(t), y: g.y(sunPath.elevation(t)))
                }

                // Daylight, above the sun's peak
                VStack(spacing: 0) {
                    Text(Fmt.duration(sunset.timeIntervalSince(sunrise))).font(.headline).monospacedDigit()
                    Text("of daylight").font(.caption).foregroundStyle(.secondary)
                }
                .fixedSize()
                .position(x: g.x(sunPath.transit), y: g.y(sunPath.high) - 26)

                // Sun times just under the horizon, inside their points
                timeLabel("Sunrise", sunrise, .primary)
                    .position(x: clampX(g.x(hours(sunrise)) + 44, geo.size.width), y: horizonY + 26)
                timeLabel("Sunset", sunset, .primary)
                    .position(x: clampX(g.x(hours(sunset)) - 44, geo.size.width), y: horizonY + 26)

            }
        }
    }

    // MARK: Building the curves

    private var dayStart: Date {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.startOfDay(for: sunrise)
    }

    /// Hours since 12 AM today (may be below 0 or above 24 for other days).
    private func hours(_ date: Date) -> Double { date.timeIntervalSince(dayStart) / 3600 }

    private var sunPath: BodyPath {
        let rise = hours(sunrise), set = hours(sunset)
        // Sun's height at noon and lowest at midnight, from its declination (good to a degree or so).
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let dayOfYear = Double(cal.ordinality(of: .day, in: .year, for: sunrise) ?? 1)
        let declination = -23.44 * cos(2 * .pi / 365 * (dayOfYear + 10))
        let lat = Location.latitude
        return BodyPath(transit: (rise + set) / 2, period: 24,
                        high: 90 - abs(lat - declination),
                        low: lat + declination - 90,
                        rise: rise, set: set)
    }

    private func timeLabel(_ name: String, _ date: Date, _ color: Color) -> some View {
        VStack(spacing: 0) {
            Text(name).font(.caption).foregroundStyle(color == .primary ? Color.secondary : color)
            Text(Fmt.time(date, zone: zone.identifier)).font(.callout.bold()).monospacedDigit()
                .foregroundStyle(color)
        }
        .fixedSize()
    }

    private func clampX(_ x: CGFloat, _ width: CGFloat) -> CGFloat { min(max(x, 40), width - 40) }

    /// The sun's height above the horizon over time, in degrees.
    /// A cosine around its highest point, stretched so it crosses 0 exactly at rise and set,
    /// and reaches the real highest and lowest heights.
    struct BodyPath {
        let transit: Double      // hours since 12 AM at its highest
        let period: Double       // hours between highest points (24 for the sun)
        let high: Double
        let low: Double
        let rise: Double?
        let set: Double?

        func elevation(_ t: Double) -> Double {
            // The highest point nearest this time.
            let k = ((t - transit) / period).rounded()
            let peak = transit + k * period
            let angle = 2 * .pi * (t - peak) / period
            // Half the time above the horizon: from rise to the peak (before it) or the peak to set (after).
            func half(_ edge: Double?, before: Bool) -> Double? {
                guard let edge else { return nil }
                // Shift the edge by whole periods so it sits next to this peak.
                let shifted = edge + ((peak - edge) / period - (before ? 0.25 : -0.25)).rounded() * period
                let h = before ? peak - shifted : shifted - peak
                return (h > 0 && h < period / 2) ? h : nil
            }
            let h = (t <= peak ? half(rise, before: true) ?? half(set, before: false)
                               : half(set, before: false) ?? half(rise, before: true)) ?? period / 4
            let c = cos(2 * .pi * h / period)
            let v = cos(angle)
            return v >= c ? high * (v - c) / (1 - c) : abs(low) * (v - c) / (1 + c)
        }
    }

    /// Maps hours (0...24) and heights (degrees) onto the view. Below the horizon is squashed
    /// so the night part doesn't take over the picture.
    struct Layout {
        let size: CGSize
        let top: CGFloat = 52, bottom: CGFloat = 52   // room for the daylight label and the times
        let below = 0.3
        let maxUp: Double, maxDown: Double

        init(size: CGSize, sun: BodyPath) {
            self.size = size
            maxUp = max(sun.high, 10)
            maxDown = abs(sun.low) * below
        }

        func x(_ hours: Double) -> CGFloat { CGFloat(hours / 24) * size.width }
        func y(_ elevation: Double) -> CGFloat {
            let v = elevation >= 0 ? elevation : elevation * below
            let usable = size.height - top - bottom
            let horizon = top + usable * CGFloat(maxUp / (maxUp + maxDown))
            return horizon - CGFloat(v / (maxUp + maxDown)) * usable
        }

        /// The curve over [from, to] hours, only the parts above (or below) the horizon.
        func curve(_ b: BodyPath, from a: Double, to z: Double, above: Bool) -> Path {
            Path { p in
                var drawing = false
                let steps = 240
                for i in 0...steps {
                    let t = a + (z - a) * Double(i) / Double(steps)
                    let e = b.elevation(t)
                    let show = above ? e >= 0 : e <= 0
                    let pt = CGPoint(x: x(t), y: y(e))
                    if show { if drawing { p.addLine(to: pt) } else { p.move(to: pt); drawing = true } }
                    else { drawing = false }
                }
            }
        }

        /// The area between the sun's daytime curve and the horizon.
        func fill(_ b: BodyPath) -> Path {
            Path { p in
                guard let r = b.rise, let s = b.set else { return }
                p.move(to: CGPoint(x: x(r), y: y(0)))
                for i in 0...160 {
                    let t = r + (s - r) * Double(i) / 160
                    p.addLine(to: CGPoint(x: x(t), y: y(max(0, b.elevation(t)))))
                }
                p.addLine(to: CGPoint(x: x(s), y: y(0)))
                p.closeSubpath()
            }
        }
    }
}

/// Weather symbol with colours that show up on light and dark backgrounds.
private struct WeatherIcon: View {
    let code: Int?
    let isDay: Bool

    var body: some View {
        let name = WeatherCode.symbol(code, isDay: isDay)
        if name == "sun.max.fill" {
            Image(systemName: name).foregroundStyle(.orange)
        } else if name == "moon.stars.fill" {
            Image(systemName: name).foregroundStyle(.indigo)
        } else if name.contains("sun") {
            Image(systemName: name).symbolRenderingMode(.palette).foregroundStyle(.gray, .orange)
        } else if name.contains("moon") {
            Image(systemName: name).symbolRenderingMode(.palette).foregroundStyle(.gray, .indigo)
        } else if name.contains("rain") || name.contains("drizzle") || name.contains("bolt") || name.contains("snow") {
            Image(systemName: name).symbolRenderingMode(.palette).foregroundStyle(.gray, .blue)
        } else {
            Image(systemName: name).foregroundStyle(.gray)
        }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

extension Notification.Name {
    /// Posted by the Customize tab when a new location is chosen.
    static let vaanilaiLocationChanged = Notification.Name("vaanilaiLocationChanged")
}

/// Each Data section sits in its own rounded box.
private struct Card: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(CardColors.card))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(CardColors.edge, lineWidth: 0.5))
            .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
    }
}

private extension View {
    func card() -> some View { modifier(Card()) }
}

/// Card colours. In both modes the cards are a bit darker than the lighter backdrop around them.
enum CardColors {
    private static func dynamic(light: CGFloat, dark: CGFloat) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(white: isDark ? dark : light, alpha: 1)
        })
    }
    static let backdrop = dynamic(light: 1.0, dark: 0.20)
    static let card = dynamic(light: 0.94, dark: 0.11)
    static let edge = dynamic(light: 0.84, dark: 0.30)
}
