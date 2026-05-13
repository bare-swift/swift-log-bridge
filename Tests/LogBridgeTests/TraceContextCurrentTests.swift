// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import Bytes
import DistributedTracingBridge
import OTLPExporter
import ServiceContextModule
import Testing
import TracingOTLP
@testable import LogBridge

@Suite("OTLP.TraceContext.current")
struct TraceContextCurrentTests {
    private static let traceID = Bytes([
        0x4b, 0xf9, 0x2f, 0x35, 0x77, 0xb3, 0x4d, 0xa6,
        0xa3, 0xce, 0x92, 0x9d, 0x0e, 0x0e, 0x47, 0x36
    ])
    private static let spanID = Bytes([
        0x00, 0xf0, 0x67, 0xaa, 0x0b, 0xa9, 0x02, 0xb7
    ])

    @Test(".topLevel ServiceContext yields nil (no otlpTraceIDs set)")
    func topLevelNil() {
        let ctx = ServiceContext.topLevel
        #expect(OTLP.TraceContext.current(in: ctx) == nil)
    }

    @Test("ServiceContext with otlpTraceIDs yields a TraceContext")
    func presentIDs() {
        var ctx = ServiceContext.topLevel
        ctx.otlpTraceIDs = OTLPTraceIDs(traceID: Self.traceID, spanID: Self.spanID)
        let tc = OTLP.TraceContext.current(in: ctx)
        #expect(tc != nil)
        #expect(tc?.traceID == Self.traceID)
        #expect(tc?.spanID == Self.spanID)
    }

    @Test("default trace flags is 0x01 (sampled)")
    func defaultFlagsSampled() {
        var ctx = ServiceContext.topLevel
        ctx.otlpTraceIDs = OTLPTraceIDs(traceID: Self.traceID, spanID: Self.spanID)
        let tc = OTLP.TraceContext.current(in: ctx)
        #expect(tc?.traceFlags == 0x01)
        #expect(tc?.isSampled == true)
    }

    @Test("traceState is empty by default")
    func emptyTraceState() {
        var ctx = ServiceContext.topLevel
        ctx.otlpTraceIDs = OTLPTraceIDs(traceID: Self.traceID, spanID: Self.spanID)
        let tc = OTLP.TraceContext.current(in: ctx)
        #expect(tc?.traceState == "")
    }

    @Test("default argument is .topLevel")
    func defaultArgumentIsTopLevel() {
        #expect(OTLP.TraceContext.current() == nil)
    }
}
