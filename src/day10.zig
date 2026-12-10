//! Advent of Code 2026 — day 10: icy expanse.
//!
//! The lake splits into regions separated by blank lines. Each region holds
//! robots (`@`), shelters (`S`), paths (`.`) and crystals (`#`).
//!
//! Part one: run one multi-source BFS from every shelter tile over the
//! non-crystal tiles; each robot's cost is its distance to the nearest
//! shelter; multiply the per-region sums.
//!
//! Part two (broadcast mode): one instruction moves every robot at once (a
//! robot that cannot move stays put). Search the joint configurations with a
//! uniform-cost bucket queue keyed by f = g + h, where h is the largest
//! nearest-shelter distance among the robots — an admissible, consistent
//! heuristic. The answer is the product of the per-region minima.

const std = @import("std");

const input = std.mem.trim(u8, @embedFile("day10.txt"), "\n");

/// Multi-source BFS from every `S`: distance of each tile to the nearest
/// shelter, plus the robots' starting positions.
const Bfs = struct {
    dist: []u32,
    robots: []u32,
};

fn regionBfs(allocator: std.mem.Allocator, lines: []const []const u8) !Bfs {
    const rows = lines.len;
    const cols = lines[0].len;
    const n = rows * cols;

    var dist = try allocator.alloc(u32, n);
    @memset(dist, std.math.maxInt(u32));

    // Every tile enters the queue at most once, so a plain slice with head
    // and tail indices is a complete FIFO — no allocator needed per step.
    const queue = try allocator.alloc(u32, n);
    defer allocator.free(queue);
    var head: usize = 0;
    var tail: usize = 0;

    const robots = try allocator.alloc(u32, n);
    var n_robots: usize = 0;

    for (0..rows) |r| {
        for (0..cols) |c| {
            const i = r * cols + c;
            switch (lines[r][c]) {
                'S' => {
                    dist[i] = 0;
                    queue[tail] = @intCast(i);
                    tail += 1;
                },
                '@' => {
                    robots[n_robots] = @intCast(i);
                    n_robots += 1;
                },
                else => {},
            }
        }
    }

    while (head < tail) {
        const p = queue[head];
        head += 1;
        const r = p / cols;
        const c = p % cols;
        const d = dist[p] + 1;
        if (r > 0 and lines[r - 1][c] != '#' and dist[p - cols] == std.math.maxInt(u32)) {
            dist[p - cols] = d;
            queue[tail] = @intCast(p - cols);
            tail += 1;
        }
        if (r + 1 < rows and lines[r + 1][c] != '#' and dist[p + cols] == std.math.maxInt(u32)) {
            dist[p + cols] = d;
            queue[tail] = @intCast(p + cols);
            tail += 1;
        }
        if (c > 0 and lines[r][c - 1] != '#' and dist[p - 1] == std.math.maxInt(u32)) {
            dist[p - 1] = d;
            queue[tail] = @intCast(p - 1);
            tail += 1;
        }
        if (c + 1 < cols and lines[r][c + 1] != '#' and dist[p + 1] == std.math.maxInt(u32)) {
            dist[p + 1] = d;
            queue[tail] = @intCast(p + 1);
            tail += 1;
        }
    }

    return .{ .dist = dist, .robots = robots[0..n_robots] };
}

/// Largest nearest-shelter distance among the robots: the fewest instructions
/// still owed from this configuration.
fn heuristic(dist: []const u32, state: []const u32) u32 {
    var m: u32 = 0;
    for (state) |b| m = @max(m, dist[b]);
    return m;
}

/// Part one per region: sum of each robot's nearest-shelter distance.
fn regionCost(allocator: std.mem.Allocator, lines: []const []const u8) !u64 {
    const bfs = try regionBfs(allocator, lines);
    defer allocator.free(bfs.dist);
    defer allocator.free(bfs.robots);
    var total: u64 = 0;
    for (bfs.robots) |bot| {
        std.debug.assert(bfs.dist[bot] != std.math.maxInt(u32)); // every robot reaches a shelter
        total += bfs.dist[bot];
    }
    return total;
}

