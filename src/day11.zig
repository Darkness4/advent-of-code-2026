//! Advent of Code 2026 — day 11: sprawling warehouse.
//!
//! The logistics software is a single-accumulator program: `acc = acc + X`
//! or `acc = X - acc`, each optionally guarded by `if acc < Y` / `if acc > Y`.
//! Part one: start at item 2026, run the program top to bottom, report the
//! final accumulator.

const std = @import("std");
const scan = @import("scan.zig");

const input = std.mem.trim(u8, @embedFile("day11.txt"), "\n");

const Inst = struct {
    x: i64,
    sub: bool, // true: acc = x - acc; false: acc = acc + x
    cond: bool, // a guard is present
    gt: bool, // guard kind: true `acc > y`, false `acc < y`
    y: i64,
};

fn parse(line: []const u8) Inst {
    const body = line["acc = ".len..];
    var inst = Inst{ .x = 0, .sub = false, .cond = false, .gt = false, .y = 0 };
    var b = body;
    if (std.mem.indexOf(u8, body, " if ")) |i| {
        inst.cond = true;
        const c = body[i + 4 ..];
        inst.gt = c[4] == '>';
        var yidx: usize = 0;
        inst.y = scan.signed(i64, std.mem.trim(u8, c[5..], " "), &yidx);
        b = body[0..i];
    }
    if (b[0] == 'a') { // "acc + X"
        var xidx: usize = 0;
        inst.x = scan.signed(i64, b["acc + ".len..], &xidx);
    } else { // "X - acc"
        inst.sub = true;
        var xidx: usize = 0;
        inst.x = scan.signed(i64, b[0 .. b.len - " - acc".len], &xidx);
    }
    return inst;
}

// !i64 (never errors) so bench.run's `try @call` accepts it.
pub fn day11(lines_src: []const u8) !i64 {
    var acc: i64 = 2026;
    var it = std.mem.splitScalar(u8, lines_src, '\n');
    while (it.next()) |line| {
        if (line.len == 0) continue;
        const inst = parse(line);
        if (inst.cond) {
            const ok = if (inst.gt) acc > inst.y else acc < inst.y;
            if (!ok) continue;
        }
        acc = if (inst.sub) inst.x - acc else acc + inst.x;
    }
    return acc;
}

// ---- Part two: range propagation ----
//
// The program maps an accumulator range to one or two ranges (splitting at the
// guard boundary); propagate a weighted range set forward and merge overlaps,
// then sum the weights of ranges still containing 2026.

const Guard = enum { none, lt, gt };

const P2Inst = struct {
    sub: bool,
    guard: Guard,
    val: i128,
    comp: i128,
};

const Range = struct { lo: i128, hi: i128, w: i128 };


fn rangeAdd(r: Range, v: i128) Range {
    return .{ .lo = r.lo + v, .hi = r.hi + v, .w = r.w };
}

fn rangeSub(r: Range, v: i128) Range {
    return .{ .lo = v - r.hi, .hi = v - r.lo, .w = r.w };
}

fn applyOp(sub: bool, r: Range, v: i128) Range {
    return if (sub) rangeSub(r, v) else rangeAdd(r, v);
}

/// Map one range through one instruction: one range when the guard is uniform
/// over it, otherwise two (split at the guard boundary).
fn singleStep(inst: P2Inst, r: Range, out: *[2]Range) usize {
    switch (inst.guard) {
        .none => {
            out[0] = applyOp(inst.sub, r, inst.val);
            return 1;
        },
        .lt => {
            if (r.hi < inst.comp) {
                out[0] = applyOp(inst.sub, r, inst.val);
                return 1;
            }
            if (r.lo >= inst.comp) {
                out[0] = r;
                return 1;
            }
            const below = Range{ .lo = r.lo, .hi = inst.comp - 1, .w = r.w };
            out[0] = applyOp(inst.sub, below, inst.val);
            out[1] = Range{ .lo = inst.comp, .hi = r.hi, .w = r.w };
            return 2;
        },
        .gt => {
            if (r.hi <= inst.comp) {
                out[0] = r;
                return 1;
            }
            if (r.lo >= inst.comp) {
                out[0] = applyOp(inst.sub, r, inst.val);
                return 1;
            }
            out[0] = Range{ .lo = r.lo, .hi = inst.comp, .w = r.w };
            const above = Range{ .lo = inst.comp + 1, .hi = r.hi, .w = r.w };
            out[1] = applyOp(inst.sub, above, inst.val);
            return 2;
        },
    }
}

