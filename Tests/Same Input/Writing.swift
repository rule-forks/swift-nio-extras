import NIOCore
import NIOEmbedded
import NIOHTTP1
import NIOHTTPCompression

/// A message whose body goes out through a compressor, in pieces with flushes between them.
struct Writing {
    let plain: [UInt8]
    let cuts: [Int]
    let flushes: [Bool]
    let accepts: [String]
    let isGzip: Bool
    let status: HTTPResponseStatus
    let isRemoved: Bool

    init(_ random: inout Random) {
        plain = Content.bytes(&random, count: Content.size(&random))
        cuts = Content.cuts(&random, count: plain.count)
        let chance = random.pick([0, 30, 100])
        flushes = (0..<8).map { _ in random.chance(chance) }
        accepts = (0..<random.number(0...2)).map { _ in
            random.pick([
                "gzip", "deflate", "x-gzip", "*", "br", "identity", "gzip;q=0", "deflate;q=0.5", "gzip;q=0.8", "*;q=0",
                "gzip;q=nan", "deflate, gzip", "gzip;q=0.2, deflate;q=0.9",
            ])
        }
        isGzip = random.chance(50)
        status = random.chance(90) ? .ok : random.pick([.noContent, .notModified, .notFound])
        isRemoved = random.chance(3)
    }

    var text: String {
        "plain \(Content.described(plain)) \(Content.hex(plain)) cuts \(cuts) flushes \(flushes) accepts \(accepts) "
            + "gzip \(isGzip) status \(status.code) removed \(isRemoved)"
    }

    private var pieces: [ByteBuffer] {
        Content.pieces(plain, at: cuts).map { ByteBuffer(bytes: $0) }
    }

    func requests() throws -> String {
        let channel = EmbeddedChannel()
        try channel.pipeline.syncOperations.addHandler(NIOHTTPRequestCompressor(encoding: isGzip ? .gzip : .deflate))
        let headers: HTTPHeaders = ["Content-Length": "\(plain.count)"]
        let head = HTTPRequestHead(version: .http1_1, method: .POST, uri: "/", headers: headers)
        var sent = Sent()
        try sent.write(HTTPClientRequestPart.head(head), to: channel, flushing: flushes[7])
        for (index, piece) in pieces.enumerated() {
            try sent.write(HTTPClientRequestPart.body(.byteBuffer(piece)), to: channel, flushing: flushes[index % 7])
        }
        if isRemoved {
            try sent.remove(NIOHTTPRequestCompressor.self, from: channel)
        } else {
            try sent.write(HTTPClientRequestPart.end(nil), to: channel, flushing: true)
        }
        _ = try? channel.finish()
        return sent.text
    }

    func responses() throws -> String {
        let channel = EmbeddedChannel()
        try channel.pipeline.syncOperations.addHandler(HTTPResponseCompressor())
        let accepted = HTTPHeaders(accepts.map { ("Accept-Encoding", $0) })
        let request = HTTPRequestHead(version: .http1_1, method: .GET, uri: "/", headers: accepted)
        try channel.writeInbound(HTTPServerRequestPart.head(request))
        try channel.writeInbound(HTTPServerRequestPart.head(request))
        let headers: HTTPHeaders = ["Content-Length": "\(plain.count)"]
        let head = HTTPResponseHead(version: .http1_1, status: status, headers: headers)
        var sent = Sent()
        for _ in 0..<(isRemoved ? 1 : 2) {
            sent.startMessage()
            try sent.write(HTTPServerResponsePart.head(head), to: channel, flushing: flushes[7])
            for (index, piece) in pieces.enumerated() {
                try sent.write(
                    HTTPServerResponsePart.body(.byteBuffer(piece)),
                    to: channel,
                    flushing: flushes[index % 7]
                )
            }
            if isRemoved {
                try sent.remove(HTTPResponseCompressor.self, from: channel)
            } else {
                try sent.write(HTTPServerResponsePart.end(nil), to: channel, flushing: true)
            }
        }
        _ = try? channel.finish()
        return sent.text
    }
}
