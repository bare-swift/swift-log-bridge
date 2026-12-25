# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [0.3.0] - 2026-12-25

### Changed

- Depends on swift-otlp-exporter 1.0 (was 0.x), so the package can share a build with the rest of the ecosystem (RFC-0054). In SwiftPM, `from: "0.1.0"` stops below 1.0.0. The 1.0 APIs match the last 0.x, so nothing else changes. Also moves to swift-tracing-otlp 0.5, swift-log-otlp 0.5 and swift-distributed-tracing-bridge 0.4, which are on the same 1.0 dependency.

## [0.2.0] - 2026-12-20

### Changed
- Depends on swift-bytes 1.0 (was 0.x), so the package can share a build with the rest of the ecosystem (RFC-0054). In SwiftPM, `from: "0.1.0"` stops below 1.0.0. The 1.0 APIs match the last 0.x, so nothing else changes. Also raises the floors to swift-otlp-exporter 0.2, swift-tracing-otlp 0.4, swift-log-otlp 0.4 and swift-distributed-tracing-bridge 0.3, which are on the same 1.0 dependencies.
- Minimum toolchain raised to Swift 6.4 (`swift-tools-version: 6.4`), per [RFC-0044](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0044-swift-6.4-toolchain-floor.md). CI now builds and tests on Swift 6.4 on macOS and Linux. No source or API changes.

### Fixed

- `OTLPLogHandler` locks with a `pthread_mutex_t` wrapper instead of `Synchronization.Mutex`. On Linux, `Mutex` uses futex calls that ThreadSanitizer cannot see, so the sanitizer job reported a race in `log(...)` on every run (main has been red since 2026-12-18). Behaviour is unchanged.

## [0.1.0] - 2026-05-13

### Added
- `OTLPLogHandler` — Apple swift-log `LogHandler` that emits `OTLP.LogRecord` to an internal buffer.
- `OTLPLogHandler.flushExport() -> Bytes` — drains buffered records and encodes as OTLP/HTTP/protobuf body for `POST /v1/logs`.
- `OTLPLogHandler.takeBufferedLogRecords() -> [OTLP.LogRecord]` — drains without encoding (custom transport).
- `OTLPLogHandler.bufferedRecordCount: Int` — observability.
- Severity mapping: swift-log `Logger.Level` (.trace/.debug/.info/.notice/.warning/.error/.critical) → OTLP `SeverityNumber` (.trace/.debug/.info/.info2/.warn/.error/.fatal).
- Metadata mapping: `Logger.Metadata.Value` recursively flattens into `OTLP.AnyValue` (.string/.kvlist/.array/.stringConvertible via `String(describing:)`).
- OpenTelemetry-conformant attributes: `source` → `code.namespace`, `file` → `code.filepath`, `function` → `code.function`, `line` → `code.lineno`.
- `OTLP.TraceContext.current(in:)` extension — bridges swift-distributed-tracing's `ServiceContext.otlpTraceIDs` (from swift-distributed-tracing-bridge) into an `OTLP.TraceContext` for cross-signal correlation. Returns `nil` if no active context.
- Automatic trace correlation: `log(...)` reads `ServiceContext.current?.otlpTraceIDs` and uses `OTLP.LogRecord(traceContext:)` (from swift-log-otlp v0.3) to fill `traceID` / `spanID` / `flags`. Trace flags default to `0x01` (sampled) when correlation is active.
- `defaultWallClock` — POSIX `clock_gettime(CLOCK_REALTIME)` wrapper via `Darwin` / `Glibc` (Foundation-free). Injectable via `nextWallInstant:` on `OTLPLogHandler` init.
- `LogBridgeError` typed-throws enum (no cases in v0.1; reserved as extension point).
- 25 tests across 4 suites (12 OTLPLogHandler + 5 TraceContextCurrent + 6 EndToEnd + 2 LogBridgeError).

### Dependencies
- Apple swift-log 1.5.0+
- Apple swift-distributed-tracing 1.0.0+
- bare-swift: swift-bytes, swift-time, swift-otlp-exporter, swift-tracing-otlp 0.3, swift-log-otlp 0.3, swift-distributed-tracing-bridge 0.1
- Deepest direct dep graph in the bare-swift ecosystem to date.

### Limitations (out of scope for v0.1)
- No HTTP transport (caller wires `Bytes` from `flushExport()` to their HTTP client).
- No sampler — every record above `logLevel` is buffered.
- No batch / buffer-bounded / retry — buffer grows unbounded until flushed.
- No W3C `traceparent` extract/inject at log time (depends on swift-distributed-tracing-bridge v0.2 adding W3C propagation; this handler will pick it up automatically).
- No new `OTLPTracer` — already in swift-distributed-tracing-bridge v0.1.

### Phase 16
- Tranche 16A of [RFC-0021](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0021-phase-16-anchor-swift-distributed-tracing-otlp.md). Closes Phase 14's documented "implicit-context bridge" gap for the log signal. RFC named the package `swift-distributed-tracing-otlp`; brainstorm-phase reality-check renamed to `swift-log-bridge` after finding the OTLPTracer already exists in swift-distributed-tracing-bridge.
