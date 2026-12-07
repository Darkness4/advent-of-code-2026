//! Advent of Code 2026 — day 7: resolve a chain of coordinate instructions
//! to find where the SHOVEL is.
//!
//! Three instruction kinds:
//!   X is at 123,456        — absolute position
//!   Y is +2,-8 from X      — offset from another location
//!   Z is between X and Y   — exact midpoint of two locations
//!
//! Locations are looked up by name in a fixed open-addressing table; each
//! instruction is resolved lazily by recursion with memoisation, so nothing is
//! heap allocated and each location is computed at most once.

const std = @import("std");

const input = std.mem.trim(u8, @embedFile("day07.txt"), "\n");
const input_test = std.mem.trim(u8, @embedFile("day07_test.txt"), "\n");

const max_names = 4096; // one slot per instruction plus its references
const max_name_len = 8;

/// A location as `{x, y}` in signed coordinates (offsets can be negative).
const Coord = struct { isize, isize };

const Rule = enum { at, from, between };

const Node = struct {
    name: [max_name_len]u8 = undefined,
    name_len: u8 = 0,
    defined: bool = false, // true once an instruction line claimed this name
    rule: Rule = .at,
    at: Coord = .{ 0, 0 },
    offset: Coord = .{ 0, 0 },
    refs: [2]u16 = .{ 0, 0 }, // slots for `from` / `between` sources
    coord: Coord = .{ 0, 0 },
    known: bool = false, // memoised resolution result
};

const Map = struct {
    nodes: [max_names]Node = undefined,
    count: usize = 0,
};

/// FNV-1a over the name bytes, folded into a table slot.
fn hashName(name: []const u8) u16 {
    var h: u32 = 2166136261;
    for (name) |c| {
        h = (h ^ c) *% 16777619;
    }
    return @intCast(h % max_names);
}

/// Find the slot for `name`, creating it on first sight. The first instruction
/// that defines a name wins; later duplicate lines (the input repeats a few)
/// are ignored.
fn lookupOrCreate(map: *Map, name: []const u8) u16 {
    var i: usize = hashName(name);
    while (true) {
        const n = &map.nodes[i];
        if (n.name_len == 0) {
            @memcpy(n.name[0..name.len], name);
            n.name_len = @intCast(name.len);
            map.count += 1;
            return @intCast(i);
        }
        if (std.mem.eql(u8, n.name[0..n.name_len], name)) return @intCast(i);
        i = (i + 1) % max_names;
    }
}

/// Find the slot of an existing name, or null.
fn find(map: *const Map, name: []const u8) ?u16 {
    var i: usize = hashName(name);
    while (map.nodes[i].name_len != 0) {
        if (std.mem.eql(u8, map.nodes[i].name[0..map.nodes[i].name_len], name))
            return @intCast(i);
        i = (i + 1) % max_names;
    }
    return null;
}

/// Parse a signed integer (`+17`, `-91`, `123`), advancing `idx` past it.
fn scanSigned(data: []const u8, idx: *usize) isize {
    var sign: isize = 1;
    if (data[idx.*] == '-') {
        sign = -1;
        idx.* += 1;
    } else if (data[idx.*] == '+') {
        idx.* += 1;
    }
    var v: isize = 0;
    while (idx.* < data.len and data[idx.*] >= '0' and data[idx.*] <= '9') {
        v = v * 10 + (data[idx.*] - '0');
        idx.* += 1;
    }
    return sign * v;
}

/// Copy a name (bytes up to the next space or newline) into `buf`.
fn scanName(data: []const u8, idx: *usize, buf: *[max_name_len]u8) usize {
    var len: usize = 0;
    while (idx.* < data.len and data[idx.*] != ' ' and data[idx.*] != '\n') {
        buf[len] = data[idx.*];
        len += 1;
        idx.* += 1;
    }
    return len;
}

