//! Runs every benchmark in one place (or the subset picked by --day N / --part 1|2).
//!
//! Each day's module is pulled in from its bin file via `#[path]`, so the
//! benchmarked code is literally the same functions the day binaries run.
//! Build with `cargo build --release`, then run `target/release/bench_all`.

use aoc2026::bench;

// The day bins keep their own `main` and tests; allow(dead_code) silences the
// unused main when the file is included as a module here. (Side effect: their
// tests also run twice under `cargo test` — harmless, they are instant.)
#[allow(dead_code)]
#[path = "day01.rs"]
mod day01;
#[allow(dead_code)]
#[path = "day02.rs"]
mod day02;
#[allow(dead_code)]
#[path = "day03.rs"]
mod day03;
#[allow(dead_code)]
#[path = "day04.rs"]
mod day04;
#[allow(dead_code)]
#[path = "day05.rs"]
mod day05;
#[allow(dead_code)]
#[path = "day06.rs"]
mod day06;
#[allow(dead_code)]
#[path = "day07.rs"]
mod day07;
#[allow(dead_code)]
#[path = "day08.rs"]
mod day08;
#[allow(dead_code)]
#[path = "day09.rs"]
mod day09;

#[allow(dead_code)]
#[path = "day10.rs"]
mod day10;

#[allow(dead_code)]
#[path = "day11.rs"]
mod day11;
#[path = "day12.rs"]
mod day12;

fn main() {
    let mut day: Option<usize> = None;
    let mut part: Option<usize> = None;
    let mut args = std::env::args().skip(1);
    while let Some(arg) = args.next() {
        match arg.as_str() {
            "--day" => day = args.next().and_then(|v| v.parse().ok()),
            "--part" => part = args.next().and_then(|v| v.parse().ok()),
            other => eprintln!("unknown flag: {other}"),
        }
    }
    let want = |d: usize, p: usize| day.is_none_or(|x| x == d) && part.is_none_or(|x| x == p);

    if want(1, 1) {
        bench::run("day01 p1", || day01::day01(day01::INPUT));
    }
    if want(1, 2) {
        bench::run("day01 p2", || day01::day01p2(day01::INPUT));
    }
    if want(2, 1) {
        bench::run("day02 p1", || day02::day02(day02::INPUT.trim_end_matches('\n')));
    }
    if want(2, 2) {
        bench::run("day02 p2", || day02::day02p2(day02::INPUT.trim_end_matches('\n')));
    }
    if want(3, 1) {
        bench::run("day03 p1", || day03::day03(day03::INPUT));
    }
    if want(3, 2) {
        bench::run("day03 p2", || day03::day03p2(day03::INPUT));
    }
    if want(4, 1) {
        bench::run("day04 p1", || day04::day04(day04::INPUT));
    }
    if want(4, 2) {
        bench::run("day04 p2", || day04::day04p2(day04::INPUT));
    }
    if want(5, 1) {
        bench::run("day05 p1", || day05::day05(day05::INPUT));
    }
    if want(5, 2) {
        bench::run("day05 p2", || day05::day05p2(day05::INPUT));
    }
    if want(6, 1) {
        bench::run("day06 p1", || day06::day06(day06::INPUT));
    }
    if want(6, 2) {
        // Puzzle anchors: tile 1 at (47, 30), tile 2 at (29, 59), tile 3 at (56, 35).
        let anchors = || {
            day06::day06p2(
                day06::INPUT,
                day06::Coord { x: 47, y: 30 },
                day06::Coord { x: 29, y: 59 },
                day06::Coord { x: 56, y: 35 },
                2026,
            )
            .expect("the puzzle grid has four corners and one fitting orientation")
        };
        bench::run("day06 p2", anchors);
    }
    if want(7, 1) {
        bench::run("day07 p1", || day07::day07(day07::INPUT));
    }
    if want(7, 2) {
        bench::run("day07 p2", || day07::day07p2(day07::INPUT));
    }
    if want(8, 1) {
        bench::run("day08 p1", || day08::day08(day08::INPUT));
    }
    if want(8, 2) {
        bench::run("day08 p2", || day08::day08p2(day08::INPUT));
    }
    if want(9, 1) {
        bench::run("day09 p1", || day09::day09(day09::INPUT));
    }
    if want(9, 2) {
        bench::run("day09 p2", || day09::day09p2(day09::INPUT));
    }
    if want(10, 1) {
        bench::run("day10 p1", || day10::day10(day10::INPUT));
    }
    if want(10, 2) {
        bench::run("day10 p2", || day10::day10p2(day10::INPUT));
    }
    if want(11, 1) {
        bench::run("day11 p1", || day11::day11(day11::INPUT));
    }
    if want(11, 2) {
        bench::run("day11 p2", || day11::day11p2(day11::INPUT));
        bench::run("day12 p1", || day12::day12(day12::INPUT));
    }
}