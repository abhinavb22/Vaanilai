import Foundation
import SwiftUI

// Fetches everything the Data tab shows. All sources are free and need no key:
//  • US National Weather Service (api.weather.gov): station reading, written forecast, alerts
//  • Open-Meteo (api.open-meteo.com): numbers for now, hourly and daily
//  • Open-Meteo air quality (air-quality-api.open-meteo.com)

// MARK: - Open-Meteo forecast

struct OMForecast: Decodable {
    let timezone: String
    let current: Current
    let hourly: Hourly
    let daily: Daily

    struct Current: Decodable {
        let time: String
        let temperature_2m: Double?
        let apparent_temperature: Double?
        let relative_humidity_2m: Double?
        let dew_point_2m: Double?
        let precipitation: Double?
        let snowfall: Double?
        let weather_code: Int?
        let cloud_cover: Double?
        let pressure_msl: Double?
        let wind_speed_10m: Double?
        let wind_direction_10m: Double?
        let wind_gusts_10m: Double?
        let visibility: Double?
        let uv_index: Double?
        let is_day: Int?
    }

    struct Hourly: Decodable {
        let time: [String]
        let temperature_2m: [Double?]
        let apparent_temperature: [Double?]
        let relative_humidity_2m: [Double?]
        let precipitation_probability: [Double?]
        let precipitation: [Double?]
        let weather_code: [Int?]
        let cloud_cover: [Double?]
        let wind_speed_10m: [Double?]
        let wind_direction_10m: [Double?]
        let wind_gusts_10m: [Double?]
        let uv_index: [Double?]
        let is_day: [Int?]
    }

    struct Daily: Decodable {
        let time: [String]
        let weather_code: [Int?]
        let temperature_2m_max: [Double?]
        let temperature_2m_min: [Double?]
        let apparent_temperature_max: [Double?]
        let apparent_temperature_min: [Double?]
        let sunrise: [String?]
        let sunset: [String?]
        let daylight_duration: [Double?]
        let uv_index_max: [Double?]
        let precipitation_sum: [Double?]
        let precipitation_probability_max: [Double?]
        let wind_speed_10m_max: [Double?]
        let wind_gusts_10m_max: [Double?]
        let wind_direction_10m_dominant: [Double?]
        let wind_speed_10m_mean: [Double?]?
        let relative_humidity_2m_mean: [Double?]?
        let relative_humidity_2m_max: [Double?]?
        let relative_humidity_2m_min: [Double?]?
        let cloud_cover_mean: [Double?]?
        let cloud_cover_max: [Double?]?
        let cloud_cover_min: [Double?]?
    }
}

struct HourRow: Identifiable {
    let id: Date
    var date: Date { id }
    let tempC, feelsC, humidity, rainChance, rainMM, cloud, windKmh, windDir, gustKmh, uv: Double?
    let code: Int?
    let isDay: Bool
}

struct DayRow: Identifiable {
    let id: String          // "2026-11-27"
    let date: Date
    let code: Int?
    let highC, lowC, feelsHighC, feelsLowC, rainMM, rainChance, windKmh, gustKmh, windDir, uvMax, daylightSeconds: Double?
    let windMeanKmh, humidityMean, humidityMax, humidityMin, cloudMean, cloudMax, cloudMin: Double?
    let sunrise, sunset: Date?
    var serviceDay: NWSPeriod?      // the weather service's written forecast for daytime
    var serviceNight: NWSPeriod?    // ... and for the night after
}

// MARK: - Weather service

struct StationNow {
    let time: Date?
    let description: String
    let tempC, dewC, humidity, windKmh, windDir, gustKmh, pressureHPa, visibilityKm, feelsC: Double?
    let clouds: String
}

struct NWSPeriod: Decodable, Identifiable {
    let number: Int
    let name: String
    let startTime: String
    let isDaytime: Bool
    let temperature: Double?
    let temperatureUnit: String?
    let shortForecast: String
    let detailedForecast: String
    var id: Int { number }
    var start: Date? { ISO8601DateFormatter().date(from: startTime) }
}

struct NWSAlert: Identifiable {
    let id: String
    let event: String
    let headline: String
    let severity: String
    let description: String
    let instruction: String?
}

