// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

import Time

/// Sendable wall-clock function returning `Time.Instant`. Uses
/// POSIX `clock_gettime(CLOCK_REALTIME)` directly to stay Foundation-free.
public let defaultWallClock: @Sendable () -> Time.Instant = {
    #if canImport(Darwin) || canImport(Glibc)
    var ts = timespec()
    _ = clock_gettime(CLOCK_REALTIME, &ts)
    let nanos = Int64(ts.tv_sec) &* 1_000_000_000 &+ Int64(ts.tv_nsec)
    return Time.Instant(nanosecondsSinceEpoch: nanos)
    #else
    return Time.Instant(nanosecondsSinceEpoch: 0)
    #endif
}
