import SwiftUI

struct WeatherView: View {
    @EnvironmentObject private var model: Forecast
    @State private var city = "Oslo"

    var body: some View {
        VStack(spacing: 0) {
            Picker("City", selection: $city) {
                ForEach(["Oslo", "Lagos", "Atlantis"], id: \.self, content: Text.init)
            }
            .pickerStyle(.segmented)
            .padding()

            Group {
                switch model.state {
                case .idle:
                    Color.clear
                case .loading:
                    ProgressView("Loading \(city)…")
                case .loaded(let report):
                    ReportView(report: report)
                case .failed(let why):
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(.orange)
                        Text(why)
                        Button("Try Again") { Task { await model.load(city) } }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Footer()
        }
        .task(id: city) { await model.load(city) }
        .onChange(of: city) { old, new in print("city", old, "to", new) }
    }
}

struct ReportView: View {
    @EnvironmentObject private var model: Forecast
    let report: Report

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Text(report.city).font(.largeTitle.bold())
                ForEach(report.days) { day in
                    HStack {
                        Image(systemName: day.sky.symbol)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(day.sky == .sun ? .yellow : .gray)
                            .frame(width: 32)
                        Text(day.name)
                        Spacer()
                        if let rain = day.rain {
                            Text("\(rain)%").foregroundStyle(.blue).font(.subheadline)
                        }
                        Text(model.text(day.low)).foregroundStyle(.secondary)
                        Text(model.text(day.high)).fontWeight(.medium)
                    }
                    .monospacedDigit()
                    Divider()
                }
            }
            .padding(.horizontal)
        }
    }
}

struct Footer: View {
    @EnvironmentObject private var model: Forecast
    @Environment(\.colorScheme) private var scheme
    @State private var running = false

    var body: some View {
        VStack(spacing: 10) {
            Toggle("Fahrenheit", isOn: $model.fahrenheit)
            HStack {
                Text("\(model.ticks) ticks")
                Spacer()
                Button(running ? "Stop" : "Start") {
                    running.toggle()
                    running ? model.startClock() : model.stopClock()
                }
                .buttonStyle(.bordered)
            }
            HStack {
                Text(model.summary)
                Spacer()
                Button("Compare") { Task { await model.compare() } }
            }
        }
        .padding()
        .background(scheme == .dark ? Color.black : Color(white: 0.95))
    }
}
