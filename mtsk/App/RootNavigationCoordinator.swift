import SwiftUI

@MainActor
final class RootNavigationCoordinator<Route: Hashable & Codable>: ObservableObject {
    @Published private(set) var resetRevision = 0

    @Published var path: [Route] = [] {
        didSet {
            if route != path.last {
                route = path.last
            }
        }
    }

    @Published var route: Route? {
        didSet {
            if let route {
                if path.last != route {
                    path.append(route)
                }
            } else {
                if !path.isEmpty {
                    path.removeAll()
                }
            }
        }
    }

    func present(_ route: Route) {
        resetRevision &+= 1
        self.path = [route]
        self.route = route
    }

    func push(_ route: Route) {
        self.path.append(route)
        self.route = route
    }

    func pop() {
        if !path.isEmpty {
            path.removeLast()
        }
        self.route = path.last
    }

    func popToRoot() {
        resetPath()
    }

    func dismissPresentedRoute() {
        pop()
    }

    func resetPath() {
        resetRevision &+= 1
        path.removeAll()
        route = nil
    }

    func restorePath(from snapshot: String) {
        guard !snapshot.isEmpty,
              let data = snapshot.data(using: .utf8)
        else {
            return
        }
        if let decodedPath = try? JSONDecoder().decode([Route].self, from: data), !decodedPath.isEmpty {
            self.path = decodedPath
            self.route = decodedPath.last
            return
        }
        if let singleRoute = try? JSONDecoder().decode(Route.self, from: data) {
            self.path = [singleRoute]
            self.route = singleRoute
        }
    }

    func encodedPathSnapshot() -> String {
        let routesToEncode = !path.isEmpty ? path : (route.map { [$0] } ?? [])
        guard !routesToEncode.isEmpty,
              let data = try? JSONEncoder().encode(routesToEncode),
              let snapshot = String(data: data, encoding: .utf8)
        else {
            return ""
        }
        return snapshot
    }
}
