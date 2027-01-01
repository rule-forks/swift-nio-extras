// The differences that the README lists, each as a change that takes its cause out of an input.

extension Case {
    static var causes: [(name: String, without: (Case) -> Case)] {
        [
            (
                "a target with a scheme and no authority",
                { input in
                    var input = input
                    if ["http:", "urn:", "mailto:", "example.com:443"].contains(input.request.prefix) {
                        input.request.prefix = "http://example.com"
                    }
                    if input.request.prefix.isEmpty, input.request.path.first?.hasPrefix("/") != true {
                        input.request.path.insert("/", at: 0)
                    }
                    return input
                }
            ),
            (
                "a target with an octet that no URI holds there",
                { input in
                    var input = input
                    let refused = [" ", "\t", "\u{7F}", "é", "寿司", "%", "%4", "%zz"]
                    input.request.path.removeAll { refused.contains($0) }
                    input.request.query?.removeAll { refused.contains($0) }
                    let refusedInHost = ["|", "^", "`", "{", "}", "<", ">", "\"", "\\", "[", "]"]
                    while let first = input.request.path.first, refusedInHost.contains(first) || first == "0" {
                        input.request.path.removeFirst()
                    }
                    if input.request.prefix == "http://exa mple.com" { input.request.prefix = "http://example.com" }
                    return input
                }
            ),
            (
                "an escaped octet beside one that is not escaped",
                { input in
                    var input = input
                    let escaped = ["/%20", "/%2f"]
                    input.request.path = input.request.path.map { escaped.contains($0) ? "/a" : $0 }
                    input.request.query = input.request.query?.map { escaped.contains($0) ? "/a" : $0 }
                    return input
                }
            ),
            (
                "a parameter of octets that are not base64",
                { input in
                    var input = input
                    for index in input.upload.fields.indices {
                        input.upload.fields[index].value = input.upload.fields[index].value.replacing(":A:", with: ":YQ==:")
                    }
                    return input
                }
            ),
            (
                "a responsiveness target without a path",
                { input in
                    var input = input
                    if input.target.path.allSatisfy({ $0 == "?" }) { input.target.path = "/" }
                    return input
                }
            ),
            (
                "a damaged stream cut short",
                { input in
                    var input = input
                    if input.reading.stream.isDamaged { input.reading.stream.tail += [UInt8](repeating: 0, count: 70_000) }
                    return input
                }
            ),
            (
                "a distance beyond the stated window",
                { input in
                    var input = input
                    for index in input.reading.stream.members.indices { input.reading.stream.members[index].reach = 8 }
                    return input
                }
            ),
            (
                "31 or 32 distance codes",
                { input in
                    var input = input
                    for index in input.reading.stream.members.indices { input.reading.stream.members[index].distances = 30 }
                    return input
                }
            ),
        ]
    }
}

extension Stream {
    var isDamaged: Bool {
        !changes.isEmpty || !tail.isEmpty || members.isEmpty || members.contains { $0.format == .raw }
    }
}
