import SwiftUI

@main
struct WeatherApp: App {
    @StateObject private var model = Forecast()

    var body: some Scene {
        WindowGroup {
            WeatherView()
                .environmentObject(model)
        }
    }
}
