// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2023-2024 Apple Inc. and the SwiftNIO project authors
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
import NIOHTTPTypes
import Synchronization

final class HTTPResumableUploadChannel: Channel, ChannelCore, @unchecked Sendable {

    let upload: HTTPResumableUpload.SendableView

    let allocator: ByteBufferAllocator

    private let closePromise: EventLoopPromise<Void>

    private var _pipeline: ChannelPipeline?

    private let _isActiveAtomic = Atomic(true)

    let eventLoop: EventLoop

    private var autoRead: NIOLoopBound<Bool>

    init(
        upload: HTTPResumableUpload.SendableView,
        parent: Channel,
        channelConfigurator: (Channel) -> Void
    ) {
        precondition(upload.eventLoop === parent.eventLoop)
        self.upload = upload
        self.allocator = parent.allocator
        self.closePromise = parent.eventLoop.makePromise()
        self.eventLoop = parent.eventLoop
        let autoRead = try? parent.requiredSyncOptions.getOption(ChannelOptions.autoRead)
        self.autoRead = NIOLoopBound(autoRead ?? false, eventLoop: eventLoop)
        self._pipeline = ChannelPipeline(channel: self)
        channelConfigurator(self)
    }
}

extension HTTPResumableUploadChannel {
    private struct SynchronousOptions: NIOSynchronousChannelOptions {
        private let channel: HTTPResumableUploadChannel

        init(channel: HTTPResumableUploadChannel) {
            self.channel = channel
        }

        func setOption<Option: ChannelOption>(_ option: Option, value: Option.Value) throws {
            try self.channel.setOption0(option, value: value)
        }

        func getOption<Option: ChannelOption>(_ option: Option) throws -> Option.Value {
            try self.channel.getOption0(option)
        }
    }

    var syncOptions: NIOSynchronousChannelOptions? {
        SynchronousOptions(channel: self)
    }
}

extension HTTPResumableUploadChannel {
    func start() {
        self.eventLoop.preconditionInEventLoop()
        self.pipeline.fireChannelRegistered()
        self.pipeline.fireChannelActive()
    }

    func receive(_ part: HTTPRequestPart) {
        self.eventLoop.preconditionInEventLoop()
        self.pipeline.fireChannelRead(part)
    }

    func receiveComplete() {
        self.eventLoop.preconditionInEventLoop()
        self.pipeline.fireChannelReadComplete()

        if self.autoRead.value {
            self.pipeline.read()
        }
    }

    func writabilityChanged() {
        self.eventLoop.preconditionInEventLoop()
        self.pipeline.fireChannelWritabilityChanged()
    }

    func end(error: Error?) {
        self.eventLoop.preconditionInEventLoop()
        if let error {
            self.pipeline.fireErrorCaught(error)
        }
        self._isActiveAtomic.store(false, ordering: .relaxed)
        self.pipeline.fireChannelInactive()
        self.pipeline.fireChannelUnregistered()
        self.eventLoop.execute {
            self.removeHandlers(pipeline: self.pipeline)
            self.closePromise.succeed()
        }
    }
}

extension HTTPResumableUploadChannel {

    var closeFuture: EventLoopFuture<Void> {
        self.closePromise.futureResult
    }

    var pipeline: ChannelPipeline {
        guard let pipeline = self._pipeline else { preconditionFailure("the pipeline is set in init") }
        return pipeline
    }

    var localAddress: SocketAddress? {
        self.parent?.localAddress
    }

    var remoteAddress: SocketAddress? {
        self.parent?.remoteAddress
    }

    var parent: Channel? {
        self.upload.parentChannel
    }

    var isWritable: Bool {
        self.parent?.isWritable ?? false
    }

    var isActive: Bool {
        self._isActiveAtomic.load(ordering: .relaxed)
    }

    var _channelCore: ChannelCore {
        self
    }

    func setOption<Option>(_ option: Option, value: Option.Value) -> EventLoopFuture<Void> where Option: ChannelOption {
        guard self.eventLoop.inEventLoop else {
            return self.eventLoop.submit { try self.setOption0(option, value: value) }
        }
        do {
            return try self.eventLoop.makeSucceededFuture(self.setOption0(option, value: value))
        } catch {
            return self.eventLoop.makeFailedFuture(error)
        }
    }

    func getOption<Option>(_ option: Option) -> EventLoopFuture<Option.Value> where Option: ChannelOption {
        guard self.eventLoop.inEventLoop else {
            return self.eventLoop.submit { try self.getOption0(option) }
        }
        do {
            return try self.eventLoop.makeSucceededFuture(self.getOption0(option))
        } catch {
            return self.eventLoop.makeFailedFuture(error)
        }
    }

    private func setOption0<Option: ChannelOption>(_ option: Option, value: Option.Value) throws {
        self.eventLoop.preconditionInEventLoop()

        switch option {
        case _ as ChannelOptions.Types.AutoReadOption:
            guard let value = value as? Bool else { preconditionFailure("the value of autoRead is a Bool") }
            self.autoRead.value = value

        default:
            guard let parent = self.parent else { throw HTTPResumableUploadError.parentNotPresent }
            try parent.requiredSyncOptions.setOption(option, value: value)
        }
    }

    private func getOption0<Option: ChannelOption>(_ option: Option) throws -> Option.Value {
        self.eventLoop.preconditionInEventLoop()

        switch option {
        case _ as ChannelOptions.Types.AutoReadOption:
            guard let value = self.autoRead.value as? Option.Value else { preconditionFailure("the value of autoRead is a Bool") }
            return value

        default:
            guard let parent = self.parent else { throw HTTPResumableUploadError.parentNotPresent }
            return try parent.requiredSyncOptions.getOption(option)
        }
    }

    func localAddress0() throws -> SocketAddress {
        fatalError()
    }

    func remoteAddress0() throws -> SocketAddress {
        fatalError()
    }

    func register0(promise: EventLoopPromise<Void>?) {
        fatalError()
    }

    func bind0(to address: SocketAddress, promise: EventLoopPromise<Void>?) {
        fatalError()
    }

    func connect0(to address: SocketAddress, promise: EventLoopPromise<Void>?) {
        fatalError()
    }

    func write0(_ data: NIOAny, promise: EventLoopPromise<Void>?) {
        self.upload.assertingCorrectEventLoop.write(unwrapData(data), promise: promise)
    }

    func flush0() {
        self.upload.assertingCorrectEventLoop.flush()
    }

    func read0() {
        self.upload.assertingCorrectEventLoop.read()
    }

    func close0(error: Error, mode: CloseMode, promise: EventLoopPromise<Void>?) {
        self.upload.assertingCorrectEventLoop.close(mode: mode, promise: promise)
    }

    func triggerUserOutboundEvent0(_ event: Any, promise: EventLoopPromise<Void>?) {
    }

    func channelRead0(_ data: NIOAny) {
    }

    func errorCaught0(error: Error) {
    }
}

extension Channel {
    fileprivate var requiredSyncOptions: any NIOSynchronousChannelOptions {
        guard let options = self.syncOptions else { preconditionFailure("the parent channel has no synchronous options") }
        return options
    }
}
