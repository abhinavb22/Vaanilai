import WidgetKit
import SwiftUI

// MARK: - Settings (edit these)

enum Settings {
    // Location and weather station are chosen in the Vaanilai app (Customize tab)
    // and saved in the shared settings, so the widget and the Data tab use the same place.
    static var latitude: Double { Location.latitude }
    static var longitude: Double { Location.longitude }
    static var stationID: String { Location.stationID }
    // Station readings older than this (minutes) are ignored and Open-Meteo is used.
    static let maxStationAgeMinutes = 90
    // Show the windy picture when wind reaches this speed (km/h), or gusts reach the second value.
    // 30 km/h ≈ 19 mph, 45 km/h ≈ 28 mph.
    static let windyKmh: Double = 30
    static let windyGustKmh: Double = 45
    // Both °C and °F are shown. true = °F first, false = °C first.
    static let useFahrenheit = false
    // How often to refresh, in minutes (macOS may stretch this a bit)
    static let refreshMinutes = 30
    // Width of the frosted-glass frame around the picture, in points (0 = no frame)
    static let frameWidth: CGFloat = 6
    // The words and pictures are now set in the Vaanilai app's window.
    // Size of the condition text, in points: small widget / medium and large widgets
    static let labelSizeSmall: CGFloat = 16
    static let labelSizeLarge: CGFloat = 20
    // How softly the picture's edge fades into the frame, in points (0 = sharp edge)
    static let edgeFade: CGFloat = 8
    // How much the corners of the picture are darkened (0 = none, 0.5 = strong)
    static let vignette: Double = 0.3
}

// MARK: - Weather conditions → your image names

/// Each case's rawValue is the name of an image set in the widget's Assets.xcassets.
enum WeatherCondition: String {
    case clear              = "clear"
    case clearNight         = "clear-night"
    case partlyCloudy       = "partly-cloudy"
    case partlyCloudyNight  = "partly-cloudy-night"
    case cloudy             = "cloudy"
    case fog                = "fog"
    case drizzle            = "drizzle"
    case rain               = "rain"
    case snow               = "snow"
    case thunderstorm       = "thunderstorm"
    case windy              = "windy"
    case unknown            = "unknown"

    /// Maps Open-Meteo's WMO weather codes to a condition.
    init(code: Int, isDay: Bool) {
        switch code {
        case 0:                    self = isDay ? .clear : .clearNight
        case 1, 2:                 self = isDay ? .partlyCloudy : .partlyCloudyNight
        case 3:                    self = .cloudy
        case 45, 48:               self = .fog
        case 51...57:              self = .drizzle
        case 61...67, 80...82:     self = .rain
        case 71...77, 85, 86:      self = .snow
        case 95...99:              self = .thunderstorm
        default:                   self = .unknown
        }
    }

    /// The picture to show. At night, conditions without their own night
    /// picture fall back to the standard night picture ("cloudy-night").
    func imageName(isDay: Bool) -> String {
        switch self {
        case .clearNight:                return "clear-night"
        case .thunderstorm, .unknown:    return rawValue          // same day and night
        case .rain:                      return isDay ? "rain" : "rain-night"
        case .partlyCloudyNight:         return "cloudy-night"
        case .windy:                     return isDay ? "windy-day" : "windy-night"
        default:                         return isDay ? rawValue : "cloudy-night"
        }
    }

    /// Which part of a wide picture to show when the widget crops it.
    /// 0 = left edge, 0.5 = middle, 1 = right edge.
    var cropX: CGFloat {
        switch self {
        case .clear, .clearNight, .thunderstorm: return 0.75  // keeps sun / moon / lightning in view
        default:                                 return 0.5
        }
    }

    /// Which word (set in the Vaanilai app) describes this condition.
    var labelKey: LabelKey? {
        switch self {
        case .clear, .clearNight:               return .clear
        case .partlyCloudy, .partlyCloudyNight: return .partlyCloudy
        case .cloudy:                           return .cloudy
        case .fog:                              return .fog
        case .drizzle:                          return .drizzle
        case .rain:                             return .rain
        case .snow:                             return .snow
        case .thunderstorm:                     return .thunderstorm
        case .windy:                            return .windy
        case .unknown:                          return nil
        }
    }

