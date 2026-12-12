const std = @import("std");
const bench = @import("bench.zig");
const d1 = @import("day01.zig");
const d2 = @import("day02.zig");
const d3 = @import("day03.zig");
const d4 = @import("day04.zig");
const d5 = @import("day05.zig");
const d6 = @import("day06.zig");
const d7 = @import("day07.zig");
const d8 = @import("day08.zig");
const d9 = @import("day09.zig");
const d10 = @import("day10.zig");
const d11 = @import("day11.zig");
const d12 = @import("day12.zig");

const input01 = std.mem.trim(u8, @embedFile("day01.txt"), "\n");
const input02 = std.mem.trim(u8, @embedFile("day02.txt"), "\n");
const input03 = std.mem.trim(u8, @embedFile("day03.txt"), "\n");
const input04 = std.mem.trim(u8, @embedFile("day04.txt"), "\n");
const input05 = std.mem.trim(u8, @embedFile("day05.txt"), "\n");
const input06 = std.mem.trim(u8, @embedFile("day06.txt"), "\n");
const input07 = std.mem.trim(u8, @embedFile("day07.txt"), "\n");
const input08 = std.mem.trim(u8, @embedFile("day08.txt"), "\n");
const input09 = std.mem.trim(u8, @embedFile("day09.txt"), "\n");
const input10 = std.mem.trim(u8, @embedFile("day10.txt"), "\n");
const input11 = std.mem.trim(u8, @embedFile("day11.txt"), "\n");

fn selected(day_filter: ?usize, part_filter: ?usize, day: usize, part: usize) bool {
    return (day_filter == null or day_filter.? == day) and
        (part_filter == null or part_filter.? == part);
}

/// Static memory pool for the day functions that take an allocator: room for
/// the biggest input plus day05's 1<<13 u64 slot table and day07's ne×cols
/// rational matrix (~22 MiB profiled peak). 32 MiB leaves slack. File-scope
/// because a 32 MiB local would overflow the stack.
var pool: [256 * 1024 * 1024]u8 = undefined;
var day_fba = std.heap.FixedBufferAllocator.init(&pool);

fn resetDay() void {
    day_fba.reset();
}

