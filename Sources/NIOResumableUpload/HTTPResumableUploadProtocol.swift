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

import HTTPTypes
import IETF_RFC_9651

enum HTTPResumableUploadProtocol {
    enum InteropVersion: Int, Comparable {
        case v3 = 3
        case v5 = 5
        case v6 = 6

        static let latest: Self = .v6

        static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }

    static func featureDetectionResponse(
        resumePath: String,
        in context: HTTPResumableUploadContext,
        version: InteropVersion
    ) -> HTTPResponse {
        var response = HTTPResponse(status: .init(code: 104, reasonPhrase: "Upload Resumption Supported"))
        response.headerFields[.uploadDraftInteropVersion] = "\(version.rawValue)"
        response.headerFields[.location] = context.origin + resumePath
        return response
    }

    static func offsetRetrievingResponse(offset: Int64, complete: Bool, version: InteropVersion) -> HTTPResponse {
        var response = HTTPResponse(status: .noContent)
        response.headerFields[.uploadDraftInteropVersion] = "\(version.rawValue)"
        if version >= .v5 {
            response.headerFields.uploadComplete = complete
        } else {
            response.headerFields.uploadIncomplete = !complete
        }
        response.headerFields.uploadOffset = offset
        response.headerFields[.cacheControl] = "no-store"
        return response
    }

    static func incompleteResponse(
        offset: Int64,
        resumePath: String,
        forUploadCreation: Bool,
        in context: HTTPResumableUploadContext,
        version: InteropVersion
    ) -> HTTPResponse {
        var response = HTTPResponse(status: .created)
        response.headerFields[.uploadDraftInteropVersion] = "\(version.rawValue)"
        if forUploadCreation {
            response.headerFields[.location] = context.origin + resumePath
        }
        if version >= .v5 {
            response.headerFields.uploadComplete = false
        } else {
            response.headerFields.uploadIncomplete = true
        }
        response.headerFields.uploadOffset = offset
        return response
    }

    static func optionsResponse(version: InteropVersion) -> HTTPResponse {
        var response = HTTPResponse(status: .ok)
        response.headerFields[.uploadDraftInteropVersion] = "\(version.rawValue)"
        response.headerFields.setUploadLimit(minSize: 0)
        return response
    }

    static func cancelledResponse(version: InteropVersion) -> HTTPResponse {
        var response = HTTPResponse(status: .noContent)
        response.headerFields[.uploadDraftInteropVersion] = "\(version.rawValue)"
        return response
    }

    static func notFoundResponse(version: InteropVersion) -> HTTPResponse {
        var response = HTTPResponse(status: .notFound)
        response.headerFields[.uploadDraftInteropVersion] = "\(version.rawValue)"
        response.headerFields[.contentLength] = "0"
        return response
    }

    static func conflictResponse(offset: Int64, complete: Bool, version: InteropVersion) -> HTTPResponse {
        var response = HTTPResponse(status: .conflict)
        response.headerFields[.uploadDraftInteropVersion] = "\(version.rawValue)"
        if version >= .v5 {
            response.headerFields.uploadComplete = complete
        } else {
            response.headerFields.uploadIncomplete = !complete
        }
        response.headerFields.uploadOffset = offset
        response.headerFields[.contentLength] = "0"
        return response
    }

    static func badRequestResponse() -> HTTPResponse {
        var response = HTTPResponse(status: .badRequest)
        response.headerFields[.uploadDraftInteropVersion] = "\(InteropVersion.latest.rawValue)"
        response.headerFields[.contentLength] = "0"
        return response
    }

    enum RequestType {
        case uploadCreation(complete: Bool, contentLength: Int64?, uploadLength: Int64?)
        case offsetRetrieving
        case uploadAppending(offset: Int64, complete: Bool, contentLength: Int64?, uploadLength: Int64?)
        case uploadCancellation
        case options
    }

    enum InvalidRequestError: Swift.Error {
        case unsupportedInteropVersion
        case unknownMethod
        case invalidPath
        case missingHeaderField
        case extraHeaderField
    }