// MARK: - Air quality

struct AirNow: Decodable {
    let us_aqi: Double?
    let pm2_5: Double?
    let pm10: Double?
    let ozone: Double?
    let nitrogen_dioxide: Double?
    let carbon_monoxide: Double?
    let sulphur_dioxide: Double?
}

// MARK: - Loading

@MainActor @Observable
final class WeatherDataModel {
    var station: StationNow?
    var forecast: OMForecast?
    var hours: [HourRow] = []
    /// For the charts: today from 12 AM to 12 AM tomorrow (25 points).
    var chartHours: [HourRow] = []
    var chartStart: Date?
    var days: [DayRow] = []
    var alerts: [NWSAlert] = []
    var air: AirNow?
    var problems: [String] = []
    var loading = false
    var updated: Date?

    var today: DayRow? { days.first }
    /// The place the data is for (chosen in the Customize tab); nil until one is chosen.
    var placeName: String?

    func load() async {
        problems = []
        guard Location.isSet else {
            placeName = nil; forecast = nil; hours = []; chartHours = []; days = []; alerts = []; air = nil
            return
        }
        loading = true
        defer { loading = false }
        placeName = Location.name
        let us = Location.isUS   // the US weather service (written forecasts, alerts) only covers the US

        async let forecastTask = Self.attempt("Open-Meteo forecast") { try await Self.fetchForecast() }
        async let periodsTask = Self.attempt("Weather service forecast") {
            us ? try await Self.fetchServiceForecast() : []
        }
        async let alertsTask = Self.attempt("Weather alerts") { us ? try await Self.fetchAlerts() : [] }
        async let airTask = Self.attempt("Air quality") { try await Self.fetchAir() }

        let (f, p, a, q) = await (forecastTask, periodsTask, alertsTask, airTask)
        for result in [f.1, p.1, a.1, q.1] { if let r = result { problems.append(r) } }

        forecast = f.0
        Fmt.locationZone = f.0.flatMap { TimeZone(identifier: $0.timezone) }
        alerts = a.0 ?? []
        air = q.0
        if let f = f.0 {
            hours = Self.nextHours(f, count: 24)
            let midnight = Self.localDate(f.daily.time.first, zone: f.timezone)
            chartStart = midnight
            chartHours = Self.nextHours(f, count: 25, from: midnight ?? .now)
            days = Self.days(f, periods: p.0 ?? [])
        }
        updated = .now
    }

    /// Runs one fetch; returns its value, or a short problem description.
    private static func attempt<T>(_ name: String, _ work: () async throws -> T) async -> (T?, String?) {
        do { return (try await work(), nil) }
        catch { return (nil, "\(name) unavailable (\(error.localizedDescription))") }
    }

    // MARK: Requests

    private static func get(_ url: URL, weatherService: Bool = false) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        if weatherService {
            request.setValue(vaanilaiUserAgent, forHTTPHeaderField: "User-Agent")   // weather.gov requires one
            request.setValue("application/geo+json", forHTTPHeaderField: "Accept")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    private static func json(_ data: Data) throws -> [String: Any] {
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw URLError(.cannotParseResponse)
        }
        return obj
    }

    /// weather.gov only accepts up to 4 decimal places.
    private static var pointString: String {
        String(format: "%.4f,%.4f", Location.latitude, Location.longitude)
    }

    // MARK: Choosing a location

    /// A place found by name (Open-Meteo's free geocoding search).
    struct Place: Decodable, Identifiable, Hashable {
        let id: Int
        let name: String
        let latitude: Double
        let longitude: Double
        let country: String?
        let country_code: String?
        let admin1: String?
        let timezone: String?

        /// "Chennai, Tamil Nadu, India"
        var label: String {
            var parts = [name]
            for p in [admin1, country] { if let p, !p.isEmpty, !parts.contains(p) { parts.append(p) } }
            return parts.joined(separator: ", ")
        }
    }

    static func searchPlaces(_ text: String) async throws -> [Place] {
        var c = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        c.queryItems = [.init(name: "name", value: text), .init(name: "count", value: "10"),
                        .init(name: "language", value: "en"), .init(name: "format", value: "json")]
        struct Response: Decodable { let results: [Place]? }
        return try JSONDecoder().decode(Response.self, from: try await get(c.url!)).results ?? []
    }

