const std = @import("std");

pub const deadline: std.Io.Duration = .fromSeconds(2);
const min_runs: usize = 4;
// Cap: at ~20ns/run the raw formula would ask for 100M samples (1.6GB).
const max_runs: usize = 1_000_000;

/// Set by the harness to reset the day allocator between runs: a
/// FixedBufferAllocator never reclaims interleaved frees, so a day function
/// that allocates per run would otherwise exhaust the pool.
pub var reset_day: ?*const fn () void = null;

/// Runs `func` repeatedly to fill a ~deadline budget, then prints
/// avg±stddev, min, max, p75, p99, p995 in nanoseconds.
pub fn run(
    allocator: std.mem.Allocator,
    io: std.Io,
    comptime name: []const u8,
    func: anytype,
    args: anytype,
) !void {
    const RT = @typeInfo(@TypeOf(func)).@"fn".return_type.?;
    const Payload = if (@typeInfo(RT) == .error_union) @typeInfo(RT).error_union.payload else RT;
    // Volatile sink: forces LLVM to keep the (otherwise pure and DCE-able) call.
    var sink_storage: Payload = undefined;
    const sink: *volatile Payload = &sink_storage;

    // Dummy run: its duration calibrates the run count.
    if (reset_day) |r| r();
    var t0 = std.Io.Timestamp.now(io, .awake);
    sink.* = try @call(.auto, func, args);
    const first_ns: i96 = t0.durationTo(std.Io.Timestamp.now(io, .awake)).nanoseconds;

    var runs = min_runs;
    if (first_ns > 0) {
        runs = @intCast(@max(@as(i96, min_runs), @min(@as(i96, max_runs), @divTrunc(deadline.nanoseconds, first_ns))));
    }

    const samples = try allocator.alloc(i96, runs);
    defer allocator.free(samples);
    for (samples) |*s| {
        if (reset_day) |r| r();
        const t = std.Io.Timestamp.now(io, .awake);
        sink.* = try @call(.auto, func, args);
        s.* = t.durationTo(std.Io.Timestamp.now(io, .awake)).nanoseconds;
    }
    _ = sink.*;
    std.mem.sort(i96, samples, {}, std.sort.asc(i96));

    var sum: f64 = 0;
    for (samples) |*s| sum += @floatFromInt(s.*);
    const avg = sum / @as(f64, @floatFromInt(runs));
    var m2: f64 = 0;
    for (samples) |s| {
        const d = @as(f64, @floatFromInt(s)) - avg;
        m2 += d * d;
    }
    const stddev = @sqrt(m2 / @as(f64, @floatFromInt(runs)));

    std.debug.print(
        "bench {s}: {d} runs, avg {d:.0}±{d:.0}ns, min {d}ns, max {d}ns, p75 {d}ns, p99 {d}ns, p995 {d}ns\n",
        .{ name, runs, avg, stddev, samples[0], samples[runs - 1], pct(samples, 0.75), pct(samples, 0.99), pct(samples, 0.995) },
    );

    // Machine-readable twin of the line above: one JSON object per benchmark on
    // stdout (the prose line stays on stderr), so tools/plot.py can chart the
    // results without parsing sentences.
    const json = try std.fmt.allocPrint(
        allocator,
        "{{\"lang\":\"zig\",\"bench\":\"{s}\",\"runs\":{d},\"avg_ns\":{d:.0},\"stddev_ns\":{d:.0},\"min_ns\":{d},\"max_ns\":{d},\"p75_ns\":{d},\"p99_ns\":{d},\"p995_ns\":{d}}}\n",
        .{ name, runs, avg, stddev, samples[0], samples[runs - 1], pct(samples, 0.75), pct(samples, 0.99), pct(samples, 0.995) },
    );
    defer allocator.free(json);
    try std.Io.File.stdout().writeStreamingAll(io, json);
}

fn pct(sorted: []const i96, p: f64) i96 {
    const rank = @max(1, @as(usize, @intFromFloat(@ceil(p * @as(f64, @floatFromInt(sorted.len))))));
    return sorted[rank - 1];
}

test "bench pct" {
    const s = [_]i96{ 10, 20, 30, 40 };
    try std.testing.expect(pct(&s, 0.75) == 30);
    try std.testing.expect(pct(&s, 0.99) == 40);
    try std.testing.expect(pct(&s, 1.0) == 40);
}
