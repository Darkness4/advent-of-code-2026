//! Advent of Code 2026 — day 6: a square grid of tiles given as an adjacency list.
//!
//! Every input line is `<id>-<n1>,<n2>,...` and declares undirected connections
//! between `id` and each `n`. The graph is a `w x w` square grid, but the tile
//! IDs are a *permutation* of the row-major order, so the geometry must be
//! recovered from the connections alone:
//!
//! ```text
//! 4--9--2    p1: which tile sits in the middle of the grid?
//! |  |  |
//! 1--6--5    p2: place the grid so three known tiles land on given
//! |  |  |     coordinates, then report where another tile ends up.
//! 3--8--7
//! ```
//!
//! Both parts share the same static `Grid`; nothing is heap allocated.

const std = @import("std");
const bench = @import("bench.zig");

const input = std.mem.trim(u8, @embedFile("day06.txt"), "\n");
const input_test = std.mem.trim(u8, @embedFile("day06_test.txt"), "\n");

const max_nodes = 2100; // ids reach 2026 but only 1681 tiles exist
const max_edges = 3600; // one edge per comma-separated neighbour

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

/// Flat adjacency list for the whole puzzle: at most four neighbours per tile.
/// `deg` doubles as the presence mask, so `deg[id] == 0` means "no such tile"
/// (the puzzle ids skip 1681..2025 and jump straight to 2026).
const Grid = struct {
    adj: [max_nodes][4]u16 = undefined, // neighbours, 0 = unused slot
    deg: [max_nodes]u8 = undefined,
};

/// Parse `<id>-<n1>,<n2>,...` lines into `g`. Two passes over the edges: count
/// the degrees first, then scatter each neighbour straight into its tile's fixed
/// slot array — no list of lists, no allocator.
fn build(g: *Grid, data: []const u8) void {
    @memset(&g.deg, 0);
    @memset(std.mem.sliceAsBytes(&g.adj), 0);
    // Collect edges, then scatter neighbours by degree.
    var edges: [max_edges][2]u16 = undefined;
    var n_edges: usize = 0;

    var idx: usize = 0;
    while (idx < data.len) {
        const a = scanNumber(u16, data, &idx) orelse break;
        while (idx < data.len and data[idx] != '-') idx += 1;
        idx += 1;
        var b = scanNumber(u16, data, &idx) orelse break;
        edges[n_edges] = .{ a, b };
        n_edges += 1;
        while (idx < data.len and data[idx] == ',') {
            idx += 1;
            b = scanNumber(u16, data, &idx) orelse break;
            edges[n_edges] = .{ a, b };
            n_edges += 1;
        }
        while (idx < data.len and data[idx] != '\n') idx += 1;
        idx += 1;
    }

    for (edges[0..n_edges]) |e| {
        g.deg[e[0]] += 1;
        g.deg[e[1]] += 1;
    }
    // deg doubles as the presence mask; fill counts neighbour slots per node.
    var fill: [max_nodes]u8 = undefined;
    @memset(&fill, 0);
    for (edges[0..n_edges]) |e| {
        g.adj[e[0]][fill[e[0]]] = e[1];
        fill[e[0]] += 1;
        g.adj[e[1]][fill[e[1]]] = e[0];
        fill[e[1]] += 1;
    }
}

/// Breadth-first search from `src`, filling `dist` with the hop count plus one
/// (so 0 stays "unseen" and the array needs no separate visited pass).
/// `dist` is cleared here, callers may pass uninitialized memory.
fn bfs(g: *const Grid, src: u16, dist: []u16) void {
    @memset(dist, 0);
    var queue: [max_nodes]u16 = undefined;
    var head: usize = 0;
    var tail: usize = 0;
    dist[src] = 1; // store distance + 1 so 0 stays "unseen"
    queue[tail] = src;
    tail += 1;
    while (head < tail) {
        const x = queue[head];
        head += 1;
        for (g.adj[x]) |y| {
            if (y == 0) break;
            if (dist[y] == 0) {
                dist[y] = dist[x] + 1;
                queue[tail] = y;
                tail += 1;
            }
        }
    }
}

