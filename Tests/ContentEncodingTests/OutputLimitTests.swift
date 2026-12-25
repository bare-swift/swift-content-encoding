// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import Testing
@testable import ContentEncoding

/// RFC-0056 D10: decoding with an output limit (S7).
@Suite("Output limit")
struct OutputLimitTests {
    static let mib = 1024 * 1024
    static let zeros = Bytes(ContiguousArray(repeating: 0, count: 8 * 1024 * 1024))

    static func wire(_ coding: String, _ plain: Bytes) throws -> Bytes {
        try ContentEncoding.encode(plain, contentEncoding: coding)
    }

    static func oneShot(_ wire: Bytes, _ coding: String, _ limit: Int) throws(ContentEncodingError) -> Bytes {
        try ContentEncoding.decode(wire, contentEncoding: coding, maxOutput: limit)
    }

    static func streaming(_ wire: Bytes, _ coding: String, _ limit: Int) throws(ContentEncodingError) -> Bytes {
        var decoder = try ContentEncoding.Streaming.Decoder(contentEncoding: coding, maxOutput: limit)
        var i = 0
        while i < wire.count {
            let end = min(i + 4096, wire.count)
            decoder.update(Bytes(wire.storage[i..<end]))
            i = end
        }
        return try decoder.finish()
    }

    @Test("a small body that expands past the limit throws, for every coding",
          arguments: ["gzip", "x-gzip", "deflate", "br", "gzip, br", "br, deflate"])
    func bombThrows(coding: String) throws {
        let wire = try Self.wire(coding, Self.zeros)
        #expect(wire.count < 64 * 1024)
        #expect(throws: ContentEncodingError.outputLimitExceeded(limit: Self.mib)) {
            try Self.oneShot(wire, coding, Self.mib)
        }
        #expect(throws: ContentEncodingError.outputLimitExceeded(limit: Self.mib)) {
            try Self.streaming(wire, coding, Self.mib)
        }
    }

    @Test("output at the limit decodes and matches decoding without one",
          arguments: ["", "identity", "gzip", "deflate", "br", "deflate, gzip", "gzip, identity, br"])
    func atLimit(coding: String) throws {
        let plain = Bytes(Array("bounded, ".utf8) + Array(repeating: 0x42, count: 7000))
        let wire = try Self.wire(coding, plain)
        let limit = max(plain.count, wire.count)
        #expect(try Self.oneShot(wire, coding, limit) == plain)
        #expect(try Self.streaming(wire, coding, limit) == plain)
        #expect(try ContentEncoding.decode(wire, contentEncoding: coding) == plain)
        #expect(throws: ContentEncodingError.outputLimitExceeded(limit: plain.count - 1)) {
            try Self.oneShot(wire, coding, plain.count - 1)
        }
        #expect(throws: ContentEncodingError.outputLimitExceeded(limit: plain.count - 1)) {
            try Self.streaming(wire, coding, plain.count - 1)
        }
    }

    @Test("a limit applies to every stage, not only the last")
    func intermediateStage() throws {
        // gzip(br(x)) of incompressible x: the brotli stage's input (the
        // gzip stage's output) is a few bytes larger than x. A limit of
        // exactly x.count fits the final output but not that stage.
        var state: UInt32 = 0x2545_F491
        var noise = ContiguousArray<UInt8>()
        for _ in 0..<1000 {
            state = state &* 1_664_525 &+ 1_013_904_223
            noise.append(UInt8(truncatingIfNeeded: state >> 24))
        }
        let plain = Bytes(noise)
        let wire = try Self.wire("br, gzip", plain)
        let inner = try ContentEncoding.decode(wire, contentEncoding: "gzip")
        try #require(inner.count > plain.count)
        #expect(throws: ContentEncodingError.outputLimitExceeded(limit: plain.count)) {
            try Self.oneShot(wire, "br, gzip", plain.count)
        }
        #expect(throws: ContentEncodingError.outputLimitExceeded(limit: plain.count)) {
            try Self.streaming(wire, "br, gzip", plain.count)
        }
        #expect(try Self.oneShot(wire, "br, gzip", inner.count) == plain)
    }

    @Test("malformed input still reports decodingFailed with a limit")
    func malformedStillReported() {
        let junk = Bytes(Array(repeating: 0x7F, count: 32))
        for coding in ["gzip", "deflate"] {
            #expect {
                try Self.oneShot(junk, coding, Self.mib)
            } throws: { error in
                guard case .decodingFailed = error as? ContentEncodingError else { return false }
                return true
            }
        }
        #expect(throws: ContentEncodingError.unsupportedEncoding("zstd")) {
            try Self.oneShot(junk, "zstd", Self.mib)
        }
    }

    @Test("a negative limit acts as zero")
    func negativeLimit() throws {
        #expect(try Self.oneShot(Bytes(), "identity", -5) == Bytes())
        #expect(throws: ContentEncodingError.outputLimitExceeded(limit: 0)) {
            try Self.oneShot(Bytes([1]), "identity", -5)
        }
    }
}
