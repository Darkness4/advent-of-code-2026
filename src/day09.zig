//! Advent of Code 2026 — day 9: peaceful parlor mainboard repair.
//!
//! The grid holds obstructions (`#`), known traces (`| - F 7 L J`) and damaged
//! traces (`.`). Model every tile as a set of connected neighbours and iterate
//! to a fixed point: a tile whose set already has exactly two members is done;
//! otherwise keep only mutually-connected neighbours, and if exactly two of
//! them are done, connect through them. Part two adds one rule: when a damaged
//! tile has exactly one done neighbour, walk the chain of done tiles starting
//! there and drop the chain's far end (a non-done tile) from its set, which
//! funnels every damaged tile into the single giant loop. The answer sums each
//! tile's base print time times its position factor (1 + row + 1000*col).

const std = @import("std");

const input = std.mem.trim(u8, @embedFile("day09.txt"), "\n");

// Direction bits: 1=up, 2=down, 4=left, 8=right.
const U: u8 = 1;
const D: u8 = 2;
const L: u8 = 4;
const R: u8 = 8;
const opposite = [_]u8{ D, U, R, L }; // by bit index: up<->down, left<->right

/// Base print time per trace shape, 0 for `#` and unresolved `.`.
fn baseTime(c: u8) u64 {
    return switch (c) {
        '|' => 2,
        '-' => 3,
        'F' => 5,
        '7' => 7,
        'L' => 11,
        'J' => 13,
        else => 0,
    };
}

/// Direction mask each shape connects in.
fn shapeMask(c: u8) u8 {
    return switch (c) {
        '|' => U | D,
        '-' => L | R,
        'F' => D | R,
        '7' => D | L,
        'L' => U | R,
        'J' => U | L,
        '.' => U | D | L | R, // damaged tiles start connected all round
        else => 0, // '#' never connects
    };
}

/// The shape whose mask is exactly `mask`, or 0 if no shape matches.
fn shapeForMask(mask: u8) u8 {
    return switch (mask) {
        U | D => '|',
        L | R => '-',
        D | R => 'F',
        D | L => '7',
        U | R => 'L',
        U | L => 'J',
        else => 0,
    };
}

/// A board position.
const Pt = struct { r: usize, c: usize };

/// Step from (r,c) along direction bit b; null when off the board.
fn step(rows: usize, cols: usize, r: usize, c: usize, b: u8) ?Pt {
    if (b == U) return if (r > 0) Pt{ .r = r - 1, .c = c } else null;
    if (b == D) return if (r + 1 < rows) Pt{ .r = r + 1, .c = c } else null;
    if (b == L) return if (c > 0) Pt{ .r = r, .c = c - 1 } else null;
    return if (c + 1 < cols) Pt{ .r = r, .c = c + 1 } else null;
}

