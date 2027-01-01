import HTTPTypes
import NIOCore
import NIOEmbedded
import NIOHTTPTypes
import NIOResumableUpload

struct Upload {
    var method: HTTPRequest.Method
    var fields: [(name: String, value: String)]
    var version: String
    var pieces: [Int]
    var isResumed: Bool

    static let booleans = ["?0", "?1", "?0", "?1", " ?1", "?1  ", "?2", "1", "true", "", "?1, ?0", "\"?1\"", "(?1)"]
    static let integers = [
        "0", "2", "3", "5", "-1", "-0", "007", " 2 ", "2.0", "+2", "999999999999999", "-999999999999999", "1000000000000000",
        "9223372036854775807", "", "@2", "?1", "\"2\"", "2, 3", "2 3", "(2)", "a", "2\t",
    ]
    static let parameters = [";a", ";a=1", "; a=b;c=\"d\"", ";a=:YQ==:", ";a=:A:", ";A=1", ";", ";a=", ";a=@1", ";a=%\"b\"", " ;a", ";a;a=?0"]

    init(_ random: inout Random) {
        isResumed = random.chance(60)
        method = random.chance(70) ? (isResumed ? .patch : .post) : random.pick([.get, .head, .put, .delete, .options, .patch, .post])
        version = random.chance(90) ? random.pick(["3", "5", "6"]) : random.pick(["4", "7", "", "?1", "06"])
        fields = []
        for name in ["Upload-Complete", "Upload-Incomplete"] where random.chance(60) {
            fields.append((name, Self.value(&random, Self.booleans)))
        }
        for name in ["Upload-Offset", "Upload-Length"] where random.chance(name == "Upload-Offset" ? 70 : 30) {
            fields.append((name, random.chance(50) ? "2" : Self.value(&random, Self.integers)))
        }
        if random.chance(10) { fields.append((random.pick(["Upload-Offset", "Upload-Complete"]), random.pick(["2", "?1"]))) }
        if random.chance(70) { fields.append(("Content-Type", "application/partial-upload")) }
        if random.chance(50) { fields.append(("Content-Length", random.pick(["0", "2", "3", "5", "a"]))) }
        pieces = (0..<random.number(0...3)).map { _ in random.pick([0, 1, 2, 3, 5]) }
    }

    private static func value(_ random: inout Random, _ values: [String]) -> String {
        random.pick(values) + (random.chance(25) ? random.pick(parameters) : "")
    }

    var text: String {
        "\(isResumed ? "resumed" : "new") \(method.rawValue) version \(version.debugDescription) "
            + "\(fields.map { "\($0.name): \($0.value.debugDescription)" }) pieces \(pieces)"
    }

    private func request(path: String) -> HTTPRequest {
        var request = HTTPRequest(method: method, scheme: "https", authority: "example.com", path: path)
        request.headerFields.append(HTTPField(name: HTTPField.Name("Upload-Draft-Interop-Version")!, value: version))
        for field in fields {
            request.headerFields.append(HTTPField(name: HTTPField.Name(field.name)!, value: field.value))
        }
        return request
    }

    func begin() throws -> String {
        let server = Server()
        return try server.exchange(request(path: "/upload"), pieces: pieces)
    }

    /// A first request leaves an upload of two octets open, and this input's request goes on with it.
    func resume() throws -> String {
        let server = Server()
        var first = HTTPRequest(method: .post, scheme: "https", authority: "example.com", path: "/upload")
        first.headerFields[HTTPField.Name("Upload-Draft-Interop-Version")!] = "6"
        first.headerFields[HTTPField.Name("Upload-Complete")!] = "?0"
        let begun = try server.exchange(first, pieces: [2])
        guard let path = server.path else { return "no location\n\(begun)" }
        return try begun + "\n" + server.exchange(request(path: isResumed ? path : path + "0"), pieces: pieces)
    }
}

private final class Server {
    let context = HTTPResumableUploadContext(origin: "https://example.com")
    let application = Application()
    var path: String?

    func exchange(_ request: HTTPRequest, pieces: [Int]) throws -> String {
        let channel = EmbeddedChannel()
        try channel.pipeline.syncOperations.addHandler(HTTPResumableUploadHandler(context: context, handlers: [application]))
        var lines: [String] = []
        do {
            try channel.writeInbound(HTTPRequestPart.head(request))
            for piece in pieces { try channel.writeInbound(HTTPRequestPart.body(ByteBuffer(repeating: 0x61, count: piece))) }
            try channel.writeInbound(HTTPRequestPart.end(nil))
        } catch {
            lines.append("error \(type(of: error))")
        }
        while let part = try channel.readOutbound(as: HTTPResponsePart.self) {
            lines.append("sent " + written(part))
        }
        lines += application.received.map { "received " + $0 }
        application.received = []
        let state = (try? channel.finish().isClean).map { "clean \($0)" } ?? "not finished"
        return (lines + [state]).joined(separator: "\n")
    }

    private func written(_ part: HTTPResponsePart) -> String {
        guard case .head(let response) = part else { return "\(part)" }
        let fields = response.headerFields.map { field in
            guard field.name == .location else { return "\(field.name): \(field.value.debugDescription)" }
            path = String(field.value.dropFirst("https://example.com".count))
            return "\(field.name)"
        }
        return "\(response.status) \(fields)"
    }
}

/// Answers each request that reaches it whole.
private final class Application: ChannelInboundHandler {
    typealias InboundIn = HTTPRequestPart
    typealias OutboundOut = HTTPResponsePart

    var received: [String] = []

    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        switch unwrapInboundIn(data) {
        case .head(let request):
            let fields = request.headerFields.map { "\($0.name): \($0.value.debugDescription)" }
            received.append("\(request.method) \(fields)")
        case .body(let body):
            received.append("body \(body.readableBytes)")
        case .end:
            received.append("end")
            context.write(wrapOutboundOut(.head(HTTPResponse(status: .ok))), promise: nil)
            context.writeAndFlush(wrapOutboundOut(.end(nil)), promise: nil)
        }
    }

    func errorCaught(context: ChannelHandlerContext, error: any Error) {
        received.append("error \(type(of: error))")
    }
}
