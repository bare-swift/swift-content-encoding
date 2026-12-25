# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [0.12.0] — 2026-12-25

### Added

- `ContentEncoding.decode(_:contentEncoding:maxOutput:)` and `ContentEncoding.Streaming.Decoder(contentEncoding:maxOutput:)`: decode with a limit on the decompressed size (RFC-0056 D10, stability criterion S7). Every coding in the chain is decoded under the same limit, through the new limits in swift-gzip 0.8, swift-zlib 0.8 and swift-brotli 1.1, which check it while decoding. Exceeding it throws the new `ContentEncodingError.outputLimitExceeded(limit:)`. `decode(_:contentEncoding:)` and `Streaming.Decoder(contentEncoding:)` keep their behaviour.

### Changed

- `ContentEncodingError` gains the case `outputLimitExceeded(limit:)`. Code that switches over the enum exhaustively needs a new branch.
- Dependency floors: swift-gzip 0.8.0, swift-zlib 0.8.0, swift-brotli 1.1.0.

## [0.11.0] — 2026-12-21

### Changed

- Depends on swift-brotli 1.0 (was 0.x), so the package can share a build with the rest of the ecosystem (RFC-0054). In SwiftPM, `from: "0.1.0"` stops below 1.0.0. The 1.0 APIs match the last 0.x, so nothing else changes.

## [0.10.0] — 2026-12-20

### Changed
- Depends on swift-bytes 1.0 (was 0.x), so the package can share a build with the rest of the ecosystem (RFC-0054). In SwiftPM, `from: "0.1.0"` stops below 1.0.0. The 1.0 APIs match the last 0.x, so nothing else changes. Also moves to swift-deflate 0.8, swift-gzip 0.7, swift-zlib 0.7 and swift-brotli 0.7, which are on the same 1.0 dependencies; output is unchanged.
- Minimum toolchain raised to Swift 6.4 (`swift-tools-version: 6.4`), per [RFC-0044](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0044-swift-6.4-toolchain-floor.md). CI now builds and tests on Swift 6.4 on macOS and Linux. No source or API changes.

## [0.9.0] — 2026-05-19

### Inherited (uniform propagation)
- **True memory-streaming inflate for `br` (brotli) coding via swift-brotli v0.6.** swift-brotli bumped 0.5 → 0.6 in v0.9. The v0.8 partial-propagation acknowledgment is retired: `ContentEncoding.Streaming.Decoder` configurations using **any** supported coding — single-coding (`identity`, `gzip`, `x-gzip`, `deflate`, `x-deflate`, `br`) or multi-coding chains (including chains that contain `br`) — now run with true memory-streaming inflate underneath. Adopters get this for free via dep bump — zero code changes; public API surface byte-for-byte preserved.

### Codec-tier true-memory-streaming story COMPLETE end-to-end
v0.9 closes the 7-phase codec-tier true-memory-streaming arc:
- Phase 30: deflate v0.5 streaming-decode API surface (foundation).
- Phase 31: gzip v0.5 + zlib v0.5 streaming-decode (buffering-wrap inheritance).
- Phase 32: brotli v0.5 streaming-decode (buffering-wrap).
- Phase 33: content-encoding v0.7 single + multi-coding streaming-decode (cascaded; buffering-wrap inheritance).
- Phase 34: deflate v0.6 **true memory-streaming** via state-machine refactor.
- Phase 35: gzip v0.6 + zlib v0.6 + content-encoding v0.8 — true-memory-streaming inheritance for deflate/gzip/zlib (brotli held at 0.5).
- Phase 36: brotli v0.6 **true memory-streaming** via state-machine refactor.
- **Phase 37 (here): content-encoding v0.9 — uniform brotli propagation; story complete.**

The 6-instance honest-scope-under-limitation pattern from Phases 25-33 is now fully RESOLVED.

