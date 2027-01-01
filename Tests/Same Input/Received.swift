import NIOCore
import NIOEmbedded
import NIOHTTP1

/// Notes what a handler passes on, its errors included, in their order.
final class Received<Part: Sendable>: ChannelInboundHandler {
    typealias InboundIn = Part

    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    private var given: [String] = []
    private var failure: [String] = []

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        let part = Self.unwrapInboundIn(data)
        if case .body(let buffer)? = part as? HTTPServerRequestPart {
            note("body \(Content.described(buffer.readableBytesView))")
        } else if case .body(let buffer)? = part as? HTTPClientResponsePart {
            note("body \(Content.described(buffer.readableBytesView))")
        } else {
            note("\(part)")
        }
    }

    func errorCaught(context: ChannelHandlerContext, error: any Error) {
        failure.append("\(type(of: error)) \(error)")
    }

    private func note(_ text: String) {
        if failure.isEmpty { given.append(text) } else { failure.append(text) }
    }

    static func reading(_ parts: [Part], through handler: some ChannelHandler) throws -> String {
        let received = Received()
        let channel = EmbeddedChannel()
        try channel.pipeline.syncOperations.addHandlers([handler, received])
        for part in parts { try channel.writeInbound(part) }
        _ = try channel.finish()
        guard received.failure.isEmpty else {
            throw Refusal(given: received.given, error: Failure(description: received.failure.joined(separator: ", ")))
        }
        return received.given.joined(separator: ", ")
    }
}
