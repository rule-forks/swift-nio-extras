import NIOCore
import NIOEmbedded
import NIOHTTP1
import NIOHTTPCompression

/// A message whose body is compressed, as it comes in.
struct Reading {
    enum Limit {
        case none
        case size(Int)
        case ratio(Int)
    }

    var stream: Stream
    let encoding: String?
    let limit: Limit
    let cuts: [Int]

    init(_ random: inout Random) {
        stream = Stream(&random)
        encoding = random.chance(94) ? random.pick(["gzip", "deflate", "GZip"]) : random.pick([nil, "br", "x-gzip", ""])
        limit =
            switch random.number(0...9) {
            case 0...5: .none
            case 6...7: .size(random.pick([0, 1, 100, 16_384, 20_000, 1_000_000]))
            default: .ratio(random.pick([0, 1, 2, 10, 500]))
            }
        cuts = Content.cuts(&random, count: stream.all.count)
    }

    var text: String {
        "encoding \(encoding ?? "-") limit \(limit) cuts \(cuts) stream \(stream.text) bytes \(Content.hex(stream.all))"
    }

    private var decompression: NIOHTTPDecompression.DecompressionLimit {
        switch limit {
        case .none: .none
        case .size(let size): .size(size)
        case .ratio(let ratio): .ratio(ratio)
        }
    }

    private var headers: HTTPHeaders {
        HTTPHeaders(encoding.map { [("Content-Encoding", $0)] } ?? [])
    }

    private var pieces: [ByteBuffer] {
        Content.pieces(stream.all, at: cuts).map { ByteBuffer(bytes: $0) }
    }

    func requests() throws -> String {
        let head = HTTPRequestHead(version: .http1_1, method: .POST, uri: "/", headers: headers)
        let plain = HTTPRequestHead(version: .http1_1, method: .POST, uri: "/plain")
        let parts = [HTTPServerRequestPart.head(head)] + pieces.map { .body($0) } + [.end(nil)]
        return try Received<HTTPServerRequestPart>.reading(
            parts + [.head(plain), .body(ByteBuffer(string: "plain")), .end(nil)],
            through: NIOHTTPRequestDecompressor(limit: decompression)
        )
    }

    func responses() throws -> String {
        let head = HTTPResponseHead(version: .http1_1, status: .ok, headers: headers)
        let plain = HTTPResponseHead(version: .http1_1, status: .accepted)
        let parts = [HTTPClientResponsePart.head(head)] + pieces.map { .body($0) } + [.end(nil)]
        return try Received<HTTPClientResponsePart>.reading(
            parts + [.head(plain), .body(ByteBuffer(string: "plain")), .end(nil)],
            through: NIOHTTPResponseDecompressor(limit: decompression)
        )
    }
}
