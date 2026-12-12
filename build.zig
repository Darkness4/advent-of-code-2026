const std = @import("std");

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    // Default to ReleaseFast; override with -Doptimize=Debug etc.
    const optimize = b.option(std.builtin.Optimize, "optimize", "Prioritize performance, safety, or binary size") orelse .fast;

    // Discover src/*.zig at build time so new days need no build.zig edit.
    const io = b.graph.io;
    var src_dir = std.Io.Dir.cwd().openDir(io, "src", .{ .iterate = true }) catch @panic("cannot open src directory");
    var days: [26][]const u8 = undefined;
    var day_count: usize = 0;
    var it = src_dir.iterate();
    while (try it.next(io)) |entry| {
        if (entry.kind != .file) continue;
        const name = entry.name;
        if (std.mem.eql(u8, name, "bench.zig")) continue; // helper module, not a day
        if (std.mem.eql(u8, name, "bench_all.zig")) continue; // benchmark binary, built below
        if (std.mem.eql(u8, name, "scan.zig")) continue; // helper module, not a day
        if (!std.mem.endsWith(u8, name, ".zig")) continue;
        days[day_count] = b.dupe(name[0 .. name.len - ".zig".len]);
        day_count += 1;
    }
    std.mem.sort([]const u8, days[0..day_count], {}, struct {
        fn lessThan(_: void, lhs: []const u8, rhs: []const u8) bool {
            return std.mem.order(u8, lhs, rhs) == .lt;
        }
    }.lessThan);

    const test_run = b.step("test", "Run unit tests");
    const all_run = b.step("all", "Run all");
    // Chain the "all" runs so days execute sequentially in ASC order
    // (independent steps would otherwise be scheduled arbitrarily).
    var prev_all: ?*std.Build.Step = null;

    for (days[0..day_count]) |day| {
        const mod = b.createModule(.{
            .root_source_file = b.path(b.fmt("src/{s}.zig", .{day})),
            .optimize = optimize,
            .target = target,
        });
        const exe = b.addExecutable(.{
            .name = day,
            .root_module = mod,
        });
        b.installArtifact(exe);

        const day_run = b.step(day, b.fmt("Run {s}", .{day}));
        day_run.dependOn(&b.addRunArtifact(exe).step);

        const all_day = b.addRunArtifact(exe);
        if (prev_all) |prev| all_day.step.dependOn(prev);
        prev_all = &all_day.step;
        all_run.dependOn(&all_day.step);

        const day_test = b.addTest(.{
            .name = day,
            .root_module = mod,
        });
        test_run.dependOn(&b.addRunArtifact(day_test).step);
    }

    // Dedicated benchmark binary: `zig build bench_all` builds it, then run
    // ./zig-out/bin/bench_all (optionally with --day N / --part 1|2).
    const bench_mod = b.createModule(.{
        .root_source_file = b.path("src/bench_all.zig"),
        .optimize = optimize,
        .target = target,
    });
    const bench_exe = b.addExecutable(.{
        .name = "bench_all",
        .root_module = bench_mod,
    });
    b.installArtifact(bench_exe);
    const bench_all_run = b.step("bench_all", "Build the bench_all benchmark binary");
    bench_all_run.dependOn(&b.addInstallArtifact(bench_exe, .{}).step);
    const bench_all_test = b.addTest(.{ .name = "bench_all", .root_module = bench_mod });
    test_run.dependOn(&b.addRunArtifact(bench_all_test).step);
}


