import Foundation
import CoreLocation
import Observation

struct TimelineWeatherDay: Identifiable, Equatable {
    let date: Date
    let symbol: String
    let description: String
    let high: Int
    let low: Int
    let precipitationChance: Int

    var id: Date { Calendar.current.startOfDay(for: date) }
}

@MainActor
@Observable
final class TimelineWeatherService: NSObject, CLLocationManagerDelegate {
    private(set) var forecast: [Date: TimelineWeatherDay] = [:]
    private(set) var isLoading = false
    private(set) var statusMessage: String?
    private let locationManager = CLLocationManager()
    private var hasRequestedLocation = false

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func refreshIfNeeded() {
        guard forecast.isEmpty, !isLoading, !hasRequestedLocation else { return }
        hasRequestedLocation = true
        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.requestLocation()
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            statusMessage = "Tillåt platsåtkomst för att visa lokalt väder."
        @unknown default:
            statusMessage = "Väderplatsen kunde inte hämtas."
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.requestLocation()
        case .denied, .restricted:
            statusMessage = "Tillåt platsåtkomst för att visa lokalt väder."
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else {
            statusMessage = "Kunde inte hitta din position."
            return
        }
        Task { await loadForecast(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude) }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        statusMessage = "Vädret kunde inte hämtas just nu."
    }

    var canRetry: Bool {
        guard statusMessage != nil, forecast.isEmpty else { return false }
        return locationManager.authorizationStatus == .authorizedAlways || locationManager.authorizationStatus == .authorizedWhenInUse
    }

    func retry() {
        guard canRetry, !isLoading else { return }
        hasRequestedLocation = false
        statusMessage = nil
        refreshIfNeeded()
    }

    func day(for date: Date) -> TimelineWeatherDay? {
        forecast[Calendar.current.startOfDay(for: date)]
    }

    private func loadForecast(latitude: Double, longitude: Double) async {
        isLoading = true
        defer { isLoading = false }
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"),
            URLQueryItem(name: "forecast_days", value: "16"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components?.url else {
            statusMessage = "Väderförfrågan kunde inte skapas."
            return
        }
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                statusMessage = "Väderprognosen är tillfälligt otillgänglig."
                return
            }
            let decoded = try JSONDecoder().decode(OpenMeteoDailyResponse.self, from: data)
            var values: [Date: TimelineWeatherDay] = [:]
            let formatter = DateFormatter()
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(identifier: decoded.timezone) ?? .current
            formatter.dateFormat = "yyyy-MM-dd"
            for index in decoded.daily.time.indices {
                guard let date = formatter.date(from: decoded.daily.time[index]),
                      decoded.daily.weatherCode.indices.contains(index),
                      decoded.daily.temperatureMax.indices.contains(index),
                      decoded.daily.temperatureMin.indices.contains(index) else { continue }
                let day = Calendar.current.startOfDay(for: date)
                let code = decoded.daily.weatherCode[index]
                values[day] = TimelineWeatherDay(
                    date: date,
                    symbol: Self.symbol(for: code),
                    description: Self.description(for: code),
                    high: Int(decoded.daily.temperatureMax[index].rounded()),
                    low: Int(decoded.daily.temperatureMin[index].rounded()),
                    precipitationChance: decoded.daily.precipitationProbability.indices.contains(index)
                        ? decoded.daily.precipitationProbability[index] : 0
                )
            }
            forecast = values
            statusMessage = values.isEmpty ? "Ingen väderprognos tillgänglig." : nil
        } catch {
            statusMessage = "Väderprognosen kunde inte hämtas."
        }
    }

    private static func symbol(for code: Int) -> String {
        switch code {
        case 0: "sun.max.fill"
        case 1, 2: "cloud.sun.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51, 53, 55, 56, 57: "cloud.drizzle.fill"
        case 61, 63, 65, 66, 67, 80, 81, 82: "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: "cloud.snow.fill"
        case 95, 96, 99: "cloud.bolt.rain.fill"
        default: "cloud.fill"
        }
    }

    private static func description(for code: Int) -> String {
        switch code {
        case 0: "Klart"
        case 1, 2: "Mestadels klart"
        case 3: "Mulet"
        case 45, 48: "Dimma"
        case 51, 53, 55, 56, 57: "Duggregn"
        case 61, 63, 65, 66, 67, 80, 81, 82: "Regn"
        case 71, 73, 75, 77, 85, 86: "Snö"
        case 95, 96, 99: "Åska"
        default: "Växlande väder"
        }
    }
}

private struct OpenMeteoDailyResponse: Decodable {
    let timezone: String
    let daily: Daily

    struct Daily: Decodable {
        let time: [String]
        let weatherCode: [Int]
        let temperatureMax: [Double]
        let temperatureMin: [Double]
        let precipitationProbability: [Int]

        enum CodingKeys: String, CodingKey {
            case time
            case weatherCode = "weather_code"
            case temperatureMax = "temperature_2m_max"
            case temperatureMin = "temperature_2m_min"
            case precipitationProbability = "precipitation_probability_max"
        }
    }
}
