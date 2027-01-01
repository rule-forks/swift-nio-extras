enum Content {
    static func size(_ random: inout Random) -> Int {
        switch random.number(0...999) {
        case 0..<40: 0
        case 40..<400: random.number(1...64)
        case 400..<800: random.number(65...4_096)
        case 800..<860: random.pick([16_383, 16_384, 16_385, 32_768, 49_152, 65_536])
        case 860..<980: random.number(4_097...65_536)
        default: random.number(65_537...300_000)
        }
    }

    static func bytes(_ random: inout Random, count: Int) -> [UInt8] {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(count)
        let words = ["the ", "gzip ", "stream ", "of ", "bytes ", "a ", "é ", "\n", "0123456789 ", "compression "]
        let kind = random.number(0...4)
        while bytes.count < count {
            switch kind == 4 ? random.number(0...3) : kind {
            case 0:
                for _ in 0..<min(count - bytes.count, 512) { bytes.append(UInt8(truncatingIfNeeded: random.next())) }
            case 1:
                let period = (0..<random.pick([1, 1, 2, 3, 7, 258, 259, 1_000])).map { _ in
                    UInt8(truncatingIfNeeded: random.next())
                }
                for _ in 0..<random.number(1...200) where bytes.count < count { bytes.append(contentsOf: period) }
            case 2:
                for _ in 0..<64 where bytes.count < count { bytes.append(contentsOf: random.pick(words).utf8) }
            default:
                if bytes.count > 1 {
                    let start = bytes.count - min(bytes.count, random.pick([1, 4, 200, 511, 513, 4_096, 32_767, 32_768]))
                    for index in 0..<random.number(3...600) { bytes.append(bytes[start + index]) }
                } else {
                    bytes.append(0)
                }
            }
        }
        bytes.removeLast(bytes.count - count)
        return bytes
    }

    static func pieces(_ bytes: [UInt8], at cuts: [Int]) -> [ArraySlice<UInt8>] {
        let cuts = Set(cuts).filter { $0 > 0 && $0 < bytes.count }.sorted()
        return zip([0] + cuts, cuts + [bytes.count]).map { bytes[$0..<$1] }
    }

    static func cuts(_ random: inout Random, count: Int) -> [Int] {
        if count < 300, random.chance(15) { return Array(0..<count) }
        return (0..<random.pick([0, 0, 1, 2, 5, 12])).map { _ in
            random.chance(40) ? random.number(0...min(count, 24)) : random.number(0...count)
        }
    }

    static func described(_ bytes: some Sequence<UInt8>) -> String {
        var count = 0
        let digest = bytes.reduce(0xCBF2_9CE4_8422_2325 as UInt64) {
            count += 1
            return ($0 ^ UInt64($1)) &* 0x100_0000_01B3
        }
        return "\(count) bytes \(String(digest, radix: 16))"
    }

    static func hex(_ bytes: [UInt8]) -> String {
        bytes.prefix(64).map { String($0 >> 4, radix: 16) + String($0 & 15, radix: 16) }.joined()
            + (bytes.count > 64 ? "…" : "")
    }
}