    /// The nearest US weather station to a place, or nil outside the US.
    static func nearestStation(latitude: Double, longitude: Double) async -> String? {
        let point = String(format: "%.4f,%.4f", latitude, longitude)
        guard let p = try? json(try await get(URL(string: "https://api.weather.gov/points/\(point)")!, weatherService: true)),
              let list = ((p["properties"] as? [String: Any])?["observationStations"] as? String).flatMap(URL.init(string:)),
              let stations = try? json(try await get(list, weatherService: true)),
              let first = (stations["features"] as? [[String: Any]])?.first,
              let id = (first["properties"] as? [String: Any])?["stationIdentifier"] as? String
        else { return nil }
        return id
    }

    static func fetchStation() async throws -> StationNow {
        let id = Location.stationID
        let p = try json(try await get(URL(string: "https://api.weather.gov/stations/\(id)/observations/latest")!,
                                       weatherService: true))["properties"] as? [String: Any] ?? [:]
        func value(_ key: String) -> Double? { (p[key] as? [String: Any])?["value"] as? Double }
        let layers = (p["cloudLayers"] as? [[String: Any]] ?? []).compactMap { $0["amount"] as? String }
        let names = ["CLR": "Clear", "SKC": "Clear", "FEW": "Few clouds", "SCT": "Scattered clouds",
                     "BKN": "Broken clouds", "OVC": "Overcast", "VV": "Sky hidden"]
        return StationNow(
            time: (p["timestamp"] as? String).flatMap { ISO8601DateFormatter().date(from: $0) },
            description: p["textDescription"] as? String ?? "",
            tempC: value("temperature"), dewC: value("dewpoint"), humidity: value("relativeHumidity"),
            windKmh: value("windSpeed"), windDir: value("windDirection"), gustKmh: value("windGust"),
            pressureHPa: value("barometricPressure").map { $0 / 100 },
            visibilityKm: value("visibility").map { $0 / 1000 },
            feelsC: value("windChill") ?? value("heatIndex"),
            clouds: layers.compactMap { names[$0] }.joined(separator: ", "))
    }

    static func fetchForecast() async throws -> OMForecast {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            .init(name: "latitude", value: String(Location.latitude)),
            .init(name: "longitude", value: String(Location.longitude)),
            .init(name: "timezone", value: "auto"),
            .init(name: "forecast_days", value: "7"),
            .init(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,dew_point_2m,precipitation,snowfall,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m,visibility,uv_index,is_day"),
            .init(name: "hourly", value: "temperature_2m,apparent_temperature,relative_humidity_2m,precipitation_probability,precipitation,weather_code,cloud_cover,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index,is_day"),
            .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,apparent_temperature_max,apparent_temperature_min,sunrise,sunset,daylight_duration,uv_index_max,precipitation_sum,precipitation_probability_max,wind_speed_10m_max,wind_gusts_10m_max,wind_direction_10m_dominant,wind_speed_10m_mean,relative_humidity_2m_mean,relative_humidity_2m_max,relative_humidity_2m_min,cloud_cover_mean,cloud_cover_max,cloud_cover_min"),
        ]
        return try JSONDecoder().decode(OMForecast.self, from: try await get(c.url!))
    }

    static func fetchServiceForecast() async throws -> [NWSPeriod] {
        let point = try json(try await get(URL(string: "https://api.weather.gov/points/\(pointString)")!,
                                           weatherService: true))
        guard let link = ((point["properties"] as? [String: Any])?["forecast"] as? String).flatMap(URL.init(string:)) else {
            throw URLError(.cannotParseResponse)
        }
        struct Response: Decodable { struct P: Decodable { let periods: [NWSPeriod] }; let properties: P }
        return try JSONDecoder().decode(Response.self, from: try await get(link, weatherService: true)).properties.periods
    }

