import SwiftUI
import UIKit

// Screens in a hosting controller of the app's own, with a recognizer of UIKit's on all of them: a
// swipe from the left edge goes back, also from a screen that itself takes every finger at once. The
// rows of a list have a recognizer of their own inside of that one, which tells a press from a tap.

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: RootView())
        window.makeKeyAndVisible()
        self.window = window
    }
}

enum Screen { case home, detail, pad, rows }

struct RootView: View {
    @State private var screen = Screen.home
    @State private var marks = 0

    var body: some View {
        ZStack {
            switch screen {
            case .home: HomeView(open: { screen = .detail }, list: { screen = .rows })
            case .detail: DetailView(back: { screen = .home }, start: { screen = .pad })
            case .pad: PadView(marks: $marks)
            case .rows: RowsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .gesture(EdgePan(enabled: screen != .home) {
            print("swiped")
            screen = screen == .pad ? .detail : .home
        })
        .overlay(alignment: .leading) {
            Color.clear
                .frame(width: 24)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel("Edge")
                .accessibilityIdentifier("edge")
                .accessibilityHidden(true)
        }
    }
}

/// What is masked is there all the same.
struct HomeView: View {
    let open: () -> Void
    let list: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text("Home").accessibilityIdentifier("home.title")
            Button("Open", action: open).accessibilityIdentifier("home.open")
            Button("Rows", action: list).accessibilityIdentifier("home.rows")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .mask { Rectangle().ignoresSafeArea() }
    }
}

struct DetailView: View {
    let back: () -> Void
    let start: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Text("Detail").accessibilityIdentifier("detail.title")
            Meta().accessibilityIdentifier("detail.meta")
            Button {} label: {
                VStack {
                    Text("Studio")
                    Meta()
                }
            }
            Button("Back", action: back).accessibilityIdentifier("detail.back")
            Button("Start", action: start).accessibilityIdentifier("detail.start")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Without it a finger at the edge would be on nothing.
        .background(.white)
    }
}

/// One element whatever it is made of. What it is made of depends on the size of the text.
struct Meta: View {
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        Group {
            if size.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 0) { parts }
            } else {
                HStack(spacing: 8) { parts }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Today with 4 marks"))
    }

    @ViewBuilder private var parts: some View {
        Text("Today")
        Text("4 marks")
    }
}

/// Every touch marks at once, except one from the edge. Something to look at lies over it.
struct PadView: View {
    @Binding var marks: Int
    @GestureState private var isTouching = false

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.yellow)
                .gesture(
                    DragGesture(minimumDistance: 0).updating($isTouching) { value, touching, _ in
                        guard !touching else { return }
                        touching = true
                        if value.startLocation.x >= 24 { marks += 1 }
                    }
                )
                .accessibilityElement()
                .accessibilityLabel("Mark")
                .accessibilityAddTraits(.isButton)
                .accessibilityRespondsToUserInteraction(true)
                .accessibilityAction { marks += 1 }
                .accessibilityIdentifier("pad.mark")
            Circle()
                .fill(.orange)
                .frame(width: 200, height: 200)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            VStack {
                Text("\(marks) marks").accessibilityIdentifier("pad.count")
                Spacer()
            }
            .allowsHitTesting(false)
        }
    }
}

/// A tap opens a row, and a finger that rests on it holds it, unless the list is dragged. Rows with an
/// odd number leave their recognizer as UIKit makes it, which takes touches from views; rows are none.
/// The button is as wide as the screen: a swipe from the edge begins and ends on it.
struct RowsView: View {
    @State private var opened = 0
    @State private var held = 0

    var body: some View {
        VStack {
            Text("\(opened) opened, \(held) held").accessibilityIdentifier("rows.count")
            Button {
                print("pressed")
            } label: {
                Text("Wide").frame(maxWidth: .infinity, minHeight: 60).contentShape(Rectangle())
            }
            .accessibilityIdentifier("rows.wide")
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(0..<30) { n in
                        HoldRow(number: n) {
                            print("opened \(n)")
                            opened += 1
                        } hold: {
                            print("held \(n)")
                            held += 1
                        }
                    }
                }
            }
        }
        .background(.white)
    }
}

struct HoldRow: View {
    let number: Int
    let open: () -> Void
    let hold: () -> Void
    @State private var pressing = false

    var body: some View {
        Text(pressing ? "Row \(number), pressed" : "Row \(number)")
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(pressing ? .yellow : .white)
            .contentShape(Rectangle())
            .onTapGesture(perform: open)
            .gesture(PressAndHold(cancels: number % 2 == 1, pressing: $pressing, held: hold))
            .accessibilityIdentifier("row.\(number)")
    }
}

/// Begins as the finger comes down and measures the time itself.
struct PressAndHold: UIGestureRecognizerRepresentable {
    let cancels: Bool
    @Binding var pressing: Bool
    let held: () -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var from = CGPoint.zero
        var timer: Task<Void, Never>?

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = 0
        recognizer.cancelsTouchesInView = cancels
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let coordinator = context.coordinator
        let point = recognizer.location(in: nil)
        switch recognizer.state {
        case .began:
            coordinator.from = point
            pressing = true
            coordinator.timer = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(480))
                guard !Task.isCancelled else { return }
                pressing = false
                held()
            }
        case .changed:
            if hypot(point.x - coordinator.from.x, point.y - coordinator.from.y) > 10 { end(coordinator) }
        default:
            end(coordinator)
        }
    }

    private func end(_ coordinator: Coordinator) {
        coordinator.timer?.cancel()
        pressing = false
    }
}

struct EdgePan: UIGestureRecognizerRepresentable {
    let enabled: Bool
    let swiped: () -> Void

    func makeUIGestureRecognizer(context: Context) -> UIScreenEdgePanGestureRecognizer {
        let recognizer = UIScreenEdgePanGestureRecognizer()
        recognizer.edges = .left
        recognizer.delegate = context.coordinator
        recognizer.isEnabled = enabled
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UIScreenEdgePanGestureRecognizer, context: Context) {
        recognizer.isEnabled = enabled
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIScreenEdgePanGestureRecognizer, context: Context) {
        if recognizer.state == .ended, recognizer.translation(in: recognizer.view).x > 80 { swiped() }
    }
}
