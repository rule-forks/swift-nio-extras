// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2017-2021 Apple Inc. and the SwiftNIO project authors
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

extension StringProtocol {
    func startsWithExactly<S: StringProtocol>(_ prefix: S) -> Bool {
        self.utf8.starts(with: prefix.utf8)
    }
}

private func qValueFromHeader<S: StringProtocol>(_ text: S) -> Float {
    let headerParts = text.split(separator: ";", maxSplits: 1, omittingEmptySubsequences: false)
    guard headerParts.count > 1 && headerParts[1].count > 0 else {
        return 1
    }

    let qParts = headerParts[1].split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)

    guard qParts.count > 1 else { return 0 }

    guard let qChar = qParts[0].utf8.first, qParts[0].utf8.count == 1 else { return 0 }
    guard qChar == UInt8(ascii: "q") || qChar == UInt8(ascii: "Q") else { return 0 }

    let qValue = Float(qParts[1]) ?? 0
    if qValue < 0 || qValue > 1 || qValue.isNaN {
        return 0
    }
    return qValue
}

public final class HTTPResponseCompressor: ChannelDuplexHandler, RemovableChannelHandler {
    public typealias InboundIn = HTTPServerRequestPart
    public typealias InboundOut = HTTPServerRequestPart
    public typealias OutboundIn = HTTPServerResponsePart
    public typealias OutboundOut = HTTPServerResponsePart

    public typealias ResponseCompressionPredicate = (
        _ responseHeaders: inout HTTPResponseHead,
        _ isCompressionSupported: Bool
    ) -> CompressionIntent

    public struct CompressionIntent: Sendable, Hashable {
        enum RawValue {
            case compressIfPossible
            case doNotCompress
        }

        let rawValue: RawValue

        init(_ rawValue: RawValue) {
            self.rawValue = rawValue
        }

        public static let compressIfPossible = CompressionIntent(.compressIfPossible)
        public static let doNotCompress = CompressionIntent(.doNotCompress)
    }

    public enum CompressionError: Error {
        case uncompressedWritesPending
        case noDataToWrite
    }

    private let compressor: NIOCompression.Compressor

    private var acceptQueue = CircularBuffer<[Substring]>(initialCapacity: 8)

    private var pendingResponse = PartialHTTPResponse(bodyBuffer: ByteBuffer())
    private var pendingWritePromise: EventLoopPromise<Void>?

    private let initialByteBufferCapacity: Int
    private let responseCompressionPredicate: ResponseCompressionPredicate?

    public convenience init(initialByteBufferCapacity: Int = 1024) {
        self.init(initialByteBufferCapacity: initialByteBufferCapacity, responseCompressionPredicate: nil)
    }

    public init(
        initialByteBufferCapacity: Int = 1024,
        responseCompressionPredicate: ResponseCompressionPredicate? = nil
    ) {
        self.initialByteBufferCapacity = initialByteBufferCapacity
        self.responseCompressionPredicate = responseCompressionPredicate
        self.compressor = NIOCompression.Compressor()
    }

    public func handlerAdded(context: ChannelHandlerContext) {
        pendingResponse = PartialHTTPResponse(
            bodyBuffer: context.channel.allocator.buffer(capacity: initialByteBufferCapacity)
        )
        pendingWritePromise = context.eventLoop.makePromise()
    }

    public func handlerRemoved(context: ChannelHandlerContext) {
        pendingWritePromise?.fail(CompressionError.uncompressedWritesPending)
        compressor.shutdownIfActive()
    }

    public func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        if case .head(let requestHead) = unwrapInboundIn(data) {
            acceptQueue.append(requestHead.headers[canonicalForm: "accept-encoding"])
        }