/// Part 1 — the ID of the tile in the middle of the grid.
///
/// The corners of a rectangular grid are exactly its degree-2 tiles, and the
/// middle tile is the one equidistant from all four of them. So: BFS from each
/// corner, then take the tile minimising the largest of its four distances.
/// That tile is unique here (1125, 40 hops from every corner).
///
/// Never fails; the error union only exists because `bench.run` calls through
/// `@call(.auto, ...)`.
fn day06(data: []const u8) !usize {
    var g: Grid = .{};
    build(&g, data);
    // Corners of the rectangular grid are the degree-2 tiles.
    var corners: [4]u16 = undefined;
    var n_corners: usize = 0;
    for (1..max_nodes) |id| {
        if (g.deg[id] == 2 and n_corners < 4) {
            corners[n_corners] = @intCast(id);
            n_corners += 1;
        }
    }

    // The middle tile of a rectangular grid is the one equidistant from all
    // four corners: BFS from each corner and minimise the maximum distance.
    var dists: [4][max_nodes]u16 = undefined;
    for (0..n_corners) |c| bfs(&g, corners[c], &dists[c]);

    var best_id: usize = 0;
    var best_ecc: u16 = std.math.maxInt(u16);
    for (1..max_nodes) |id| {
        if (g.deg[id] == 0) continue;
        var ecc: u16 = 0;
        for (0..n_corners) |c| ecc = @max(ecc, dists[c][id]);
        if (ecc < best_ecc) {
            best_ecc = ecc;
            best_id = id;
        }
    }
    return best_id;
}

/// A tile coordinate in the placed grid: `{x, y}`.
const Coord = struct { usize, usize };

/// Apply one of the eight orientations of the square (transpose, flips and
/// rotations) around the origin. Returns the raw `isize` pair so the caller can
/// translate and negate without overflow worries.
fn orient(p: Coord, swap: bool, sx: isize, sy: isize) [2]isize {
    const x: isize = @intCast(p[0]);
    const y: isize = @intCast(p[1]);
    return if (swap) .{ sx * y, sy * x } else .{ sx * x, sy * y };
}

/// Part 2 — place the grid so tile 1 lands on `u1_coord`, tile 2 on `u2_coord`
/// and tile 3 on `u3_coord`, then return the placed coordinate of `find_id`.
///
/// Because the IDs are permuted, the geometry is rebuilt first: BFS from two
/// edge-adjacent corners gives every tile a canonical coordinate (see
/// `canonical`). The three anchors then pin both the orientation and the
/// translation — of the eight orientations only one can map all three anchors
/// onto their targets, and that orientation is the grid's true placement.
///
/// Errors with `error.NotAGrid` when the graph does not have exactly four
/// corners, and `error.NoPlacement` when no orientation fits the anchors.
fn day06p2(data: []const u8, u1_coord: Coord, u2_coord: Coord, u3_coord: Coord, find_id: u16) !Coord {
    var g: Grid = .{};
    build(&g, data);

    var n_nodes: usize = 0;
    for (1..max_nodes) |id| {
        if (g.deg[id] != 0) n_nodes += 1;
    }
    var w: usize = 1; // grid is square: side = sqrt(node count)
    while (w * w < n_nodes) w += 1;

    var corners: [4]u16 = undefined;
    var n_corners: usize = 0;
    for (1..max_nodes) |id| {
        if (g.deg[id] == 2 and n_corners < 4) {
            corners[n_corners] = @intCast(id);
            n_corners += 1;
        }
    }
    if (n_corners != 4) return error.NotAGrid;

    // Canonical frame: BFS from corner A, and from corner B sitting w-1 steps
    // away (an edge neighbour, not the diagonal one). For a tile at (x,y):
    // distA = x+y and distB = (w-1-x)+y, so x = (distA-distB+w-1)/2.
    var dist_a: [max_nodes]u16 = undefined;
    bfs(&g, corners[0], &dist_a);
    var b: u16 = 0;
    for (corners) |c| {
        if (dist_a[c] == w) b = c; // stored distances are true + 1
    }
    var dist_b: [max_nodes]u16 = undefined;
    bfs(&g, b, &dist_b);

    const anchors = [3]Coord{ u1_coord, u2_coord, u3_coord };
    const anchor_ids = [3]u16{ 1, 2, 3 }; // the anchors are always tiles 1, 2 and 3
    for (0..8) |k| {
        // k encodes the orientation: bit 0 = x sign, bit 1 = y sign, bit 2 = transpose.
        const swap = (k & 4) != 0;
        const sx: isize = if (k & 1 != 0) -1 else 1;
        const sy: isize = if (k & 2 != 0) -1 else 1;

        const p0 = orient(canonical(&dist_a, &dist_b, w, anchor_ids[0]), swap, sx, sy);
        // Anchor 1 fixes the translation; the other two only validate it.
        const tx: isize = @as(isize, @intCast(anchors[0][0])) - p0[0];
        const ty: isize = @as(isize, @intCast(anchors[0][1])) - p0[1];

        var ok = true;
        for (1..3) |i| {
            const p = orient(canonical(&dist_a, &dist_b, w, anchor_ids[i]), swap, sx, sy);
            if (p[0] + tx != @as(isize, @intCast(anchors[i][0])) or
                p[1] + ty != @as(isize, @intCast(anchors[i][1])))
            {
                ok = false;
                break;
            }
        }
        if (!ok) continue;

        // Found the placement: report `find_id` in the anchored frame.
        const p = orient(canonical(&dist_a, &dist_b, w, find_id), swap, sx, sy);
        return .{ @intCast(p[0] + tx), @intCast(p[1] + ty) };
    }
    return error.NoPlacement;
}

