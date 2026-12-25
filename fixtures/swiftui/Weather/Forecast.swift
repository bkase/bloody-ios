import Combine
import Foundation

struct Day: Codable, Identifiable {
    let name: String
    let low: Double
    let high: Double
    let sky: Sky
    let rain: Int?
    var id: String { name }

    enum CodingKeys: String, CodingKey {
        case name, low, high, sky
        case rain = "chance_of_rain"
    }
}

enum Sky: String, Codable {
    case sun, cloud, rain, snow

    var symbol: String {
        switch self {
        case .sun: "sun.max.fill"
        case .cloud: "cloud.fill"
        case .rain: "cloud.rain.fill"
        case .snow: "snowflake"
        }
    }
}

struct Report: Codable {
    let city: String
    let days: [Day]
}

enum WeatherError: LocalizedError {
    case unknownCity(String)

    var errorDescription: String? {
        switch self {
        case .unknownCity(let name): "There is no city called \(name)."
        }
    }
}

/// Stands in for a server: answers after a while.
actor Station {
    private var asked: [String: Int] = [:]

    func report(for city: String) async throws -> Report {
        asked[city, default: 0] += 1
        try await Task.sleep(for: .milliseconds(300))
        guard let json = Self.answers[city] else { throw WeatherError.unknownCity(city) }
        return try JSONDecoder().decode(Report.self, from: Data(json.utf8))
    }

    func requests(for city: String) -> Int { asked[city] ?? 0 }

    private static let answers = [
        "Oslo": """
        {"city": "Oslo", "days": [
          {"name": "Monday", "low": -4.5, "high": 1.25, "sky": "snow", "chance_of_rain": 80},
          {"name": "Tuesday", "low": -2, "high": 3, "sky": "cloud"},
          {"name": "Wednesday", "low": 0, "high": 5.5, "sky": "sun", "chance_of_rain": null}
        ]}
        """,
        "Lagos": """
        {"city": "Lagos", "days": [
          {"name": "Monday", "low": 24, "high": 32.5, "sky": "rain", "chance_of_rain": 60},
          {"name": "Tuesday", "low": 23, "high": 33, "sky": "sun", "chance_of_rain": 5}
        ]}
        """,
    ]
}

@MainActor
final class Forecast: ObservableObject {
    enum State {
        case idle, loading
        case loaded(Report)
        case failed(String)
    }

    @Published private(set) var state = State.idle
    @Published var fahrenheit = false
    @Published private(set) var ticks = 0
    @Published private(set) var summary = "Nothing yet"

    private let station = Station()
    private var timer: AnyCancellable?
    private var watching = Set<AnyCancellable>()

    init() {
        $fahrenheit
            .removeDuplicates()
            .dropFirst()
            .sink { print("fahrenheit", $0) }
            .store(in: &watching)
    }

    func load(_ city: String) async {
        state = .loading
        do {
            let report = try await station.report(for: city)
            state = .loaded(report)
            print("loaded", report.city, report.days.count, "asked", await station.requests(for: city))
        } catch {
            state = .failed(error.localizedDescription)
            print("failed", error)
        }
    }

    func compare() async {
        async let oslo = station.report(for: "Oslo")
        async let lagos = station.report(for: "Lagos")
        do {
            let both = try await [oslo, lagos]
            let warmest = both.max { ($0.days.map(\.high).max() ?? 0) < ($1.days.map(\.high).max() ?? 0) }
            summary = "Warmest: \(warmest?.city ?? "none")"
        } catch {
            summary = "No idea"
        }
        let total = await withTaskGroup(of: Int.self) { group in
            for n in 1...4 {
                group.addTask {
                    try? await Task.sleep(for: .milliseconds(10 * (5 - n)))
                    return n * n
                }
            }
            var sum = 0
            for await n in group { sum += n }
            return sum
        }
        print("group", total)
    }

    func startClock() {
        timer = Timer.publish(every: 0.5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.ticks += 1 }
    }

    func stopClock() { timer = nil }

    func text(_ celsius: Double) -> String {
        let value = fahrenheit ? celsius * 9 / 5 + 32 : celsius
        return value.formatted(.number.precision(.fractionLength(0))) + "°"
    }
}
