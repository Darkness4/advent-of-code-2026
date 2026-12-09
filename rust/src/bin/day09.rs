//! Day 9 — peaceful parlor mainboard repair.
//!
//! The grid holds obstructions (`#`), known traces (`| - F 7 L J`) and damaged
//! traces (`.`). Model every tile as a set of connected neighbours and iterate
//! to a fixed point: a tile whose set already has exactly two members is done;
//! otherwise keep only mutually-connected neighbours, and if exactly two of
//! them are done, connect through them. Part two adds one rule: when a damaged
//! tile has exactly one done neighbour, walk the chain of done tiles starting
//! there and drop the chain's far end (a non-done tile) from its set, which
//! funnels every damaged tile into the single giant loop. The answer sums each
//! tile's base print time times its position factor (1 + row + 1000*col).

use std::time::Instant;

use aoc2026::inputs;

pub const INPUT: &str = inputs::DAY09;

// Direction bits: 1=up, 2=down, 4=left, 8=right.
const U: u8 = 1;
const D: u8 = 2;
const L: u8 = 4;
const R: u8 = 8;
const ALL: u8 = U | D | L | R;
/// By bit index: up<->down, left<->right.
const OPPOSITE: [u8; 4] = [D, U, R, L];

/// Base print time per trace shape, 0 for `#` and unresolved `.`.
fn base_time(c: u8) -> u64 {
    match c {
        b'|' => 2,
        b'-' => 3,
        b'F' => 5,
        b'7' => 7,
        b'L' => 11,
        b'J' => 13,
        _ => 0,
    }
}

/// Direction mask each shape connects in; `.` starts connected all round,
/// `#` never connects.
fn shape_mask(c: u8) -> u8 {
    match c {
        b'|' => U | D,
        b'-' => L | R,
        b'F' => D | R,
        b'7' => D | L,
        b'L' => U | R,
        b'J' => U | L,
        b'.' => ALL,
        _ => 0,
    }
}

/// The shape whose mask is exactly `mask`, or `None` if no shape matches.
fn shape_for_mask(mask: u8) -> Option<u8> {
    // Combined masks, not or-patterns: U|D = 3, L|R = 12, D|R = 10,
    // D|L = 6, U|R = 9, U|L = 5.
    Some(match mask {
        3 => b'|',
        12 => b'-',
        10 => b'F',
        6 => b'7',
        9 => b'L',
        5 => b'J',
        _ => return None,
    })
}

/// Step from (r,c) along direction bit b; `None` when off the board.
fn step(rows: usize, cols: usize, r: usize, c: usize, b: u8) -> Option<(usize, usize)> {
    match b {
        U => (r > 0).then_some((r - 1, c)),
        D => (r + 1 < rows).then_some((r + 1, c)),
        L => (c > 0).then_some((r, c - 1)),
        _ => (c + 1 < cols).then_some((r, c + 1)),
    }
}

