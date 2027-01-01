import NIOCertificateReloading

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

    func run() throws -> String {
        try waited {
            let (asked, asking) = AsyncStream.makeStream(of: Void.self)
            let reloader = TimedCertificateReloader(
                refreshInterval: interval,
                certificateSource: .init(
                    location: .memory {
                        asking.yield()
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