### Internal
- swift-brotli dep floor: 0.5.0 → 0.6.0. (deflate/gzip/zlib already at 0.6 from v0.8.)
- Public API surface byte-for-byte unchanged. All 91 v0.8 tests pass without modification.

### Migration (v0.8 → v0.9)
- **Additive only — non-breaking.** All v0.1-v0.8 APIs unchanged.
- Adopters consuming `br`-containing multi-coding chains automatically benefit from true memory-streaming end-to-end with zero code changes.

### Phase 37
- Tranche 37A of [RFC-0042](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0042-phase-37-anchor-swift-content-encoding-v0.9-uniform-brotli-propagation.md). Caps the 7-phase codec-tier true-memory-streaming arc cleanly.

## [0.8.0] — 2026-05-18

### Inherited (partial propagation)
- **True memory-streaming inflate for deflate/gzip/zlib codings via codec v0.6.** swift-deflate, swift-gzip, and swift-zlib all bumped to v0.6 in v0.8. `ContentEncoding.Streaming.Decoder` configurations using `gzip`, `x-gzip`, `deflate`, `x-deflate`, or `identity` codings (including multi-coding chains composed entirely of these) now run with true memory-streaming inflate underneath. Adopters get this for free via dep bump — zero code changes; public API surface byte-for-byte preserved.

### Partial-propagation acknowledgment
- **`br` (brotli) coding remains buffering-wrap.** swift-brotli is intentionally pinned at v0.5 in v0.8 — brotli true memory-streaming inflate is a separate state-machine refactor (Phase 36+ candidate; brotli's Decoder is more complex than deflate's Inflater). Multi-coding chains that include `br` (e.g. `"gzip, br"`, `"br, gzip"`) still buffer through the brotli stage; the deflate/gzip/zlib stages of those chains are true-memory-streaming, but the chain as a whole is buffering until the brotli stage produces its complete output at finish().
- **Memory implication:** for a `"gzip, br"`-encoded body of size N, v0.8 holds at most N compressed bytes in memory during decode (in the brotli stage's buffer) plus the deflate-streamed gzip-decoded output (which itself doesn't buffer). v0.7 held the brotli-decoded gzip-encoded intermediate too. v0.9 (post-brotli-v0.6) will eliminate the brotli-stage buffer.

### Internal
- swift-deflate dep floor: 0.5.0 → 0.6.0.
- swift-gzip dep floor: 0.5.0 → 0.6.0.
- swift-zlib dep floor: 0.5.0 → 0.6.0.
- swift-brotli dep floor: 0.5.0 (unchanged; Phase 36+ candidate).
- Public API surface byte-for-byte unchanged. All 91 v0.7 tests pass without modification.

### Migration (v0.7 → v0.8)
- **Additive only — non-breaking.** All v0.1-v0.7 APIs unchanged.

### Phase 35
- Tranche 35C of [RFC-0040](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0040-phase-35-anchor-downstream-propagation-sweep.md). Downstream propagation sweep — bumps deflate/gzip/zlib deps to inherit Phase 34's true memory-streaming inflate. **Partial-propagation acknowledgment** for brotli — codifies new sub-pattern.

## [0.7.0] — 2026-05-18

### Added
- **`ContentEncoding.Streaming.Decoder`** — Sendable value-type streaming decoder with `init(contentEncoding:)` / `update(_ chunk: Bytes)` / `finish() throws(ContentEncodingError) -> Bytes`. Supports both single-coding (`"gzip"`, `"br"`, `"deflate"`, `"identity"`, empty) and multi-coding (`"gzip, br"`, `"deflate, gzip"`, `"gzip, deflate, br"`, etc.) per RFC 9110 § 8.4 reverse-order semantics. Dispatches to streaming decoders in swift-brotli / swift-deflate / swift-gzip / swift-zlib v0.5+ via an internal `InnerCoding` enum mirroring v0.6's `Encoder` pipeline.
- **`ContentEncodingError.decoderFinished`** — thrown when `finish()` is called twice on the same decoder.
- 25 new tests covering single-coding round-trip (identity / gzip / x-gzip / deflate / x-deflate / br), multi-coding round-trip (`gzip, br`, `br, gzip`, `deflate, gzip`, `identity, gzip`, three-coding chain), multi-chunk decode, tiny 1-byte chunks, empty stream, single-byte payload, whitespace-tolerant headers, unsupported-coding errors (init-time, in-chain), truncated input, double-finish, update-after-finish no-op, and equivalence with `ContentEncoding.decode(_:contentEncoding:)` one-shot.