/// Parse every instruction line into the table.
fn build(map: *Map, data: []const u8) void {
    @memset(std.mem.sliceAsBytes(&map.nodes), 0);
    var idx: usize = 0;
    while (idx < data.len) {
        var name: [max_name_len]u8 = undefined;
        const name_len = scanName(data, &idx, &name);
        idx += " is ".len; // the separator is always " is "

        var slot: [2]u16 = .{ 0, 0 };
        var rule: Rule = undefined;
        var at: Coord = .{ 0, 0 };
        var offset: Coord = .{ 0, 0 };

        if (std.mem.startsWith(u8, data[idx..], "at ")) {
            idx += "at ".len;
            const x = scanSigned(data, &idx);
            idx += 1; // ','
            const y = scanSigned(data, &idx);
            rule = .at;
            at = .{ x, y };
        } else if (std.mem.startsWith(u8, data[idx..], "between ")) {
            idx += "between ".len;
            var n1: [max_name_len]u8 = undefined;
            var n2: [max_name_len]u8 = undefined;
            const l1 = scanName(data, &idx, &n1);
            idx += " and ".len;
            const l2 = scanName(data, &idx, &n2);
            rule = .between;
            slot[0] = lookupOrCreate(map, n1[0..l1]);
            slot[1] = lookupOrCreate(map, n2[0..l2]);
        } else {
            // "<dx>,<dy> from <name>"
            const dx = scanSigned(data, &idx);
            idx += 1; // ','
            const dy = scanSigned(data, &idx);
            idx += " from ".len;
            var n1: [max_name_len]u8 = undefined;
            const l1 = scanName(data, &idx, &n1);
            rule = .from;
            offset = .{ dx, dy };
            slot[0] = lookupOrCreate(map, n1[0..l1]);
        }

        const s = lookupOrCreate(map, name[0..name_len]);
        const n = &map.nodes[s];
        if (!n.defined) {
            n.defined = true;
            n.rule = rule;
            n.at = at;
            n.offset = offset;
            n.refs = slot;
        }

        while (idx < data.len and data[idx] != '\n') idx += 1;
        idx += 1;
    }
}

/// Resolve the location of `slot`, memoising the result. Errors with
/// `error.DanglingReference` when the chain reaches a name that no instruction
/// ever defines (referenced but never a subject of a line).
fn resolve(nodes: []Node, slot: u16) !Coord {
    if (nodes[slot].known) return nodes[slot].coord;
    const n = &nodes[slot];
    if (!n.defined) return error.DanglingReference;
    const c: Coord = switch (n.rule) {
        .at => n.at,
        .from => blk: {
            const base = try resolve(nodes, n.refs[0]);
            break :blk .{ base[0] + n.offset[0], base[1] + n.offset[1] };
        },
        .between => blk: {
            const a = try resolve(nodes, n.refs[0]);
            const b = try resolve(nodes, n.refs[1]);
            break :blk .{ @divFloor(a[0] + b[0], 2), @divFloor(a[1] + b[1], 2) };
        },
    };
    n.coord = c;
    n.known = true;
    return c;
}

/// Resolve the location named `name` in `data`.
fn resolveNamed(data: []const u8, name: []const u8) !Coord {
    var map: Map = .{};
    build(&map, data);
    const slot = find(&map, name) orelse return error.NoSuchLocation;
    const c = try resolve(&map.nodes, slot);
    return .{ @intCast(c[0]), @intCast(c[1]) }; 
}

/// Part 1 — the coordinate of the SHOVEL.
///
/// Stack-only: `resolveNamed` builds its lookup table on the stack, so the
/// allocator is accepted for signature symmetry with part 2 (and the bench
/// harness) but never touched.
pub fn day07(allocator: std.mem.Allocator, data: []const u8) !Coord {
    _ = allocator;
    return resolveNamed(data, "SHOVEL");
}

