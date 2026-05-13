# ``LogBridge``

Apple swift-log LogHandler that emits OTLP log records with automatic trace correlation. Sendable, Foundation-free.

## Overview

`LogBridge` bridges Apple's [`swift-log`](https://github.com/apple/swift-log)
into [`swift-log-otlp`](https://github.com/bare-swift/swift-log-otlp). Bootstrap
once at startup with `OTLPLogHandler`; standard `Logger` calls accumulate
into an in-memory buffer; the caller drains via ``OTLPLogHandler/flushExport()``
to get OTLP-encoded `Bytes` ready for `HTTP POST /v1/logs`.

When the active swift-distributed-tracing `ServiceContext` has trace IDs
set (typically by the `OTLPTracer` from
[`swift-distributed-tracing-bridge`](https://github.com/bare-swift/swift-distributed-tracing-bridge)),
the handler reads them and fills `traceID` / `spanID` / `flags` on the
emitted record automatically — no per-call-site plumbing required.

```swift
import Logging
import LogBridge
import OTLPExporter

let handler = OTLPLogHandler(
    resource: OTLP.Resource(attributes: [
        OTLP.KeyValue(key: "service.name", value: .string("api"))
    ]),
    scope: OTLP.InstrumentationScope(name: "myapp", version: "1.0")
)
LoggingSystem.bootstrap { _ in handler }

let logger = Logger(label: "checkout")
logger.info("payment received", metadata: ["order.id": "o-1"])

let payload = handler.flushExport()
// HTTP POST /v1/logs, Content-Type: application/x-protobuf
```

Per [RFC-0021](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0021-phase-16-anchor-swift-distributed-tracing-otlp.md),
this is Tranche 16A of Phase 16.

## Topics

### Log Handler

- ``OTLPLogHandler``

### Trace Correlation

`OTLP.TraceContext.current(in:)` bridges swift-distributed-tracing's
`ServiceContext.otlpTraceIDs` to an `OTLP.TraceContext`. See the
README for usage.

### Errors

- ``LogBridgeError``

### Top-level

- ``LogBridge``