/// Iterate the neighbour-set fixed point and sum print times. `part` selects
/// the part-two chain rule.
pub fn solve(data: &str, part: u8) -> u64 {
    // Parse the grid: one row per line, all lines the same width.
    let lines: Vec<&str> = data.lines().filter(|l| !l.is_empty()).collect();
    let rows = lines.len();
    let cols = lines.first().map(|l| l.len()).expect("non-empty grid");
    let mut chars = Vec::with_capacity(rows * cols);
    for line in &lines {
        assert_eq!(line.len(), cols, "ragged grid");
        chars.extend_from_slice(line.as_bytes());
    }
    let n = rows * cols;

    // masks[i] = direction mask of tile i's current neighbour set.
    let mut masks: Vec<u8> = chars.iter().map(|&c| shape_mask(c)).collect();
    let mut prev = vec![0u8; n];

    // Fixed-point iteration, row-major like the reference implementation.
    loop {
        prev.copy_from_slice(&masks);
        for r in 0..rows {
            for c in 0..cols {
                let i = r * cols + c;
                if masks[i].count_ones() == 2 {
                    continue; // done tile, never revisited
                }

                // Keep only neighbours that connect back (and are on the board).
                let mut m = 0u8;
                for k in 0..4u32 {
                    let b = 1u8 << k;
                    if masks[i] & b == 0 {
                        continue;
                    }
                    let (qr, qc) = match step(rows, cols, r, c, b) {
                        Some(p) => p,
                        None => continue,
                    };
                    if masks[qr * cols + qc] & OPPOSITE[k as usize] != 0 {
                        m |= b;
                    }
                }
                masks[i] = m;

                // Done neighbours: those whose set already has two members.
                let mut done = 0u8;
                let mut done_count = 0usize;
                let mut first_done = 0u8;
                for k in 0..4u32 {
                    let b = 1u8 << k;
                    if m & b == 0 {
                        continue;
                    }
                    let (qr, qc) = step(rows, cols, r, c, b).expect("in-bounds after filter");
                    if masks[qr * cols + qc].count_ones() == 2 {
                        done |= b;
                        done_count += 1;
                        first_done = b;
                    }
                }

                if done_count == 2 {
                    masks[i] = done; // forced to connect through the two done tiles
                } else if done_count == 1 && part == 2 {
                    // Walk the chain of done tiles from the done neighbour until
                    // a non-done tile; drop that tile from this tile's set.
                    let (mut br, mut bc) = step(rows, cols, r, c, first_done).expect("in-bounds");
                    let mut bb = OPPOSITE[first_done.trailing_zeros() as usize]; // back to previous
                    while masks[br * cols + bc].count_ones() == 2 {
                        // Move to the done tile's other neighbour.
                        let other = masks[br * cols + bc] & !bb;
                        let ob = other & other.wrapping_neg(); // lowest set bit
                        if ob == 0 {
                            break;
                        }
                        let back = OPPOSITE[ob.trailing_zeros() as usize];
                        match step(rows, cols, br, bc, ob) {
                            Some((qr, qc)) => {
                                br = qr;
                                bc = qc;
                                bb = back;
                            }
                            None => break,
                        }
                    }
                    // Remove the chain end from this tile's set when adjacent.
                    let eb = if br + 1 == r && bc == c {
                        Some(U)
                    } else if br == r + 1 && bc == c {
                        Some(D)
                    } else if bc + 1 == c && br == r {
                        Some(L)
                    } else if bc == c + 1 && br == r {
                        Some(R)
                    } else {
                        None
                    };
                    if let Some(e) = eb {
                        masks[i] &= !e;
                    }
                }
            }
        }
        if prev == masks {
            break;
        }
    }

    // Sum base time × position factor over tiles whose set matches a shape.
    let mut total = 0u64;
    for (i, &mask) in masks.iter().enumerate() {
        if let Some(s) = shape_for_mask(mask) {
            let (r, c) = (i / cols, i % cols);
            total += base_time(s) * (1 + r as u64 + 1000 * c as u64);
        }
    }
    total
}

/// Part one: deduce every forced `.` tile and sum the print times.
pub fn day09(data: &str) -> u64 {
    solve(data, 1)
}

/// Part two: repair every damaged trace into one giant closed loop.
pub fn day09p2(data: &str) -> u64 {
    solve(data, 2)
}

/// Run the puzzle input and print both answers with their wall times.
fn main() {
    let start = Instant::now();
    let result_p1 = day09(INPUT);
    let after_p1 = Instant::now();
    let result_p2 = day09p2(INPUT);
    println!("day09 p1: {result_p1} in {}ns", start.elapsed().as_nanos());
    println!("day09 p2: {result_p2} in {}ns", after_p1.elapsed().as_nanos());
}

#[cfg(test)]
mod tests {
    use super::*;

    // The first example from the puzzle statement: 290521 / 662985 microseconds.
    #[test]
    fn day09_test() {
        let synthetic = "...#..\n......\nF...F.\nL..7..\n......\n...#..\n";
        assert_eq!(day09(synthetic), 290521);
        assert_eq!(day09p2(synthetic), 662985);
    }

    // The tiny mainboard: 50104 microseconds for both parts (already one loop).
    #[test]
    fn day09_tiny_test() {
        let synthetic = "F-7\n|#|\nL-J\n";
        assert_eq!(day09(synthetic), 50104);
        assert_eq!(day09p2(synthetic), 50104);
    }

    // The larger damaged mainboard: 1853455 / 2663193 microseconds.
    #[test]
    fn day09_large_test() {
        let synthetic = "..........\n.|.F..|...\n..|....-..\n...L.F-..J\nL...#...-.\n.....-...|\n..7#L..|..\n|.........\n..||..-.-.\n..........\n";
        assert_eq!(day09(synthetic), 1853455);
        assert_eq!(day09p2(synthetic), 2663193);
    }
}