        context.fireChannelRead(data)
    }

    public func write(context: ChannelHandlerContext, data: NIOAny, promise: EventLoopPromise<Void>?) {
        let httpData = unwrapOutboundIn(data)
        switch httpData {
        case .head(var responseHead):
            let algorithm = compressionAlgorithm()
            let requestSupportsCompression = algorithm != nil && responseHead.status.mayHaveResponseBody

            let predicateCompressionIntent =
                responseCompressionPredicate?(&responseHead, requestSupportsCompression) ?? .compressIfPossible

            guard let algorithm, requestSupportsCompression, predicateCompressionIntent == .compressIfPossible else {
                context.write(wrapOutboundOut(.head(responseHead)), promise: promise)
                return
            }

            responseHead.headers.replaceOrAdd(name: "Content-Encoding", value: algorithm.description)

            compressor.initialize(encoding: algorithm)
            pendingResponse.bufferResponseHead(responseHead)
            pendingWritePromise?.futureResult.cascade(to: promise)

        case .body(let body):
            if compressor.isActive {
                pendingResponse.bufferBodyPart(body)
                pendingWritePromise?.futureResult.cascade(to: promise)
            } else {
                context.write(data, promise: promise)
            }

        case .end:
            guard compressor.isActive else {
                context.write(data, promise: promise)
                return
            }

            pendingResponse.bufferResponseEnd(httpData)
            pendingWritePromise?.futureResult.cascade(to: promise)
            emitPendingWrites(context: context)
            compressor.shutdown()
        }
    }

    public func flush(context: ChannelHandlerContext) {
        emitPendingWrites(context: context)
        context.flush()
    }

    private func compressionAlgorithm() -> NIOCompression.Algorithm? {
        let acceptHeaders = acceptQueue.removeFirst()

        var gzipQValue: Float = -1
        var deflateQValue: Float = -1
        var anyQValue: Float = -1

        for acceptHeader in acceptHeaders {
            if acceptHeader.startsWithExactly("gzip") || acceptHeader.startsWithExactly("x-gzip") {
                gzipQValue = qValueFromHeader(acceptHeader)
            } else if acceptHeader.startsWithExactly("deflate") {
                deflateQValue = qValueFromHeader(acceptHeader)
            } else if acceptHeader.startsWithExactly("*") {
                anyQValue = qValueFromHeader(acceptHeader)
            }
        }

        if gzipQValue > 0 || deflateQValue > 0 {
            return gzipQValue > deflateQValue ? .gzip : .deflate
        } else if anyQValue > 0 {
            return .gzip
        }

        return nil
    }

    private func emitPendingWrites(context: ChannelHandlerContext) {
        let writesToEmit = pendingResponse.flush(compressor: compressor, allocator: context.channel.allocator)
        var pendingPromise = pendingWritePromise

        if let writeHead = writesToEmit.0 {
            context.write(wrapOutboundOut(.head(writeHead)), promise: pendingPromise)
            pendingPromise = nil
        }

        if let writeBody = writesToEmit.1 {
            context.write(wrapOutboundOut(.body(.byteBuffer(writeBody))), promise: pendingPromise)
            pendingPromise = nil
        }

        if let writeEnd = writesToEmit.2 {
            context.write(wrapOutboundOut(writeEnd), promise: pendingPromise)
            pendingPromise = nil
        }

        if let stillPendingPromise = pendingPromise {
            stillPendingPromise.fail(CompressionError.noDataToWrite)
        }

        pendingWritePromise = context.eventLoop.makePromise()
    }
}

@available(*, unavailable)
extension HTTPResponseCompressor: Sendable {}

private struct PartialHTTPResponse {
    var head: HTTPResponseHead?
    var body: ByteBuffer
    var end: HTTPServerResponsePart?
    private let initialBufferSize: Int

    var isCompleteResponse: Bool {
        head != nil && end != nil
    }

    var mustFlush: Bool {
        end != nil
    }

    init(bodyBuffer: ByteBuffer) {
        body = bodyBuffer
        initialBufferSize = bodyBuffer.capacity
    }

    mutating func bufferResponseHead(_ head: HTTPResponseHead) {
        precondition(self.head == nil)
        self.head = head
    }

    mutating func bufferBodyPart(_ bodyPart: IOData) {
        switch bodyPart {
        case .byteBuffer(var buffer):
            body.writeBuffer(&buffer)

        case .fileRegion:
            fatalError("Cannot currently compress file regions")
        }
    }

    mutating func bufferResponseEnd(_ end: HTTPServerResponsePart) {
        precondition(self.end == nil)
        guard case .end = end else {
            fatalError("Buffering wrong entity type: \(end)")
        }
        self.end = end
    }

    private mutating func clear() {
        head = nil
        end = nil
        body.clear()
        body.reserveCapacity(initialBufferSize)
    }

    mutating func flush(
        compressor: NIOCompression.Compressor,
        allocator: ByteBufferAllocator
    ) -> (HTTPResponseHead?, ByteBuffer?, HTTPServerResponsePart?) {
        var outputBody: ByteBuffer? = nil
        if self.body.readableBytes > 0 || mustFlush {
            let compressedBody = compressor.compress(inputBuffer: &self.body, allocator: allocator, finalise: mustFlush)
            if isCompleteResponse {
                head?.headers.remove(name: "transfer-encoding")
                head?.headers.replaceOrAdd(name: "content-length", value: "\(compressedBody.readableBytes)")
            } else if head?.status.mayHaveResponseBody == true {
                head?.headers.remove(name: "content-length")
                head?.headers.replaceOrAdd(name: "transfer-encoding", value: "chunked")
            }
            outputBody = compressedBody
        }

        let response = (head, outputBody, end)
        clear()
        return response
    }
}