    /// The word shown on the widget, in the language chosen in the app.
    var label: String {
        guard let key = labelKey else { return "—" }
        return WidgetContent.load().word(key)
    }
}

// MARK: - Fetching from Open-Meteo (free, no API key)

struct OpenMeteoResponse: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let weather_code: Int
        let is_day: Int
        let wind_speed_10m: Double?   // km/h
        let wind_gusts_10m: Double?   // km/h
    }
    let current: Current
}

enum OpenMeteo {
    static func fetch() async throws -> OpenMeteoResponse.Current {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(Settings.latitude)),
            URLQueryItem(name: "longitude", value: String(Settings.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day,wind_speed_10m,wind_gusts_10m"),
            // Always fetch Celsius; Fahrenheit is calculated from it.
            URLQueryItem(name: "temperature_unit", value: "celsius"),
        ]
        let (data, _) = try await URLSession.shared.data(from: components.url!)
        return try JSONDecoder().decode(OpenMeteoResponse.self, from: data).current
    }
}

// MARK: - Real station readings from the US National Weather Service (free, no key, US only)

struct StationObservation {
    let temperatureC: Double?
    let weatherCode: Int?   // condition translated to the same codes Open-Meteo uses
    let isDay: Bool?
    let windKmh: Double?
    let gustKmh: Double?
}

enum WeatherStation {
    private static func get(_ url: URL) async throws -> [String: Any] {
        var request = URLRequest(url: url)
        request.setValue(vaanilaiUserAgent, forHTTPHeaderField: "User-Agent")  // weather.gov requires one
        request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        else { throw URLError(.badServerResponse) }
        return json
    }

    /// The station found when the location was chosen in the app (US only).
    /// Outside the US there is none, and Open-Meteo is used on its own.
    private static func stationID() async throws -> String {
        guard !Settings.stationID.isEmpty else { throw URLError(.resourceUnavailable) }
        return Settings.stationID
    }

    static func fetch() async throws -> StationObservation {
        let id = try await stationID()
        let json = try await get(URL(string: "https://api.weather.gov/stations/\(id)/observations/latest")!)
        guard let p = json["properties"] as? [String: Any] else { throw URLError(.cannotParseResponse) }

        // Ignore readings that are too old.
        if let stamp = p["timestamp"] as? String,
           let time = ISO8601DateFormatter().date(from: stamp),
           Date.now.timeIntervalSince(time) > Double(Settings.maxStationAgeMinutes) * 60 {
            throw URLError(.resourceUnavailable)
        }

        let temp = (p["temperature"] as? [String: Any])?["value"] as? Double
        let text = (p["textDescription"] as? String ?? "").lowercased()
        let layers = (p["cloudLayers"] as? [[String: Any]] ?? []).compactMap { $0["amount"] as? String }
        let icon = p["icon"] as? String ?? ""
        let isDay: Bool? = icon.contains("/day/") ? true : icon.contains("/night/") ? false : nil
        let wind = (p["windSpeed"] as? [String: Any])?["value"] as? Double   // km/h
        let gust = (p["windGust"] as? [String: Any])?["value"] as? Double    // km/h

        return StationObservation(temperatureC: temp,
                                  weatherCode: code(text: text, cloudLayers: layers),
                                  isDay: isDay,
                                  windKmh: wind,
                                  gustKmh: gust)
    }

