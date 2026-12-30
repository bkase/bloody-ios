import SwiftUI

// Views that something else stands for, for whoever listens instead of looking
// (`accessibilityRepresentation`), a scroll view that starts further down than its insets are high, and
// views whose names come from modifiers around them while what is in them changes.

@main
struct StandsApp: App {
    @State private var page = Page.stands
    enum Page { case stands, scrolls, names }

    var body: some Scene {
        WindowGroup {
            switch page {
            case .stands: StandsView { page = $0 }
            case .scrolls: ScrollsView()
            case .names: NamesView()
            }
        }
    }
}

struct StandsView: View {
    let go: (StandsApp.Page) -> Void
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
            HStack {
                Button("Scroll") { go(.scrolls) }.accessibilityIdentifier("stands.scroll")
                Button("Names") { go(.names) }.accessibilityIdentifier("stands.names")
            }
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

/// Every view here is called something by a modifier around it. "Next" changes the texts in them, how many
/// there are, or only what the modifier says.
struct NamesView: View {
    @State private var n = 0

    var body: some View {
        VStack(spacing: 10) {
            ZStack { Name("own \(n)").accessibilityIdentifier("names.own") }
            Washed(text: "washed \(n)").accessibilityIdentifier("names.washed")
            ZStack { Dot(); Text("on a dot \(n)") }.accessibilityIdentifier("names.dot")
            Text("before a dot \(n)").background(Dot()).accessibilityIdentifier("names.back")
            Name("unheard \(n)").accessibilityLabel("fixed")
            Name("same").accessibilityLabel("label \(n)")
            Name("inside \(n)").accessibilityIdentifier("names.id.label").accessibilityLabel("outside \(n)")
            Name("inside \(n)").accessibilityLabel("within \(n)").accessibilityIdentifier("names.label.id")
            Name("valued \(n)").accessibilityValue("value \(n)").accessibilityIdentifier("names.value")
            Name("header \(n)").accessibilityAddTraits(n % 2 == 1 ? .isHeader : []).accessibilityIdentifier("names.traits")
            VStack {
                Text("one \(n)")
                if n % 2 == 1 { Text("two") }
            }
            .accessibilityIdentifier("names.many")
            ZStack {
                Dot()
                if n % 2 == 1 { Text("came later") }
            }
            .accessibilityLabel("dot")
            VStack { Text("left \(n)"); Text("right") }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("names.combined")
            Button { n += 1 } label: { Name("Next") }.accessibilityIdentifier("names.next")
        }
    }
}

struct Name: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View { Text(text) }
}

/// A text with something in front of it.
struct Washed: View {
    let text: String
    var body: some View { Text(text).overlay(Color.red.opacity(0.2)) }
}

/// Stays as it is, whatever changes around it.
struct Dot: View {
    var body: some View { Circle().fill(.yellow).frame(width: 30, height: 30) }
}