    static func fetchAlerts() async throws -> [NWSAlert] {
        let obj = try json(try await get(URL(string: "https://api.weather.gov/alerts/active?point=\(pointString)")!,
                                         weatherService: true))
        return (obj["features"] as? [[String: Any]] ?? []).compactMap { f in
            guard let p = f["properties"] as? [String: Any] else { return nil }
            return NWSAlert(id: p["id"] as? String ?? UUID().uuidString,
                            event: p["event"] as? String ?? "Alert",
                            headline: p["headline"] as? String ?? "",
                            severity: p["severity"] as? String ?? "",
                            description: p["description"] as? String ?? "",
                            instruction: p["instruction"] as? String)
        }
    }

    static func fetchAir() async throws -> AirNow {
        var c = URLComponents(string: "https://air-quality-api.open-meteo.com/v1/air-quality")!
        c.queryItems = [
            .init(name: "latitude", value: String(Location.latitude)),
            .init(name: "longitude", value: String(Location.longitude)),
            .init(name: "timezone", value: "auto"),
            .init(name: "current", value: "us_aqi,pm2_5,pm10,ozone,nitrogen_dioxide,carbon_monoxide,sulphur_dioxide"),
        ]
        struct Response: Decodable { let current: AirNow }
        return try JSONDecoder().decode(Response.self, from: try await get(c.url!)).current
    }

    // MARK: Shaping the numbers into rows

    /// Open-Meteo gives local times without a zone ("2026-11-27T13:00"); read them in the location's zone.
    static func localDate(_ text: String?, zone: String) -> Date? {
        guard let text else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: zone)
        f.dateFormat = text.count > 10 ? "yyyy-MM-dd'T'HH:mm" : "yyyy-MM-dd"
        return f.date(from: text)
    }

    static func nextHours(_ f: OMForecast, count: Int, from start: Date = .now) -> [HourRow] {
        let h = f.hourly
        let startOfHour = Calendar.current.dateInterval(of: .hour, for: start)?.start ?? start
        var rows: [HourRow] = []
        for i in h.time.indices {
            guard let date = localDate(h.time[i], zone: f.timezone), date >= startOfHour else { continue }
            rows.append(HourRow(id: date,
                                tempC: h.temperature_2m[i], feelsC: h.apparent_temperature[i],
                                humidity: h.relative_humidity_2m[i], rainChance: h.precipitation_probability[i],
                                rainMM: h.precipitation[i], cloud: h.cloud_cover[i],
                                windKmh: h.wind_speed_10m[i], windDir: h.wind_direction_10m[i],
                                gustKmh: h.wind_gusts_10m[i], uv: h.uv_index[i],
                                code: h.weather_code[i], isDay: h.is_day[i] != 0))
            if rows.count == count { break }
        }
        return rows
    }

    static func days(_ f: OMForecast, periods: [NWSPeriod]) -> [DayRow] {
        let d = f.daily
        let zone = TimeZone(identifier: f.timezone) ?? .current
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return d.time.indices.compactMap { i in
            guard let date = localDate(d.time[i], zone: f.timezone) else { return nil }
            // Match the weather service's day and night periods to this date.
            let same = periods.filter { $0.start.map { cal.isDate($0, inSameDayAs: date) } ?? false }
            return DayRow(id: d.time[i], date: date, code: d.weather_code[i],
                          highC: d.temperature_2m_max[i], lowC: d.temperature_2m_min[i],
                          feelsHighC: d.apparent_temperature_max[i], feelsLowC: d.apparent_temperature_min[i],
                          rainMM: d.precipitation_sum[i], rainChance: d.precipitation_probability_max[i],
                          windKmh: d.wind_speed_10m_max[i], gustKmh: d.wind_gusts_10m_max[i],
                          windDir: d.wind_direction_10m_dominant[i], uvMax: d.uv_index_max[i],
                          daylightSeconds: d.daylight_duration[i],
                          windMeanKmh: d.wind_speed_10m_mean?[i] ?? nil,
                          humidityMean: d.relative_humidity_2m_mean?[i] ?? nil,
                          humidityMax: d.relative_humidity_2m_max?[i] ?? nil,
                          humidityMin: d.relative_humidity_2m_min?[i] ?? nil,
                          cloudMean: d.cloud_cover_mean?[i] ?? nil,
                          cloudMax: d.cloud_cover_max?[i] ?? nil,
                          cloudMin: d.cloud_cover_min?[i] ?? nil,
                          sunrise: localDate(d.sunrise[i], zone: f.timezone),
                          sunset: localDate(d.sunset[i], zone: f.timezone),
                          serviceDay: same.first { $0.isDaytime },
                          serviceNight: same.first { !$0.isDaytime })
        }
    }
}

