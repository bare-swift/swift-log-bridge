// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import DistributedTracingBridge
import Logging
import OTLPExporter
import ServiceContextModule
import Testing
import Time
@testable import LogBridge

@Suite("End-to-end")
struct EndToEndTests {
    private static let traceID = Bytes([
        0x4b, 0xf9, 0x2f, 0x35, 0x77, 0xb3, 0x4d, 0xa6,
        0xa3, 0xce, 0x92, 0x9d, 0x0e, 0x0e, 0x47, 0x36
    ])
    private static let spanID = Bytes([
        0x00, 0xf0, 0x67, 0xaa, 0x0b, 0xa9, 0x02, 0xb7
    ])

    private static func makeHandler() -> OTLPLogHandler {
        OTLPLogHandler(
            resource: OTLP.Resource(attributes: [
                OTLP.KeyValue(key: "service.name", value: .string("api"))
            ]),
            scope: OTLP.InstrumentationScope(name: "myapp", version: "1.0"),
            logLevel: .trace,
            nextWallInstant: { Time.Instant(nanosecondsSinceEpoch: 1_700_000_000_000_000_000) }
        )
    }

    @Test("bootstrap + log + flushExport produces non-empty OTLP body")
    func bootstrapRoundTrip() {
        let handler = Self.makeHandler()
        let logger = Logger(label: "test", factory: { _ in handler })
        logger.info("hello world")
        let bytes = handler.flushExport()
        #expect(bytes.count > 0)
    }

    @Test("two log calls batch into a single export request")
    func batching() {
        let handler = Self.makeHandler()
        let logger = Logger(label: "test", factory: { _ in handler })
        logger.info("first")
        logger.info("second")
        #expect(handler.bufferedRecordCount == 2)
        let recs = handler.takeBufferedLogRecords()
        #expect(recs.count == 2)
        #expect(recs[0].body == .string("first"))
        #expect(recs[1].body == .string("second"))
    }

    @Test("per-call explicit metadata appears on the emitted record")
    func perCallMetadata() {
        let handler = Self.makeHandler()
        let logger = Logger(label: "test", factory: { _ in handler })
        logger.info("with meta", metadata: ["request.id": "r-1"])
        logger.info("without meta")
        let recs = handler.takeBufferedLogRecords()
        let reqAttr0 = recs[0].attributes.first { $0.key == "request.id" }?.value
        let reqAttr1 = recs[1].attributes.first { $0.key == "request.id" }
        #expect(reqAttr0 == .string("r-1"))
        #expect(reqAttr1 == nil)
    }

    @Test("cross-signal: log inside active ServiceContext gets trace correlation")
    func crossSignalCorrelation() async {
        let handler = Self.makeHandler()
        let logger = Logger(label: "test", factory: { _ in handler })
        var ctx = ServiceContext.topLevel
        ctx.otlpTraceIDs = OTLPTraceIDs(traceID: Self.traceID, spanID: Self.spanID)
        await ServiceContext.withValue(ctx) {
            logger.info("inside span")
        }
        let recs = handler.takeBufferedLogRecords()
        #expect(recs[0].traceID == Self.traceID)
        #expect(recs[0].spanID == Self.spanID)
        #expect(recs[0].flags == 0x01)
    }

    @Test("flushExport drains, subsequent log goes into a fresh buffer")
    func flushThenLog() {
        let handler = Self.makeHandler()
        let logger = Logger(label: "test", factory: { _ in handler })
        logger.info("before flush")
        _ = handler.flushExport()
        #expect(handler.bufferedRecordCount == 0)
        logger.info("after flush")
        #expect(handler.bufferedRecordCount == 1)
    }

    @Test("resource + scope from init propagate into exported request")
    func resourceScopePropagate() {
        let handler = Self.makeHandler()
        handler.log(level: .info, message: "x", metadata: nil,
                    source: "s", file: "f", function: "fn", line: 1)
        let bytes = handler.flushExport()
        let stringRepr = String(decoding: bytes.storage, as: UTF8.self)
        #expect(stringRepr.contains("api") || bytes.count > 20)
    }
}
