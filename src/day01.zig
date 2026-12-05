const std = @import("std");
const bench = @import("bench.zig");

const input = std.mem.trim(u8, @embedFile("day01.txt"), "\n");
const input_test = std.mem.trim(u8, @embedFile("day01_test.txt"), "\n");

/// scanNumber scans a number in a string. Much more efficient than std.fmt.parseInt
/// since we ignore '-' and other characters that could define a number (like hex, etc...).
/// A very naive implementation, yet the fastest for Advent of Code.
fn scanNumber(comptime T: type, data: []const u8, idx: *usize) ?T {
    if (idx.* >= data.len) return null;
    var char = data[idx.*];
    if (char < '0' or char > '9') return null;
    // Peel the first digit so the loop body has no optional branch.
    var number: T = char - '0';
    while (true) {
        idx.* += 1;
        if (idx.* >= data.len) return number;
        char = data[idx.*];
        if (char < '0' or char > '9') return number;
        number = number * 10 + (char - '0');
    }
}

fn day01(data: []const u8) !usize {
    return pick(data, false);
}

fn day01p2(data: []const u8) !usize {
    return pick(data, true);
}

fn pick(data: []const u8, comptime least: bool) !usize {
    // shortcut: assumes every number is < 10_000, use a hash map if inputs can be larger
    var counts = std.mem.zeroes([10_000]u32);
    var lines = std.mem.splitScalar(u8, data, '\n');
    while (lines.next()) |line| {
        var ch_idx: usize = 0;
        const v = scanNumber(i64, line, &ch_idx) orelse unreachable;
        counts[@intCast(v)] += 1;
    }
    // top/bottom 3 by count, first occurrence wins ties
    const none: u32 = if (least) std.math.maxInt(u32) else 0;
    var top: [3]struct { count: u32, number: usize } = .{ .{ .count = none, .number = 0 }, .{ .count = none, .number = 0 }, .{ .count = none, .number = 0 } };
    for (counts, 0..) |count, number| {
        if (least and count == 0) continue;
        for (0..3) |i| {
            const better = if (least) count < top[i].count else count > top[i].count;
            if (better) {
                var j: usize = 2;
                while (j > i) : (j -= 1) top[j] = top[j - 1];
                top[i] = .{ .count = count, .number = number };
                break;
            }
        }
    }
    return top[0].number * top[1].number * top[2].number;
}

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    const start = std.Io.Timestamp.now(io, .awake);
    const result_p1 = try day01(input);
    const p1_time = start.durationTo(std.Io.Timestamp.now(io, .awake)).nanoseconds;
    const result_p2 = try day01p2(input);
    const p2_time = start.durationTo(std.Io.Timestamp.now(io, .awake)).nanoseconds;
    std.debug.print("day01 p1: {} in {}ns\n", .{ result_p1, p1_time });
    std.debug.print("day01 p2: {} in {}ns\n", .{ result_p2, p2_time });
    try bench.run(std.heap.page_allocator, io, "day01 p1", day01, .{input});
    try bench.run(std.heap.page_allocator, io, "day01 p2", day01p2, .{input});
}

test "day01" {
    const result = try day01(input_test);
    const expect = 186276;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day01p2" {
    const result = try day01p2(input_test);
    const expect = 193050;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
