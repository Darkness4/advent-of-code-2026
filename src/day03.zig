const std = @import("std");
const bench = @import("bench.zig");

const input = std.mem.trim(u8, @embedFile("day03.txt"), "\n");

fn day03(data: []const u8) !usize {
    // shortcut: assumes rectangular map (all rows same length), per the exercise
    const w = std.mem.indexOfScalar(u8, data, '\n').?;
    const h = (data.len + 1) / (w + 1);
    // Count axis-aligned squares whose 4 corners are '#'
    var count: usize = 0;
    var s: usize = 1;
    while (s < h and s < w) : (s += 1) {
        var r: usize = 0;
        while (r + s < h) : (r += 1) {
            const row0 = r * (w + 1);
            const row1 = (r + s) * (w + 1);
            var c: usize = 0;
            while (c + s < w) : (c += 1) {
                if (data[row0 + c] == '#' and data[row0 + c + s] == '#' and
                    data[row1 + c] == '#' and data[row1 + c + s] == '#')
                {
                    count += 1;
                }
            }
        }
    }
    return count;
}

fn day03p2(data: []const u8) !usize {
    // shortcut: assumes rectangular map (all rows same length), per the exercise
    const w = std.mem.indexOfScalar(u8, data, '\n').?;
    const h = (data.len + 1) / (w + 1);
    // Diamonds inscribed in an axis-aligned bounding box of side `size`,
    // with each corner `rot` steps around from its box corner (rot=0 = p1 square).
    var count: usize = 0;
    var size: usize = 1;
    while (size < h and size < w) : (size += 1) {
        var rot: usize = 0;
        while (rot < size) : (rot += 1) {
            var x: usize = 0;
            while (x + size < h) : (x += 1) {
                var y: usize = 0;
                while (y + size < w) : (y += 1) {
                    if (data[(x + rot) * (w + 1) + y] == '#' and
                        data[(x + size) * (w + 1) + (y + rot)] == '#' and
                        data[x * (w + 1) + (y + size - rot)] == '#' and
                        data[(x + size - rot) * (w + 1) + (y + size)] == '#')
                    {
                        count += 1;
                    }
                }
            }
        }
    }
    return count;
}

pub fn main() !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    const start = std.Io.Timestamp.now(io, .awake);
    const result_p1 = try day03(input);
    const p1_time = start.durationTo(std.Io.Timestamp.now(io, .awake)).nanoseconds;
    const result_p2 = try day03p2(input);
    const p2_time = start.durationTo(std.Io.Timestamp.now(io, .awake)).nanoseconds;
    std.debug.print("day03 p1: {} in {}ns\n", .{ result_p1, p1_time });
    std.debug.print("day03 p2: {} in {}ns\n", .{ result_p2, p2_time });
    try bench.run(std.heap.page_allocator, io, "day03 p1", day03, .{input});
    try bench.run(std.heap.page_allocator, io, "day03 p2", day03p2, .{input});
}

test "day03" {
    const result = try day03(
        \\#...#
        \\.....
        \\.....
        \\.....
        \\#...#
    );
    const expect = 1;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03.1" {
    const result = try day03(
        \\.#..#
        \\.....
        \\.....
        \\.#..#
        \\.....
    );
    const expect = 1;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03.2" {
    const result = try day03(
        \\.....
        \\.....
        \\.##..
        \\.##..
        \\.....
    );
    const expect = 1;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03.3" {
    const result = try day03(
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
    );
    const expect = 1;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03.4" {
    const result = try day03(
        \\#..#
        \\.##.
        \\.##.
        \\#..#
    );
    const expect = 2;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03.5" {
    const result = try day03(
        \\#...#
        \\.....
        \\..#.#
        \\.....
        \\#.#.#
    );
    const expect = 2;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03.6" {
    const result = try day03(
        \\#...#..
        \\.......
        \\..#...#
        \\.......
        \\#...#..
        \\.......
        \\..#...#
    );
    const expect = 2;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03.7" {
    const result = try day03(
        \\.##..
        \\.##.#
        \\.....
        \\#.##.
        \\..##.
    );
    const expect = 2;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03.8" {
    const result = try day03(
        \\#.#.#
        \\.....
        \\#.#.#
        \\.....
        \\#.#.#
    );
    const expect = 5;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03.9" {
    const result = try day03(
        \\#####
        \\#####
        \\#####
        \\#####
        \\#####
    );
    const expect = 30;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03p2" {
    const result = try day03p2(
        \\#...#
        \\.....
        \\.....
        \\.....
        \\#...#
    );
    const expect = 1;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03p2.1" {
    const result = try day03p2(
        \\.#...
        \\....#
        \\.....
        \\#....
        \\...#.
    );
    const expect = 1;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03p2.2" {
    const result = try day03p2(
        \\..#..
        \\.....
        \\#...#
        \\.....
        \\..#..
    );
    const expect = 1;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03p2.3" {
    const result = try day03p2(
        \\#..#..#
        \\.......
        \\.......
        \\#..#..#
        \\.......
        \\.......
        \\#..#..#
    );
    const expect = 6;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03p2.4" {
    const result = try day03p2(
        \\..#....
        \\....#..
        \\.#....#
        \\...#...
        \\#....#.
        \\..#....
        \\....#..
    );
    const expect = 6;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03p2.5" {
    const result = try day03p2(
        \\#.###
        \\.##.#
        \\##.##
        \\.#.#.
        \\.##.#
    );
    const expect = 5;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}

test "day03p2.6" {
    const result = try day03p2(
        \\#######
        \\#######
        \\#######
        \\#######
        \\#######
        \\#######
        \\#######
    );
    const expect = 196;
    std.testing.expect(result == expect) catch |err| {
        std.debug.print("got: {}, expect: {}\n", .{ result, expect });
        return err;
    };
}
