const std = @import("std");
const bench = @import("bench.zig");

const input = std.mem.trim(u8, @embedFile("day04.txt"), "\n");

fn day04(data: []const u8) !usize {
    // Per-line: shortest period; accumulate over all lines.
    var total: usize = 0;
    var lines = std.mem.splitScalar(u8, data, '\n');
    while (lines.next()) |line| {
        if (line.len == 0) continue;
        total += try period(line);
    }
    return total;
}

fn day04p2(allocator: std.mem.Allocator, data: []const u8) !usize {
    // One big line: newlines removed.
    const buf = try allocator.alloc(u8, data.len);
    defer allocator.free(buf);
    var n: usize = 0;
    for (data) |c| {
        if (c != '\n') {
            buf[n] = c;
            n += 1;
        }
    }
    return try period(buf[0..n]);
}

fn period(line: []const u8) !usize {
    // Smallest period `len` such that every fixed char at index i forces the
    // same char at i+len, i+2*len, ... ('?' is a wildcard and never conflicts).
    for (1..line.len + 1) |len| {
        var ok = true;
        for (0..line.len) |i| {
            const c = line[i];
            if (c == '?') continue;
            var j = i + len;
            while (j < line.len) : (j += len) {
                if (line[j] != '?' and line[j] != c) {
                    ok = false;
                    break;
                }
            }
            if (!ok) break;
        }
        if (ok) return len;
    }
    return line.len;
}

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    // Static memory pool: no OS heap calls inside the timed region.
    var pool: [input.len + 16]u8 = undefined;
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const allocator = fba.allocator();
    const start = std.Io.Timestamp.now(io, .awake);
    const result_p1 = try day04(input);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const p1_time = start.durationTo(after_p1).nanoseconds;
    const result_p2 = try day04p2(allocator, input);
    const p2_time = after_p1.durationTo(std.Io.Timestamp.now(io, .awake)).nanoseconds;
    std.debug.print("day04 p1: {} in {}ns\n", .{ result_p1, p1_time });
    std.debug.print("day04 p2: {} in {}ns\n", .{ result_p2, p2_time });
    try bench.run(std.heap.page_allocator, io, "day04 p1", day04, .{input});
    try bench.run(std.heap.page_allocator, io, "day04 p2", day04p2, .{ allocator, input });
}

test "day04" {
    const result = try day04("rgbrgbrgbr");
    const expect = 3;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day04.1" {
    const result = try day04("?rv");
    const expect = 2;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day04.2" {
    const result = try day04("o??v???y");
    const expect = 5;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day04.3" {
    const result = try day04("??bg?v??");
    const expect = 4;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day04.4" {
    const result = try day04("??b?????");
    const expect = 1;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day04.5" {
    const result = try day04("???");
    const expect = 1;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day04p2" {
    const result = try day04p2(std.heap.page_allocator, "rro???g?g?????r???????g???yy?v?o???vb?g???y??v?or????r?o????????r??v?r");
    const expect = 16;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
