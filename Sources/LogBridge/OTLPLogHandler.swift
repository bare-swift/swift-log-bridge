// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import Logging
import OTLPExporter
import LogOTLP
import Synchronization
import Time
import Tracing
import TracingOTLP

/// Apple swift-log `LogHandler` that emits `OTLP.LogRecord` to an
/// internal buffer. Caller drains via ``flushExport()`` (OTLP-encoded
/// `Bytes`) or ``takeBufferedLogRecords()`` (`[OTLP.LogRecord]` for
/// custom transport).
///
/// Bootstrap once at startup:
///
/// ```swift
/// let handler = OTLPLogHandler(resource: ..., scope: ...)
/// LoggingSystem.bootstrap { _ in handler }
/// ```
///
/// When called inside a swift-distributed-tracing span (e.g., via
/// `OTLPTracer` from swift-distributed-tracing-bridge), the handler
/// automatically reads `ServiceContext.current?.otlpTraceIDs` and
/// fills `traceID` / `spanID` / `flags` on the emitted record.
public final class OTLPLogHandler: LogHandler, @unchecked Sendable {
    public var logLevel: Logger.Level
    public var metadata: Logger.Metadata

    let resource: OTLP.Resource
    let scope: OTLP.InstrumentationScope
    private let nextWallInstant: @Sendable () -> Time.Instant
    private let buffer: Mutex<[OTLP.LogRecord]>

    public init(
        resource: OTLP.Resource = OTLP.Resource(),
        scope: OTLP.InstrumentationScope = OTLP.InstrumentationScope(),
        logLevel: Logger.Level = .info,
        nextWallInstant: @escaping @Sendable () -> Time.Instant = defaultWallClock
    ) {
        self.resource = resource
        self.scope = scope
        self.logLevel = logLevel
        self.metadata = [:]
        self.nextWallInstant = nextWallInstant
        self.buffer = Mutex([])
    }

    public subscript(metadataKey key: String) -> Logger.Metadata.Value? {
        get { metadata[key] }
        set { metadata[key] = newValue }
    }

    public func log(
        level: Logger.Level,
        message: Logger.Message,
        metadata explicitMetadata: Logger.Metadata?,
        source: String,
        file: String,
        function: String,
        line: UInt
    ) {
        if level < logLevel { return }
        let now = nextWallInstant()
        var merged = metadata
        if let explicit = explicitMetadata {
            for (k, v) in explicit { merged[k] = v }
        }
        let attrs = Self.attributes(
            merged: merged, source: source, file: file, function: function, line: line
        )
        let context = ServiceContext.current ?? .topLevel
        let traceContext = OTLP.TraceContext.current(in: context)
        let timeNano = UInt64(max(now.nanosecondsSinceEpoch, 0))
        let severity = Self.severityNumber(level)
        let body: OTLP.AnyValue = .string("\(message)")

        let record: OTLP.LogRecord
        if let tc = traceContext {
            record = OTLP.LogRecord(
                timeUnixNano: timeNano,
                severityNumber: severity,
                severityText: "\(level)",
                body: body,
                attributes: attrs,
                traceContext: tc
            )
        } else {
            record = OTLP.LogRecord(
                timeUnixNano: timeNano,
                severityNumber: severity,
                severityText: "\(level)",
                body: body,
                attributes: attrs
            )
        }
        buffer.withLock { $0.append(record) }
    }

    /// Count of buffered records (for tests / metrics).
    public var bufferedRecordCount: Int {
        buffer.withLock { $0.count }
    }

    /// Drain without encoding (custom transport).
    public func takeBufferedLogRecords() -> [OTLP.LogRecord] {
        buffer.withLock { recs in
            let drained = recs
            recs.removeAll(keepingCapacity: true)
            return drained
        }
    }

    /// Drain + encode to OTLP/HTTP/protobuf body bytes.
    public func flushExport() -> Bytes {
        let records = takeBufferedLogRecords()
        if records.isEmpty { return Bytes() }
        let req = OTLP.ExportLogsServiceRequest(resourceLogs: [
            OTLP.ResourceLogs(
                resource: resource,
                scopeLogs: [
                    OTLP.ScopeLogs(scope: scope, logRecords: records)
                ]
            )
        ])
        return OTLP.encodeLogs(req)
    }
}

extension OTLPLogHandler {
    /// Map swift-log `Logger.Level` to OTLP `SeverityNumber`.
    @usableFromInline
    internal static func severityNumber(_ level: Logger.Level) -> OTLP.SeverityNumber {
        switch level {
        case .trace:    return .trace
        case .debug:    return .debug
        case .info:     return .info
        case .notice:   return .info2
        case .warning:  return .warn
        case .error:    return .error
        case .critical: return .fatal
        }
    }

    /// Recursively map `Logger.MetadataValue` to `OTLP.AnyValue`.
    @usableFromInline
    internal static func anyValue(_ value: Logger.MetadataValue) -> OTLP.AnyValue {
        switch value {
        case .string(let s):
            return .string(s)
        case .stringConvertible(let c):
            return .string(String(describing: c))
        case .dictionary(let d):
            let kvs = d.map { OTLP.KeyValue(key: $0.key, value: anyValue($0.value)) }
            return .kvlist(kvs)
        case .array(let a):
            return .array(a.map(anyValue))
        }
    }

    /// Build the OTLP attribute list from merged metadata + code.* attrs.
    @usableFromInline
    internal static func attributes(
        merged metadata: Logger.Metadata,
        source: String,
        file: String,
        function: String,
        line: UInt
    ) -> [OTLP.KeyValue] {
        var out: [OTLP.KeyValue] = []
        out.reserveCapacity(metadata.count + 4)
        for (key, value) in metadata {
            out.append(OTLP.KeyValue(key: key, value: anyValue(value)))
        }
        out.append(OTLP.KeyValue(key: "code.namespace", value: .string(source)))
        out.append(OTLP.KeyValue(key: "code.filepath", value: .string(file)))
        out.append(OTLP.KeyValue(key: "code.function", value: .string(function)))
        out.append(OTLP.KeyValue(key: "code.lineno", value: .int(Int64(line))))
        return out
    }
}
