// ===----------------------------------------------------------------------===//
//
// This source file is part of the SwiftNIO open source project
//
// Copyright (c) 2025 Apple Inc. and the SwiftNIO project authors
// Licensed under Apache License v2.0
//
// See LICENSE.txt for license information
// See CONTRIBUTORS.txt for the list of SwiftNIO project authors
//
// SPDX-License-Identifier: Apache-2.0
//
// ===----------------------------------------------------------------------===//

// Changed by rule.codes.

import Async_Sequence_Clock
import Logging
import NIOConcurrencyHelpers
import NIOSSL
import ServiceLifecycle
import SwiftASN1
import X509

import struct NIOCore.TimeAmount

#if canImport(FoundationEssentials)
    import FoundationEssentials
#else
    import Foundation
#endif

@available(macOS 13, iOS 16, watchOS 9, tvOS 16, macCatalyst 16, visionOS 1, *)
public struct TimedCertificateReloader: CertificateReloader {
    public struct Encoding: Sendable, Hashable {
        fileprivate enum _Backing {
            case der
            case pem
        }
        fileprivate let _backing: _Backing

        private init(_ backing: _Backing) {
            self._backing = backing
        }

        public static var der: Self { .init(.der) }

        public static var pem: Self { .init(.pem) }
    }

    public struct Location: Sendable, CustomStringConvertible {
        fileprivate enum _Backing: CustomStringConvertible {
            case file(path: String)
            case memory(provider: @Sendable () throws -> [UInt8])

            var description: String {
                switch self {
                case .file(let path):
                    return "Filepath: \(path)"

                case .memory:
                    return "<in-memory location>"
                }
            }
        }

        fileprivate let _backing: _Backing

        private init(_ backing: _Backing) {
            self._backing = backing
        }

        public var description: String {
            self._backing.description
        }

        public static func file(path: String) -> Self { Self(_Backing.file(path: path)) }

        public static func memory(provider: @Sendable @escaping () throws -> [UInt8]) -> Self {
            Self(_Backing.memory(provider: provider))
        }
    }

    public struct CertificateSource: Sendable {

        public var location: Location

        public var format: Encoding

        public init(location: Location, format: Encoding) {
            self.location = location
            self.format = format
        }
    }

    public struct PrivateKeySource: Sendable {

        public var location: Location

        public var format: Encoding

        public init(location: Location, format: Encoding) {
            self.location = location
            self.format = format
        }
    }

    public struct Error: Swift.Error, Hashable, CustomStringConvertible {
        private enum _Backing: Hashable, CustomStringConvertible {
            case certificatePathNotFound(String)
            case privateKeyPathNotFound(String)
            case certificateLoadingError(reason: String)
            case privateKeyLoadingError(reason: String)
            case publicKeyMismatch

            var description: String {
                switch self {
                case .certificatePathNotFound(let path):
                    return "Certificate path not found: \(path)"

                case .privateKeyPathNotFound(let path):
                    return "Private key path not found: \(path)"

                case .certificateLoadingError(let reason):
                    return "Failed to load certificate: \(reason)"

                case .privateKeyLoadingError(let reason):
                    return "Failed to load private key: \(reason)"

                case .publicKeyMismatch:
                    return
                        """
                        The public key derived from the private key does not match the public key in the certificate. \n
                        This may occur if the certificate and key were reloaded inconsistently or during an update in progress.
                        """
                }
            }
        }

        private let _backing: _Backing

        private init(_ backing: _Backing) {
            self._backing = backing
        }

        public static func certificatePathNotFound(_ path: String) -> Self {
            Self(.certificatePathNotFound(path))
        }

        public static func privateKeyPathNotFound(_ path: String) -> Self {
            Self(.privateKeyPathNotFound(path))
        }

        public static func certificateLoadingError(reason: String) -> Self {
            Self(.certificateLoadingError(reason: reason))
        }

        public static func privateKeyLoadingError(reason: String) -> Self {
            Self(.privateKeyLoadingError(reason: reason))
        }

        public static var publicKeyMismatch: Self {
            Self(.publicKeyMismatch)
        }

        public var description: String {
            self._backing.description
        }
    }

    private struct CertificateKeyPair: Hashable {
        var certificates: [NIOSSLCertificateSource]
        var privateKey: NIOSSLPrivateKeySource

        var x509Certificates: [Certificate]
        var x509Key: Certificate.PrivateKey
    }

    public struct CertificateChainAndKeyPairReloadDiff: Sendable {
        public var previousCertificateChain: [NIOSSLCertificateSource]?
        public var previousX509CertificateChain: [Certificate]?
        public var previousPrivateKey: NIOSSLPrivateKeySource?
        public var previousX509PrivateKey: Certificate.PrivateKey?