    /// Turns the station's description ("Light Rain and Fog", "Clear", ...) and cloud
    /// layers into an Open-Meteo style code, or nil if it can't be matched.
    static func code(text: String, cloudLayers: [String]) -> Int? {
        // Things falling from the sky win over clouds; most severe first.
        if text.contains("thunder")                                         { return 95 }
        if text.contains("snow") || text.contains("sleet") || text.contains("ice") { return 71 }
        if text.contains("drizzle")                                         { return 51 }
        if text.contains("rain") || text.contains("shower")                 { return 61 }
        if text.contains("fog") || text.contains("mist") || text.contains("haze") { return 45 }

        // Otherwise use the thickest cloud layer the station measured.
        let order = ["CLR": 0, "SKC": 0, "FEW": 1, "SCT": 2, "BKN": 3, "OVC": 4, "VV": 4]
        if let worst = cloudLayers.compactMap({ order[$0] }).max() {
            switch worst {
            case 0, 1: return 0    // clear / a few clouds
            case 2:    return 2    // scattered → partly cloudy
            default:   return 3    // broken / overcast → cloudy
            }
        }

        // No cloud data: fall back to the wording.
        if text.contains("partly") || text.contains("mostly sunny") || text.contains("mostly clear") { return 2 }
        if text.contains("cloud") || text.contains("overcast")             { return 3 }
        if text.contains("clear") || text.contains("fair") || text.contains("sunny") { return 0 }
        return nil
    }
}

// MARK: - Combining the two: station first, Open-Meteo as backup

enum WeatherService {
    static func fetch() async throws -> WeatherEntry {
        async let stationTask = try? WeatherStation.fetch()
        async let modelTask = try? OpenMeteo.fetch()
        let station = await stationTask
        let model = await modelTask

        guard let temperature = station?.temperatureC ?? model?.temperature_2m,
              let code = station?.weatherCode ?? model?.weather_code else {
            throw URLError(.cannotLoadFromNetwork)  // both failed
        }
        let isDay = model.map { $0.is_day == 1 } ?? station?.isDay ?? true
        var condition = WeatherCondition(code: code, isDay: isDay)

        // Strong wind replaces clear / partly cloudy / cloudy (rain, fog, storms etc. win).
        let wind = station?.windKmh ?? model?.wind_speed_10m ?? 0
        let gust = station?.gustKmh ?? model?.wind_gusts_10m ?? 0
        let calmSky: [WeatherCondition] = [.clear, .clearNight, .partlyCloudy, .partlyCloudyNight, .cloudy]
        if calmSky.contains(condition), wind >= Settings.windyKmh || gust >= Settings.windyGustKmh {
            condition = .windy
        }

        return WeatherEntry(
            date: .now,
            temperature: temperature,
            condition: condition,
            isDay: isDay
        )
    }
}

// MARK: - Timeline

struct WeatherEntry: TimelineEntry {
    let date: Date
    /// Temperature in Celsius.
    let temperature: Double?
    let condition: WeatherCondition
    /// false between sunset and sunrise; picks the night pictures.
    var isDay: Bool = true
    /// Shown instead of the condition word, e.g. when no location has been chosen yet.
    var message: String? = nil

    var imageName: String { condition.imageName(isDay: isDay) }

    var celsiusText: String? {
        temperature.map { "\(Int($0.rounded()))°C" }
    }

    var fahrenheitText: String? {
        temperature.map { "\(Int(($0 * 9 / 5 + 32).rounded()))°F" }
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> WeatherEntry {
        WeatherEntry(date: .now, temperature: 18, condition: .partlyCloudy)
    }

    func getSnapshot(in context: Context, completion: @escaping (WeatherEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task {
            let entry = (try? await WeatherService.fetch()) ?? placeholder(in: context)
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeatherEntry>) -> Void) {
        Task {
            let entry: WeatherEntry
            let nextRefresh: Date
            if !Location.isSet {
                // Nothing to show until a location is chosen in the app.
                let entry = WeatherEntry(date: .now, temperature: nil, condition: .unknown,
                                         message: "Open Vaanilai to choose a location")
                completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(15 * 60))))
                return
            }
            do {
                entry = try await WeatherService.fetch()
                nextRefresh = .now.addingTimeInterval(Double(Settings.refreshMinutes) * 60)
            } catch {
                // Network hiccup: show "unknown" and retry sooner
                entry = WeatherEntry(date: .now, temperature: nil, condition: .unknown)
                nextRefresh = .now.addingTimeInterval(5 * 60)
            }
            completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
        }
    }
}

// MARK: - The widget's look

struct VaanilaiWidgetView: View {
    var entry: WeatherEntry
    @Environment(\.widgetFamily) private var family

