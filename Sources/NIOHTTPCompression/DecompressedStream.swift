import Byte
import Cardinal
import IETF_RFC_1950
import IETF_RFC_1952
import NIOCore

struct DecompressedStream {
    private var decompressor: (any StreamDecompressor)?
    private var octets = 0
    private var needsDictionary = false
}

extension DecompressedStream {

    mutating func read(_ input: inout ByteBuffer, into output: inout ByteBuffer) throws -> InflateResult {
        let before = output.readableBytes
        output.reserveCapacity(minimumWritableBytes: 2 * input.readableBytes)
        var written = BufferedOctets(buffer: ByteBuffer())
        swap(&written.buffer, &output)
        defer { swap(&written.buffer, &output) }

        try unsafe input.readWithUnsafeReadableBytes { readable in
            try unsafe readable.withMemoryRebound(to: Byte.self) { octets in
                try unsafe self.read(octets, into: &written)
            }
        }
        return InflateResult(
            written: written.buffer.readableBytes - before,
            complete: self.decompressor?.status == .finished
        )
    }

    private mutating func read(
        _ input: UnsafeBufferPointer<Byte>,
        into output: inout BufferedOctets
    ) throws -> Int {
        guard self.decompressor?.status != .finished else { return 0 }
        guard !self.needsDictionary else { return try unsafe self.readDictionary(input) }
        if self.decompressor == nil, let first = unsafe input.first {
            self.decompressor =
                first == Byte(0x1F)
                ? IETF.RFC.`1952`.Decompressor() : IETF.RFC.`1950`.Decompressor()
        }
        do {
            let maximum = Cardinal(UInt(output.buffer.writableBytes))
            let end = try unsafe self.decompressor?.update(input, into: &output, maximum: maximum) ?? input.startIndex
            self.octets += end
            return end
        } catch IETF.RFC.`1950`.Error.presetDictionaryRequired {
            self.needsDictionary = true
            return try unsafe self.readDictionary(input)
        } catch {
            throw NIOHTTPDecompression.DecompressionError.inflationError(ZlibCode.data)
        }
    }

    private mutating func readDictionary(_ input: UnsafeBufferPointer<Byte>) throws -> Int {
        guard self.octets + input.count < 6 else {
            throw NIOHTTPDecompression.DecompressionError.inflationError(ZlibCode.needsDictionary)
        }
        self.octets += input.count
        return input.count
    }
}
