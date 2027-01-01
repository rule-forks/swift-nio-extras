import NIOCore
import NIOEmbedded
import NIOHTTP1
import NIOHTTPCompression

/// Notes what a compressor sends at each flush: the heads, and what the body sent so far is when it is read.
/// The compressed bytes and their number are the compressor's own choice, and are left out.
struct Sent {
    private var notes: [String] = []
    private var encoding: String?
    private var body: [ByteBuffer] = []

    init() {}
}

extension Sent {
    final class Outcome {
        var text = "waits"
    }

    var text: String { notes.joined(separator: ", ") }

    mutating func startMessage() {
        encoding = nil
        body = []
    }

    mutating func write<Part: Sendable>(_ part: Part, to channel: EmbeddedChannel, flushing isFlushed: Bool) throws {
        let promise = channel.eventLoop.makePromise(of: Void.self)
        let outcome = Outcome()
        promise.futureResult.assumeIsolated().whenComplete { outcome.text = "\($0)" }
        channel.write(part, promise: promise)
        if isFlushed { channel.flush() }
        channel.embeddedEventLoop.run()
        while let part = try channel.readOutbound(as: Part.self) {
            if let part = part as? HTTPClientRequestPart {
                switch part {
                case .head(let head): note(head.headers)
                case .body(let data): try note(data)
                case .end: notes.append("end")
                }
            } else if let part = part as? HTTPServerResponsePart {
                switch part {
                case .head(let head): note(head.headers)
                case .body(let data): try note(data)
                case .end: notes.append("end")
                }
            }
        }
        notes.append("write \(outcome.text)")
    }

    mutating func remove<Handler: RemovableChannelHandler>(_ handler: Handler.Type, from channel: EmbeddedChannel) throws {
        let context = try channel.pipeline.syncOperations.context(handlerType: handler)
        channel.pipeline.syncOperations.removeHandler(context: context, promise: nil)
        channel.embeddedEventLoop.run()
        notes.append("removed")
    }

    private mutating func note(_ headers: HTTPHeaders) {
        encoding = headers.first(name: "Content-Encoding")
        let described = headers.map { name, value in
            encoding != nil && name.lowercased() == "content-length" ? name : "\(name): \(value)"
        }
        notes.append("head \(described)")
    }

    private mutating func note(_ data: IOData) throws {
        guard case .byteBuffer(let buffer) = data else { return }
        body.append(buffer)
        guard let encoding else {
            notes.append("body \(Content.described(buffer.readableBytesView))")
            return
        }
        let channel = EmbeddedChannel(handler: NIOHTTPResponseDecompressor(limit: .none))
        let head = HTTPResponseHead(version: .http1_1, status: .ok, headers: ["Content-Encoding": encoding])
        try channel.writeInbound(HTTPClientResponsePart.head(head))
        for part in body { try channel.writeInbound(HTTPClientResponsePart.body(part)) }
        var read: [UInt8] = []
        while let part = try channel.readInbound(as: HTTPClientResponsePart.self) {
            if case .body(let buffer) = part { read += buffer.readableBytesView }
        }
        notes.append("body so far \(Content.described(read))")
    }
}
