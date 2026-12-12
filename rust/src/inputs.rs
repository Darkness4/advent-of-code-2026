//! Puzzle inputs, embedded at compile time from the Zig `src/` directory.
//!
//! The Rust port deliberately does not duplicate the inputs: `src/` stays where
//! it is and both implementations read the same files, so the two can never
//! drift apart. Paths are relative to this file (`rust/src/inputs.rs`), hence
//! the `../../src/` prefix.

pub const DAY01: &str = include_str!("../../src/day01.txt");
pub const DAY01_TEST: &str = include_str!("../../src/day01_test.txt");
pub const DAY02: &str = include_str!("../../src/day02.txt");
pub const DAY03: &str = include_str!("../../src/day03.txt");
pub const DAY04: &str = include_str!("../../src/day04.txt");
pub const DAY05: &str = include_str!("../../src/day05.txt");
pub const DAY06: &str = include_str!("../../src/day06.txt");
pub const DAY06_TEST: &str = include_str!("../../src/day06_test.txt");
pub const DAY07: &str = include_str!("../../src/day07.txt");
pub const DAY07_TEST: &str = include_str!("../../src/day07_test.txt");
pub const DAY08: &str = include_str!("../../src/day08.txt");
pub const DAY09: &str = include_str!("../../src/day09.txt");
pub const DAY10: &str = include_str!("../../src/day10.txt");
pub const DAY11: &str = include_str!("../../src/day11.txt");
pub const DAY12: &str = include_str!("../../src/day12.txt");
