const std = @import("std");
const bench = @import("bench.zig");

const input = std.mem.trim(u8, @embedFile("day06.txt"), "\n");
const input_test = std.mem.trim(u8, @embedFile("day06_test.txt"), "\n");

const max_nodes = 2100; // puzzle ids are dense in 1..max_id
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

const Grid = struct {
    adj: [max_nodes][4]u16 = undefined, // neighbours, 0 = unused slot
    deg: [max_nodes]u8 = undefined,
};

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

const Coord = struct { usize, usize };

/// Apply one of the 8 orientations of the square (transpose + flips + rotations).
fn orient(p: Coord, swap: bool, sx: isize, sy: isize) [2]isize {
    const x: isize = @intCast(p[0]);
    const y: isize = @intCast(p[1]);
    return if (swap) .{ sx * y, sy * x } else .{ sx * x, sy * y };
}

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
    const anchor_ids = [3]u16{ 1, 2, 3 };
    for (0..8) |k| {
        const swap = (k & 4) != 0;
        const sx: isize = if (k & 1 != 0) -1 else 1;
        const sy: isize = if (k & 2 != 0) -1 else 1;

        const p0 = orient(canonical(&dist_a, &dist_b, w, anchor_ids[0]), swap, sx, sy);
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

        const p = orient(canonical(&dist_a, &dist_b, w, find_id), swap, sx, sy);
        return .{ @intCast(p[0] + tx), @intCast(p[1] + ty) };
    }
    return error.NoPlacement;
}

fn canonical(dist_a: *const [max_nodes]u16, dist_b: *const [max_nodes]u16, w: usize, id: u16) Coord {
    const dx: isize = @as(isize, dist_a[id]) - @as(isize, dist_b[id]) + @as(isize, @intCast(w)) - 1;
    const x = @divFloor(dx, 2);
    const y = @as(isize, dist_a[id]) - 1 - x;
    return .{ @intCast(x), @intCast(y) };
}

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    const start = std.Io.Timestamp.now(io, .awake);
    const result_p1 = try day06(input);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const p1_time = start.durationTo(after_p1).nanoseconds;
    const result_p2 = try day06p2(input, .{ 47, 30 }, .{ 29, 59 }, .{ 56, 35 }, 2026);
    const after_p2 = std.Io.Timestamp.now(io, .awake);
    const p2_time = after_p1.durationTo(after_p2).nanoseconds;
    std.debug.print("day06 p1: {} in {}ns\n", .{ result_p1, p1_time });
    std.debug.print("day06 p2: ({}, {}) in {}ns\n", .{ result_p2[0], result_p2[1], p2_time });
    try bench.run(std.heap.page_allocator, io, "day06 p1", day06, .{input});
    try bench.run(std.heap.page_allocator, io, "day06 p2", day06p2, .{ input, .{ 47, 30 }, .{ 29, 59 }, .{ 56, 35 }, @as(u16, 2026) });
}

test "day06" {
    const result = try day06(input_test);
    const expect = 6;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
test "day06p2" {
    const result = try day06p2(input_test, .{ 11, 20 }, .{ 10, 22 }, .{ 12, 20 }, 7);
    const expect = Coord{ 12, 22 };
    std.testing.expect(std.meta.eql(result, expect)) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
