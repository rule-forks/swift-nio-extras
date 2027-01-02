// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2019-2026 Apple Inc. and the SwiftNIO project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftNIO project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule.codes.

public import NIOCore
public import NIOHTTP1

public final class NIOHTTPRequestDecompressor: ChannelDuplexHandler, RemovableChannelHandler {

    private var decompressor: Decompressor<HTTPRequestHead>

    public init(limit: NIOHTTPDecompression.DecompressionLimit) {
        self.decompressor = Decompressor(limit: limit)
    }
}

@available(*, unavailable)
extension NIOHTTPRequestDecompressor: Sendable {}

public final class NIOHTTPResponseDecompressor: ChannelDuplexHandler, RemovableChannelHandler {

    private var decompressor: Decompressor<HTTPResponseHead>

    public init(limit: NIOHTTPDecompression.DecompressionLimit) {
        self.decompressor = Decompressor(limit: limit)
    }
}

@available(*, unavailable)
extension NIOHTTPResponseDecompressor: Sendable {}

private protocol HTTPHead: Equatable {
    var headers: HTTPHeaders { get }
}

extension HTTPRequestHead: HTTPHead {}
extension HTTPResponseHead: HTTPHead {}

private final class HTTPDecompressionDecoder: NIOSingleStepByteToMessageDecoder {

    private let allocator: ByteBufferAllocator
    private let decompressor: NIOHTTPDecompression.Decompressor
    private var compressedLength: Int
    private var complete: Bool

    init(limit: NIOHTTPDecompression.DecompressionLimit, allocator: ByteBufferAllocator) throws {
        self.allocator = allocator
        self.decompressor = NIOHTTPDecompression.Decompressor(limit: limit)
        self.compressedLength = 0
        self.complete = false
        try self.decompressor.initializeDecoder()
    }

    deinit {
        self.decompressor.deinitializeDecoder()
    }
}

private final class Decompressor<InboundHead: HTTPHead> {

    private let limit: NIOHTTPDecompression.DecompressionLimit
    private var processor: NIOSingleStepByteToMessageProcessor<HTTPDecompressionDecoder>?

    init(limit: NIOHTTPDecompression.DecompressionLimit) {
        self.limit = limit
        self.processor = nil
    }
}

extension NIOHTTPRequestDecompressor {
    public typealias InboundIn = HTTPServerRequestPart
    public typealias InboundOut = HTTPServerRequestPart
    public typealias OutboundIn = HTTPServerResponsePart
    public typealias OutboundOut = HTTPServerResponsePart

    public func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        self.decompressor.channelRead(context: context, part: Self.unwrapInboundIn(data))
    }
}

extension NIOHTTPResponseDecompressor {
    public typealias InboundIn = HTTPClientResponsePart
    public typealias InboundOut = HTTPClientResponsePart
    public typealias OutboundIn = HTTPClientRequestPart
    public typealias OutboundOut = HTTPClientRequestPart

    public func write(context: ChannelHandlerContext, data: NIOAny, promise: EventLoopPromise<Void>?) {
        let request = self.unwrapOutboundIn(data)
        switch request {
        case .head(var head):
            if head.headers.contains(name: "Accept-Encoding") {
                context.write(data, promise: promise)
            } else {
                head.headers.replaceOrAdd(name: "Accept-Encoding", value: "deflate, gzip")
                context.write(self.wrapOutboundOut(.head(head)), promise: promise)
            }

        default:
            context.write(data, promise: promise)
        }
    }

    public func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        self.decompressor.channelRead(context: context, part: Self.unwrapInboundIn(data))
    }
}

extension HTTPDecompressionDecoder {
    typealias InboundOut = ByteBuffer

    func decode(buffer: inout ByteBuffer) throws -> ByteBuffer? {
        guard !self.complete, buffer.readableBytes > 0 else {
            return nil
        }

        let compressedLength = self.compressedLength + buffer.readableBytes
        var output = self.allocator.buffer(capacity: 16384)
        let readableBytesBefore = buffer.readableBytes
        let result = try self.decompressor.decompress(
            part: &buffer,
            buffer: &output,
            compressedLength: compressedLength
        )
        self.compressedLength += readableBytesBefore - buffer.readableBytes
        if result.complete {
            self.complete = true
        }
        return output
    }

    func decodeLast(buffer: inout ByteBuffer, seenEOF: Bool) throws -> ByteBuffer? {
        if let output = try self.decode(buffer: &buffer) {
            return output
        }
        if !self.complete {
            throw NIOHTTPDecompression.ExtraDecompressionError.truncatedData
        }
        return nil
    }
}

extension Decompressor {
    typealias Inbound = HTTPPart<InboundHead, ByteBuffer>

    func channelRead(context: ChannelHandlerContext, part: Inbound) {
        switch part {
        case .head(let head):
            let contentType = head.headers[canonicalForm: "Content-Encoding"].first?.lowercased()
            let algorithm = NIOHTTPDecompression.CompressionAlgorithm(header: contentType)

            do {
                if algorithm != nil {
                    let decoder = try HTTPDecompressionDecoder(
                        limit: self.limit,
                        allocator: context.channel.allocator
                    )
                    self.processor = NIOSingleStepByteToMessageProcessor(decoder)
                }

                context.fireChannelRead(NIOAny(part))
            } catch {
                context.fireErrorCaught(error)
            }

        case .body(let buffer):
            guard let processor = self.processor else {
                context.fireChannelRead(NIOAny(part))
                return
            }

            do {
                try processor.process(buffer: buffer) { output in
                    context.fireChannelRead(NIOAny(Inbound.body(output)))
                }

                if processor.unprocessedBytes > 0 {
                    context.fireErrorCaught(NIOHTTPDecompression.ExtraDecompressionError.invalidTrailingData)
                }
            } catch {
                context.fireErrorCaught(error)
            }

        case .end:
            if let processor = self.processor {
                self.processor = nil

                do {
                    try processor.finishProcessing(seenEOF: true) { output in
                        context.fireChannelRead(NIOAny(Inbound.body(output)))
                    }
                } catch {
                    context.fireErrorCaught(error)
                }
            }
            context.fireChannelRead(NIOAny(part))
        }
    }
}
