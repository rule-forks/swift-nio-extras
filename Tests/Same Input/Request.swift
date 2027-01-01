import HTTPTypes
import NIOHTTP1
import NIOHTTPTypesHTTP1

struct Request {
    var prefix: String
    var path: [String]
    var query: [String]?
    var fragment: String?
    var method: HTTPMethod
    var isSecure: Bool
    var isSplit: Bool

    static let prefixes = [
        "", "", "http://example.com", "https://example.com", "HTTP://EXAMPLE.com", "http://example.com:8080",
        "http://example.com:", "http://user:secret@example.com", "http://127.0.0.1:80", "http://[::1]:8080",
        "http://[2001:db8::1]", "http://", "ws+unix://host", "http:", "urn:", "mailto:", "//example.com", "example.com:443",
        "1http://example.com", "http://exa mple.com", "http://example.com:99999", "http://exam%41ple.com",
    ]
    static let pieces = [
        "/", "/", "/a", "/path", "/.", "/..", "//", "/%20", "/%2f", "/a:b", "/@", "/;v=1", "/~", "/-._", "/!$&'()*+,=",
        "b", "0", ":", "*", "|", "^", "`", "{", "}", "<", ">", "\"", "\\", "[", "]", " ", "\t", "\u{7F}", "é", "寿司",
        "%", "%4", "%zz",
    ]
    static let methods: [HTTPMethod] = [.GET, .GET, .POST, .OPTIONS, .HEAD, .CONNECT, .RAW(value: "QUERY")]

    init(_ random: inout Random) {
        prefix = random.pick(Self.prefixes)
        path = Self.text(&random, isPath: true)
        query = random.chance(50) ? Self.text(&random, isPath: false) : nil
        fragment = random.chance(8) ? random.pick(["", "f", "a/b?c"]) : nil
        method = random.pick(Self.methods)
        isSecure = random.chance(50)
        isSplit = random.chance(50)
    }

    private static func text(_ random: inout Random, isPath: Bool) -> [String] {
        var pieces = (0..<random.number(0...4)).map { _ in
            random.chance(85) ? Self.pieces[random.number(0...16)] : random.pick(Self.pieces)
        }
        if isPath, let first = pieces.first, !first.hasPrefix("/"), random.chance(90) { pieces.insert("/", at: 0) }
        if !isPath, random.chance(20) { pieces.append(random.pick(["?", "a=1&b=2", "a[]=1", "q=a|b"])) }
        return pieces
    }

    var target: String {
        prefix + path.joined() + (query.map { "?" + $0.joined() } ?? "") + (fragment.map { "#" + $0 } ?? "")
    }

    var text: String { "\(method) \(target.debugDescription) secure \(isSecure) split \(isSplit)" }

    func convert() throws -> String {
        let headers: HTTPHeaders = ["Host": "example.com", "Cookie": "a=1; b=2", "Accept": "*/*"]
        let head = HTTPRequestHead(version: .http1_1, method: method, uri: target, headers: headers)
        let request = try HTTPRequest(head, secure: isSecure, splitCookie: isSplit)
        let fields = request.headerFields.map { "\($0.name.rawName): \($0.value)" }.joined(separator: ", ")
        return "\(request.method) \(request.scheme ?? "-") \(request.authority ?? "-") "
            + "\((request.path ?? "-").debugDescription) [\(fields)]"
    }
}