    static func identifyRequest(
        _ request: HTTPRequest,
        in context: HTTPResumableUploadContext
    ) throws -> (RequestType, InteropVersion)? {
        guard let versionValue = request.headerFields[.uploadDraftInteropVersion] else {
            return nil
        }
        guard let versionNumber = Int(versionValue),
            let version = InteropVersion(rawValue: versionNumber)
        else {
            throw InvalidRequestError.unsupportedInteropVersion
        }
        let complete: Bool?
        if version >= .v5 {
            complete = request.headerFields.uploadComplete
        } else {
            complete = request.headerFields.uploadIncomplete.map { !$0 }
        }
        let offset = request.headerFields.uploadOffset
        let contentLength = request.headerFields[.contentLength].flatMap(Int64.init)
        let uploadLength = request.headerFields.uploadLength
        if request.method == .options {
            guard complete == nil && offset == nil && uploadLength == nil else {
                throw InvalidRequestError.extraHeaderField
            }
            return (.options, version)
        }
        guard let path = request.path, context.isResumption(path: path) else {
            guard let complete else { return nil }
            if let offset, offset != 0 {
                throw InvalidRequestError.invalidPath
            }
            return (
                .uploadCreation(complete: complete, contentLength: contentLength, uploadLength: uploadLength),
                version
            )
        }
        switch request.method {
        case .head:
            guard complete == nil && offset == nil && uploadLength == nil else {
                throw InvalidRequestError.extraHeaderField
            }
            return (.offsetRetrieving, version)

        case .patch:
            guard let offset else {
                throw InvalidRequestError.missingHeaderField
            }
            if version >= .v6 && request.headerFields[.contentType] != "application/partial-upload" {
                throw InvalidRequestError.missingHeaderField
            }
            return (
                .uploadAppending(
                    offset: offset,
                    complete: complete ?? true,
                    contentLength: contentLength,
                    uploadLength: uploadLength
                ), version
            )

        case .delete:
            guard complete == nil && offset == nil && uploadLength == nil else {
                throw InvalidRequestError.extraHeaderField
            }
            return (.uploadCancellation, version)

        default:
            throw InvalidRequestError.unknownMethod
        }
    }

    static func stripRequest(_ request: HTTPRequest) -> HTTPRequest {
        var strippedRequest = request
        strippedRequest.headerFields[.uploadComplete] = nil
        strippedRequest.headerFields[.uploadIncomplete] = nil
        strippedRequest.headerFields[.uploadOffset] = nil
        return strippedRequest
    }

    static func processResponse(
        _ response: HTTPResponse,
        offset: Int64,
        resumePath: String,
        forUploadCreation: Bool,
        in context: HTTPResumableUploadContext,
        version: InteropVersion
    ) -> HTTPResponse {
        var finalResponse = response
        finalResponse.headerFields[.uploadDraftInteropVersion] = "\(version.rawValue)"
        if forUploadCreation {
            finalResponse.headerFields[.location] = context.origin + resumePath
        }
        if version >= .v5 {
            finalResponse.headerFields.uploadIncomplete = false
        } else {
            finalResponse.headerFields.uploadComplete = true
        }
        finalResponse.headerFields.uploadOffset = offset
        return finalResponse
    }

    static func processOptionsResponse(_ response: HTTPResponse) -> HTTPResponse {
        var response = response
        if response.status == .notImplemented {
            response = HTTPResponse(status: .ok)
        }
        response.headerFields.setUploadLimit(minSize: 0)
        return response
    }
}

extension HTTPField.Name {
    fileprivate static let uploadDraftInteropVersion = known("Upload-Draft-Interop-Version")
    fileprivate static let uploadComplete = known("Upload-Complete")
    fileprivate static let uploadIncomplete = known("Upload-Incomplete")
    fileprivate static let uploadOffset = known("Upload-Offset")
    fileprivate static let uploadLength = known("Upload-Length")
    fileprivate static let uploadLimit = known("Upload-Limit")

    private static func known(_ text: String) -> Self {
        guard let name = Self(text) else { preconditionFailure("\(text) is a field name") }
        return name
    }
}

extension HTTPFields {
    private subscript(item name: HTTPField.Name) -> IETF.RFC.`9651`.BareItem? {
        get {
            guard let text = self[name] else { return nil }
            return try? IETF.RFC.`9651`.Item(text).value
        }
        set {
            self[name] = newValue.map { IETF.RFC.`9651`.Item($0).text }
        }
    }

    private subscript(boolean name: HTTPField.Name) -> Bool? {
        get {
            guard case .boolean(let value) = self[item: name] else { return nil }
            return value
        }
        set {
            self[item: name] = newValue.map { .boolean($0) }
        }
    }

    private subscript(integer name: HTTPField.Name) -> Int64? {
        get {
            guard case .integer(let integer) = self[item: name] else { return nil }
            return integer.value
        }
        set {
            self[item: name] = newValue.map { .integer(.init(octets: $0)) }
        }
    }

    fileprivate var uploadComplete: Bool? {
        get { self[boolean: .uploadComplete] }
        set { self[boolean: .uploadComplete] = newValue }
    }

    fileprivate var uploadIncomplete: Bool? {
        get { self[boolean: .uploadIncomplete] }
        set { self[boolean: .uploadIncomplete] = newValue }
    }

    fileprivate var uploadOffset: Int64? {
        get { self[integer: .uploadOffset] }
        set { self[integer: .uploadOffset] = newValue }
    }

    fileprivate var uploadLength: Int64? {
        self[integer: .uploadLength]
    }

    fileprivate mutating func setUploadLimit(minSize: Int64) {
        let limits: IETF.RFC.`9651`.Dictionary = [
            .init(unchecked: "min-size"): .item(.init(.integer(.init(octets: minSize))))
        ]
        self[.uploadLimit] = limits.text
    }
}

extension IETF.RFC.`9651`.Integer {
    fileprivate init(octets count: Int64) {
        do {
            try self.init(count)
        } catch {
            preconditionFailure("\(count) has more than the 15 digits of a structured field's integer")
        }
    }
}
