import AppKit
import Combine
import Foundation

@MainActor
final class ReadySessionsStore: ObservableObject {
    @Published private(set) var readySessions: [ReadySession] = []
    @Published private(set) var lastRefresh: Date?

    private let detector = SessionDetector()
    private var pollTask: Task<Void, Never>?

    var readyCount: Int {
        readySessions.count
    }

    func start() {
        guard pollTask == nil else { return }

        pollTask = Task {
            await refresh()

            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(4))
                await refresh()
            }
        }
    }

    func stop() {
        pollTask?.cancel()
        pollTask = nil
    }

    func refresh() async {
        let sessions = await detector.fetchReadySessions()
        readySessions = sessions.sorted { lhs, rhs in
            if lhs.updatedAt == rhs.updatedAt {
                return lhs.title < rhs.title
            }

            return lhs.updatedAt > rhs.updatedAt
        }
        lastRefresh = Date()
    }
}