// MARK: - Formatting helpers

enum Fmt {
    static func temp(_ c: Double?) -> String {
        guard let c else { return "—" }
        return "\(Int(c.rounded()))°C / \(Int((c * 9 / 5 + 32).rounded()))°F"
    }

    /// Compact "16° / 61°" for tables whose header says °C / °F.
    static func tempShort(_ c: Double?) -> String {
        guard let c else { return "—" }
        return "\(Int(c.rounded()))° / \(Int((c * 9 / 5 + 32).rounded()))°"
    }

    static func num(_ v: Double?, _ unit: String = "", digits: Int = 0) -> String {
        guard let v else { return "—" }
        return String(format: "%.\(digits)f", v) + unit
    }

    static func compass(_ degrees: Double?) -> String {
        guard let degrees else { return "" }
        let names = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
        return names[Int(((degrees.truncatingRemainder(dividingBy: 360) + 360) / 45).rounded()) % 8]
    }

    static func wind(_ kmh: Double?, _ dir: Double?) -> String {
        guard let kmh else { return "—" }
        return "\(Int(kmh.rounded())) km/h \(compass(dir))".trimmingCharacters(in: .whitespaces)
    }

    /// The chosen location's time zone (set when data loads), so times on the Data tab are
    /// the place's local time even when it's in a different zone from this Mac.
    static var locationZone: TimeZone?

    private static func formatter(_ format: String, zone: String? = nil) -> DateFormatter {
        let f = DateFormatter()
        f.dateFormat = format
        if let tz = zone.flatMap(TimeZone.init(identifier:)) ?? locationZone { f.timeZone = tz }
        return f
    }

    static func time(_ date: Date?, zone: String? = nil) -> String {
        guard let date else { return "—" }
        return formatter("h:mm a", zone: zone).string(from: date)
    }

    static func hour(_ date: Date) -> String {
        formatter("h a").string(from: date)
    }

    static func weekday(_ date: Date, isFirst: Bool) -> String {
        if isFirst { return "Today" }
        return formatter("EEE d MMM").string(from: date)
    }

    static func duration(_ seconds: Double?) -> String {
        guard let seconds else { return "—" }
        let m = Int(seconds / 60)
        return "\(m / 60)h \(m % 60)m"
    }
}

/// English description and SF Symbol for Open-Meteo's WMO weather codes.
enum WeatherCode {
    static func text(_ code: Int?) -> String {
        switch code {
        case 0: return "Clear"
        case 1: return "Mainly clear"
        case 2: return "Partly cloudy"
        case 3: return "Overcast"
        case 45, 48: return "Fog"
        case 51, 53, 55: return "Drizzle"
        case 56, 57: return "Freezing drizzle"
        case 61, 63: return "Rain"
        case 65: return "Heavy rain"
        case 66, 67: return "Freezing rain"
        case 71, 73, 75, 77: return "Snow"
        case 80, 81: return "Showers"
        case 82: return "Heavy showers"
        case 85, 86: return "Snow showers"
        case 95: return "Thunderstorm"
        case 96, 99: return "Thunderstorm, hail"
        default: return "—"
        }
    }

    static func symbol(_ code: Int?, isDay: Bool = true) -> String {
        guard let code else { return "questionmark.circle" }
        switch code {
        case 0: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 65, 82: return "cloud.heavyrain.fill"
        case 61...67, 80, 81: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "questionmark.circle"
        }
    }
}

/// US AQI categories (EPA).
enum AQI {
    static func category(_ v: Double?) -> (String, Color) {
        guard let v else { return ("—", .secondary) }
        switch v {
        case ..<51:  return ("Good", .green)
        case ..<101: return ("Moderate", .yellow)
        case ..<151: return ("Unhealthy for sensitive groups", .orange)
        case ..<201: return ("Unhealthy", .red)
        case ..<301: return ("Very unhealthy", .purple)
        default:     return ("Hazardous", Color(red: 0.5, green: 0, blue: 0.15))
        }
    }
}