/// Runs every benchmark in one place (or the subset picked by --day N / --part 1|2).
/// Build with `zig build bench_all`, then run `./zig-out/bin/bench_all`.
pub fn main(init: std.process.Init.Minimal) !void {
    var io_threaded = std.Io.Threaded.init_single_threaded;
    const io = io_threaded.io();
    // Harness scratch (sample buffer); the day functions get their own pool below.
    const allocator = std.heap.page_allocator;
    const day_allocator = day_fba.allocator();
    bench.reset_day = resetDay;

    var day_filter: ?usize = null;
    var part_filter: ?usize = null;
    const argv = init.args.vector;
    var i: usize = 1;
    while (i < argv.len) : (i += 1) {
        const flag = std.mem.span(argv[i]);
        const value: ?[*:0]const u8 = if (i + 1 < argv.len) argv[i + 1] else null;
        if (std.mem.eql(u8, flag, "--day")) {
            day_filter = try parseFlag("day", value);
            i += 1;
        } else if (std.mem.eql(u8, flag, "--part")) {
            part_filter = try parseFlag("part", value);
            i += 1;
        }
    }

    if (selected(day_filter, part_filter, 1, 1)) try bench.run(allocator, io, "day01 p1", d1.day01, .{input01});
    if (selected(day_filter, part_filter, 1, 2)) try bench.run(allocator, io, "day01 p2", d1.day01p2, .{input01});
    if (selected(day_filter, part_filter, 2, 1)) try bench.run(allocator, io, "day02 p1", d2.day02, .{input02});
    if (selected(day_filter, part_filter, 2, 2)) try bench.run(allocator, io, "day02 p2", d2.day02p2, .{ day_allocator, input02 });
    if (selected(day_filter, part_filter, 3, 1)) try bench.run(allocator, io, "day03 p1", d3.day03, .{input03});
    if (selected(day_filter, part_filter, 3, 2)) try bench.run(allocator, io, "day03 p2", d3.day03p2, .{input03});
    if (selected(day_filter, part_filter, 4, 1)) try bench.run(allocator, io, "day04 p1", d4.day04, .{input04});
    if (selected(day_filter, part_filter, 4, 2)) try bench.run(allocator, io, "day04 p2", d4.day04p2, .{ day_allocator, input04 });
    if (selected(day_filter, part_filter, 5, 1)) try bench.run(allocator, io, "day05 p1", d5.day05, .{ day_allocator, input05 });
    if (selected(day_filter, part_filter, 5, 2)) try bench.run(allocator, io, "day05 p2", d5.day05p2, .{ day_allocator, input05 });
    if (selected(day_filter, part_filter, 6, 1)) try bench.run(allocator, io, "day06 p1", d6.day06, .{input06});
    // Puzzle anchors: tile 1 at (47, 30), tile 2 at (29, 59), tile 3 at (56, 35).
    if (selected(day_filter, part_filter, 6, 2)) try bench.run(allocator, io, "day06 p2", d6.day06p2, .{ input06, .{ 47, 30 }, .{ 29, 59 }, .{ 56, 35 }, @as(u16, 2026) });
    if (selected(day_filter, part_filter, 7, 1)) try bench.run(allocator, io, "day07 p1", d7.day07, .{ day_allocator, input07 });
    if (selected(day_filter, part_filter, 7, 2)) try bench.run(allocator, io, "day07 p2", d7.day07p2, .{ day_allocator, input07 });
    if (selected(day_filter, part_filter, 8, 1)) try bench.run(allocator, io, "day08 p1", d8.day08, .{ day_allocator, input08 });
    if (selected(day_filter, part_filter, 8, 2)) try bench.run(allocator, io, "day08 p2", d8.day08p2, .{ day_allocator, input08 });
    if (selected(day_filter, part_filter, 9, 1)) try bench.run(allocator, io, "day09 p1", d9.day09, .{ day_allocator, input09 });
    if (selected(day_filter, part_filter, 9, 2)) try bench.run(allocator, io, "day09 p2", d9.day09p2, .{ day_allocator, input09 });
    if (selected(day_filter, part_filter, 10, 1)) try bench.run(allocator, io, "day10 p1", d10.day10, .{ day_allocator, input10 });
    if (selected(day_filter, part_filter, 10, 2)) try bench.run(allocator, io, "day10 p2", d10.day10p2, .{ day_allocator, input10 });
    if (selected(day_filter, part_filter, 11, 1)) try bench.run(allocator, io, "day11 p1", d11.day11, .{ input11 });
    if (selected(day_filter, part_filter, 11, 2)) try bench.run(allocator, io, "day11 p2", d11.day11p2, .{ day_allocator, input11 });
    if (selected(day_filter, part_filter, 12, 1)) try bench.run(allocator, io, "day12 p1", d12.day12, .{ allocator });
}

fn parseFlag(name: []const u8, value: ?[*:0]const u8) !usize {
    const v = value orelse {
        std.debug.print("--{s} needs a value\n", .{name});
        std.process.exit(1);
    };
    return std.fmt.parseInt(usize, std.mem.span(v), 10) catch {
        std.debug.print("--{s} expects a number, got '{s}'\n", .{ name, std.mem.span(v) });
        std.process.exit(1);
    };
}

test "bench_all selection" {
    try std.testing.expect(selected(null, null, 3, 2));
    try std.testing.expect(selected(3, null, 3, 1));
    try std.testing.expect(!selected(3, null, 4, 1));
    try std.testing.expect(!selected(null, 2, 3, 1));
    try std.testing.expect(selected(6, 2, 6, 2));
}