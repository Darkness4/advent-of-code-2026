const std = @import("std");
const scan = @import("scan.zig");

// Day 12: recursive rooms. Each room collapses to a 4x4 door-to-door distance
// map (doors at the centre of each side). Level 0 = mundane BFS; level d =
// recursive expansion using level d-1 distances of the sub-rooms.
const N = 21;

const ExitDist = struct { dir: u8, distance: u64 };
const MaxEx = 8;
const Level = struct { d: [4][MaxEx]ExitDist = undefined, n: [4]usize = [_]usize{ 0, 0, 0, 0 } };

const Room = struct {
    arena: std.mem.Allocator = undefined,
    width: usize = 0,
    height: usize = 0,
    rec: [N][N]u8 = undefined,
    mun: [N][N]u8 = undefined,
    // levels[l].distances[entrance] = list of (exit dir, distance)
    levels: [10]Level = undefined,
    nlevels: usize = 0,
};

const dirs = [4][2]i64{ .{ 0, -1 }, .{ 0, 1 }, .{ -1, 0 }, .{ 1, 0 } }; // up down left right
fn opposite(d: u8) u8 { return ([4]u8{ 1, 0, 3, 2 })[d]; }

fn exits(r: *const Room) [4][2]i64 {
    return .{
        .{ @intCast(r.width / 2), 0 },
        .{ @intCast(r.width / 2), @intCast(r.height - 1) },
        .{ 0, @intCast(r.height / 2) },
        .{ @intCast(r.width - 1), @intCast(r.height / 2) },
    };
}

fn solveMundane(room: *Room) !void {
    const ex = exits(room);
    var lv = Level{};
    for (0..4) |i| {
        var grid = std.mem.zeroes([N][N]u32);
        var stack: [N * N]struct { x: i64, y: i64 } = undefined;
        var sp: usize = 0;
        grid[@intCast(ex[i][0])][@intCast(ex[i][1])] = 1;
        stack[sp] = .{ .x = ex[i][0], .y = ex[i][1] };
        sp += 1;
        while (sp > 0) {
            sp -= 1;
            const cur = stack[sp];
            const offset = grid[@intCast(cur.x)][@intCast(cur.y)];
            for (dirs) |d| {
                const nx = cur.x + d[0];
                const ny = cur.y + d[1];
                if (nx < 0 or ny < 0 or nx >= room.width or ny >= room.height) {
                    if (offset != 1) {
                        for (0..4) |k| {
                            if (cur.x == ex[k][0] and cur.y == ex[k][1]) {
                                lv.d[i][lv.n[i]] = .{ .dir = @intCast(k), .distance = offset };
                                lv.n[i] += 1;
                            }
                        }
                    }
                } else if (room.mun[@intCast(nx)][@intCast(ny)] != '#' and grid[@intCast(nx)][@intCast(ny)] == 0) {
                    grid[@intCast(nx)][@intCast(ny)] = offset + 1;
                    stack[sp] = .{ .x = nx, .y = ny };
                    sp += 1;
                }
            }
        }
    }
    room.levels[room.nlevels] = lv;
    room.nlevels += 1;
}

fn solveRecursive(rooms: *const std.StringHashMap(*Room), room: *Room, depth: usize) !void {
    const ex = exits(room);
    var lv = Level{};
    for (0..4) |i| {
        var grid = std.mem.zeroes([N][N]u64);
        var stack: [N * N]struct { ent: u8, x: i64, y: i64 } = undefined;
        var sp: usize = 0;
        grid[@intCast(ex[i][0])][@intCast(ex[i][1])] = 1;
        stack[sp] = .{ .ent = @intCast(i), .x = ex[i][0], .y = ex[i][1] };
        sp += 1;
        while (sp > 0) {
            sp -= 1;
            const cur = stack[sp];
            const sub = rooms.get(@ptrCast(&[_]u8{room.rec[@intCast(cur.x)][@intCast(cur.y)]})).?;
            const dists = &sub.levels[depth - 1].d[cur.ent];
            const nd = sub.levels[depth - 1].n[cur.ent];
            const curdist = grid[@intCast(cur.x)][@intCast(cur.y)];
            for (0..nd) |e| {
                const ed = dists[e];
                const nx = cur.x + dirs[ed.dir][0];
                const ny = cur.y + dirs[ed.dir][1];
                if (nx < 0 or ny < 0 or nx >= room.width or ny >= room.height) {
                    if (curdist != 1) {
                        for (0..4) |k| {
                            if (cur.x == ex[k][0] and cur.y == ex[k][1]) {
                                lv.d[i][lv.n[i]] = .{ .dir = @intCast(k), .distance = curdist + ed.distance - 1 };
                                lv.n[i] += 1;
                            }
                        }
                    }
                } else if (grid[@intCast(nx)][@intCast(ny)] == 0) {
                    grid[@intCast(nx)][@intCast(ny)] = curdist + ed.distance;
                    stack[sp] = .{ .ent = opposite(ed.dir), .x = nx, .y = ny };
                    sp += 1;
                }
            }
        }
    }
    room.levels[room.nlevels] = lv;
    room.nlevels += 1;
}

pub fn day12(alloc: std.mem.Allocator) !u64 {
    return day12From(alloc, @embedFile("day12.txt"));
}

pub fn day12From(alloc: std.mem.Allocator, input: []const u8) !u64 {
    var rooms = std.StringHashMap(*Room).init(alloc);
    var it = std.mem.splitScalar(u8, input, '\n');
    var cur: ?*Room = null;
    var mode: u8 = 0; // 0 done,1 rec,2 mun
    var h: usize = 0;
    while (it.next()) |line| {
        if (mode == 0 and line.len > 6 and line[0] == 'R') {
            const name = line[6];
            const room = try alloc.create(Room);
            room.* = .{};
            room.arena = alloc;
            try rooms.put(try alloc.dupe(u8, &[_]u8{name}), room);
            cur = room;
            mode = 1;
            h = 0;
        } else if (mode == 1) {
            if (h > 0 and line.len == 0) {
                mode = 2;
                h = 0;
            } else if (line.len > 0) {
                var w: usize = 0;
                for (line) |c| {
                    cur.?.rec[w][h] = c;
                    w += 1;
                }
                cur.?.width = w;
                h += 1;
            }
        } else if (mode == 2) {
            if (h > 0 and line.len == 0) {
                cur.?.height = h;
                mode = 0;
            } else if (line.len > 0) {
                var w: usize = 0;
                for (line) |c| {
                    cur.?.mun[w][h] = c;
                    w += 1;
                }
                h += 1;
            }
        }
    }
    var rit = rooms.valueIterator();
    while (rit.next()) |rp| try solveMundane(rp.*);
    var level: usize = 1;
    while (level <= 9) : (level += 1) {
        var it2 = rooms.valueIterator();
        while (it2.next()) |rp| try solveRecursive(&rooms, rp.*, level);
    }
    const t = rooms.get("T").?;
    return t.levels[t.nlevels - 1].d[2][0].distance - 1;
}

pub fn main() !void {
    const alloc = std.heap.page_allocator;
    std.debug.print("day12 p1: {d}\n", .{try day12(alloc)});
}
test "day12 example" {
    const alloc = std.testing.allocator;
    try std.testing.expectEqual(@as(u64, 19472200), try day12From(alloc, @embedFile("day12_test.txt")));
}
