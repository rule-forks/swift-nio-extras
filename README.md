# swift-nio-extras

A fork of [apple/swift-nio-extras](https://github.com/apple/swift-nio-extras) 1.35.6: its API over rule.codes' packages. Not affiliated with apple.

The original is the work of apple, under the Apache 2.0 licence, and is available at the link above. Its code in this fork keeps that licence and its notice (`LICENSE-APACHE` and `NOTICE`). rule.codes' own code is under the AGPL 3.0 only, so the package as a whole is under the AGPL 3.0 (`LICENSE`), or under the [commercial licence](https://rule.codes/licence), which is not on sale yet.

This fork is in preparation. It stands on rule.codes' forks of [swift-nio](https://github.com/rule-forks/swift-nio), swift-nio-http2, swift-nio-ssl and the other packages beneath it; its own code is still Apple's, as the list below says. It takes Apple's swift-certificates, swift-crypto and swift-asn1 themselves.

This package declares version 27 for each Apple platform, because the packages below it do. A package that uses it on Apple's platforms must declare them too, or SwiftPM refuses the build:

```swift
platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
```

## Use it in place of the original

```swift
// The original
.package(url: "https://github.com/apple/swift-nio-extras", from: "1.35.6")
.product(name: "NIOExtras", package: "swift-nio-extras")

// This fork
.package(url: "https://github.com/rule-forks/swift-nio-extras", branch: "main")
.product(name: "NIOExtras", package: "swift-nio-extras")
```

The `package:` names of this package stay. Where another dependency still takes an original, the root package also sets a mirror, for the address as that dependency writes it:

```sh
swift package config set-mirror --original https://github.com/apple/swift-nio-extras --mirror https://github.com/rule-forks/swift-nio-extras
swift package config set-mirror --original https://github.com/apple/swift-nio-extras.git --mirror https://github.com/rule-forks/swift-nio-extras
swift package config set-mirror --original https://github.com/apple/swift-nio --mirror https://github.com/rule-forks/swift-nio
swift package config set-mirror --original https://github.com/apple/swift-nio.git --mirror https://github.com/rule-forks/swift-nio
swift package config set-mirror --original https://github.com/apple/swift-nio-http2 --mirror https://github.com/rule-forks/swift-nio-http2
swift package config set-mirror --original https://github.com/apple/swift-nio-http2.git --mirror https://github.com/rule-forks/swift-nio-http2
swift package config set-mirror --original https://github.com/apple/swift-nio-ssl --mirror https://github.com/rule-forks/swift-nio-ssl
swift package config set-mirror --original https://github.com/apple/swift-nio-ssl.git --mirror https://github.com/rule-forks/swift-nio-ssl
swift package config set-mirror --original https://github.com/apple/swift-http-types --mirror https://github.com/rule-forks/swift-http-types
swift package config set-mirror --original https://github.com/apple/swift-http-types.git --mirror https://github.com/rule-forks/swift-http-types
swift package config set-mirror --original https://github.com/apple/swift-log --mirror https://github.com/rule-forks/swift-log
swift package config set-mirror --original https://github.com/apple/swift-log.git --mirror https://github.com/rule-forks/swift-log
swift package config set-mirror --original https://github.com/swift-server/swift-service-lifecycle --mirror https://github.com/rule-forks/swift-server-swift-service-lifecycle
swift package config set-mirror --original https://github.com/swift-server/swift-service-lifecycle.git --mirror https://github.com/rule-forks/swift-server-swift-service-lifecycle
```

## What is kept from swift-nio-extras 1.35.6

All of the original's code is kept for now.

- `Sources/NIOExtras`: NIO's channel handlers, frame decoders, quiescing and PCAP writing; each is still to be compared with rule.codes' packages
- `Sources/NIOHTTPCompression`: Apple's handlers and their use of zlib, until rule.codes' gzip takes its place
- `Sources/CNIOExtrasZlib`: the C shim over zlib, which the handlers and tests of compression use
- `Sources/NIOSOCKS`: SOCKS5; rule.codes has no package for it
- `Sources/NIOHTTPTypes`: NIO's channel part types over swift-http-types
- `Sources/NIOHTTPTypesHTTP1`: the conversions between NIO's HTTP/1 types and swift-http-types
- `Sources/NIOHTTPTypesHTTP2`: the conversions between NIO's HTTP/2 frames and swift-http-types
- `Sources/NIOResumableUpload`: the server side of resumable upload; rule.codes has no package for it
- `Sources/NIOHTTPResponsiveness`: Apple's handlers that measure responsiveness
- `Sources/NIOCertificateReloading`: NIO's handling of certificates as Apple's X509 types
- `Sources/NIOCertificateHelpers`: helpers over Apple's X509 types and NIOSSL
- `Sources/NIONFS3`: NFS version 3; rule.codes has no package for it
- `Sources/HTTPServerWithQuiescingDemo`: Apple's example program
- `Sources/NIOExtrasPerformanceTester`: Apple's load for measuring speed
- `Sources/NIOResumableUploadDemo`: Apple's example program
- `Sources/NIOSOCKSClient`: Apple's example program
- `Sources/NIOWritePCAPDemo`: Apple's example program
- `Sources/NIOWritePartialPCAPDemo`: Apple's example program

## Notice

The sources that come from apple/swift-nio-extras stay under the Apache License 2.0 (`LICENSE-APACHE`, `NOTICE`). What rule.codes wrote is under the AGPL 3.0 only (`LICENSE`) or the commercial licence (`LICENSE-COMMERCIAL.md`).

---

The original's README follows.

# NIOExtras

NIOExtras is a good place for code that is related to NIO but not core. It can also be used to incubate APIs for tasks that are possible with core-NIO but are cumbersome today.

What makes a good contribution to NIOExtras?

- a protocol encoder/decoder pair (also called "codec") that is often used but is small enough so it doesn't need its own repository
- a helper to achieve a task that is harder-than-necessary to achieve with core-NIO

## Code Quality / Stability

All code will go through code review like in the other repositories related to the SwiftNIO project.

`swift-nio-extras` part of the SwiftNIO 2 family of repositories and depends on the following:

- [`swift-nio`](https://github.com/apple/swift-nio), version 2.30.0 or better.
- Swift 6.2
- `zlib` and its development headers installed on the system. But don't worry, you'll find `zlib` on pretty much any UNIX system that can compile any sort of code.

To depend on `swift-nio-extras`, put the following in the `dependencies` of your `Package.swift`:

```swift
.package(url: "https://github.com/apple/swift-nio-extras.git", from: "1.0.0"),
```

### Support for older Swift versions

The most recent versions of SwiftNIO Extras support Swift 6.2 and newer. The minimum Swift version supported by SwiftNIO Extras releases are detailed below:

SwiftNIO Extras     | Minimum Swift Version
--------------------|----------------------
`1.0.0 ..< 1.10.0`  | 5.0
`1.10.0 ..< 1.11.0` | 5.2
`1.11.0 ..< 1.14.0` | 5.4
`1.14.0 ..< 1.19.0` | 5.5.2
`1.19.0 ..< 1.20.0` | 5.6
`1.20.0 ..< 1.23.0` | 5.7.1
`1.23.0 ..< 1.27.0` | 5.8
`1.27.0 ..< 1.30.0` | 5.10
`1.30.0 ..< 1.34.0` | 6.0
`1.34.0 ..< 1.36.0` | 6.1
`1.36.0 ..<`        | 6.2

On the [`nio-extras-0.1`](https://github.com/apple/swift-nio-extras/tree/nio-extras-0.1) branch, you can find the `swift-nio-extras` version for the SwiftNIO 1 family. It requires Swift 4.1 or better.

## Current Contents

- [`QuiescingHelper`](Sources/NIOExtras/QuiescingHelper.swift): Helps to quiesce
  a server by notifying user code when all previously open connections have closed.
- [`LineBasedFrameDecoder`](Sources/NIOExtras/LineBasedFrameDecoder.swift) Splits incoming `ByteBuffer`s on line endings.
- [`FixedLengthFrameDecoder`](Sources/NIOExtras/FixedLengthFrameDecoder.swift) Splits incoming `ByteBuffer`s by a fixed number of bytes.
- [`LengthFieldBasedFrameDecoder`](Sources/NIOExtras/LengthFieldBasedFrameDecoder.swift) Splits incoming `ByteBuffer`s by a number of bytes specified in a fixed length header contained within the buffer.
- [`LengthFieldPrepender`](Sources/NIOExtras/LengthFieldPrepender.swift) Prepends the number of bytes to outgoing `ByteBuffer`s as a fixed length header. Can be used in a codec pair with the `LengthFieldBasedFrameDecoder`.
- [`RequestResponseHandler`](Sources/NIOExtras/RequestResponseHandler.swift) Matches a request and a promise with the corresponding response.
- [`HTTPResponseCompressor`](Sources/NIOHTTPCompression/HTTPResponseCompressor.swift) Compresses the body of every HTTP/1 response message.
- [`DebugInboundsEventHandler`](Sources/NIOExtras/DebugInboundEventsHandler.swift) Prints out all inbound events that travel through the `ChannelPipeline`.
- [`DebugOutboundsEventHandler`](Sources/NIOExtras/DebugOutboundEventsHandler.swift) Prints out all outbound events that travel through the `ChannelPipeline`.
- [`WritePCAPHandler`](Sources/NIOExtras/WritePCAPHandler.swift) A `ChannelHandler` that writes `.pcap` containing the traffic of the `ChannelPipeline` that you can inspect with Wireshark/tcpdump.
- [`HTTP1ToHTTPClientCodec`](Sources/NIOHTTPTypesHTTP1/HTTP1ToHTTPCodec.swift) A `ChannelHandler` that translates HTTP/1 messages into shared HTTP types for the client side.
- [`HTTP1ToHTTPServerCodec`](Sources/NIOHTTPTypesHTTP1/HTTP1ToHTTPCodec.swift) A `ChannelHandler` that translates HTTP/1 messages into shared HTTP types for the server side.
- [`HTTPToHTTP1ClientCodec`](Sources/NIOHTTPTypesHTTP1/HTTPToHTTP1Codec.swift) A `ChannelHandler` that translates shared HTTP types into HTTP/1 messages for the client side for compatibility purposes.
- [`HTTPToHTTP1ServerCodec`](Sources/NIOHTTPTypesHTTP1/HTTPToHTTP1Codec.swift) A `ChannelHandler` that translates shared HTTP types into HTTP/1 messages for the server side for compatibility purposes.
- [`HTTP2FramePayloadToHTTPClientCodec`](Sources/NIOHTTPTypesHTTP2/HTTP2ToHTTPCodec.swift) A `ChannelHandler` that translates HTTP/2 concepts into shared HTTP types for the client side.
- [`HTTP2FramePayloadToHTTPServerCodec`](Sources/NIOHTTPTypesHTTP2/HTTP2ToHTTPCodec.swift) A `ChannelHandler` that translates HTTP/2 concepts into shared HTTP types for the server side.
- [`HTTPResumableUploadHandler`](Sources/NIOResumableUpload/HTTPResumableUploadHandler.swift) A `ChannelHandler` that translates HTTP resumable uploads to regular uploads.
- [`HTTPDrippingDownloadHandler`](Sources/NIOHTTPResponsiveness/HTTPDrippingDownloadHandler.swift) A `ChannelHandler` that sends a configurable stream of zeroes to a client.
- [`HTTPReceiveDiscardHandler`](Sources/NIOHTTPResponsiveness/HTTPReceiveDiscardHandler.swift) A `ChannelHandler` that receives arbitrary bytes from a client and discards them.
