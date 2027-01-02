// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2020-2021 Apple Inc. and the SwiftNIO project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftNIO project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule.codes.

import Byte
import IETF_RFC_1950
import IETF_RFC_1952
import NIOCore

public enum NIOCompression: Sendable {

    public struct Algorithm: CustomStringConvertible, Equatable, Sendable {
        fileprivate enum AlgorithmEnum: String {
            case gzip
            case deflate
        }
        fileprivate let algorithm: AlgorithmEnum

        public var description: String { "\(algorithm)" }

        public static let gzip = Algorithm(algorithm: .gzip)
        public static let deflate = Algorithm(algorithm: .deflate)
    }

    public struct Error: Swift.Error, CustomStringConvertible, Equatable {
        fileprivate enum ErrorEnum: String {
            case uncompressedWritesPending
            case noDataToWrite
        }
        fileprivate let error: ErrorEnum

        public var description: String { "\(error)" }

        public static let uncompressedWritesPending = Error(error: .uncompressedWritesPending)
        public static let noDataToWrite = Error(error: .noDataToWrite)
    }

    final class Compressor {
        private var stream: (any StreamCompressor)?
        private(set) var isActive = false

        var zlibStateIsAllocated: Bool { self.isActive }

        func initialize(encoding: Algorithm) {
            assert(!isActive)
            switch encoding.algorithm {
            case .deflate: self.stream = IETF.RFC.`1950`.Compressor()
            case .gzip: self.stream = IETF.RFC.`1952`.Compressor()
            }
            self.isActive = true
        }

        func compress(
            inputBuffer: inout ByteBuffer,
            allocator: ByteBufferAllocator,
            finalise: Bool
        ) -> ByteBuffer {
            assert(isActive)
            guard inputBuffer.readableBytes > 0 || finalise else { return allocator.buffer(capacity: 0) }
            var output = BufferedOctets(buffer: allocator.buffer(capacity: inputBuffer.readableBytes + 32))
            unsafe inputBuffer.readWithUnsafeReadableBytes { readable in
                unsafe readable.withMemoryRebound(to: Byte.self) { octets in
                    unsafe self.stream?.update(octets, into: &output)
                }
                return readable.count
            }
            if finalise {
                self.stream.take()?.finish(into: &output)
            } else {
                self.stream?.flush(into: &output)
            }
            return output.buffer
        }

        @discardableResult
        func shutdown() -> Int32 {
            assert(isActive)
            self.stream = nil
            self.isActive = false
            return 0
        }

        @discardableResult
        func shutdownIfActive() -> Int32? {
            self.isActive ? self.shutdown() : nil
        }
    }
}
