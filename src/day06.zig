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

fn day06(g: *const Grid) !usize {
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
    for (0..n_corners) |c| bfs(g, corners[c], &dists[c]);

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

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    var grid: Grid = .{};
    build(&grid, input);
    const start = std.Io.Timestamp.now(io, .awake);
    const result_p1 = try day06(&grid);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const p1_time = start.durationTo(after_p1).nanoseconds;
    std.debug.print("day06 p1: {} in {}ns\n", .{ result_p1, p1_time });
    try bench.run(std.heap.page_allocator, io, "day06 p1", day06, .{&grid});
}

test "day06" {
    var grid: Grid = .{};
    build(&grid, input_test);
    const result = try day06(&grid);
    const expect = 6;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}