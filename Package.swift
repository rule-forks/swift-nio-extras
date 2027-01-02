// swift-tools-version:6.4
// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2017-2025 Apple Inc. and the SwiftNIO project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftNIO project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule.codes.

import PackageDescription

import class Foundation.ProcessInfo

let strictConcurrencyDevelopment = false

let strictConcurrencySettings: [SwiftSetting] = {
    var initialSettings: [SwiftSetting] = []

    if strictConcurrencyDevelopment {
        // -warnings-as-errors here is a workaround so that IDE-based development can
        // get tripped up on -require-explicit-sendable.
        initialSettings.append(.unsafeFlags(["-require-explicit-sendable", "-warnings-as-errors"]))
    }

    return initialSettings
}()

let package = Package(
    name: "swift-nio-extras",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [
        .library(name: "NIOExtras", targets: ["NIOExtras"]),
        .library(name: "NIOSOCKS", targets: ["NIOSOCKS"]),
        .library(name: "NIOHTTPCompression", targets: ["NIOHTTPCompression"]),
        .library(name: "NIOHTTPTypes", targets: ["NIOHTTPTypes"]),
        .library(name: "NIOHTTPTypesHTTP1", targets: ["NIOHTTPTypesHTTP1"]),
        .library(name: "NIOHTTPTypesHTTP2", targets: ["NIOHTTPTypesHTTP2"]),
        .library(name: "NIOResumableUpload", targets: ["NIOResumableUpload"]),
        .library(name: "NIOHTTPResponsiveness", targets: ["NIOHTTPResponsiveness"]),
        .library(name: "NIOCertificateReloading", targets: ["NIOCertificateReloading"]),
        .library(name: "NIOCertificateHelpers", targets: ["NIOCertificateHelpers"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-3986", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9112", branch: "main", traits: ["Coder"]),
        .package(url: "https://github.com/rule-forks/swift-nio", branch: "main"),
        .package(url: "https://github.com/rule-forks/swift-nio-http2", branch: "main"),
        .package(url: "https://github.com/rule-forks/swift-http-types", branch: "main"),
        .package(url: "https://github.com/apple/swift-certificates.git", from: "1.14.0"),
        .package(url: "https://github.com/rule-forks/swift-nio-ssl", branch: "main"),
        .package(url: "https://github.com/apple/swift-asn1.git", from: "1.3.1"),
        .package(url: "https://github.com/rule-forks/swift-server-swift-service-lifecycle", branch: "main"),
        .package(url: "https://github.com/rule-codes/async-sequence", branch: "main", traits: ["Clock"]),
        .package(url: "https://github.com/rule-codes/ietf-rfc-9651", branch: "main"),
        .package(url: "https://github.com/rule-forks/swift-log", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1950", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1951", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-1952", branch: "main"),
    ],
    targets: [
        .target(
            name: "NIOExtras",
            dependencies: [
                .product(name: "NIO", package: "swift-nio"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIOHTTPCompression",
            dependencies: [
                .product(name: "Byte", package: "byte"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "IETF RFC 1950", package: "ietf-rfc-1950"),
                .product(name: "IETF RFC 1951", package: "ietf-rfc-1951"),
                .product(name: "IETF RFC 1952", package: "ietf-rfc-1952"),
                .product(name: "NIO", package: "swift-nio"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .executableTarget(
            name: "HTTPServerWithQuiescingDemo",
            dependencies: [
                .target(name: "NIOExtras"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .executableTarget(
            name: "NIOWritePCAPDemo",
            dependencies: [
                .target(name: "NIOExtras"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .executableTarget(
            name: "NIOWritePartialPCAPDemo",
            dependencies: [
                .target(name: "NIOExtras"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .executableTarget(
            name: "NIOExtrasPerformanceTester",
            dependencies: [
                .target(name: "NIOExtras"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
                .product(name: "NIOEmbedded", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIOSOCKS",
            dependencies: [
                .product(name: "NIO", package: "swift-nio"),
                .product(name: "NIOCore", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .executableTarget(
            name: "NIOSOCKSClient",
            dependencies: [
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
                .target(name: "NIOSOCKS"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "CNIOExtrasZlib",
            dependencies: [],
            cSettings: [
                .define("HAVE_HIDDEN"),
                .define("_CRT_SECURE_NO_WARNINGS", .when(platforms: [.windows])),
            ],
            linkerSettings: [
                .linkedLibrary("z", .when(platforms: [.linux, .macOS, .iOS, .tvOS, .watchOS, .visionOS])),
                .linkedLibrary("zlib", .when(platforms: [.windows])),
            ]
        ),
        .testTarget(
            name: "NIOExtrasTests",
            dependencies: [
                .target(name: "NIOExtras"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOEmbedded", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
                .product(name: "NIOTestUtils", package: "swift-nio"),
                .product(name: "NIOConcurrencyHelpers", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .testTarget(
            name: "NIOHTTPCompressionTests",
            dependencies: [
                .target(name: "CNIOExtrasZlib"),
                .target(name: "NIOHTTPCompression"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOEmbedded", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
                .product(name: "NIOConcurrencyHelpers", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .testTarget(
            name: "NIOSOCKSTests",
            dependencies: [
                .target(name: "NIOSOCKS"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOEmbedded", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIONFS3",
            dependencies: [
                .product(name: "NIOCore", package: "swift-nio")
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .testTarget(
            name: "NIONFS3Tests",
            dependencies: [
                .target(name: "NIONFS3"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOEmbedded", package: "swift-nio"),
                .product(name: "NIOTestUtils", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIOHTTPTypes",
            dependencies: [
                .product(name: "HTTPTypes", package: "swift-http-types"),
                .product(name: "NIOCore", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIOHTTPTypesHTTP1",
            dependencies: [
                .target(name: "NIOHTTPTypes"),
                .product(name: "Byte", package: "byte"),
                .product(name: "IETF RFC 3986", package: "ietf-rfc-3986"),
                .product(name: "IETF RFC 9112", package: "ietf-rfc-9112"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIOHTTPTypesHTTP2",
            dependencies: [
                .target(name: "NIOHTTPTypes"),
                .product(name: "NIOHTTP2", package: "swift-nio-http2"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .testTarget(
            name: "NIOHTTPTypesHTTP1Tests",
            dependencies: [
                .target(name: "NIOHTTPTypesHTTP1")
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .testTarget(
            name: "NIOHTTPTypesHTTP2Tests",
            dependencies: [
                .target(name: "NIOHTTPTypesHTTP2")
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIOResumableUpload",
            dependencies: [
                .target(name: "NIOHTTPTypes"),
                .product(name: "HTTPTypes", package: "swift-http-types"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "IETF RFC 9651", package: "ietf-rfc-9651"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .executableTarget(
            name: "NIOResumableUploadDemo",
            dependencies: [
                .target(name: "NIOResumableUpload"),
                .target(name: "NIOHTTPTypesHTTP1"),
                .product(name: "HTTPTypes", package: "swift-http-types"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .testTarget(
            name: "NIOResumableUploadTests",
            dependencies: [
                .target(name: "NIOResumableUpload"),
                .target(name: "NIOHTTPTypes"),
                .target(name: "NIOHTTPTypesHTTP1"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOEmbedded", package: "swift-nio"),
                .product(name: "NIOHTTP1", package: "swift-nio"),
                .product(name: "NIOPosix", package: "swift-nio"),
                .product(name: "HTTPTypes", package: "swift-http-types"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIOHTTPResponsiveness",
            dependencies: [
                .target(name: "NIOHTTPTypes"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "HTTPTypes", package: "swift-http-types"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .testTarget(
            name: "NIOHTTPResponsivenessTests",
            dependencies: [
                .target(name: "NIOHTTPResponsiveness"),
                .target(name: "NIOHTTPTypes"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOEmbedded", package: "swift-nio"),
                .product(name: "HTTPTypes", package: "swift-http-types"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIOCertificateReloading",
            dependencies: [
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOSSL", package: "swift-nio-ssl"),
                .product(name: "X509", package: "swift-certificates"),
                .product(name: "SwiftASN1", package: "swift-asn1"),
                .product(name: "ServiceLifecycle", package: "swift-server-swift-service-lifecycle"),
                .product(name: "Async Sequence Clock", package: "async-sequence"),
                .product(name: "Logging", package: "swift-log"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .testTarget(
            name: "NIOCertificateReloadingTests",
            dependencies: [
                .target(name: "NIOCertificateReloading"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOSSL", package: "swift-nio-ssl"),
                .product(name: "X509", package: "swift-certificates"),
                .product(name: "SwiftASN1", package: "swift-asn1"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .target(
            name: "NIOCertificateHelpers",
            dependencies: [
                .product(name: "NIOSSL", package: "swift-nio-ssl"),
                .product(name: "SwiftASN1", package: "swift-asn1"),
                .product(name: "X509", package: "swift-certificates"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
        .testTarget(
            name: "NIOCertificateHelpersTests",
            dependencies: [
                .target(name: "NIOCertificateHelpers"),
                .product(name: "NIOCore", package: "swift-nio"),
                .product(name: "NIOConcurrencyHelpers", package: "swift-nio"),
                .product(name: "NIOSSL", package: "swift-nio-ssl"),
                .product(name: "X509", package: "swift-certificates"),
                .product(name: "SwiftASN1", package: "swift-asn1"),
                .product(name: "Crypto", package: "swift-crypto"),
            ],
            swiftSettings: strictConcurrencySettings
        ),
    ]
)

// If the `SWIFT_NIO_EXTRAS_ALLOW_SWIFT_CRYPTO_BETA` environment variable is set
// swift-nio-extras will accept swift-crypto beta releases as a dependency.
//
// Note: A beta release can only be used if other packages in the dependency tree
// that have a direct dependency on swift-crypto accept beta releases as well.
if ProcessInfo.processInfo.environment["SWIFT_NIO_EXTRAS_ALLOW_SWIFT_CRYPTO_BETA"] == nil {
    package.dependencies += [
        .package(url: "https://github.com/apple/swift-crypto.git", "3.0.0"..<"6.0.0")
    ]
} else {
    print("Accepting beta versions of swift-crypto!")
    package.dependencies += [
        .package(url: "https://github.com/apple/swift-crypto.git", "3.0.0"..<"6.0.0-beta.max")
    ]
}

for target in package.targets where ![.system, .binary, .plugin, .macro, .test].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}

for target in package.targets where target.type == .test {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("ImmutableWeakCaptures"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
        ]
}

// Apple's tests, and Apple's modules that do not stand on a rule.codes package yet, build with Apple's own settings.
// A module leaves this list when its sources are replaced.
let apple = [
    "NIOExtras",
    "HTTPServerWithQuiescingDemo",
    "NIOWritePCAPDemo",
    "NIOWritePartialPCAPDemo",
    "NIOExtrasPerformanceTester",
    "NIOSOCKS",
    "NIOSOCKSClient",
    "NIOExtrasTests",
    "NIOHTTPCompressionTests",
    "NIOSOCKSTests",
    "NIONFS3",
    "NIONFS3Tests",
    "NIOHTTPTypes",
    "NIOHTTPTypesHTTP1",
    "NIOHTTPTypesHTTP2",
    "NIOHTTPTypesHTTP1Tests",
    "NIOHTTPTypesHTTP2Tests",
    "NIOResumableUpload",
    "NIOResumableUploadDemo",
    "NIOResumableUploadTests",
    "NIOHTTPResponsiveness",
    "NIOHTTPResponsivenessTests",
    "NIOCertificateReloading",
    "NIOCertificateReloadingTests",
    "NIOCertificateHelpers",
    "NIOCertificateHelpersTests",
]
for target in package.targets where apple.contains(target.name) {
    // https://github.com/swiftlang/swift-evolution/blob/main/proposals/0444-member-import-visibility.md
    target.swiftSettings = strictConcurrencySettings + [.enableUpcomingFeature("MemberImportVisibility")]
}