### Honest scope under limitation (v0.7)
The underlying codec streaming decoders (swift-brotli v0.5 / swift-deflate v0.5 / swift-gzip v0.5 / swift-zlib v0.5) **buffer all compressed input internally and run one-shot decode at `finish()`**. v0.7's `ContentEncoding.Streaming.Decoder` inherits this — `update(_:)` accumulates compressed bytes into the first-decoded stage; the full decode chain runs at `finish()` (reverse-order cascade for multi-coding). The streaming-symmetric API surface is stable today; true memory-streaming decode lands when the underlying codec decoders gain state-machine internals (codec v0.6+ on those packages; demand-driven).

This matches the codec-tier v0.5 streaming-decode honest-scope-under-limitation pattern (Phases 30-32) — 6th instance of the pattern across the ecosystem.

### Migration (v0.6 → v0.7)
- **Additive only — non-breaking.** All v0.1-v0.6 APIs unchanged.
- `ContentEncoding.encode(_:contentEncoding:level:)`, `ContentEncoding.decode(_:contentEncoding:)`, and `ContentEncoding.Streaming.Encoder` are unchanged.
- New error case `ContentEncodingError.decoderFinished` is additive.
- Codec dependency floors bumped to 0.5.0 (was 0.4.0 for brotli/gzip/zlib, 0.2.0 for deflate) for streaming-decoder access. v0.5 codec packages preserve v0.1-v0.4 API byte-for-byte.

### Dependencies
- swift-brotli dep bumped 0.4.0 → 0.5.0 (for `Brotli.Streaming.Decoder`).
- swift-deflate dep bumped 0.2.0 → 0.5.0 (for `Deflate.Streaming.Decoder`).
- swift-gzip dep bumped 0.4.0 → 0.5.0 (for `Gzip.Streaming.Decoder`).
- swift-zlib dep bumped 0.4.0 → 0.5.0 (for `Zlib.Streaming.Decoder`).

### Phase 33
- Tranche 33A of [RFC-0038](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0038-phase-33-anchor-swift-content-encoding-v0.7-streaming-decode.md). Single combined tranche (single-coding + multi-coding decode together; Shape B). Closes HTTP body streaming story end-to-end (codec-tier + content-encoding tier both stream-capable in both directions).

## [0.6.0] — 2026-05-17

### Added
- **Multi-coding streaming** — `ContentEncoding.Streaming.Encoder(contentEncoding:level:)` now supports multi-coding headers (e.g., `"gzip, br"`, `"deflate, gzip"`, `"gzip, deflate, br"`). Builds a cascaded pipeline of inner streaming encoders applied left-to-right at encode time per RFC 9110 § 8.4. Each `update(_:)` cascades chunks through the pipeline via `drain()` calls on the underlying v0.4 codec encoders; `finish()` cascades finalization in order.
- 9 new tests covering 2-coding round-trips (`"gzip, br"`, `"br, gzip"`, `"deflate, gzip"`), 3-coding chain (`"gzip, deflate, br"`), identity-in-chain (`"identity, gzip"`, `"gzip, identity"`), multi-chunk multi-coding, unsupported-coding-in-pipeline, and backwards-compat of `.multipleCodingsNotStreamable` enum case.