        public var currentCertificateChain: [NIOSSLCertificateSource]
        public var currentX509CertificateChain: [Certificate]
        public var currentPrivateKey: NIOSSLPrivateKeySource
        public var currentX509PrivateKey: Certificate.PrivateKey

        public init(
            previousCertificateChain: [NIOSSLCertificateSource]?,
            previousX509CertificateChain: [Certificate]?,
            previousPrivateKey: NIOSSLPrivateKeySource?,
            previousX509PrivateKey: Certificate.PrivateKey?,
            currentCertificateChain: [NIOSSLCertificateSource],
            currentX509CertificateChain: [Certificate],
            currentPrivateKey: NIOSSLPrivateKeySource,
            currentX509PrivateKey: Certificate.PrivateKey
        ) {
            self.previousCertificateChain = previousCertificateChain
            self.previousX509CertificateChain = previousX509CertificateChain
            self.previousPrivateKey = previousPrivateKey
            self.previousX509PrivateKey = previousX509PrivateKey
            self.currentCertificateChain = currentCertificateChain
            self.currentX509CertificateChain = currentX509CertificateChain
            self.currentPrivateKey = currentPrivateKey
            self.currentX509PrivateKey = currentX509PrivateKey
        }
    }

    public struct CertificateChainAndKeyPairReloadFailure: Sendable {
        public var error: any Swift.Error

        public init(error: any Swift.Error) {
            self.error = error
        }
    }

    public struct Configuration: Sendable {
        public var refreshInterval: Duration
        public var certificateSource: CertificateSource
        public var privateKeySource: PrivateKeySource
        public var logger: Logger?
        public var onCertificateLoaded: (@Sendable (CertificateChainAndKeyPairReloadDiff) -> Void)?
        public var onCertificateLoadFailed: (@Sendable (CertificateChainAndKeyPairReloadFailure) -> Void)?

        public init(
            refreshInterval: Duration,
            certificateSource: CertificateSource,
            privateKeySource: PrivateKeySource,
            _ configure: (inout Self) -> Void = { _ in }
        ) {
            self.refreshInterval = refreshInterval
            self.certificateSource = certificateSource
            self.privateKeySource = privateKeySource
            configure(&self)
        }
    }

    private let refreshInterval: Duration
    private let certificateSource: CertificateSource
    private let privateKeySource: PrivateKeySource
    private let state: NIOLockedValueBox<CertificateKeyPair?>
    private let logger: Logger?
    private let onCertificateLoaded: (@Sendable (CertificateChainAndKeyPairReloadDiff) -> Void)?
    private let onCertificateLoadFailed: (@Sendable (CertificateChainAndKeyPairReloadFailure) -> Void)?

    public var sslContextConfigurationOverride: NIOSSLContextConfigurationOverride {
        guard let certificateKeyPair = self.state.withLockedValue({ $0 }) else {
            return .noChanges
        }
        var override = NIOSSLContextConfigurationOverride()
        override.certificateChain = certificateKeyPair.certificates
        override.privateKey = certificateKeyPair.privateKey
        return override
    }

    public init(
        refreshInterval: Duration,
        certificateSource: CertificateSource,
        privateKeySource: PrivateKeySource,
        logger: Logger? = nil
    ) {
        let configuration = Configuration(
            refreshInterval: refreshInterval,
            certificateSource: certificateSource,
            privateKeySource: privateKeySource
        ) {
            $0.logger = logger
        }
        self.init(configuration: configuration)
    }

    public init(
        configuration: Configuration
    ) {
        self.refreshInterval = configuration.refreshInterval
        self.certificateSource = configuration.certificateSource
        self.privateKeySource = configuration.privateKeySource
        self.state = NIOLockedValueBox(nil)
        self.logger = configuration.logger
        self.onCertificateLoaded = configuration.onCertificateLoaded
        self.onCertificateLoadFailed = configuration.onCertificateLoadFailed
    }

    public static func makeReloaderValidatingSources(
        refreshInterval: Duration,
        certificateSource: CertificateSource,
        privateKeySource: PrivateKeySource,
        logger: Logger? = nil
    ) throws -> Self {
        let configuration = Configuration(
            refreshInterval: refreshInterval,
            certificateSource: certificateSource,
            privateKeySource: privateKeySource
        ) {
            $0.logger = logger
        }
        return try makeReloaderValidatingSources(configuration: configuration)
    }

    public static func makeReloaderValidatingSources(
        configuration: Configuration
    ) throws -> Self {
        let reloader = Self(configuration: configuration)
        try reloader.reload()
        return reloader
    }