fn rangeLt(a: Range, b: Range) bool {
    if (a.lo != b.lo) return a.lo < b.lo;
    if (a.hi != b.hi) return a.hi < b.hi;
    return a.w < b.w;
}

/// Natural merge sort: detect ascending runs (reversing descending ones) and
/// merge adjacent runs through a scratch buffer. Near-linear on the two-piece
/// input day11p2 produces; std.mem.sort's in-place block sort is not.
fn sortedRanges(allocator: std.mem.Allocator, src: []Range) ![]Range {
    const n = src.len;
    const cur = try allocator.alloc(Range, n);
    const nxt = try allocator.alloc(Range, n);
    @memcpy(cur, src);
    var a: []Range = cur;
    var b: []Range = nxt;
    var starts = std.ArrayList(usize).empty;
    defer starts.deinit(allocator);
    var i: usize = 0;
    while (i < n) {
        var j = i;
        if (j + 1 < n and rangeLt(a[j + 1], a[j])) {
            while (j + 1 < n and rangeLt(a[j + 1], a[j])) j += 1;
            var k = j;
            while (true) : (k -= 1) {
                b[i + (j - k)] = a[k];
                if (k == i) break;
            }
        } else {
            while (j + 1 < n and rangeLt(a[j], a[j + 1])) j += 1;
            @memcpy(b[i .. j + 1], a[i .. j + 1]);
        }
        try starts.append(allocator, i);
        i = j + 1;
    }
    try starts.append(allocator, n);
    {
        const t = a;
        a = b;
        b = t;
    }
    while (starts.items.len > 2) {
        var o: usize = 0;
        var wi: usize = 0;
        while (wi + 2 < starts.items.len) : (wi += 2) {
            const l = starts.items[wi];
            const m = starts.items[wi + 1];
            const r = starts.items[wi + 2];
            var x = l;
            var y = m;
            while (x < m and y < r) : (o += 1) {
                if (rangeLt(a[x], a[y])) {
                    b[o] = a[x];
                    x += 1;
                } else {
                    b[o] = a[y];
                    y += 1;
                }
            }
            while (x < m) : (o += 1) {
                b[o] = a[x];
                x += 1;
            }
            while (y < r) : (o += 1) {
                b[o] = a[y];
                y += 1;
            }
        }
        if (wi + 1 < starts.items.len) {
            const l = starts.items[wi];
            const len = starts.items[wi + 1] - l;
            @memcpy(b[o .. o + len], a[l .. l + len]);
            o += len;
        }
        const t = a;
        a = b;
        b = t;
        starts.clearRetainingCapacity();
        var s: usize = 0;
        while (s < n) {
            var e = s;
            while (e + 1 < n and !rangeLt(a[e + 1], a[e])) e += 1;
            try starts.append(allocator, s);
            s = e + 1;
        }
        try starts.append(allocator, n);
    }
    const out = try allocator.alloc(Range, n);
    @memcpy(out, a[0..n]);
    allocator.free(cur);
    allocator.free(nxt);
    return out;
}

