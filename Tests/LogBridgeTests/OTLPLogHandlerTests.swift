// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Logging
import OTLPExporter
import Testing
import Time
@testable import LogBridge

@Suite("OTLPLogHandler")
struct OTLPLogHandlerTests {
    private static func makeHandler(
        logLevel: Logger.Level = .trace,
        clock: @escaping @Sendable () -> Time.Instant = { Time.Instant(nanosecondsSinceEpoch: 1_700_000_000_000_000_000) }
    ) -> OTLPLogHandler {
        OTLPLogHandler(
            resource: OTLP.Resource(),
            scope: OTLP.InstrumentationScope(name: "test"),
            logLevel: logLevel,
            nextWallInstant: clock
        )
    }

    @Test("empty buffer flushes to empty Bytes")
    func emptyFlush() {
        let handler = Self.makeHandler()
        let bytes = handler.flushExport()
        #expect(bytes.count == 0)
    }

    @Test("log .info captures the message as body")
    func logInfo() {
        let handler = Self.makeHandler()
        handler.log(level: .info, message: "hello", metadata: nil,
                    source: "src", file: "f.swift", function: "fn()", line: 42)
        #expect(handler.bufferedRecordCount == 1)
        let records = handler.takeBufferedLogRecords()
        #expect(records.count == 1)
        #expect(records[0].body == .string("hello"))
        #expect(records[0].severityNumber == .info)
        #expect(records[0].severityText == "info")
        #expect(records[0].timeUnixNano == 1_700_000_000_000_000_000)
    }

    @Test("logLevel filters records below threshold")
    func levelFilter() {
        let handler = Self.makeHandler(logLevel: .info)
        handler.log(level: .debug, message: "below", metadata: nil,
                    source: "s", file: "f", function: "fn", line: 1)
        #expect(handler.bufferedRecordCount == 0)
        handler.log(level: .info, message: "at-threshold", metadata: nil,
                    source: "s", file: "f", function: "fn", line: 1)
        #expect(handler.bufferedRecordCount == 1)
    }

    @Test("all 7 severity levels map to OTLP SeverityNumber")
    func severityMapping() {
        let cases: [(Logger.Level, OTLP.SeverityNumber)] = [
            (.trace, .trace),
            (.debug, .debug),
            (.info, .info),
            (.notice, .info2),
            (.warning, .warn),
            (.error, .error),
            (.critical, .fatal)
        ]
        for (level, expected) in cases {
            #expect(OTLPLogHandler.severityNumber(level) == expected)
        }
    }

    @Test("flushExport returns non-empty bytes for non-empty buffer")
    func nonEmptyFlush() {
        let handler = Self.makeHandler()
        handler.log(level: .info, message: "x", metadata: nil,
                    source: "s", file: "f", function: "fn", line: 1)
        let bytes = handler.flushExport()
        #expect(bytes.count > 0)
        #expect(handler.bufferedRecordCount == 0)
    }

    @Test("handler.metadata is merged into emitted record attributes")
    func handlerMetadataMerged() {
        let handler = Self.makeHandler()
        handler.metadata["user.id"] = .string("u-1")
        handler.log(level: .info, message: "x", metadata: nil,
                    source: "s", file: "f", function: "fn", line: 1)
        let recs = handler.takeBufferedLogRecords()
        let userIDAttr = recs[0].attributes.first { $0.key == "user.id" }
        #expect(userIDAttr?.value == .string("u-1"))
    }

    @Test("call-site metadata overrides handler metadata on key collision")
    func callSiteOverridesHandler() {
        let handler = Self.makeHandler()
        handler.metadata["k"] = .string("from-handler")
        handler.log(level: .info, message: "x",
                    metadata: ["k": .string("from-call-site")],
                    source: "s", file: "f", function: "fn", line: 1)
        let recs = handler.takeBufferedLogRecords()
        let attr = recs[0].attributes.first { $0.key == "k" }
        #expect(attr?.value == .string("from-call-site"))
    }

    @Test("source/file/function/line map to code.* attributes")
    func codeAttributes() {
        let handler = Self.makeHandler()
        handler.log(level: .info, message: "x", metadata: nil,
                    source: "myapp.checkout", file: "Checkout.swift",
                    function: "process()", line: 42)
        let recs = handler.takeBufferedLogRecords()
        let attrs = Dictionary(uniqueKeysWithValues: recs[0].attributes.map { ($0.key, $0.value) })
        #expect(attrs["code.namespace"] == .string("myapp.checkout"))
        #expect(attrs["code.filepath"] == .string("Checkout.swift"))
        #expect(attrs["code.function"] == .string("process()"))
        #expect(attrs["code.lineno"] == .int(42))
    }

    @Test("subscript reads + writes handler metadata")
    func subscriptAccess() {
        let handler = Self.makeHandler()
        handler[metadataKey: "service.name"] = .string("checkout")
        #expect(handler[metadataKey: "service.name"] == .string("checkout"))
        handler[metadataKey: "service.name"] = nil
        #expect(handler[metadataKey: "service.name"] == nil)
    }

    @Test("nextWallInstant injection produces expected timeUnixNano")
    func customClock() {
        let custom: @Sendable () -> Time.Instant = {
            Time.Instant(nanosecondsSinceEpoch: 1_234_567_890_000_000_000)
        }
        let handler = OTLPLogHandler(
            resource: OTLP.Resource(),
            scope: OTLP.InstrumentationScope(name: "t"),
            logLevel: .trace,
            nextWallInstant: custom
        )
        handler.log(level: .info, message: "x", metadata: nil,
                    source: "s", file: "f", function: "fn", line: 1)
        let recs = handler.takeBufferedLogRecords()
        #expect(recs[0].timeUnixNano == 1_234_567_890_000_000_000)
    }

    @Test("bufferedRecordCount tracks state correctly")
    func bufferedCount() {
        let handler = Self.makeHandler()
        #expect(handler.bufferedRecordCount == 0)
        for _ in 0..<3 {
            handler.log(level: .info, message: "x", metadata: nil,
                        source: "s", file: "f", function: "fn", line: 1)
        }
        #expect(handler.bufferedRecordCount == 3)
        _ = handler.takeBufferedLogRecords()
        #expect(handler.bufferedRecordCount == 0)
    }

    @Test("concurrent log() calls are thread-safe")
    func concurrentLogs() async {
        let handler = Self.makeHandler()
        await withTaskGroup(of: Void.self) { group in
            for i in 0..<100 {
                group.addTask {
                    handler.log(level: .info, message: "msg-\(i)", metadata: nil,
                                source: "s", file: "f", function: "fn", line: 1)
                }
            }
        }
        #expect(handler.bufferedRecordCount == 100)
    }
}
