import NIOCertificateReloading
import Synchronization

/// Certificates whose source always fails, asked for at an interval until the task is cancelled.
struct Reload {
    var interval: Duration
    var count: Int

    init(_ random: inout Random) {
        interval = random.pick([.zero, .nanoseconds(-1), .seconds(-5), .nanoseconds(1), .microseconds(10), .microseconds(300)])
        count = random.number(0...4)
    }

    var text: String { "every \(interval), \(count) times" }

    private struct Missing: Error {}

    /// Ends the task that asks once it has asked often enough, so that an interval without a pause does not spin until another thread cancels it.
    private final class Source: Sendable {
        private let left: Mutex<Int>
        private let asking: AsyncStream<Void>.Continuation

        init(count: Int, asking: AsyncStream<Void>.Continuation) {
            left = Mutex(count)
            self.asking = asking
        }

        func ask() {
            let isLast = left.withLock { left in
                left -= 1
                return left <= 0
            }
            if isLast { withUnsafeCurrentTask { $0?.cancel() } }
            asking.yield()
        }
    }

    func run() throws -> String {
        try waited {
            let (asked, asking) = AsyncStream.makeStream(of: Void.self)
            let source = Source(count: count, asking: asking)
            let reloader = TimedCertificateReloader(
                refreshInterval: interval,
                certificateSource: .init(
                    location: .memory {
                        source.ask()
                        throw Missing()
                    },
                    format: .pem
                ),
                privateKeySource: .init(location: .memory { [] }, format: .pem)
            )
            let start = SuspendingClock.now
            let running = Task { try await reloader.run() }
            var left = count
            if left > 0 {
                for await _ in asked {
                    left -= 1
                    if left == 0 { break }
                }
            }
            let isEarly = start.duration(to: .now) < interval * count
            running.cancel()
            let end = await running.result
            return "\(count - left) reloads, early \(isEarly && interval > .zero), \(end)"
        }
    }
}
