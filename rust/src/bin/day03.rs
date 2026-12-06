//! Day 3 — counts axis-aligned '#' squares (p1) and the diamonds inscribed in
//! them, one per corner rotated `rot` steps around the box (p2).

use std::time::Instant;

use aoc2026::{bench, inputs};

const INPUT: &str = inputs::DAY03;

/// The map as rows of bytes; rectangular, per the shortcut note below.
fn rows(data: &str) -> Vec<&[u8]> {
    // shortcut: assumes a rectangular map (all rows the same length), per the exercise
    data.lines().map(|l| l.as_bytes()).collect()
}

fn day03(data: &str) -> usize {
    let rows = rows(data);
    let h = rows.len();
    let w = rows[0].len();

    // Count axis-aligned squares whose 4 corners are '#'.
    let mut count = 0;
    for s in 1..h.min(w) {
        for r in 0..h - s {
            for c in 0..w - s {
                if rows[r][c] == b'#'
                    && rows[r][c + s] == b'#'
                    && rows[r + s][c] == b'#'
                    && rows[r + s][c + s] == b'#'
                {
                    count += 1;
                }
            }
        }
    }
    count
}

/// Diamonds inscribed in an axis-aligned bounding box of side `size`, with each
/// corner `rot` steps around from its box corner (rot=0 is the p1 square).
fn day03p2(data: &str) -> usize {
    let rows = rows(data);
    let h = rows.len();
    let w = rows[0].len();

    let mut count = 0;
    for size in 1..h.min(w) {
        for rot in 0..size {
            for x in 0..h - size {
                for y in 0..w - size {
                    if rows[x + rot][y] == b'#'
                        && rows[x + size][y + rot] == b'#'
                        && rows[x][y + size - rot] == b'#'
                        && rows[x + size - rot][y + size] == b'#'
                    {
                        count += 1;
                    }
                }
            }
        }
    }
    count
}

/// Run both parts on the puzzle input, print the answers with their wall time,
/// then hand each part to the shared benchmark harness.
fn main() {
    let start = Instant::now();
    let result_p1 = day03(INPUT);
    let p1_time = start.elapsed().as_nanos();
    let result_p2 = day03p2(INPUT);
    let p2_time = start.elapsed().as_nanos();
    println!("day03 p1: {result_p1} in {p1_time}ns");
    println!("day03 p2: {result_p2} in {p2_time}ns");
    bench::run("day03 p1", || day03(INPUT));
    bench::run("day03 p2", || day03p2(INPUT));
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn day03_test() {
        assert_eq!(day03("#...#\n.....\n.....\n.....\n#...#"), 1);
        assert_eq!(day03(".#..#\n.....\n.....\n.#..#\n....."), 1);
        assert_eq!(day03(".....\n.....\n.##..\n.##..\n....."), 1);
        assert_eq!(day03("#.###\n.##.#\n##.##\n.#.#.\n.##.#"), 1);
    }

    #[test]
    fn day03_multi_count_test() {
        assert_eq!(day03("#..#\n.##.\n.##.\n#..#"), 2);
        assert_eq!(day03("#...#\n.....\n..#.#\n.....\n#.#.#"), 2);
        assert_eq!(
            day03("#...#..\n.......\n..#...#\n.......\n#...#..\n.......\n..#...#"),
            2
        );
        assert_eq!(day03(".##..\n.##.#\n.....\n#.##.\n..##."), 2);
    }

    #[test]
    fn day03_dense_test() {
        assert_eq!(day03("#.#.#\n.....\n#.#.#\n.....\n#.#.#"), 5);
        assert_eq!(day03("#####\n#####\n#####\n#####\n#####"), 30);
    }

    #[test]
    fn day03p2_test() {
        assert_eq!(day03p2("#...#\n.....\n.....\n.....\n#...#"), 1);
        assert_eq!(day03p2(".#...\n....#\n.....\n#....\n...#."), 1);
        assert_eq!(day03p2("..#..\n.....\n#...#\n.....\n..#.."), 1);
    }

    #[test]
    fn day03p2_rotated_test() {
        assert_eq!(
            day03p2("#..#..#\n.......\n.......\n#..#..#\n.......\n.......\n#..#..#"),
            6
        );
        assert_eq!(
            day03p2("..#....\n....#..\n.#....#\n...#...\n#....#.\n..#....\n....#.."),
            6
        );
        assert_eq!(day03p2("#.###\n.##.#\n##.##\n.#.#.\n.##.#"), 5);
    }

    #[test]
    fn day03p2_dense_test() {
        assert_eq!(
            day03p2("#######\n#######\n#######\n#######\n#######\n#######\n#######"),
            196
        );
    }
}
