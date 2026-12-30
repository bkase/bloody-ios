import SwiftUI
import UIKit

// Screens in a hosting controller of the app's own, with a recognizer of UIKit's on all of them: a
// swipe from the left edge goes back, also from a screen that itself takes every finger at once.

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

enum Screen { case home, detail, pad }

struct RootView: View {
    @State private var screen = Screen.home
    @State private var marks = 0

    var body: some View {
        ZStack {
            switch screen {
            case .home: HomeView { screen = .detail }
            case .detail: DetailView(back: { screen = .home }, start: { screen = .pad })
            case .pad: PadView(marks: $marks)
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

    var body: some View {
        VStack(spacing: 24) {
            Text("Home").accessibilityIdentifier("home.title")
            Button("Open", action: open).accessibilityIdentifier("home.open")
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
            Button("Back", action: back).accessibilityIdentifier("detail.back")
            Button("Start", action: start).accessibilityIdentifier("detail.start")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Without it a finger at the edge would be on nothing.
        .background(.white)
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
