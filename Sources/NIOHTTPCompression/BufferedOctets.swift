import Byte
import NIOCore

struct BufferedOctets {
    var buffer: ByteBuffer
}

extension BufferedOctets: RandomAccessCollection {

    var startIndex: Int { 0 }

    var endIndex: Int { self.buffer.readableBytes }

    subscript(position: Int) -> Byte {
        Byte(bitPattern: self.buffer.readableBytesView[self.buffer.readerIndex + position])
    }

    func withContiguousStorageIfAvailable<Result>(
        _ body: (UnsafeBufferPointer<Byte>) throws -> Result
    ) rethrows -> Result? {
        try unsafe self.buffer.withUnsafeReadableBytes { readable in
            try unsafe readable.withMemoryRebound(to: Byte.self, body)
        }
    }
}

extension BufferedOctets: RangeReplaceableCollection {

    init() {
        self.init(buffer: ByteBuffer())
    }

    mutating func append(_ octet: Byte) {
        self.buffer.writeInteger(octet.bitPattern)
    }

    mutating func append(contentsOf octets: some Swift.Sequence<Byte>) {
        let contiguous: Void? = octets.withContiguousStorageIfAvailable { octets in
            _ = unsafe self.buffer.writeBytes(UnsafeRawBufferPointer(octets))
        }
        if contiguous == nil {
            self.buffer.writeBytes(octets.lazy.map(\.bitPattern))
        }
    }

    mutating func replaceSubrange(_ range: Range<Int>, with octets: some Swift.Collection<Byte>) {
        let start = self.buffer.readerIndex
        let rest = self.buffer.getSlice(at: start + range.upperBound, length: self.endIndex - range.upperBound)
        self.buffer.moveWriterIndex(to: start + range.lowerBound)
        self.append(contentsOf: octets)
        if let rest { self.buffer.writeImmutableBuffer(rest) }
    }
}