/// Part two per region: uniform-cost search over joint robot configurations.
/// A broadcast moves every robot one step in the same direction (blocked
/// robots stay put). Buckets keyed by f = g + h make this Dial's algorithm;
/// h changes by at most one per broadcast, so it is consistent and the first
/// goal popped is optimal.
fn regionP2Cost(allocator: std.mem.Allocator, lines: []const []const u8) !u64 {
    const rows = lines.len;
    const cols = lines[0].len;
    const n = rows * cols;

    const bfs = try regionBfs(allocator, lines);
    defer allocator.free(bfs.dist);
    defer allocator.free(bfs.robots);
    const dist = bfs.dist;
    const robots = bfs.robots;
    const k = robots.len;

    // Per-tile destination for each of the four broadcast directions; a
    // blocked direction keeps the robot where it is.
    const nbrs = try allocator.alloc([4]u32, n);
    defer allocator.free(nbrs);
    for (0..rows) |r| {
        for (0..cols) |c| {
            const i = r * cols + c;
            nbrs[i][0] = if (r > 0 and lines[r - 1][c] != '#') @intCast(i - cols) else @intCast(i);
            nbrs[i][1] = if (r + 1 < rows and lines[r + 1][c] != '#') @intCast(i + cols) else @intCast(i);
            nbrs[i][2] = if (c > 0 and lines[r][c - 1] != '#') @intCast(i - 1) else @intCast(i);
            nbrs[i][3] = if (c + 1 < cols and lines[r][c + 1] != '#') @intCast(i + 1) else @intCast(i);
        }
    }

    // Expanded configurations, keyed by their raw position bytes.
    const StateKey = struct {
        bytes: []const u8,
    };
    const StateCtx = struct {
        pub fn hash(_: @This(), key: StateKey) u64 {
            return std.hash.Wyhash.hash(0, key.bytes);
        }
        pub fn eql(_: @This(), a: StateKey, b: StateKey) bool {
            return std.mem.eql(u8, a.bytes, b.bytes);
        }
    };
    var seen = std.HashMap(StateKey, void, StateCtx, 80).init(allocator);
    defer seen.deinit();

    // Bucket queue indexed by f; grows on demand.
    var buckets: std.ArrayList(std.ArrayList([]const u32)) = .empty;
    defer {
        for (buckets.items) |*b| b.deinit(allocator);
        buckets.deinit(allocator);
    }

    const init_state = try allocator.alloc(u32, k);
    for (robots, 0..) |b, i| init_state[i] = b;
    const f0 = heuristic(dist, init_state);
    while (buckets.items.len <= f0) try buckets.append(allocator, .empty);
    try buckets.items[f0].append(allocator, init_state);

    var f: usize = 0;
    while (true) {
        while (f < buckets.items.len and buckets.items[f].items.len == 0) f += 1;
        std.debug.assert(f < buckets.items.len);
        const state = buckets.items[f].pop().?; // bucket verified non-empty above
        const gres = try seen.fetchPut(.{ .bytes = std.mem.sliceAsBytes(state) }, {});
        if (gres != null) continue; // already expanded
        const h = heuristic(dist, state);
        if (h == 0) return f; // every robot sits on a shelter
        const g1 = f + 1 - @as(usize, h); // cost of the next configuration
        for (0..4) |d| {
            // Build the successor on the stack first: skipped states never
            // touch the allocator, which FBA never reuses anyway.
            var buf: [16]u32 = undefined;
            std.debug.assert(k <= buf.len);
            for (state, 0..) |b, i| buf[i] = nbrs[b][d];
            const succ = buf[0..k];
            const h_next = heuristic(dist, succ);
            // A robot in a pocket sealed off from every shelter can never
            // leave it, so that branch is dead — and its u32::MAX distance
            // would index the dense bucket queue past all memory.
            if (h_next == std.math.maxInt(u32) or seen.contains(.{ .bytes = std.mem.sliceAsBytes(succ) })) {
                continue;
            }
            const next = try allocator.alloc(u32, k);
            @memcpy(next, succ);
            const idx = g1 + h_next;
            while (buckets.items.len <= idx) try buckets.append(allocator, .empty);
            try buckets.items[idx].append(allocator, next);
        }
    }
}

