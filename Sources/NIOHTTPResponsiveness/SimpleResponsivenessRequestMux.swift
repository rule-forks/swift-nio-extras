// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2024 Apple Inc. and the SwiftNIO project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftNIO project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule.codes.

import HTTPTypes
import NIOCore
import NIOHTTPTypes

public final class SimpleResponsivenessRequestMux: ChannelInboundHandler {

    private let responsivenessConfigBuffer: ByteBuffer

    private var forwardOtherRequests: Bool

    public init(responsivenessConfigBuffer: ByteBuffer) {
        self.responsivenessConfigBuffer = responsivenessConfigBuffer
        self.forwardOtherRequests = false
    }

    public init(responsivenessConfigBuffer: ByteBuffer, forwardOtherRequests: Bool) {
        self.responsivenessConfigBuffer = responsivenessConfigBuffer
        self.forwardOtherRequests = forwardOtherRequests
    }
}

@available(*, unavailable)
extension SimpleResponsivenessRequestMux: Sendable {}

extension SimpleResponsivenessRequestMux {

    public typealias InboundIn = HTTPRequestPart
    public typealias OutboundOut = HTTPResponsePart

    private static let notFoundBody = ByteBuffer(string: "Not Found")

    public func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        do {
            if case .head(let request) = self.unwrapInboundIn(data) {
                guard let path = request.path else {
                    self.writeSimpleResponse(
                        context: context,
                        status: .notFound,
                        body: SimpleResponsivenessRequestMux.notFoundBody
                    )
                    return
                }

                let target = path.utf8.drop { $0 == UInt8(ascii: "?") }
                let firstPathComponent = target.prefix { $0 != UInt8(ascii: "?") }
                let query = target[firstPathComponent.endIndex...].dropFirst()
                let queryArgsString = query.isEmpty ? nil : query

                var uriComponentIterator = firstPathComponent.split(
                    separator: UInt8(ascii: "/"),
                    maxSplits: 3,
                    omittingEmptySubsequences: false
                ).lazy.map(Substring.init).makeIterator()

                switch (
                    request.method, uriComponentIterator.next(), uriComponentIterator.next(),
                    uriComponentIterator.next(), uriComponentIterator.next().flatMap { Int($0) }
                ) {
                case (.get, .some(""), .some("responsiveness"), .none, .none):
                    self.writeSimpleResponse(
                        context: context,
                        status: .ok,
                        body: self.responsivenessConfigBuffer
                    )

                case (.get, .some(""), .some("responsiveness"), .some("download"), .some(let size)):
                    try context.pipeline.syncOperations.addHandler(
                        HTTPDrippingDownloadHandler(count: 1, size: size),
                        position: .after(self)
                    )

                case (.post, .some(""), .some("responsiveness"), .some("upload"), .none):
                    var expectation: Int?
                    if let lengthHeaderValue = request.headerFields[.contentLength] {
                        if let expectedLength = Int(lengthHeaderValue) {
                            expectation = expectedLength
                        }
                    }
                    try context.pipeline.syncOperations.addHandler(
                        HTTPReceiveDiscardHandler(expectation: expectation),
                        position: .after(self)
                    )

                case (_, .some(""), .some("drip"), .none, .none):
                    if let queryArgsString {
                        guard let handler = HTTPDrippingDownloadHandler(queryArgsString: queryArgsString) else {
                            self.writeSimpleResponse(context: context, status: .badRequest, body: .init())
                            return
                        }
                        try context.pipeline.syncOperations.addHandler(handler, position: .after(self))
                    } else {
                        try context.pipeline.syncOperations.addHandler(
                            HTTPDrippingDownloadHandler(),
                            position: .after(self)
                        )
                    }

                default:
                    if !self.forwardOtherRequests {
                        self.writeSimpleResponse(
                            context: context,
                            status: .notFound,
                            body: SimpleResponsivenessRequestMux.notFoundBody
                        )
                        return
                    }
                }
            }

            context.fireChannelRead(data)
        } catch {
            self.writeSimpleResponse(
                context: context,
                status: .internalServerError,
                body: ByteBuffer()
            )
        }
    }

    private func writeSimpleResponse(
        context: ChannelHandlerContext,
        status: HTTPResponse.Status,
        body: ByteBuffer
    ) {
        let bodyLen = body.readableBytes
        let responseHead = HTTPResponse(
            status: status,
            headerFields: HTTPFields(dictionaryLiteral: (.contentLength, "\(bodyLen)"))
        )
        context.write(self.wrapOutboundOut(.head(responseHead)), promise: nil)
        context.write(self.wrapOutboundOut(.body(body)), promise: nil)
        context.writeAndFlush(self.wrapOutboundOut(.end(nil)), promise: nil)
    }
}