    // Text sizes: small widget stays compact, bigger widgets get bigger text.
    private var tempSize: CGFloat { family == .systemSmall ? 22 : 26 }
    private var labelFont: Font {
        .system(size: family == .systemSmall ? Settings.labelSizeSmall : Settings.labelSizeLarge, weight: .semibold)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Spacer()
            if let c = entry.celsiusText, let f = entry.fahrenheitText {
                let first = Settings.useFahrenheit ? f : c
                let second = Settings.useFahrenheit ? c : f
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(first)
                    Text("/").opacity(0.7)
                    Text(second)
                }
                .font(.system(size: tempSize, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
            Text(entry.message ?? entry.condition.label)
                .font(entry.message == nil ? labelFont : .system(size: 12, weight: .semibold))
                .lineLimit(entry.message == nil ? 1 : 3)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.5), radius: 3)
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        // The picture, inset from the widget's edge with matching rounded corners.
        .background {
            CroppedImage(name: entry.imageName, cropX: entry.condition.cropX)
                // Vignette: gently darkens toward the edges.
                .overlay {
                    EllipticalGradient(colors: [.clear, .clear, .black.opacity(Settings.vignette)],
                                       center: .center)
                }
                // Edge fade: the picture's border dissolves softly into the frosted frame.
                .mask { EdgeFadeMask(fade: Settings.edgeFade) }
        }
        .clipShape(ContainerRelativeShape())
        .padding(Settings.frameWidth)
        // The frame: frosted glass that blurs and picks up the wallpaper's colours.
        .containerBackground(.ultraThinMaterial, for: .widget)
    }
}

/// Opaque in the middle, fading to transparent over `fade` points at every edge.
/// Built from plain gradients (no blur), which the desktop widget renderer supports.
struct EdgeFadeMask: View {
    let fade: CGFloat

    var body: some View {
        GeometryReader { geo in
            let fx = min(fade / max(geo.size.width, 1), 0.5)
            let fy = min(fade / max(geo.size.height, 1), 0.5)
            LinearGradient(stops: [.init(color: .clear, location: 0),
                                   .init(color: .black, location: fx),
                                   .init(color: .black, location: 1 - fx),
                                   .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
                .mask {
                    LinearGradient(stops: [.init(color: .clear, location: 0),
                                           .init(color: .black, location: fy),
                                           .init(color: .black, location: 1 - fy),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
        }
    }
}

/// Fills the widget with a picture, cropping it at a chosen horizontal position.
struct CroppedImage: View {
    let name: String
    let cropX: CGFloat

    var body: some View {
        GeometryReader { geo in
            let box = geo.size
            // Your uploaded picture if there is one, otherwise the built-in one.
            let custom = SharedStore.customPicture(name)
            let pic = custom?.size ?? NSImage(named: name)?.size ?? box
            let aspect = pic.height > 0 ? pic.width / pic.height : 1
            // Scale so the picture covers the whole widget.
            let width = max(box.width, box.height * aspect)
            let height = width / aspect
            (custom.map { Image(nsImage: $0) } ?? Image(name))
                .resizable()
                // Keep the picture in colour when macOS fades desktop widgets
                // (e.g. while another window is in front) instead of a white block.
                .widgetAccentedRenderingMode(.fullColor)
                .frame(width: width, height: height)
                .offset(x: -(width - box.width) * cropX,
                        y: -(height - box.height) * 0.5)
        }
        .clipped()
    }
}

// MARK: - Widget definition

struct VaanilaiWidget: Widget {
    let kind = "VaanilaiWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            VaanilaiWidgetView(entry: entry)
        }
        .configurationDisplayName("Vaanilai")
        .description("Current weather with your own images.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()  // we set our own frame width instead of the system margins
    }
}

// MARK: - Xcode canvas preview

#Preview(as: .systemSmall) {
    VaanilaiWidget()
} timeline: {
    WeatherEntry(date: .now, temperature: 21, condition: .clear)
    WeatherEntry(date: .now, temperature: 12, condition: .rain)
    WeatherEntry(date: .now, temperature: -2, condition: .snow)
}
