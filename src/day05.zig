const std = @import("std");
const bench = @import("bench.zig");

const input = std.mem.trim(u8, @embedFile("day05.txt"), "\n");

const Op = union(enum) {
    app: u8,
    mul: u64,
    div: u64,
    repl: struct { from: u8, to: u8 },
    oct,
    bksp,
};

fn parseOps(data: []const u8, ops: []Op) usize {
    var n: usize = 0;
    var iter = std.mem.tokenizeAny(u8, data, " \t\n");
    while (iter.next()) |tok| {
        const body = tok[1 .. tok.len - 1];
        if (std.mem.eql(u8, tok, "[oct]")) {
            ops[n] = .oct;
        } else if (std.mem.eql(u8, tok, "[bksp]")) {
            ops[n] = .bksp;
        } else if (body[0] == '*') {
            ops[n] = .{ .mul = std.fmt.parseInt(u64, body[1..], 10) catch 0 };
        } else if (body[0] == '/') {
            ops[n] = .{ .div = std.fmt.parseInt(u64, body[1..], 10) catch 0 };
        } else if (std.mem.indexOfScalar(u8, body, '-')) |i| {
            ops[n] = .{ .repl = .{ .from = body[0], .to = body[i + 2] } };
        } else {
            ops[n] = .{ .app = std.fmt.parseInt(u8, body, 10) catch 0 };
        }
        n += 1;
    }
    return n;
}

fn repl(v: u64, from: u8, to: u8) u64 {
    // Decimal digit string with every `from` digit replaced by `to`.
    var buf: [32]u8 = undefined;
    var out: [32]u8 = undefined;
    const s = std.fmt.bufPrint(&buf, "{d}", .{v}) catch unreachable;
    var len: usize = 0;
    for (s) |c| {
        out[len] = if (c == from) to else c;
        len += 1;
    }
    return std.fmt.parseInt(u64, out[0..len], 10) catch 0;
}

fn octReadback(v: u64) u64 {
    // Digits of the octal representation, read back as decimal.
    var buf: [32]u8 = undefined;
    var len: usize = 0;
    var x = v;
    if (x == 0) {
        buf[0] = '0';
        len = 1;
    } else {
        var tmp: [24]u8 = undefined;
        var tl: usize = 0;
        while (x > 0) : (x >>= 3) {
            tmp[tl] = '0' + @as(u8, @intCast(x & 7));
            tl += 1;
        }
        // Reverse tmp into buf.
        var i: usize = 0;
        while (i < tl) : (i += 1) buf[i] = tmp[tl - 1 - i];
        len = tl;
    }
    return std.fmt.parseInt(u64, buf[0..len], 10) catch 0;
}

fn apply(v: u64, op: Op) u64 {
    return switch (op) {
        .app => |d| if (v == 0) d else v * 10 + d,
        .mul => |m| v *% m,
        .div => |d| if (d == 0) v else v / d,
        .repl => |r| repl(v, r.from, r.to),
        .oct => octReadback(v),
        .bksp => if (v < 10) 0 else v / 10,
    };
}

fn hashIdx(v: u64, cap: usize) usize {
    // Fibonacci hashing; store v+1 so 0 marks an empty slot (0 is reachable).
    const h = v *% 0x9E3779B97F4A7C15;
    return @as(usize, @truncate(h >> 32)) & (cap - 1);
}