### Changed
- v0.5's behavior of throwing `ContentEncodingError.multipleCodingsNotStreamable` at init for multi-coding headers is **removed**. Multi-coding now works.
- Internal: `InnerEncoder` single-stage enum replaced with `[InnerCoding]` array (ordered pipeline).
- Identity coding in v0.6 is implemented as a buffering passthrough stage so it composes uniformly with other codings in cascades.

### Backwards compatibility
- **`ContentEncodingError.multipleCodingsNotStreamable` case is preserved in the enum.** v0.5 callers that pattern-match this case continue to compile. v0.6 simply no longer throws it for valid multi-coding headers. Callers can remove their catch-and-fall-back-to-one-shot logic for this case.
- Single-coding behavior (gzip, x-gzip, deflate, x-deflate, br, identity, empty header) is byte-for-byte preserved from v0.5 (regression-tested via per-coding round-trip tests).

### Dependencies
- swift-gzip dep bumped 0.3.0 → 0.4.0 (for `Gzip.Streaming.Encoder.drain()`).
- swift-zlib dep bumped 0.3.0 → 0.4.0 (for `Zlib.Streaming.Encoder.drain()`).
- swift-brotli dep bumped 0.3.0 → 0.4.0 (for `Brotli.Streaming.Encoder.drain()`).
- swift-deflate dep unchanged.

### Migration (v0.5 → v0.6)
- **Additive only — non-breaking.** All v0.5 APIs unchanged.
- Multi-coding headers that previously threw `.multipleCodingsNotStreamable` now work. Callers catching this error case can remove the catch (the fall-back path to v0.4 one-shot is no longer needed).
- `ContentEncoding.encode(_:contentEncoding:level:)` v0.4 one-shot path continues to work byte-for-byte unchanged.
- `ContentEncoding.decode(_:contentEncoding:)` unchanged from v0.1.
- `ContentEncodingError` cases unchanged (5 total; `.multipleCodingsNotStreamable` kept for backwards-compat).

### Out of scope (deferred to v0.7+)
- Streaming decode (depends on streaming decoders in codec packages — Phase 29+).
- `reset()` for encoder reuse.
- Explicit flush API.
- Level → brotli Quality mapping (still uses `.default` quality for br).

### Phase 28
- Tranche 28A of [RFC-0033](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0033-phase-28-anchor-content-encoding-v0.6-multi-coding-streaming.md). Completes the streaming HTTP body story (encode side) by wiring Phase 27's codec-tier `drain()` API through the HTTP Content-Encoding layer.

## [0.5.0] — 2026-05-16

### Added
- **Streaming encoder** — `ContentEncoding.Streaming.Encoder(contentEncoding:level:) throws` / `update(_:)` / `finish() throws -> Bytes`. Dispatches to the streaming encoders in swift-gzip / swift-zlib / swift-brotli (all v0.3+) per the configured coding. Empty / whitespace header and `identity` coding buffer and return verbatim at `finish()`.
- `ContentEncoding.Streaming` public namespace enum.
- `ContentEncodingError.multipleCodingsNotStreamable(String)` — thrown at init when the header contains multiple codings.
- `ContentEncodingError.encoderFinished` — thrown when `finish()` is called on an already-finished encoder.
- 18 new tests covering per-coding round-trip (identity / gzip / x-gzip / deflate / x-deflate / br), multi-chunk feeds, level coverage, multi-coding-throws, unsupported-coding errors, and double-finish / update-after-finish edge cases.

### Multi-coding limitation
- v0.5 streaming supports **single-coding only**. Multi-coding chains like `"gzip, br"` throw `ContentEncodingError.multipleCodingsNotStreamable` at init.
- The underlying streaming encoders in swift-gzip / swift-zlib / swift-brotli emit output bytes only at `finish()`, not during `update(_:)`. Composing them in a chain would require buffering each encoder's full output before feeding it to the next — defeating the streaming purpose. A coordinated codec-tier `drain() -> Bytes` API is a Phase 26+ candidate that would unblock multi-coding streaming in a future v0.6.
- For multi-coding bodies, callers should buffer the input and use the v0.4 one-shot `ContentEncoding.encode(_:contentEncoding:level:)` path.

