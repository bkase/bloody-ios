import SwiftUI

@main
struct SettingsApp: App {
    @AppStorage("dark") private var dark = false

    var body: some Scene {
        WindowGroup {
            SettingsView()
                .preferredColorScheme(dark ? .dark : .light)
        }
    }
}

struct Country: Identifiable, Hashable {
    let id: String
    let name: String
}

struct SettingsView: View {
    @AppStorage("dark") private var dark = false
    @AppStorage("name") private var name = "Ada"
    @State private var volume = 0.4
    @State private var secret = ""
    @State private var country = "NO"
    @State private var expanded = false
    @State private var asking = false
    @State private var log: [String] = []
    @State private var bio = "I like\nshort lines."
    @FocusState private var field: Field?

    enum Field: Hashable { case name, secret }

    static let countries = [Country(id: "NO", name: "Norway"), Country(id: "NG", name: "Nigeria"), Country(id: "NZ", name: "New Zealand"), Country(id: "PE", name: "Peru")]

    var body: some View {
        NavigationView {
            Form {
                Section("You") {
                    HStack {
                        Label("Name", systemImage: "person.fill")
                        TextField("Your name", text: $name)
                            .multilineTextAlignment(.trailing)
                            .focused($field, equals: .name)
                            .submitLabel(.done)
                            .onSubmit { log.append("name \(name)") }
                    }
                    SecureField("Password", text: $secret)
                        .focused($field, equals: .secret)
                    LabeledContent("Characters", value: secret.count, format: .number)
                }
                Section {
                    Toggle(isOn: $dark.animation()) { Label("Dark Mode", systemImage: "moon.fill") }
                    VStack(alignment: .leading) {
                        Text("Volume \(volume, format: .percent.precision(.fractionLength(0)))")
                        Slider(value: $volume, in: 0...1, step: 0.1) { Text("Volume") } minimumValueLabel: { Image(systemName: "speaker") } maximumValueLabel: { Image(systemName: "speaker.wave.3") }
                    }
                    ProgressView(value: volume)
                    NavigationLink {
                        CountryList(picked: $country)
                    } label: {
                        LabeledContent("Country", value: Self.countries.first { $0.id == country }?.name ?? "None")
                    }
                } header: {
                    Text("Phone")
                } footer: {
                    Text("Changes are saved **right away**.")
                }
                Section {
                    DisclosureGroup("More", isExpanded: $expanded) {
                        TextEditor(text: $bio).frame(height: 70)
                        Link("Website", destination: URL(string: "https://example.com")!)
                    }
                    Menu("Actions") {
                        Button("Louder", systemImage: "speaker.plus") { volume = min(volume + 0.1, 1) }
                        Button("Quieter") { volume = max(volume - 0.1, 0) }
                    }
                    Button("Reset…", role: .destructive) { asking = true }
                }
                if !log.isEmpty {
                    Section("Log") { ForEach(log, id: \.self) { Text($0).font(.footnote.monospaced()) } }
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog("Reset everything?", isPresented: $asking, titleVisibility: .visible) {
                Button("Reset", role: .destructive) {
                    name = "Ada"
                    volume = 0.4
                    log.append("reset")
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

struct CountryList: View {
    @Binding var picked: String
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    private var found: [Country] {
        query.isEmpty ? SettingsView.countries : SettingsView.countries.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        List(found) { country in
            Button {
                picked = country.id
                dismiss()
            } label: {
                HStack {
                    Text(country.name).foregroundStyle(.primary)
                    Spacer()
                    if country.id == picked { Image(systemName: "checkmark").foregroundStyle(.tint) }
                }
            }
            .swipeActions { Button("Pin") { print("pin", country.id) }.tint(.orange) }
        }
        .searchable(text: $query, prompt: "Find a country")
        .navigationTitle("Country")
        .listStyle(.plain)
        .overlay {
            if found.isEmpty { ContentUnavailableView.search(text: query) }
        }
    }
}