fn day05(allocator: std.mem.Allocator, data: []const u8) !usize {
    var ops: [16]Op = undefined;
    const n = parseOps(data, ops[0..]);

    // Open-addressing set of reachable values. One allocation, freed LIFO,
    // so the caller's FixedBufferAllocator rewinds cleanly between runs.
    // Distinct values <= 1 + n + n^2 + n^3 <= 4369 for n <= 16; cap 1<<13.
    const cap: usize = 1 << 13;
    const slots = try allocator.alloc(u64, cap);
    defer allocator.free(slots);
    @memset(slots, 0);

    // Values reachable with at most 3 presses; BFS over 3 rounds.
    var frontier: [4608]u64 = undefined;
    var fcount: usize = 1;
    frontier[0] = 0;
    var seed = hashIdx(0, cap);
    while (slots[seed] != 0) seed = (seed + 1) & (cap - 1);
    slots[seed] = 1; // value 0 + 1
    for (0..3) |_| {
        var next: [4608]u64 = undefined;
        var ncount: usize = 0;
        for (frontier[0..fcount]) |v| {
            for (ops[0..n]) |op| {
                const nv = apply(v, op);
                var i = hashIdx(nv, cap);
                while (slots[i] != 0 and slots[i] -% 1 != nv) i = (i + 1) & (cap - 1);
                if (slots[i] == 0) {
                    slots[i] = nv + 1;
                    next[ncount] = nv;
                    ncount += 1;
                }
            }
        }
        frontier = next;
        fcount = ncount;
        if (fcount == 0) break;
    }

    // Sum every distinct reachable value.
    var sum: u64 = 0;
    for (slots) |s| {
        if (s != 0) sum += s - 1;
    }
    return sum;
}

fn applyP2(v: u64, op: Op) ?u64 {
    // Null when the press would push the display past 4 digits (no effect).
    const r: u64 = switch (op) {
        .app => |d| if (v == 0) d else v * 10 + d,
        .mul => |m| v * m,
        .div => |d| if (d == 0) v else v / d,
        .repl => |rm| repl(v, rm.from, rm.to),
        .oct => octReadback(v),
        .bksp => if (v < 10) 0 else v / 10,
    };
    return if (r > 9999) null else r;
}

fn day05p2(allocator: std.mem.Allocator, data: []const u8) !usize {
    _ = allocator; // State space is 0..9999; everything lives on the stack.
    var ops: [16]Op = undefined;
    const n = parseOps(data, ops[0..]);

    var visited = std.mem.zeroes([10000]bool);
    var queue = std.mem.zeroes([10000]u16);
    var qhead: usize = 0;
    var qtail: usize = 1; // value 0
    visited[0] = true;
    while (qhead < qtail) {
        const v = queue[qhead];
        qhead += 1;
        for (ops[0..n]) |op| {
            const maybe = applyP2(v, op);
            if (maybe) |nv| {
                const u: u16 = @intCast(nv);
                if (!visited[u]) {
                    visited[u] = true;
                    queue[qtail] = u;
                    qtail += 1;
                }
            }
        }
    }

    var sum: usize = 0;
    for (0..10000) |i| {
        if (visited[i]) sum += i;
    }
    return sum;
}

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    // Static memory pool: no OS heap calls inside the timed region.
    // Needs to hold the 1<<13 u64 slot table (64 KiB) plus slack.
    var pool: [128 * 1024]u8 = undefined;
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const allocator = fba.allocator();
    const start = std.Io.Timestamp.now(io, .awake);
    const result_p1 = try day05(allocator, input);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const p1_time = start.durationTo(after_p1).nanoseconds;
    const result_p2 = try day05p2(allocator, input);
    const after_p2 = std.Io.Timestamp.now(io, .awake);
    const p2_time = after_p1.durationTo(after_p2).nanoseconds;
    std.debug.print("day05 p1: {} in {}ns\n", .{ result_p1, p1_time });
    std.debug.print("day05 p2: {} in {}ns\n", .{ result_p2, p2_time });
    try bench.run(std.heap.page_allocator, io, "day05 p1", day05, .{ allocator, input });
    try bench.run(std.heap.page_allocator, io, "day05 p2", day05p2, .{ allocator, input });
}

test "day05" {
    const result = try day05(std.heap.page_allocator, "[9] [*9] [/2] [1->9] [oct] [bksp]");
    const expect = 4268;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
test "day05p2" {
    const result = try day05p2(std.heap.page_allocator, "[9] [*9] [/2] [1->9] [oct] [bksp]");
    const expect = 35332647;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