/// Part one: multiply together the per-region sums of nearest-shelter distances.
pub fn day10(_: std.mem.Allocator, data: []const u8) !u64 {
    // Resettable search pool: the bench harness calls this thousands of times
    // and the FBA cannot roll back interleaved frees, so every call starts
    // fresh instead of leaking into the caller's allocator.
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const allocator = fba.allocator();
    var region: std.ArrayList([]const u8) = .empty;
    defer region.deinit(allocator);

    var product: u64 = 1;
    var it = std.mem.splitScalar(u8, data, '\n');
    while (it.next()) |line| {
        if (std.mem.trim(u8, line, " \t\r").len == 0) {
            if (region.items.len > 0) {
                product *= try regionCost(allocator, region.items);
                region.clearRetainingCapacity(); // keep the buffer, drop the lines
            }
        } else {
            try region.append(allocator, line);
        }
    }
    if (region.items.len > 0) product *= try regionCost(allocator, region.items);
    return product;
}

/// Part two: multiply together the per-region broadcast-mode minima.
pub fn day10p2(_: std.mem.Allocator, data: []const u8) !u64 {
    // See day10: resettable pool so repeated bench calls never leak.
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const allocator = fba.allocator();
    var region: std.ArrayList([]const u8) = .empty;
    defer region.deinit(allocator);

    var product: u64 = 1;
    var it = std.mem.splitScalar(u8, data, '\n');
    while (it.next()) |line| {
        if (std.mem.trim(u8, line, " \t\r").len == 0) {
            if (region.items.len > 0) {
                product *= try regionP2Cost(allocator, region.items);
                region.clearRetainingCapacity();
            }
        } else {
            try region.append(allocator, line);
        }
    }
    if (region.items.len > 0) product *= try regionP2Cost(allocator, region.items);
    return product;
}

/// Static memory pool for the timed region: no heap calls inside it. The
/// search expands a few hundred thousand configurations of at most a dozen
/// robots; 256 MiB covers any plausible lake sketch with room to spare.
/// File-scope because a large local risks the stack; .bss costs no file space.
var pool: [256 * 1024 * 1024]u8 = undefined;

/// Run the puzzle input and print both answers with their wall times.
pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    var fba = std.heap.FixedBufferAllocator.init(&pool);
    const allocator = fba.allocator();
    const start = std.Io.Timestamp.now(io, .awake);
    const result = try day10(allocator, input);
    const after_p1 = std.Io.Timestamp.now(io, .awake);
    const result_p2 = try day10p2(allocator, input);
    const after_p2 = std.Io.Timestamp.now(io, .awake);
    std.debug.print("day10 p1: {d} in {}ns\n", .{ result, start.durationTo(after_p1).nanoseconds });
    std.debug.print("day10 p2: {d} in {}ns\n", .{ result_p2, after_p1.durationTo(after_p2).nanoseconds });
}

// The example from the puzzle statement: regions cost 28/36/48 instructions
// in part one and 21/16/34 in broadcast mode.
const example =
    \\###################
    \\#@#...#@....#@....#
    \\#.#.#.#.###.#.#####
    \\#...#.#.#.#.#.#...#
    \\#.#####.#.#.#.#.#.#
    \\#....S#...#S#...#S#
    \\###################
    \\
    \\#########################
    \\#@..#.#@....#@..#.#@....#
    \\#.###.#.#####.#.#.#####.#
    \\#.....#.#...#.#.#.#.#...#
    \\#####.#.#.###.###.#.#.###
    \\#....S#....S#....S#....S#
    \\#########################
    \\
    \\#########################
    \\#@..#...#@....#.#@......#
    \\#.#.#.#.#.#####.#.#.#####
    \\#.#...#.#.#.....#.#.....#
    \\#.#######.#.###.#.#####.#
    \\#...#...#.#...#.#.#...#.#
    \\#.#.#.###.###.#.#.###.#.#
    \\#.#....S#.....#S#...#..S#
    \\#########################
;

test "day10 example" {
    try std.testing.expectEqual(@as(u64, 48384), try day10(std.heap.page_allocator, example));
    try std.testing.expectEqual(@as(u64, 11424), try day10p2(std.heap.page_allocator, example));
}
