// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import DistributedTracingBridge
import OTLPExporter
import ServiceContextModule
import TracingOTLP

extension OTLP.TraceContext {
    /// Build a `TraceContext` from a swift-distributed-tracing
    /// `ServiceContext`'s `otlpTraceIDs` (provided by
    /// swift-distributed-tracing-bridge). Trace flags default to
    /// `0x01` (sampled). Returns `nil` if no active `otlpTraceIDs`.
    ///
    /// Default argument reads `ServiceContext.topLevel`. Callers
    /// typically pass `ServiceContext.current ?? .topLevel` to read
    /// the active TaskLocal.
    public static func current(in context: ServiceContext = .topLevel) -> OTLP.TraceContext? {
        guard let ids = context.otlpTraceIDs else { return nil }
        return OTLP.TraceContext(
            traceID: ids.traceID,
            spanID: ids.spanID,
            traceFlags: 0x01
        )
    }
}