### Dependencies
- swift-gzip dep bumped 0.2.0 → 0.3.0 (for `Gzip.Streaming.Encoder`).
- swift-zlib dep bumped 0.2.0 → 0.3.0 (for `Zlib.Streaming.Encoder`).
- swift-brotli dep bumped 0.2.0 → 0.3.0 (for `Brotli.Streaming.Encoder`).
- swift-deflate dep unchanged (not used directly).

### Migration (v0.4 → v0.5)
- **Additive only — non-breaking.** All v0.4 APIs unchanged.
- `ContentEncoding.encode(_:contentEncoding:level:)` continues byte-equal output.
- `ContentEncoding.decode(_:contentEncoding:)` unchanged from v0.1.
- `ContentEncodingError` adds 2 new cases (additive; existing cases unchanged).

### Out of scope (deferred to v0.6+)
- **Multi-coding streaming chains.** Requires Phase 26+ codec-tier `drain()` API.
- **Streaming decode.** No codec package has streaming decode yet.
- **`reset()` for encoder reuse.**
- **Explicit flush API.**
- **Level → brotli Quality mapping.** v0.5 `br` streaming ignores `level` (uses brotli `.default` quality), matching v0.4 one-shot behavior.

### Phase 25
- Tranche 25A of [RFC-0030](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0030-phase-25-anchor-swift-content-encoding-v0.5-streaming.md). Wires the codec-tier streaming sweep (Phase 22-24) through the HTTP `Content-Encoding` layer for single-coding bodies.

## [0.4.0] - 2026-05-13

### Added
- **`br` (Brotli) encode** via swift-brotli 0.2.0's encoder. `ContentEncoding.encode(_:contentEncoding:level:)` now accepts `br` (and multi-coding chains containing `br`). Closes symmetric encode/decode story across all five web codings (identity / gzip / deflate / br + raw deflate via swift-deflate direct).
- `ContentEncodingError.encodingFailed(String)` case for encoder-side errors (additive; existing switch consumers must extend their exhaustive match).
- 2 new tests covering `br` encode round-trip and `br` in encode chain.

