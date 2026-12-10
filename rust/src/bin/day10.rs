//! Day 10 — icy expanse.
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

use std::collections::{HashSet, VecDeque};
use std::time::Instant;

use aoc2026::inputs;

pub const INPUT: &str = inputs::DAY10;

/// Multi-source BFS from every `S`: distance of each tile to the nearest
/// shelter, plus the robots' starting positions.
fn region_bfs(grid: &[&str]) -> (Vec<u32>, Vec<usize>) {
    let rows = grid.len();
    let cols = grid[0].len();
    let n = rows * cols;

    let mut dist = vec![u32::MAX; n];
    let mut queue: VecDeque<usize> = VecDeque::with_capacity(n);
    let mut robots = Vec::new();

    for (i, line) in grid.iter().enumerate() {
        for (c, ch) in line.bytes().enumerate() {
            match ch {
                b'S' => {
                    dist[i * cols + c] = 0;
                    queue.push_back(i * cols + c);
                }
                b'@' => robots.push(i * cols + c),
                _ => {}
            }
        }
    }

    while let Some(p) = queue.pop_front() {
        let (r, c) = (p / cols, p % cols);
        let d = dist[p] + 1;
        for (nr, nc) in [(r.wrapping_sub(1), c), (r + 1, c), (r, c.wrapping_sub(1)), (r, c + 1)] {
            if nr < rows && nc < cols && grid[nr].as_bytes()[nc] != b'#' && dist[nr * cols + nc] == u32::MAX
            {
                dist[nr * cols + nc] = d;
                queue.push_back(nr * cols + nc);
            }
        }
    }

    (dist, robots)
}

/// Largest nearest-shelter distance among the robots: the fewest instructions
/// still owed from this configuration.
fn heuristic(dist: &[u32], state: &[usize]) -> u32 {
    state.iter().map(|&b| dist[b]).max().unwrap_or(0)
}

/// Part one per region: sum of each robot's nearest-shelter distance.
fn region_cost(grid: &[&str]) -> u64 {
    let (dist, robots) = region_bfs(grid);
    robots
        .iter()
        .map(|&bot| {
            assert_ne!(dist[bot], u32::MAX, "every robot reaches a shelter");
            dist[bot] as u64
        })
        .sum()
}

/// Part two per region: uniform-cost search over joint robot configurations.
/// A broadcast moves every robot one step in the same direction (blocked
/// robots stay put). Buckets keyed by f = g + h make this Dial's algorithm;
/// h changes by at most one per broadcast, so it is consistent and the first
/// goal popped is optimal.
fn region_p2_cost(grid: &[&str]) -> u64 {
    let rows = grid.len();
    let cols = grid[0].len();
    let n = rows * cols;

    let (dist, robots) = region_bfs(grid);

    // Per-tile destination for each of the four broadcast directions; a
    // blocked direction keeps the robot where it is.
    let mut nbrs = vec![[0usize; 4]; n];
    for r in 0..rows {
        for c in 0..cols {
            let i = r * cols + c;
            nbrs[i] = [
                if r > 0 && grid[r - 1].as_bytes()[c] != b'#' {
                    i - cols
                } else {
                    i
                },
                if r + 1 < rows && grid[r + 1].as_bytes()[c] != b'#' {
                    i + cols
                } else {
                    i
                },
                if c > 0 && grid[r].as_bytes()[c - 1] != b'#' {
                    i - 1
                } else {
                    i
                },
                if c + 1 < cols && grid[r].as_bytes()[c + 1] != b'#' {
                    i + 1
                } else {
                    i
                },
            ];
        }
    }

    // Expanded configurations, keyed by their position vectors.
    let mut seen: HashSet<Vec<usize>> = HashSet::new();

    // Bucket queue indexed by f; grows on demand.
    let mut buckets: Vec<Vec<Vec<usize>>> = Vec::new();
    let f0 = heuristic(&dist, &robots) as usize;
    buckets.resize(f0 + 1, Vec::new());
    buckets[f0].push(robots.clone());

    let mut f = 0usize;
    loop {
        while f < buckets.len() && buckets[f].is_empty() {
            f += 1;
        }
        if f >= buckets.len() {
            // Unreachable in principle: every robot can always reach some
            // shelter, so a goal configuration always exists.
            unreachable!("a goal configuration always exists");
        }
        let state = buckets[f].pop().unwrap();
        if !seen.insert(state.clone()) {
            continue; // already expanded
        }
        let h = heuristic(&dist, &state);
        if h == 0 {
            return f as u64; // every robot sits on a shelter
        }
        let g1 = f + 1 - h as usize; // cost of the next configuration
        for d in 0..4 {
            let next: Vec<usize> = state.iter().map(|&b| nbrs[b][d]).collect();
            let h_next = heuristic(&dist, &next);
            // A robot in a pocket sealed off from every shelter can never
            // leave it, so that branch is dead — and its u32::MAX distance
            // would index the dense bucket queue past all memory.
            if h_next == u32::MAX || seen.contains(&next) {
                continue;
            }
            let idx = g1 + h_next as usize;
            if idx >= buckets.len() {
                buckets.resize(idx + 1, Vec::new());
            }
            buckets[idx].push(next);
        }
    }
}

/// Split the input into regions separated by blank lines.
fn regions(data: &str) -> Vec<Vec<&str>> {
    let mut out = Vec::new();
    let mut region: Vec<&str> = Vec::new();
    for line in data.lines() {
        if line.trim().is_empty() {
            if !region.is_empty() {
                out.push(std::mem::take(&mut region));
            }
        } else {
            region.push(line);
        }
    }
    if !region.is_empty() {
        out.push(region);
    }
    out
}

/// Part one: multiply together the per-region sums of nearest-shelter distances.
pub fn day10(data: &str) -> u64 {
    regions(data).iter().map(|r| region_cost(r)).product()
}

/// Part two: multiply together the per-region broadcast-mode minima.
pub fn day10p2(data: &str) -> u64 {
    regions(data).iter().map(|r| region_p2_cost(r)).product()
}

/// Run the puzzle input and print both answers with their wall times.
fn main() {
    let start = Instant::now();
    let result_p1 = day10(INPUT);
    let after_p1 = Instant::now();
    let result_p2 = day10p2(INPUT);
    println!("day10 p1: {result_p1} in {}ns", start.elapsed().as_nanos());
    println!("day10 p2: {result_p2} in {}ns", after_p1.elapsed().as_nanos());
}

#[cfg(test)]
mod tests {
    use super::*;

    // The example from the puzzle statement: regions cost 28/36/48 instructions
    // in part one and 21/16/34 in broadcast mode.
    const EXAMPLE: &str = "\
###################
#@#...#@....#@....#
#.#.#.#.###.#.#####
#...#.#.#.#.#.#...#
#.#####.#.#.#.#.#.#
#....S#...#S#...#S#
###################

#########################
#@..#.#@....#@..#.#@....#
#.###.#.#####.#.#.#####.#
#.....#.#...#.#.#.#.#...#
#####.#.#.###.###.#.#.###
#....S#....S#....S#....S#
#########################

#########################
#@..#...#@....#.#@......#
#.#.#.#.#.#####.#.#.#####
#.#...#.#.#.....#.#.....#
#.#######.#.###.#.#####.#
#...#...#.#...#.#.#...#.#
#.#.#.###.###.#.#.###.#.#
#.#....S#.....#S#...#..S#
#########################
";

    #[test]
    fn day10_test() {
        assert_eq!(day10(EXAMPLE), 48384);
    }

    #[test]
    fn day10p2_test() {
        assert_eq!(day10p2(EXAMPLE), 11424);
    }
}
