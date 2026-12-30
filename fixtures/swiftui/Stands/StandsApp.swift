import SwiftUI

// Views that something else stands for, for whoever listens instead of looking
// (`accessibilityRepresentation`), and a scroll view that starts further down than its insets are high.

@main
struct StandsApp: App {
    @State private var scrolls = false

    var body: some Scene {
        WindowGroup {
            if scrolls { ScrollsView() } else { StandsView { scrolls = true } }
        }
    }
}

struct StandsView: View {
    let scroll: () -> Void
    @State private var clip = true
    @State private var sound = false
    @State private var level = 0.25

    var body: some View {
        VStack(spacing: 24) {
            Toggle(isOn: $clip) { EmptyView() }
                .toggleStyle(PaperSwitch())
                .fixedSize()
                .accessibilityLabel("Include the clip")
                .accessibilityIdentifier("stands.clip")
            Toggle("Sound", isOn: $sound)
                .toggleStyle(PaperSwitch())
                .accessibilityIdentifier("stands.sound")
            Toggle("Locked", isOn: .constant(true))
                .toggleStyle(PaperSwitch())
                .disabled(true)
                .accessibilityIdentifier("stands.locked")
            Text("drawn")
                .frame(width: 200, height: 40)
                .background(.yellow)
                .accessibilityRepresentation {
                    Slider(value: $level, in: 0...1)
                }
                .accessibilityLabel("Level")
                .accessibilityValue("a quarter")
                .accessibilityIdentifier("stands.level")
            Rectangle()
                .fill(.orange)
                .frame(width: 200, height: 80)
                .accessibilityRepresentation {
                    HStack {
                        Button("Earlier") { level -= 0.25 }.accessibilityIdentifier("stands.earlier")
                        Button("Later") { level += 0.25 }.accessibilityIdentifier("stands.later")
                    }
                }
            Text("clip \(clip ? "on" : "off"), sound \(sound ? "on" : "off"), level \(level, format: .number)")
                .accessibilityIdentifier("stands.state")
            Button("Scroll", action: scroll).accessibilityIdentifier("stands.scroll")
        }
        .padding()
    }
}

/// Looks like a switch and is a button. For whoever listens it is a switch.
struct PaperSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack {
                configuration.label
                Spacer(minLength: 12)
                Capsule()
                    .fill(configuration.isOn ? Color.blue : .gray)
                    .frame(width: 52, height: 32)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// The first row is out of sight until somebody pulls it down. When what covers the top gets higher or
/// lower while it is hidden, the list hides it again.
struct ScrollsView: View {
    static let first = 84.0
    @State private var position = ScrollPosition(y: first)
    @State private var insets = 0
    @State private var y = 0.0

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                Text("Search").frame(height: Self.first)
                ForEach(0..<40) { n in
                    Text("Row \(n)")
                        .frame(maxWidth: .infinity, minHeight: 60)
                        .accessibilityIdentifier("scrolls.row.\(n)")
                }
            }
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: Top.self) {
            Top(y: $0.contentOffset.y + $0.contentInsets.top, inset: $0.contentInsets.top)
        } action: { old, new in
            print("inset \(old.inset) -> \(new.inset), y \(old.y) -> \(new.y)")
            let hides = y <= Self.first + 1
            y = new.y
            guard old.inset != new.inset else { return }
            insets += 1
            guard hides else { return }
            Task { @MainActor in position.scrollTo(y: Self.first) }
        }
        .overlay(alignment: .bottom) {
            HStack {
                Text("\(insets) insets").accessibilityIdentifier("scrolls.insets")
                Button("Back") { position.scrollTo(y: Self.first) }.accessibilityIdentifier("scrolls.back")
            }
            .padding()
            .background(.white)
        }
    }

    struct Top: Equatable {
        var y: Double
        var inset: Double
    }
}
