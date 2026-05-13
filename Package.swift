// swift-tools-version: 6.0
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

import PackageDescription

let package = Package(
    name: "swift-log-bridge",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "LogBridge", targets: ["LogBridge"])
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-docc-plugin.git", from: "1.4.0"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.5.0"),
        .package(url: "https://github.com/apple/swift-distributed-tracing.git", from: "1.0.0"),
        .package(url: "https://github.com/bare-swift/swift-bytes.git", from: "0.1.0"),
        .package(url: "https://github.com/bare-swift/swift-time.git", from: "0.1.0"),
        .package(url: "https://github.com/bare-swift/swift-otlp-exporter.git", from: "0.1.0"),
        .package(url: "https://github.com/bare-swift/swift-tracing-otlp.git", from: "0.3.0"),
        .package(url: "https://github.com/bare-swift/swift-log-otlp.git", from: "0.3.0"),
        .package(url: "https://github.com/bare-swift/swift-distributed-tracing-bridge.git", from: "0.1.0")
    ],
    targets: [
        .target(
            name: "LogBridge",
            dependencies: [
                .product(name: "Logging", package: "swift-log"),
                .product(name: "Tracing", package: "swift-distributed-tracing"),
                .product(name: "Bytes", package: "swift-bytes"),
                .product(name: "Time", package: "swift-time"),
                .product(name: "OTLPExporter", package: "swift-otlp-exporter"),
                .product(name: "TracingOTLP", package: "swift-tracing-otlp"),
                .product(name: "LogOTLP", package: "swift-log-otlp"),
                .product(name: "DistributedTracingBridge", package: "swift-distributed-tracing-bridge")
            ]
        ),
        .testTarget(
            name: "LogBridgeTests",
            dependencies: ["LogBridge"]
        )
    ]
)
