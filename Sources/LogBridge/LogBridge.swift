// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// Apple swift-log LogHandler that emits OTLP log records with
/// automatic trace correlation via swift-distributed-tracing.
///
/// Mirrors swift-distributed-tracing-bridge's factory + flush pattern.
/// See ``OTLPLogHandler`` for the public surface.
public enum LogBridge: Sendable {}