/// Iterate the neighbour-set fixed point and sum print times. `part` selects
/// the part-two chain rule. Returns 0 when the board holds no loop at all.
fn solve(allocator: std.mem.Allocator, data: []const u8, part: u8) !u64 {
    // Parse the grid: one row per line, all lines the same width.
    var rows: usize = 0;
    var cols: usize = 0;
    var idx: usize = 0;
    while (idx < data.len) {
        var line_len: usize = 0;
        while (idx < data.len and data[idx] != '\n') : (idx += 1) line_len += 1;
        if (line_len == 0) continue; // skip blank lines
        if (rows == 0) cols = line_len else if (line_len != cols) return error.RaggedGrid;
        rows += 1;
        if (idx < data.len) idx += 1;
    }
    if (rows == 0) return error.EmptyInput;

    const n = rows * cols;
    const chars = try allocator.alloc(u8, n);
    defer allocator.free(chars);
    idx = 0;
    for (0..rows) |r| {
        @memcpy(chars[r * cols ..][0..cols], data[idx .. idx + cols]);
        idx += cols;
        if (idx < data.len) idx += 1; // newline
    }

    // masks[i] = direction mask of tile i's current neighbour set.
    const masks = try allocator.alloc(u8, n);
    defer allocator.free(masks);
    for (0..n) |i| masks[i] = shapeMask(chars[i]);

    const prev = try allocator.alloc(u8, n);
    defer allocator.free(prev);

    // Fixed-point iteration, row-major like the reference implementation.
    while (true) {
        @memcpy(prev, masks);
        for (0..rows) |r| {
            for (0..cols) |c| {
                const i = r * cols + c;
                if (@popCount(masks[i]) == 2) continue; // done tile, never revisited

                // Keep only neighbours that connect back (and are on the board).
                var m: u8 = 0;
                for (0..4) |k| {
                    const b: u8 = @as(u8, 1) << @intCast(k);
                    if (masks[i] & b == 0) continue;
                    const q = step(rows, cols, r, c, b) orelse continue;
                    const qi = q.r * cols + q.c;
                    if (masks[qi] & opposite[k] != 0) m |= b;
                }
                masks[i] = m;

                // Done neighbours: those whose set already has two members.
                var done: u8 = 0;
                var done_count: usize = 0;
                var first_done: u8 = 0;
                for (0..4) |k| {
                    const b: u8 = @as(u8, 1) << @intCast(k);
                    if (m & b == 0) continue;
                    const q = step(rows, cols, r, c, b).?;
                    if (@popCount(masks[q.r * cols + q.c]) == 2) {
                        done |= b;
                        done_count += 1;
                        first_done = b;
                    }
                }

                if (done_count == 2) {
                    masks[i] = done; // forced to connect through the two done tiles
                } else if (done_count == 1 and part == 2) {
                    // Walk the chain of done tiles from the done neighbour until
                    // a non-done tile; drop that tile from this tile's set.
                    const q0 = step(rows, cols, r, c, first_done).?;
                    var br = q0.r;
                    var bc = q0.c;
                    var bb = opposite[@ctz(first_done)]; // direction back to previous
                    while (@popCount(masks[br * cols + bc]) == 2) {
                        // Move to the done tile's other neighbour.
                        const other = masks[br * cols + bc] & ~bb;
                        const ob = other & (~other + 1); // lowest set bit
                        const back = opposite[@ctz(ob)];
                        const q = step(rows, cols, br, bc, ob) orelse break;
                        br = q.r;
                        bc = q.c;
                        bb = back;
                    }
                    // Remove the chain end from this tile's set when adjacent.
                    const eb: ?u8 =
                        if (br + 1 == r and bc == c) U
                        else if (br == r + 1 and bc == c) D
                        else if (bc + 1 == c and br == r) L
                        else if (bc == c + 1 and br == r) R
                        else null;
                    if (eb) |e| masks[i] &= ~e;
                }
            }
        }
        var same = true;
        for (0..n) |i| same = same and prev[i] == masks[i];
        if (same) break;
    }

    // Sum base time × position factor over tiles whose set matches a shape.
    var total: u64 = 0;
    for (0..rows) |r| {
        for (0..cols) |c| {
            const i = r * cols + c;
            const s = shapeForMask(masks[i]);
            if (s == 0) continue; // '#' and unresolved '.' contribute nothing
            total += baseTime(s) * (1 + @as(u64, @intCast(r)) + 1000 * @as(u64, @intCast(c)));
        }
    }
    return total;
}

/// Part one: deduce every forced `.` tile and sum the print times.
pub fn day09(allocator: std.mem.Allocator, data: []const u8) !u64 {
    return solve(allocator, data, 1);
}

/// Part two: repair every damaged trace into one giant closed loop.
pub fn day09p2(allocator: std.mem.Allocator, data: []const u8) !u64 {
    return solve(allocator, data, 2);
}

/// Static memory pool for the timed region: no heap calls inside it. The grid
/// is rows×cols bytes times three mask arrays plus slack; 1 MiB covers any
/// plausible mainboard sketch. File-scope because a large local risks the stack.

/// Run the puzzle input and print both answers with their wall times.
var pool: [1024 * 1024]u8 = undefined;

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const allocator = fba.allocator();
    const start = std.Io.Timestamp.now(io, .awake);
    const result = try day09(allocator, input);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const result_p2 = try day09p2(allocator, input);
    const after_p2 = std.Io.Timestamp.now(io, .awake);
    std.debug.print("day09 p1: {d} in {}ns\n", .{ result, start.durationTo(after_p1).nanoseconds });
    std.debug.print("day09 p2: {d} in {}ns\n", .{ result_p2, after_p1.durationTo(after_p2).nanoseconds });
}

// The first example from the puzzle statement: 290521 / 662985 microseconds.
test "day09 example one" {
    const synthetic =
        \\...#..
        \\......
        \\F...F.
        \\L..7..
        \\......
        \\...#..
    ;
    try std.testing.expectEqual(@as(u64, 290521), try day09(std.heap.page_allocator, synthetic));
    try std.testing.expectEqual(@as(u64, 662985), try day09p2(std.heap.page_allocator, synthetic));
}

// The tiny mainboard: 50104 microseconds for both parts (already one loop).
test "day09 tiny" {
    const synthetic =
        \\F-7
        \\|#|
        \\L-J
    ;
    try std.testing.expectEqual(@as(u64, 50104), try day09(std.heap.page_allocator, synthetic));
    try std.testing.expectEqual(@as(u64, 50104), try day09p2(std.heap.page_allocator, synthetic));
}

// The larger damaged mainboard: 1853455 / 2663193 microseconds.
test "day09 large" {
    const synthetic =
        \\..........
        \\.|.F..|...
        \\..|....-..
        \\...L.F-..J
        \\L...#...-.
        \\.....-...|
        \\..7#L..|..
        \\|.........
        \\..||..-.-.
        \\..........
    ;
    try std.testing.expectEqual(@as(u64, 1853455), try day09(std.heap.page_allocator, synthetic));
    try std.testing.expectEqual(@as(u64, 2663193), try day09p2(std.heap.page_allocator, synthetic));
}
