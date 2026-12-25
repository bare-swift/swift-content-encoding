// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import Brotli
import Deflate
import Gzip
import Zlib

/// HTTP `Content-Encoding` header multiplexer — Sendable, Foundation-free.
///
/// Composes swift-gzip and swift-zlib into a single header-driven API:
/// pass the raw response body and the `Content-Encoding` header value,
/// get back the decoded plaintext.
///
/// ```swift
/// import ContentEncoding
/// import Bytes
///
/// let body: Bytes = ...                 // raw HTTP response body
/// let header = "gzip"                   // from response Content-Encoding
/// let plain = try ContentEncoding.decode(body, contentEncoding: header)
/// ```
///
/// **Supported codings (case-insensitive):**
/// - `identity` — passthrough.
/// - `gzip` and the legacy alias `x-gzip` — RFC 1952 (via swift-gzip).
/// - `deflate` and the legacy alias `x-deflate` — zlib-framed DEFLATE
///   per RFC 7230 § 4.2.2 (via swift-zlib). **Not** raw DEFLATE; if a
///   non-conformant origin sends raw DEFLATE under the `deflate` name,
///   reach for swift-deflate directly instead.
///
/// **Unsupported codings:** `br` (Brotli), `zstd`, `compress` —
/// ``ContentEncodingError/unsupportedEncoding(_:)`` is thrown.
///
/// **Multi-coding** values (e.g. `Content-Encoding: gzip, br`) apply
/// codings in declaration order at encode time, so decoding applies
/// them in **reverse** order. v0.1 supports multi-coding parsing and
/// dispatch; an unsupported coding anywhere in the chain throws.
public enum ContentEncoding: Sendable {
    /// Decode `bytes` per the `Content-Encoding` header value. An empty
    /// or whitespace-only header is treated as `identity` (passthrough).
    public static func decode(
        _ bytes: Bytes,
        contentEncoding header: String
    ) throws(ContentEncodingError) -> Bytes {
        try decode(bytes, contentEncoding: header, limit: nil)
    }

    /// Decode `bytes` per the `Content-Encoding` header value, refusing
    /// to produce more than `maxOutput` bytes at any stage.
    ///
    /// Use this for bodies from a peer you don't trust, such as an HTTP
    /// response: a few kilobytes of gzip can expand to gigabytes. Every
    /// coding in the chain is decoded with the same limit, and each
    /// codec checks it while decoding, before the output is stored.
    /// Exceeding it throws
    /// ``ContentEncodingError/outputLimitExceeded(limit:)``.
    ///
    /// A negative `maxOutput` is treated as `0`.
    public static func decode(
        _ bytes: Bytes,
        contentEncoding header: String,
        maxOutput: Int
    ) throws(ContentEncodingError) -> Bytes {
        try decode(bytes, contentEncoding: header, limit: Swift.max(0, maxOutput))
    }

    private static func decode(
        _ bytes: Bytes,
        contentEncoding header: String,
        limit: Int?
    ) throws(ContentEncodingError) -> Bytes {
        let codings = parseCodings(header)
        if codings.isEmpty {
            try checkIdentity(bytes, limit: limit)
            return bytes
        }
        // RFC 9110 § 8.4: codings are applied left-to-right at encode time;
        // decoding reverses the list.
        var current = bytes
        for coding in codings.reversed() {
            current = try apply(coding: coding, to: current, limit: limit)
        }
        return current
    }

    static func checkIdentity(_ bytes: Bytes, limit: Int?) throws(ContentEncodingError) {
        if let limit, bytes.count > limit {
            throw .outputLimitExceeded(limit: limit)
        }
    }

    private static func apply(
        coding: String,
        to bytes: Bytes,
        limit: Int?
    ) throws(ContentEncodingError) -> Bytes {
        switch coding {
        case "identity":
            try checkIdentity(bytes, limit: limit)
            return bytes
        case "gzip", "x-gzip":
            do {
                if let limit { return try Gzip.decode(bytes, maxOutput: limit) }
                return try Gzip.decode(bytes)
            } catch {
                throw mapGzip(error, limit: limit)
            }
        case "deflate", "x-deflate":
            do {
                if let limit { return try Zlib.decode(bytes, maxOutput: limit) }
                return try Zlib.decode(bytes)
            } catch {
                throw mapZlib(error, limit: limit)
            }
        case "br":
            do {
                if let limit { return try Brotli.decode(bytes, maxOutput: limit) }
                return try Brotli.decode(bytes)
            } catch {
                throw mapBrotli(error, limit: limit)
            }
        default:
            throw .unsupportedEncoding(coding)
        }
    }

