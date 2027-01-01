import HTTPTypes
import NIOCore
import NIOEmbedded
import NIOHTTPResponsiveness
import NIOHTTPTypes

struct Target {
    var method: HTTPRequest.Method
    var path: String
    var length: String?
    var isForwarding: Bool

    init(_ random: inout Random) {
        method = random.pick([.get, .get, .get, .post, .head])
        path =
            random.chance(40)
            ? random.pick([
                "/responsiveness", "/responsiveness/download/10", "/responsiveness/upload", "/drip", "/drip?size=3&count=2", "", "?", "??",
            ])
            : (0..<random.number(1...7)).map { _ in
                random.pick([
                    "/", "/", "/", "?", "?", "responsiveness", "drip", "download", "upload", "7", "0", "-1", "size=2", "count=3", "code=204",
                    "code=20", "&", "=", "delay=0", "é", "%3F", "/drip", "/drip?", "/responsiveness/download/",
                ])
            }.joined()
        length = random.chance(40) ? random.pick(["0", "4", "a"]) : nil
        isForwarding = random.chance(30)
    }

    var text: String { "\(method.rawValue) \(path.debugDescription) length \(length ?? "none") forwarding \(isForwarding)" }

    func ask() throws -> String {
        let channel = EmbeddedChannel()
        try channel.pipeline.syncOperations.addHandler(
            SimpleResponsivenessRequestMux(
                responsivenessConfigBuffer: ByteBuffer(string: "config"),
                forwardOtherRequests: isForwarding
            )
        )
        var request = HTTPRequest(method: method, scheme: "https", authority: "example.com", path: path)
        if let length { request.headerFields[.contentLength] = length }
        var lines: [String] = []
        do {
            try channel.writeInbound(HTTPRequestPart.head(request))
            try channel.writeInbound(HTTPRequestPart.body(ByteBuffer(string: "abcd")))
            try channel.writeInbound(HTTPRequestPart.end(nil))
        } catch {
            lines.append("error \(type(of: error))")
        }
        while let part = try channel.readOutbound(as: HTTPResponsePart.self) { lines.append("sent \(part)") }
        while let part = try channel.readInbound(as: HTTPRequestPart.self) { lines.append("passed on \(part)") }
        return lines.joined(separator: "\n")
    }
}