/// Part 2 — the coordinate of the location named X.
///
/// Part 1 walks each instruction chain forward, but X's chain is a dead end:
/// `X is between HQKCQP and SDQV` names two locations no instruction ever
/// defines. The instructions are nonetheless a linear system — every line is
/// an equation over the coordinates — and X is pinned by the system even though
/// the intermediate names are not. Lines 189 and 330 both assert "midpoint of
/// HQKCQP and SDQV", forcing X == NQMQK, whose value the anchored part of the
/// system determines. So part 2 solves the whole system by exact Gaussian
/// elimination over the rationals and reads off X.
///
/// Each instruction becomes one equation per coordinate:
///   at      A = c        ->  A            = c
///   from    Y = X + off  ->  Y - X        = off
///   between 2Z = X + Y   ->  2Z - X - Y   = 0
/// Coefficients are 0/±1/±2 and the solution is integral; intermediates stay
/// under 2^21, so i128 rationals are exact with huge headroom.
///
/// REUSING THIS NEXT YEAR — three pieces are puzzle-agnostic, lift them as-is:
///   1. `Rat`        exact rational arithmetic (norm/mul/sub/div), no deps.
///   2. `VarMap`     name -> contiguous variable index, open-addressed FNV-1a.
///   3. the elimination core of `solveSystem` — everything from "Stage 2" on:
///      build a dense ne×(nv+2) rational matrix, Gauss-Jordan to RREF, check
///      consistency, read off whichever variable column you care about.
/// Only "Stage 1" (the line parser) is specific to this puzzle's grammar; swap
/// it for whatever produces (terms, rhs) and the rest works unchanged. If a
/// future input is much larger, the dense matrix is the bottleneck — replace it
/// with a sparse representation and the same elimination steps.
const max_vars = 4096;
const max_eqs = 2048;

/// Exact rational n/d, the backbone of the elimination. Every arithmetic op
/// renormalizes by the gcd and keeps d > 0, so values never blow up and
/// comparisons are exact. Generic — reuse for any puzzle needing exact linear
/// algebra over integers/fractions. Zig 0.17.1 notes: @abs on i128 yields u128
/// (cast with @intCast); signed i128 needs @rem/@divExact, not %/.
const Rat = struct {
    n: i128 = 0,
    d: i128 = 1, // always > 0, gcd(n, d) == 1

    fn norm(self: *Rat) void {
        if (self.n == 0) {
            self.d = 1;
            return;
        }
        var a: i128 = @intCast(@abs(self.n));
        var b: i128 = @intCast(@abs(self.d));
        while (b != 0) {
            const t = @rem(a, b);
            a = b;
            b = t;
        }
        if (a != 1) {
            self.n = @divExact(self.n, a);
            self.d = @divExact(self.d, a);
        }
        if (self.d < 0) {
            self.d = -self.d;
            self.n = -self.n;
        }
    }
    fn mul(a: Rat, b: Rat) Rat {
        var r = Rat{ .n = a.n * b.n, .d = a.d * b.d };
        r.norm();
        return r;
    }
    fn sub(a: Rat, b: Rat) Rat {
        var r = Rat{ .n = a.n * b.d - b.n * a.d, .d = a.d * b.d };
        r.norm();
        return r;
    }
    fn div(a: Rat, b: Rat) Rat {
        var r = Rat{ .n = a.n * b.d, .d = a.d * b.n };
        r.norm();
        return r;
    }
};

/// One equation: up to 3 variable terms plus a right-hand side per coordinate.
const Eqn = struct {
    vars: [3]u16 = .{ 0, 0, 0 },
    coeffs: [3]i128 = .{ 0, 0, 0 },
    nt: u8 = 0,
    rx: i128 = 0,
    ry: i128 = 0,
};

/// Name -> variable index, open-addressed; indices are assigned 0,1,2,...
const VarMap = struct {
    names: [max_vars][max_name_len]u8 = undefined,
    lens: [max_vars]u8 = undefined,
    idxs: [max_vars]u16 = undefined,
    used: [max_vars]bool = undefined,
    count: u16 = 0,

    fn slot(name: []const u8) u16 {
        var h: u32 = 2166136261;
        for (name) |c| h = (h ^ c) *% 16777619;
        return @intCast(h % max_vars);
    }
    fn getOrCreate(self: *VarMap, name: []const u8) u16 {
        var i = slot(name);
        while (true) {
            if (!self.used[i]) {
                @memcpy(self.names[i][0..name.len], name);
                self.lens[i] = @intCast(name.len);
                self.idxs[i] = self.count;
                self.used[i] = true;
                const idx = self.count;
                self.count += 1;
                return idx;
            }
            if (self.lens[i] == name.len and
                std.mem.eql(u8, self.names[i][0..name.len], name)) return self.idxs[i];
            i = (i + 1) % max_vars;
        }
    }
};

