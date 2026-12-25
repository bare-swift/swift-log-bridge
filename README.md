# swift-log-bridge

Apple [`swift-log`](https://github.com/apple/swift-log) LogHandler that emits OTLP log records with automatic trace correlation. Sendable, Foundation-free.

Mirrors [`swift-distributed-tracing-bridge`](https://github.com/bare-swift/swift-distributed-tracing-bridge)'s shape: Apple-frontend → bare-swift backend, factory class with caller-driven flush.

Part of the [bare-swift](https://github.com/bare-swift) ecosystem. Phase 16 Tranche 16A.

## Install

```swift
.package(url: "https://github.com/bare-swift/swift-log-bridge.git", from: "0.3.0")
```

```swift
.product(name: "LogBridge", package: "swift-log-bridge")
```

## Usage

```swift
import Logging                            // Apple swift-log
import LogBridge                          // this package
import OTLPExporter

let handler = OTLPLogHandler(
    resource: OTLP.Resource(attributes: [
        OTLP.KeyValue(key: "service.name", value: .string("api"))
    ]),
    scope: OTLP.InstrumentationScope(name: "myapp", version: "1.0")
)
LoggingSystem.bootstrap { _ in handler }

// In app code, the standard swift-log API:
let logger = Logger(label: "checkout")
logger.info("payment received", metadata: ["order.id": "o-1"])

// Periodically (timer, request cycle, shutdown):
let payload = handler.flushExport()
// HTTP POST /v1/logs, Content-Type: application/x-protobuf, body = payload.storage
```

When called inside a `swift-distributed-tracing` span (e.g., via `OTLPTracer` from `swift-distributed-tracing-bridge`), the handler automatically reads `ServiceContext.current?.otlpTraceIDs` and fills `traceID` / `spanID` / `flags` on the emitted record.

## Documentation

Full DocC documentation: <https://bare-swift.github.io/swift-log-bridge/>

## License

Apache 2.0 with LLVM exception. See [LICENSE](./LICENSE) and [NOTICE](./NOTICE).