    public func run() async throws {
        guard
            let ticks = Async.Sequence.Interval(
                every: max(self.refreshInterval, Duration(attoseconds: 1)),
                clock: SuspendingClock(),
                missed: .given
            )
        else { return }
        for try await _ in ticks.cancelOnGracefulShutdown() {
            do {
                try self.reload()
            } catch {
                self.logger?.debug(
                    "Failed to reload certificate and private key.",
                    metadata: [
                        "error": "\(error)",
                        "certificatePath": "\(self.certificateSource.location)",
                        "privateKeyPath": "\(self.privateKeySource.location)",
                    ]
                )
            }
        }
    }

    public func reload() throws {
        do {
            let certificateBytes = try self.loadCertificate()
            let keyBytes = try self.loadPrivateKey()

            let certificates = try self.parseCertificates(from: certificateBytes)
            let key = try self.parsePrivateKey(from: keyBytes)

            guard let firstCertificate = certificates.first else {
                throw Error.certificateLoadingError(reason: "The provided file does not contain any certificates.")
            }

            guard key.publicKey == firstCertificate.publicKey else {
                throw Error.publicKeyMismatch
            }

            try self.attemptToUpdatePair(certificates: certificates, key: key)
        } catch {
            self.onCertificateLoadFailed?(CertificateChainAndKeyPairReloadFailure(error: error))
            throw error
        }
    }

    private func loadCertificate() throws -> [UInt8] {
        let certificateBytes: [UInt8]
        switch self.certificateSource.location._backing {
        case .file(let path):
            guard let bytes = FileManager.default.contents(atPath: path) else {
                throw Error.certificatePathNotFound(path)
            }
            certificateBytes = Array(bytes)

        case .memory(let bytesProvider):
            certificateBytes = try bytesProvider()
        }
        return certificateBytes
    }

    private func loadPrivateKey() throws -> [UInt8] {
        let keyBytes: [UInt8]
        switch self.privateKeySource.location._backing {
        case .file(let path):
            guard let bytes = FileManager.default.contents(atPath: path) else {
                throw Error.privateKeyPathNotFound(path)
            }
            keyBytes = Array(bytes)

        case .memory(let bytesProvider):
            keyBytes = try bytesProvider()
        }
        return keyBytes
    }

    private func parseCertificates(from certificateBytes: [UInt8]) throws -> [Certificate] {
        let certificates: [Certificate]
        switch self.certificateSource.format._backing {
        case .der:
            certificates = [try Certificate(derEncoded: certificateBytes)]

        case .pem:
            guard let pemString = String(bytes: certificateBytes, encoding: .utf8) else {
                throw Error.certificateLoadingError(reason: "Certificate data is not valid UTF-8.")
            }

            certificates = try PEMDocument.parseMultiple(pemString: pemString)
                .map { try Certificate(pemDocument: $0) }
        }
        return certificates
    }

    private func parsePrivateKey(from keyBytes: [UInt8]) throws -> Certificate.PrivateKey {
        let key: Certificate.PrivateKey
        switch self.privateKeySource.format._backing {
        case .der:
            key = try Certificate.PrivateKey(derBytes: keyBytes)

        case .pem:
            guard let pemString = String(bytes: keyBytes, encoding: .utf8) else {
                throw Error.privateKeyLoadingError(reason: "Private Key data is not valid UTF-8.")
            }
            key = try Certificate.PrivateKey(pemEncoded: pemString)
        }
        return key
    }

    private func attemptToUpdatePair(certificates: [Certificate], key: Certificate.PrivateKey) throws {
        let nioSSLCertificates =
            try certificates
            .map {
                try NIOSSLCertificate(
                    bytes: $0.serializeAsPEM().derBytes,
                    format: .der
                )
            }
        let nioSSLPrivateKey = try NIOSSLPrivateKey(
            bytes: key.serializeAsPEM().derBytes,
            format: .der
        )
        let newPair = CertificateKeyPair(
            certificates: nioSSLCertificates.map { .certificate($0) },
            privateKey: .privateKey(nioSSLPrivateKey),
            x509Certificates: certificates,
            x509Key: key
        )
        let oldPair = self.state.withLockedValue {
            let oldPair = $0
            $0 = newPair
            return oldPair
        }
        self.onCertificateLoaded?(
            CertificateChainAndKeyPairReloadDiff(
                previousCertificateChain: oldPair?.certificates,
                previousX509CertificateChain: oldPair?.x509Certificates,
                previousPrivateKey: oldPair?.privateKey,
                previousX509PrivateKey: oldPair?.x509Key,
                currentCertificateChain: newPair.certificates,
                currentX509CertificateChain: newPair.x509Certificates,
                currentPrivateKey: newPair.privateKey,
                currentX509PrivateKey: newPair.x509Key
            )
        )
    }
}

@available(macOS 13, iOS 16, watchOS 9, tvOS 16, macCatalyst 16, visionOS 1, *)
extension TimedCertificateReloader: Service {}