/// Sort by (lo, hi, w) and sweep, summing weights where ranges overlap.
fn mergeRanges(allocator: std.mem.Allocator, src: []Range) ![]Range {
    const sorted = try sortedRanges(allocator, src);
    defer allocator.free(sorted);
    var merged = std.ArrayList(Range).empty;
    var active = sorted[0];
    var i: usize = 1;
    while (i < sorted.len) {
        const next = sorted[i];
        if (next.lo > active.hi) {
            try merged.append(allocator, active);
            active = next;
            i += 1;
            continue;
        }
        if (active.lo < next.lo) {
            try merged.append(allocator, Range{ .lo = active.lo, .hi = next.lo - 1, .w = active.w });
            active.lo = next.lo;
            continue;
        }
        if (active.hi == next.hi) {
            active.w += next.w;
            i += 1;
            continue;
        }
        if (next.hi < active.hi) {
            try merged.append(allocator, Range{ .lo = next.lo, .hi = next.hi, .w = next.w + active.w });
            active.lo = next.hi + 1;
            i += 1;
            continue;
        }
        const end = Range{ .lo = active.hi + 1, .hi = next.hi, .w = next.w };
        active.w += next.w;
        try merged.append(allocator, active);
        active = end;
        i += 1;
    }
    try merged.append(allocator, active);
    return merged.toOwnedSlice(allocator);
}

fn parseP2(line: []const u8) P2Inst {
    const i = parse(line);
    return .{
        .sub = i.sub,
        .guard = if (!i.cond) .none else if (i.gt) .gt else .lt,
        .val = i.x,
        .comp = i.y,
    };
}

pub fn day11p2(allocator: std.mem.Allocator, lines_src: []const u8) !i128 {
    const a = allocator;
    var insts = std.ArrayList(P2Inst).empty;
    defer insts.deinit(a);
    var it = std.mem.splitScalar(u8, lines_src, '\n');
    while (it.next()) |line| {
        if (line.len == 0) continue;
        try insts.append(a, parseP2(line));
    }

    var accs = std.ArrayList(Range).empty;
    defer accs.deinit(a);
    try accs.append(a, .{ .lo = -(1 << 48), .hi = 1 << 48, .w = 1 });

    var buf: [2]Range = undefined;
    for (insts.items) |inst| {
        var next = std.ArrayList(Range).empty;
        defer next.deinit(a);
        for (accs.items) |r| {
            const n = singleStep(inst, r, &buf);
            try next.appendSlice(a, buf[0..n]);
        }
        const merged = try mergeRanges(a, next.items);
        accs.clearRetainingCapacity();
        try accs.appendSlice(a, merged);
        a.free(merged);
    }

    var answer: i128 = 0;
    for (accs.items) |r| {
        if (r.lo <= 2026 and 2026 <= r.hi) answer += r.w;
    }
    return answer;
}

/// File-scope because a 256 MiB local would overflow the stack.
var pool: [256 * 1024 * 1024]u8 = undefined;

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const start = std.Io.Timestamp.now(io, .awake);
    const result = try day11(input);
    const after = std.Io.Timestamp.now(io, .awake);
    const result_p2 = try day11p2(fba.allocator(), input);
    const after_p2 = std.Io.Timestamp.now(io, .awake);
    std.debug.print("day11 p1: {d} in {d}ns\n", .{ result, start.durationTo(after).nanoseconds });
    std.debug.print("day11 p2: {d} in {d}ns\n", .{ result_p2, after.durationTo(after_p2).nanoseconds });
}

// The example from the puzzle statement: item 2026 lands on 3545.
const example =
    \\acc = acc + 48 if acc < 460
    \\acc = 1538 - acc
    \\acc = 2109 - acc if acc > 1055
    \\acc = acc + 513
    \\acc = acc + -8 if acc > 1554
    \\acc = 3937 - acc
    \\acc = 4773 - acc if acc > 2385
    \\acc = acc + 1 if acc > 2380
    \\acc = 4765 - acc if acc < 2382
    \\acc = acc + -1 if acc < 2384
    \\acc = 4769 - acc if acc < 2385
    \\acc = acc + -359
;

test "day11 example" {
    try std.testing.expectEqual(@as(i64, 3545), try day11(example));
    try std.testing.expectEqual(@as(i128, 40), try day11p2(std.heap.page_allocator, example));
}