### Changed
- swift-brotli dep bumped 0.1.0 → 0.2.0 (encoder added in upstream's v0.2).

### Notes
- The `level` parameter is ignored for `br` — v0.4 always uses brotli `.default` quality (level 6). Map Level → brotli Quality in a future v0.5 if adopter demand surfaces.
- swift-brotli v0.2's encoder produces valid brotli streams but does NOT match the reference encoder's compression ratio. See swift-brotli v0.2 CHANGELOG for the explicit non-goals list.

### Unchanged from v0.3
- Decode path bit-for-bit unchanged.

## [0.3.0] - 2026-05-12

### Added
- **`br` (Brotli) decode** routed through swift-brotli 0.1.0. `Content-Encoding: br` and case-insensitive variants now decode end-to-end. Multi-coding chains containing `br` (e.g. `gzip, br` for decode) work.
- 2 new tests covering `br` decode and case-insensitivity.

### Changed
- swift-brotli 0.1.0 added as a direct dep.

### Unchanged from v0.2
- `ContentEncoding.decode(_:contentEncoding:)` — bit-for-bit unchanged for non-`br` codings.
- `ContentEncoding.encode(_:contentEncoding:level:)` — `br` is NOT yet supported on encode (swift-brotli v0.1 ships decoder-only); encoding `br` throws `.unsupportedEncoding("br")`. Encoder support arrives when swift-brotli v0.2 ships.
- `ContentEncodingError` cases — both v0.1 cases preserved.

### Limitations (out of scope for v0.3)
- Brotli encoding. Lands when swift-brotli v0.2 ships.
- zstd, compress.
- Streaming encoding.

## [0.2.0] - 2026-05-12

### Added
- `ContentEncoding.encode(_:contentEncoding:level:)` — mirror of the v0.1 decoder. Parses the header into a coding list and applies them left-to-right per RFC 9110 § 8.4. Supports `identity`, `gzip` / `x-gzip` (via swift-gzip v0.2), and `deflate` / `x-deflate` (via swift-zlib v0.2). Empty / whitespace-only header → passthrough.
- `ContentEncoding.Level` typealias for `Deflate.Encoder.Level` — `.none` / `.fast` / `.default` / `.best`. Forwarded to the underlying codec; `identity` ignores it.
- 22 new tests across 4 suites covering API surface, per-coding round-trip (gzip/x-gzip/deflate/x-deflate × four levels each), multi-coding round-trips (`gzip, deflate` / `deflate, gzip` / `identity, gzip` / whitespace-tolerant parsing), unsupported-coding errors (`br`, `zstd`, unsupported in chain), and v0.1 stability.

### Changed
- swift-gzip dep bumped from 0.1.0 to 0.2.0.
- swift-zlib dep bumped from 0.1.0 to 0.2.0.
- swift-deflate 0.2.0 added as a direct dep so the public `Level` typealias resolves cleanly without forcing consumers to `import Deflate`.

### Unchanged from v0.1
- `ContentEncoding.decode(_:contentEncoding:)` — bit-for-bit unchanged.
- `ContentEncodingError` cases — both v0.1 cases preserved.
- Coding multiplex semantics (case-insensitivity, whitespace handling, comma-separated tokens, `identity` passthrough).

### Limitations (out of scope for v0.2)
- Brotli (`br`), zstd (`zstd`), legacy compress (`compress`). Brotli is a Phase 10 candidate per RFC-0014.
- Streaming encoding. v0.2 takes a single full `Bytes` input.
- `Accept-Encoding` negotiation — separate concern; consumers compose at the request layer.

## [0.1.0] - 2026-05-10

### Added
- `ContentEncoding.decode(_:contentEncoding:)` — header-driven multiplexer that parses an HTTP `Content-Encoding` value and dispatches to swift-gzip / swift-zlib / passthrough.
- Supported codings (case-insensitive): `identity`, `gzip`, `x-gzip`, `deflate`, `x-deflate`. The `deflate` coding routes through swift-zlib because HTTP `Content-Encoding: deflate` actually means zlib-framed DEFLATE per RFC 7230 § 4.2.2 — not raw DEFLATE.
- Multi-coding parsing per RFC 9110 § 8.4: comma-separated codings apply right-to-left at decode time.
- `ContentEncodingError` typed-throws enum (`unsupportedEncoding(String)` for `br`/`zstd`/`compress`/etc.; `decodingFailed(String)` for inner-codec failures).
- 17 tests across 4 suites covering: header parsing (empty, single, multi, case-insensitivity, empty entries dropped), single-coding decode (identity, gzip, x-gzip, deflate, x-deflate, uppercase, whitespace), error paths (unsupported, malformed payload, multi-coding with unsupported in chain), and multi-coding chaining.

### Dependencies
- `swift-bytes` 0.1.0 — input/output buffer.
- `swift-gzip` 0.1.0 — RFC 1952 decoder.
- `swift-zlib` 0.1.0 — RFC 1950 decoder.

### Limitations (out of scope for v0.1)
- **Brotli (`br`)** — different algorithm; throws `.unsupportedEncoding("br")` until the brotli package lands.
- **zstd**, **compress** (LZW) — defer.
- **Encoder side.** v0.1 decodes only; the v0.2 minor release adds an `encode(_:contentEncoding:)` method once the underlying codecs ship their encoders.
- `Codable` bridging — same Foundation-free / non-Codable differentiator as the rest of the ecosystem.
