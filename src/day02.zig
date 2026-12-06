const std = @import("std");

const input = std.mem.trim(u8, @embedFile("day02.txt"), "\n");

const pattern = "roygbv";

// Comptime char -> pattern-index table: forces a branchless lookup instead of
// the indirect jump table LLVM builds from indexOfScalar (which mispredicts
// on random input). 255 marks a non-colour byte, keeping the old panic shape.
const lookup = blk: {
    var table: [256]u8 = @splat(255);
    for (pattern, 0..) |c, i| table[c] = @intCast(i);
    break :blk table;
};

pub fn day02(data: []const u8) !usize {
    var steps: usize = 0;
    var cursor: usize = 0;
    for (data) |c| {
        const target = lookup[c];
        if (target == 255) return error.InvalidColour;
        // Walk right (cyclically); landing on the cursor's own char costs a full loop.
        const dist = (target + pattern.len - cursor) % pattern.len;
        steps += if (dist == 0) pattern.len else dist;
        cursor = target;
    }
    return steps;
}

pub fn day02p2(allocator: std.mem.Allocator, data: []const u8) !usize {
    // Counting sort: only 6 distinct chars, emit in descending legend order.
    var counts: [256]u32 = @splat(0);
    for (data) |c| counts[c] += 1;
    const sorted = try allocator.alloc(u8, data.len);
    defer allocator.free(sorted);
    var i: usize = 0;
    for ("rvbgyo") |c| {
        @memset(sorted[i .. i + counts[c]], c);
        i += counts[c];
    }
    return day02(sorted);
}

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    // Static memory pool: no OS heap calls inside the timed region.
    var pool: [input.len + 16]u8 = undefined;
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const allocator = fba.allocator();
    const start = std.Io.Timestamp.now(io, .awake);
    const result_p1 = try day02(input);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const p1_time = start.durationTo(after_p1).nanoseconds;
    const result_p2 = try day02p2(allocator, input);
    const p2_time = after_p1.durationTo(std.Io.Timestamp.now(io, .awake)).nanoseconds;
    std.debug.print("day02 p1: {} in {}ns\n", .{ result_p1, p1_time });
    std.debug.print("day02 p2: {} in {}ns\n", .{ result_p2, p2_time });
}

test "day02" {
    const result = try day02("obbvb");
    const expect = 16;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day02.1" {
    const result = try day02("roygbv");
    const expect = 11;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day02.2" {
    const result = try day02("vbgyor");
    const expect = 30;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day02.3" {
    const result = try day02("vvvvvv");
    const expect = 35;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day02p2" {
    const result = try day02p2(std.heap.page_allocator, "rybryb");
    const expect = 32;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day02p2.1" {
    const result = try day02p2(std.heap.page_allocator, "vrvbvg");
    const expect = 33;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day02p2.2" {
    const result = try day02p2(std.heap.page_allocator, "groovyyoyo");
    const expect = 55;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
test "day02p2.3" {
    const result = try day02p2(std.heap.page_allocator, "roygbvroygbvroygbv");
    const expect = 103;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