    static func mapGzip(_ error: GzipError, limit: Int?) -> ContentEncodingError {
        if let limit, case .malformedDeflate(.outputTooLarge) = error {
            return .outputLimitExceeded(limit: limit)
        }
        return .decodingFailed("gzip: \(error)")
    }

    static func mapZlib(_ error: ZlibError, limit: Int?) -> ContentEncodingError {
        if let limit, case .malformedDeflate(.outputTooLarge) = error {
            return .outputLimitExceeded(limit: limit)
        }
        return .decodingFailed("deflate: \(error)")
    }

    static func mapBrotli(_ error: BrotliError, limit: Int?) -> ContentEncodingError {
        if let limit, case .outputTooLarge = error {
            return .outputLimitExceeded(limit: limit)
        }
        return .decodingFailed("br: \(error)")
    }

    /// Parse an HTTP token-list header into lowercase codings, dropping
    /// empty entries. RFC 9110 § 5.6.1 token grammar is permissive on
    /// whitespace around commas; we trim aggressively.
    static func parseCodings(_ header: String) -> [String] {
        var out: [String] = []
        for token in header.split(separator: ",", omittingEmptySubsequences: true) {
            let trimmed = trimASCIIWhitespace(String(token))
            if trimmed.isEmpty { continue }
            out.append(asciiLowercased(trimmed))
        }
        return out
    }

    private static func trimASCIIWhitespace(_ s: String) -> String {
        var start = s.startIndex
        var end = s.endIndex
        while start < end, isASCIIWS(s[start]) { start = s.index(after: start) }
        while end > start {
            let prev = s.index(before: end)
            if isASCIIWS(s[prev]) { end = prev } else { break }
        }
        return String(s[start..<end])
    }

    private static func isASCIIWS(_ c: Character) -> Bool {
        c == " " || c == "\t" || c == "\n" || c == "\r"
    }

    private static func asciiLowercased(_ s: String) -> String {
        var out = ""
        out.reserveCapacity(s.count)
        for scalar in s.unicodeScalars {
            if scalar.value >= 0x41 && scalar.value <= 0x5A {
                out.unicodeScalars.append(Unicode.Scalar(scalar.value + 0x20)!)
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        return out
    }
}

extension ContentEncoding {
    /// Compression level for `gzip` / `deflate` codings — typealias for
    /// `Deflate.Encoder.Level`. `identity` ignores it.
    public typealias Level = Deflate.Encoder.Level

    /// Encode `bytes` per the `Content-Encoding` header value. An empty
    /// or whitespace-only header is treated as `identity` (passthrough).
    ///
    /// Per RFC 9110 § 8.4, codings in a multi-coding header are applied
    /// left-to-right at encode time (decoding reverses the list).
    ///
    /// Per [RFC-0014](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0014-phase-9-anchor-compression-encoder-sweep.md),
    /// v0.2 commits to *correctness* — zopfli-style size tuning lands
    /// as v0.2.x patch releases.
    public static func encode(
        _ bytes: Bytes,
        contentEncoding header: String,
        level: Level = .default
    ) throws(ContentEncodingError) -> Bytes {
        let codings = parseCodings(header)
        if codings.isEmpty {
            return bytes
        }
        var current = bytes
        for coding in codings {
            current = try applyEncode(coding: coding, to: current, level: level)
        }
        return current
    }

    private static func applyEncode(
        coding: String,
        to bytes: Bytes,
        level: Level
    ) throws(ContentEncodingError) -> Bytes {
        switch coding {
        case "identity":
            return bytes
        case "gzip", "x-gzip":
            return Gzip.encode(bytes, level: level)
        case "deflate", "x-deflate":
            return Zlib.encode(bytes, level: level)
        case "br":
            // swift-brotli v0.2 takes a `Quality` (0..11) rather than a
            // Deflate.Level (0..9). v0.4 uses `.default` (level 6) always;
            // the `level` parameter is ignored for `br`. A future v0.5 may
            // map Level → Quality if adopter demand surfaces.
            do {
                return try Brotli.compress(bytes)
            } catch {
                throw .encodingFailed("br: \(error)")
            }
        default:
            throw .unsupportedEncoding(coding)
        }
    }
}

extension ContentEncoding {
    /// Streaming encoder namespace (v0.5+). For one-shot compression of
    /// bounded inputs, use ``ContentEncoding/encode(_:contentEncoding:level:)``.
    public enum Streaming: Sendable {}
}