/// Canonical coordinate of `id` in the frame anchored on the two BFS corners.
///
/// With A at the origin and B `w-1` steps along one axis, a tile at `(x, y)`
/// satisfies `distA = x + y` and `distB = (w - 1 - x) + y`; solving the pair
/// gives `x = (distA - distB + w - 1) / 2` and `y = distA - x`. The stored
/// distances are true + 1, hence the `- 1` offsets. The result is only defined
/// up to the eight orientations of the square, which `day06p2` resolves.
fn canonical(dist_a: *const [max_nodes]u16, dist_b: *const [max_nodes]u16, w: usize, id: u16) Coord {
    const dx: isize = @as(isize, dist_a[id]) - @as(isize, dist_b[id]) + @as(isize, @intCast(w)) - 1;
    const x = @divFloor(dx, 2);
    const y = @as(isize, dist_a[id]) - 1 - x;
    return .{ @intCast(x), @intCast(y) };
}

/// Run both parts on the puzzle input, print the answers with their wall time,
/// then hand each part to the shared benchmark harness.
pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    const start = std.Io.Timestamp.now(io, .awake);
    const result_p1 = try day06(input);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const p1_time = start.durationTo(after_p1).nanoseconds;
    // Puzzle anchors: tile 1 at (47, 30), tile 2 at (29, 59), tile 3 at (56, 35).
    const result_p2 = try day06p2(input, .{ 47, 30 }, .{ 29, 59 }, .{ 56, 35 }, 2026);
    const after_p2 = std.Io.Timestamp.now(io, .awake);
    const p2_time = after_p1.durationTo(after_p2).nanoseconds;
    std.debug.print("day06 p1: {} in {}ns\n", .{ result_p1, p1_time });
    std.debug.print("day06 p2: ({}, {}) in {}ns\n", .{ result_p2[0], result_p2[1], p2_time });
    try bench.run(std.heap.page_allocator, io, "day06 p1", day06, .{input});
    try bench.run(std.heap.page_allocator, io, "day06 p2", day06p2, .{ input, .{ 47, 30 }, .{ 29, 59 }, .{ 56, 35 }, @as(u16, 2026) });
}

// The 3x3 example grid: its middle tile is 6.
test "day06" {
    const result = try day06(input_test);
    const expect = 6;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
// Same grid placed with tiles 1, 2 and 3 on (11, 20), (10, 22) and (12, 20):
// tile 7 must then land on (12, 22).
test "day06p2" {
    const result = try day06p2(input_test, .{ 11, 20 }, .{ 10, 22 }, .{ 12, 20 }, 7);
    const expect = Coord{ 12, 22 };
    std.testing.expect(std.meta.eql(result, expect)) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
