# swift-nio-extras

A fork of [apple/swift-nio-extras](https://github.com/apple/swift-nio-extras) 1.35.6: its API over rule.codes' packages. Not affiliated with apple.

The original is the work of apple, under the Apache 2.0 licence, and is available at the link above. Its code in this fork keeps that licence and its notice (`LICENSE-APACHE` and `NOTICE`). rule.codes' own code is under the AGPL 3.0 only, so the package as a whole is under the AGPL 3.0 (`LICENSE`), or under the [commercial licence](https://rule.codes/licence), which is not on sale yet.

This fork is in preparation. It stands on rule.codes' forks of [swift-nio](https://github.com/rule-forks/swift-nio), swift-nio-http2, swift-nio-ssl and the other packages beneath it; most of its own code is still Apple's, as the list below says. rule.codes' [IETF RFC 9112](https://github.com/rule-codes/ietf-rfc-9112) reads the target of an HTTP/1 request in `NIOHTTPTypesHTTP1`, where Apple's code uses Foundation's `URLComponents`. Four packages that only Apple's own code used are gone: [ietf-rfc-9651](https://github.com/rule-codes/ietf-rfc-9651) reads and writes the structured fields of resumable upload in place of swift-http-structured-headers, [async-sequence](https://github.com/rule-codes/async-sequence) gives the interval of certificate reloading in place of swift-async-algorithms, and the standard library does what swift-atomics and swift-algorithms did. `NIOHTTPCompression` compresses and decompresses with rule.codes' own gzip and zlib ([IETF RFC 1950](https://github.com/rule-codes/ietf-rfc-1950), [1951](https://github.com/rule-codes/ietf-rfc-1951) and [1952](https://github.com/rule-codes/ietf-rfc-1952)), so a program that uses it no longer links zlib for it. It takes Apple's swift-certificates, swift-crypto and swift-asn1 themselves.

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
swift package config set-mirror --original https://github.com/apple/swift-collections --mirror https://github.com/rule-forks/swift-collections
swift package config set-mirror --original https://github.com/apple/swift-collections.git --mirror https://github.com/rule-forks/swift-collections
swift package config set-mirror --original https://github.com/apple/swift-system --mirror https://github.com/rule-forks/swift-system
swift package config set-mirror --original https://github.com/apple/swift-system.git --mirror https://github.com/rule-forks/swift-system
```

## What differs from swift-nio-extras

An `HTTPRequest` made from an `HTTPRequestHead` has a path, which comes from the request target. The path `/path?query`, a target that is only `*`, and the path of `http://example.com/path?query` are the same as with Apple's code. The test of equal input in `Tests/Same Input` gives both packages the same targets, broken ones included, and the same upload requests, responsiveness targets, reload intervals, and compressed messages, whole and damaged. Of a message that it compresses it compares what is read back, never the compressed bytes. Each difference it finds comes from one of these causes:

- input `a target with a scheme and no authority`: the path is the target as it came, so `CONNECT example.com:443` keeps `example.com:443`, where Apple's code takes `example.com` for a scheme and gives the path `443` (RFC 9112 3.2)
- input `a target with an octet that no URI holds there`: a target such as `http://example.com/é`, or one with a `{` in its host, is broken, and the path is the target as it came, where Apple's code escapes the octet and gives the path (RFC 9112 3.2, RFC 3986 2)
- input `an escaped octet beside one that is not escaped`: `http://example.com/%20?a[]=1` keeps its `%20`, where Apple's code escapes it a second time to `%2520` (RFC 3986 2.4)
- input `a parameter of octets that are not base64`: an upload field with such a parameter, as in `?1;a=:A:`, is malformed and is ignored (RFC 9651 4.2.7), where Apple's reads its value and passes over the parameter
- input `a responsiveness target without a path`: a target that is empty or only question marks is answered as any other unknown target, where Apple's `SimpleResponsivenessRequestMux` ends the process
- input `a distance beyond the stated window`: a zlib stream states its window in its header (RFC 1950, 2.2). One that reaches back further is refused, where zlib reads it.
- input `31 or 32 distance codes`: RFC 1951, 3.2.7 allows them, so the stream is read, where zlib refuses it.
- input `a damaged stream cut short`: the damage is named as soon as the bytes read prove it (`inflationError`), where zlib still waits for more input and the handler answers `truncatedData`.
- input `another result before a refusal`: both refuse the damaged stream, and have passed on a different number of its bytes by then.
- input `another message`: both refuse the stream, one for its damage and the other for the limit it also exceeds.

Two more differences are in compression:

- behaviour `NIOHTTPCompression.NIOCompression.Algorithm`: the compressed bytes are not zlib's, and name no operating system in the header of gzip. RFC 1951 leaves the choice of bytes to the compressor, and zlib reads them.
- test `HTTPResponseCompressorTest.testConditionalCompressionEnabled`: it expects the 23 bytes that zlib makes of its body. This package makes 22, which every decompressor reads: RFC 1951 leaves the choice of bytes to the compressor, and zlib never refers back to the first byte of its input.
- test `HTTPResponseCompressorTest.testConditionalCompressionModifiedHeaders`: the same 23 bytes

## What is kept from swift-nio-extras 1.35.6

- `Sources/NIOExtras`: NIO's channel handlers for requests and responses, an HTTP proxy, quiescing and printing events, which are about NIO's channels alone; and the parts named next
- `Sources/NIOExtras/LineBasedFrameDecoder.swift`: rule.codes' `Stream.Lines` leaves out empty lines, and Apple's decoder gives each as an empty frame
- `Sources/NIOExtras/FixedLengthFrameDecoder.swift`, `Sources/NIOExtras/LengthFieldBasedFrameDecoder.swift`, `Sources/NIOExtras/LengthFieldPrepender.swift`: they only cut and join NIO's `ByteBuffer`; rule.codes has no package for frames of a given length
- `Sources/NIOExtras/JSONRPCFraming+ContentLengthHeader.swift`: rule.codes' `json-rpc` holds the messages and not their framing ([rule-codes/Issues#454](https://github.com/rule-codes/Issues/issues/454))
- `Sources/NIOExtras/WritePCAPHandler.swift`, `Sources/NIOExtras/PCAPRingBuffer.swift`: rule.codes has no package for the pcap format and no whole IPv4 header; its TCP and IPv6 headers are written octet by octet into a collection of `Byte`, which a `ByteBuffer` is not ([rule-codes/Issues#452](https://github.com/rule-codes/Issues/issues/452))
- `Sources/NIOHTTPCompression/HTTPCompression.swift`: Apple's algorithms and errors for compression
- `Sources/NIOHTTPCompression/HTTPDecompression.swift`: Apple's limits and errors for decompression
- `Sources/NIOHTTPCompression/HTTPDecompressor.swift`: NIO's handlers that read a compressed message
- `Sources/NIOHTTPCompression/HTTPRequestCompressor.swift`: NIO's handler that compresses a request
- `Sources/NIOHTTPCompression/HTTPResponseCompressor.swift`: NIO's handler that compresses a response
- `Sources/CNIOExtrasZlib`: zlib, for the original's tests alone, which call it by this name to check both directions; no product links it
- `Sources/NIOSOCKS`: SOCKS 5; rule.codes has no package for RFC 1928 ([rule-codes/Issues#450](https://github.com/rule-codes/Issues/issues/450))
- `Sources/NIOHTTPTypes`: the parts of a message as NIO's channels pass them, over swift-http-types; there is no engine in it
- `Sources/NIOHTTPTypesHTTP1`: the conversions between NIO's HTTP/1 types and swift-http-types, apart from the request target
- `Sources/NIOHTTPTypesHTTP2`: the conversions between NIO's HTTP/2 frames and swift-http-types; rule.codes' `ietf-rfc-9113` refuses a whole message for a field that Apple's code leaves out or takes, and does not keep how a field is to be indexed
- `Sources/NIOResumableUpload`: the server side of resumable upload; its structured fields are read and written by `ietf-rfc-9651`, and rule.codes has no package for that draft ([rule-codes/Issues#453](https://github.com/rule-codes/Issues/issues/453))
- `Sources/NIOHTTPResponsiveness`: Apple's own test endpoints, with their paths and query names; rule.codes has no package for measuring responsiveness
- `Sources/NIOCertificateReloading`: NIO's handling of certificates as Apple's X509 types; the interval of its reloading is `async-sequence`'s
- `Sources/NIOCertificateHelpers`: helpers over Apple's X509 types and NIOSSL
- `Sources/NIONFS3`: NFS version 3; rule.codes has no package for RFC 1813, nor for XDR and RPC beneath it ([rule-codes/Issues#451](https://github.com/rule-codes/Issues/issues/451))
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