/// Solve the full instruction system and return the coordinate of `target`.
fn solveSystem(allocator: std.mem.Allocator, data: []const u8, target: []const u8) !Coord {
    var vm = VarMap{};
    @memset(&vm.used, false);
    var eqs = try allocator.alloc(Eqn, max_eqs);
    defer allocator.free(eqs);
    var ne: usize = 0;

    // Stage 1 — parse each instruction line into one equation. This is the only
    // puzzle-specific part; the rest of solveSystem is generic linear algebra.
    var idx: usize = 0;
    while (idx < data.len) {
        var name: [max_name_len]u8 = undefined;
        const name_len = scanName(data, &idx, &name);
        idx += " is ".len;
        const self_idx = vm.getOrCreate(name[0..name_len]);

        var e = Eqn{};
        if (std.mem.startsWith(u8, data[idx..], "at ")) {
            idx += "at ".len;
            const x = scanSigned(data, &idx);
            idx += 1;
            const y = scanSigned(data, &idx);
            e.vars[0] = self_idx;
            e.coeffs[0] = 1;
            e.nt = 1;
            e.rx = x;
            e.ry = y;
        } else if (std.mem.startsWith(u8, data[idx..], "between ")) {
            idx += "between ".len;
            var n1: [max_name_len]u8 = undefined;
            var n2: [max_name_len]u8 = undefined;
            const l1 = scanName(data, &idx, &n1);
            idx += " and ".len;
            const l2 = scanName(data, &idx, &n2);
            const a = vm.getOrCreate(n1[0..l1]);
            const b = vm.getOrCreate(n2[0..l2]);
            e.vars[0] = self_idx;
            e.coeffs[0] = 2;
            e.vars[1] = a;
            e.coeffs[1] = -1;
            e.vars[2] = b;
            e.coeffs[2] = -1;
            e.nt = 3;
        } else {
            const dx = scanSigned(data, &idx);
            idx += 1;
            const dy = scanSigned(data, &idx);
            idx += " from ".len;
            var n1: [max_name_len]u8 = undefined;
            const l1 = scanName(data, &idx, &n1);
            const src = vm.getOrCreate(n1[0..l1]);
            e.vars[0] = self_idx;
            e.coeffs[0] = 1;
            e.vars[1] = src;
            e.coeffs[1] = -1;
            e.nt = 2;
            e.rx = dx;
            e.ry = dy;
        }
        eqs[ne] = e;
        ne += 1;
        while (idx < data.len and data[idx] != '\n') idx += 1;
        idx += 1;
    }

    // Stage 2 — build the dense matrix. Layout: ne rows × (nv+2) cols, row-major.
    // Columns 0..nv-1 are variables; col nv is rhs_x, col nv+1 is rhs_y. Solving
    // both coordinates at once keeps the elimination to a single pass.
    const nv = vm.count;
    const target_idx = vm.getOrCreate(target); // ensure it exists even if unreferenced
    const cols = nv + 2; // variable columns + rhs_x + rhs_y
    const m = try allocator.alloc(Rat, ne * cols);
    defer allocator.free(m);
    @memset(m, .{});
    for (0..ne) |r| {
        const e = eqs[r];
        for (0..e.nt) |k| m[r * cols + e.vars[k]] = Rat{ .n = e.coeffs[k], .d = 1 };
        m[r * cols + nv] = Rat{ .n = e.rx, .d = 1 };
        m[r * cols + nv + 1] = Rat{ .n = e.ry, .d = 1 };
    }

    // Stage 3 — Gauss-Jordan to reduced row echelon form over the rationals.
    // For each column left to right: pick a pivot row, scale it to make the pivot
    // 1, then clear that column from every other row. pivot_col[row] records which
    // variable each pivot row isolates, so we can read the target back out later.
    // Cost is O(ne·nv·cols) rational ops; the `f.n == 0` skip avoids most work.
    var pivot_col = try allocator.alloc(u16, ne);
    defer allocator.free(pivot_col);
    var row: usize = 0;
    var col: u16 = 0;
    while (col < nv and row < ne) : (col += 1) {
        var pr: ?usize = null;
        for (row..ne) |i| {
            if (m[i * cols + col].n != 0) {
                pr = i;
                break;
            }
        }
        const p = pr orelse continue; // no pivot in this column -> it is a free variable
        if (p != row) {
            for (0..cols) |j| std.mem.swap(Rat, &m[row * cols + j], &m[p * cols + j]);
        }
        // Scale the pivot row so its leading entry becomes 1.
        const pv = m[row * cols + col];
        for (0..cols) |j| m[row * cols + j] = m[row * cols + j].div(pv);
        // Clear column `col` from every other row: row_i -= f * pivot_row.
        for (0..ne) |i| {
            if (i == row) continue;
            const f = m[i * cols + col];
            if (f.n == 0) continue; // already zero here, skip the whole row update
            for (0..cols) |j| {
                const mj = m[i * cols + j];
                m[i * cols + j] = mj.sub(f.mul(m[row * cols + j]));
            }
        }
        pivot_col[row] = col;
        row += 1;
    }

    // Consistency: a zero row with a nonzero rhs means no solution.
    for (row..ne) |i| {
        var allz = true;
        for (0..nv) |j| {
            if (m[i * cols + j].n != 0) {
                allz = false;
                break;
            }
        }
        if (allz and (m[i * cols + nv].n != 0 or m[i * cols + nv + 1].n != 0))
            return error.InconsistentSystem;
    }

    // Read X: the pivot row whose pivot column is target_idx isolates X == rhs.
    for (0..row) |r| {
        if (pivot_col[r] == target_idx) {
            const x = m[r * cols + nv];
            const y = m[r * cols + nv + 1];
            if (x.d != 1 or y.d != 1) return error.NonIntegralSolution;
            return .{ @intCast(x.n), @intCast(y.n) };
        }
    }
    return error.Undetermined;
}

