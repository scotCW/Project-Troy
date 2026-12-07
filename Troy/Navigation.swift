import SwiftUI

/// Screens pushed onto Home's and Search's navigation stacks.
enum Route: Hashable {
    case channel(ChannelSummary)
    case video(Claim)
}

/// Opens a screen on the current tab's stack. Opening the screen just below the current one goes back to it instead,
/// so channel → video → channel doesn't keep piling up.
struct NavigateAction {
    let action: (Route) -> Void
    func callAsFunction(_ route: Route) { action(route) }

    static func on(_ path: Binding<[Route]>) -> NavigateAction {
        NavigateAction { route in
            if path.wrappedValue.dropLast().last == route {
                path.wrappedValue.removeLast()
            } else {
                path.wrappedValue.append(route)
            }
        }
    }
}

extension EnvironmentValues {
    @Entry var navigate: NavigateAction?
}

extension View {
    /// The destinations every tab's stack can show.
    func routeDestinations() -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .channel(let channel): ChannelView(channel: channel)
            case .video(let video): VideoDetailView(video: video)
            }
        }
    }
}
