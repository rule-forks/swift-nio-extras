// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2019-2021 Apple Inc. and the SwiftNIO project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftNIO project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule.codes.

import NIOCore

public enum NIOHTTPDecompression: Sendable {
    public struct DecompressionLimit: Sendable {
        private enum Limit {
            case none
            case size(Int)
            case ratio(Int)
        }

        private var limit: Limit

        public static let none = DecompressionLimit(limit: .none)
        public static func size(_ value: Int) -> DecompressionLimit { DecompressionLimit(limit: .size(value)) }
        public static func ratio(_ value: Int) -> DecompressionLimit { DecompressionLimit(limit: .ratio(value)) }

        func exceeded(compressed: Int, decompressed: Int) -> Bool {
            switch self.limit {
            case .none:
                return false

            case .size(let allowed):
                return decompressed > allowed

            case .ratio(let ratio):
                return decompressed > compressed * ratio
            }
        }
    }

    public enum DecompressionError: Error, Equatable {
        case limit
        case inflationError(Int)
        case initializationError(Int)
    }

    public struct ExtraDecompressionError: Error, Hashable, CustomStringConvertible {
        private var backing: Backing

        private enum Backing {
            case invalidTrailingData
            case truncatedData
        }

        private init(_ backing: Backing) {
            self.backing = backing
        }

        public static let invalidTrailingData = Self(.invalidTrailingData)

        public static let truncatedData = Self(.truncatedData)

        public var description: String {
            String(describing: self.backing)
        }
    }

    enum CompressionAlgorithm: String {
        case gzip
        case deflate

        init?(header: String?) {
            switch header {
            case .some("gzip"):
                self = .gzip

            case .some("deflate"):
                self = .deflate

            default:
                return nil
            }
        }
    }

    final class Decompressor {
        static let windowBitsWithAutomaticCompressionFormatDetection: Int32 = 15 + 32

        private let limit: NIOHTTPDecompression.DecompressionLimit
        private var stream: DecompressedStream?
        private var inflated = 0

        var zlibStateIsAllocated: Bool { self.stream != nil }

        init(limit: NIOHTTPDecompression.DecompressionLimit) {
            self.limit = limit
        }

        func decompress(
            part: inout ByteBuffer,
            buffer: inout ByteBuffer,
            compressedLength: Int
        ) throws -> InflateResult {
            guard let result = try self.stream?.read(&part, into: &buffer) else {
                throw NIOHTTPDecompression.DecompressionError.inflationError(ZlibCode.stream)
            }
            self.inflated += result.written

            if self.limit.exceeded(compressed: compressedLength, decompressed: self.inflated) {
                throw NIOHTTPDecompression.DecompressionError.limit
            }

            return result
        }

        func initializeDecoder() throws {
            try self.initializeDecoder(windowBits: Self.windowBitsWithAutomaticCompressionFormatDetection)
        }

        func initializeDecoder(windowBits: Int32) throws {
            precondition(self.stream == nil)
            guard windowBits == Self.windowBitsWithAutomaticCompressionFormatDetection else {
                throw NIOHTTPDecompression.DecompressionError.initializationError(ZlibCode.stream)
            }
            self.inflated = 0
            self.stream = DecompressedStream()
        }

        @discardableResult
        func deinitializeDecoder() -> Int32? {
            defer { self.stream = nil }
            return self.stream == nil ? nil : 0
        }
    }
}