pub fn day07p2(allocator: std.mem.Allocator, data: []const u8) !Coord {
    return solveSystem(allocator, data, "X");
}

/// Static memory pool for the timed region: no OS heap calls inside it.
/// Profiled peak for the real input is ~22 MiB — the ne×cols rational matrix
/// (801×895×32 B) dominates, with the equation table (~192 KiB) and pivot
/// column on top. 32 MiB leaves comfortable slack. File-scope because a
/// 32 MiB local would overflow the stack.
var pool: [32 * 1024 * 1024]u8 = undefined;

/// Run the puzzle input and print the answer with its wall time.
pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const allocator = fba.allocator();
    const start = std.Io.Timestamp.now(io, .awake);
    const result_p1 = try day07(allocator, input);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const p1_time = start.durationTo(after_p1).nanoseconds;
    const result_p2 = try day07p2(allocator, input);
    const after_p2 = std.Io.Timestamp.now(io, .awake);
    const p2_time = after_p1.durationTo(after_p2).nanoseconds;
    std.debug.print("day07 p1: ({}, {}) in {}ns\n", .{ result_p1[0], result_p1[1], p1_time });
    std.debug.print("day07 p2: ({}, {}) in {}ns\n", .{ result_p2[0], result_p2[1], p2_time });
}

// The example from the puzzle statement: the SHOVEL ends up at 10185,13797.
test "day07" {
    const result = try day07(std.heap.page_allocator, input_test);
    const expect = Coord{ 10185, 13797 };
    std.testing.expect(std.meta.eql(result, expect)) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

// X's parents P and Q are never defined, but X and N are both midpoints of the
// same pair (P,Q), so the system forces X == N == midpoint(A,B). Greedy forward
// propagation stalls here (it cannot see X == N); Gaussian elimination determines
// X. This mirrors the real input, where X and NQMQK are both midpoints of the
// undefined HQKCQP/SDQV pair, pinning X to NQMQK's anchored value.
test "day07p2" {
    const synthetic =
        \\A is at 10,20
        \\B is at 30,40
        \\N is between A and B
        \\X is between P and Q
        \\N is between P and Q
    ;
    const result = try day07p2(std.heap.page_allocator, synthetic);
    const expect = Coord{ 20, 30 };
    std.testing.expect(std.meta.eql(result, expect)) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}