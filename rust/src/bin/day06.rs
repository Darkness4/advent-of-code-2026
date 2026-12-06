//! Day 6 — a square grid of tiles given as an adjacency list; p1 finds the tile
//! in the middle of the grid, p2 places the grid from three known tiles.

use std::collections::VecDeque;
use std::time::Instant;

use aoc2026::{bench, inputs};

const INPUT: &str = inputs::DAY06;

/// A tile coordinate in the placed grid.
#[derive(Clone, Copy, PartialEq, Debug)]
struct Coord {
    x: usize,
    y: usize,
}

/// The eight orientations of a square: transpose flag plus one sign per axis.
const ORIENTATIONS: [(bool, isize, isize); 8] = [
    (false, 1, 1),
    (false, -1, 1),
    (false, 1, -1),
    (false, -1, -1),
    (true, 1, 1),
    (true, -1, 1),
    (true, 1, -1),
    (true, -1, -1),
];

/// Adjacency list indexed by tile id; an empty entry means "no such tile"
/// (the puzzle ids skip 1681..2025 and jump straight to 2026).
type Adj = Vec<Vec<usize>>;

/// Parse `<id>-<n1>,<n2>,...` lines into an adjacency list.
fn build(data: &str) -> Adj {
    let mut edges: Vec<(usize, usize)> = Vec::new();
    for line in data.lines() {
        let (id, rest) = line.split_once('-').expect("<id>-<neighbours>");
        let id: usize = id.parse().expect("tile id");
        for other in rest.split(',') {
            let other: usize = other.parse().expect("neighbour id");
            edges.push((id, other));
        }
    }

    let max_id = edges.iter().flat_map(|&(a, b)| [a, b]).max().unwrap_or(0);
    let mut adj: Adj = vec![Vec::new(); max_id + 1];
    for &(a, b) in &edges {
        adj[a].push(b);
        adj[b].push(a);
    }
    adj
}

/// The degree-2 tiles: the four corners of the rectangular grid.
fn corners(adj: &Adj) -> Vec<usize> {
    adj.iter()
        .enumerate()
        .filter(|(_, n)| n.len() == 2)
        .map(|(id, _)| id)
        .collect()
}

/// Breadth-first search from `src`; `usize::MAX` marks the unreachable.
fn bfs(adj: &Adj, src: usize) -> Vec<usize> {
    let mut dist = vec![usize::MAX; adj.len()];
    let mut queue = VecDeque::new();
    dist[src] = 0;
    queue.push_back(src);
    while let Some(x) = queue.pop_front() {
        for &y in &adj[x] {
            if dist[y] == usize::MAX {
                dist[y] = dist[x] + 1;
                queue.push_back(y);
            }
        }
    }
    dist
}

/// Part 1 — the ID of the tile in the middle of the grid.
///
/// The middle tile of a rectangular grid is the one equidistant from all four
/// corners, so: BFS from each corner, then take the tile minimising the largest
/// of its four distances.
fn day06(data: &str) -> usize {
    let adj = build(data);
    let dists: Vec<Vec<usize>> = corners(&adj).iter().map(|&c| bfs(&adj, c)).collect();

    (1..adj.len())
        .filter(|&id| !adj[id].is_empty())
        .map(|id| (dists.iter().map(|d| d[id]).max().unwrap(), id))
        .min()
        .unwrap()
        .1
}

/// Apply one of the eight orientations around the origin. Returns `isize` pairs
/// so the caller can translate and negate without overflow worries.
fn orient(p: [isize; 2], swap: bool, sx: isize, sy: isize) -> [isize; 2] {
    if swap {
        [sx * p[1], sy * p[0]]
    } else {
        [sx * p[0], sy * p[1]]
    }
}

/// Canonical coordinate of `id` in the frame anchored on the two BFS corners.
///
/// With A at the origin and B `w-1` steps along one axis, a tile at `(x, y)`
/// satisfies `distA = x + y` and `distB = (w - 1 - x) + y`; solving the pair
/// gives `x = (distA - distB + w - 1) / 2` and `y = distA - x`. The result is
/// only defined up to the eight orientations of the square, which `day06p2`
/// resolves against the anchors.
fn canonical(dist_a: &[usize], dist_b: &[usize], w: usize, id: usize) -> [isize; 2] {
    let da = dist_a[id] as isize;
    let db = dist_b[id] as isize;
    let x = (da - db + w as isize - 1).div_euclid(2);
    [x, da - x]
}

/// Part 2 — place the grid so tile 1 lands on `u1_coord`, tile 2 on `u2_coord`
/// and tile 3 on `u3_coord`, then return the placed coordinate of `find_id`.
///
/// Because the IDs are permuted, the geometry is rebuilt first: BFS from two
/// edge-adjacent corners gives every tile a canonical coordinate (see
/// `canonical`). The three anchors then pin both the orientation and the
/// translation — of the eight orientations only one can map all three anchors
/// onto their targets, and that orientation is the grid's true placement.
///
/// `None` when the graph does not have exactly four corners, or when no
/// orientation fits the anchors.
fn day06p2(
    data: &str,
    u1_coord: Coord,
    u2_coord: Coord,
    u3_coord: Coord,
    find_id: usize,
) -> Option<Coord> {
    let adj = build(data);
    // The grid is square: side = sqrt(tile count).
    let n_tiles = adj.iter().filter(|n| !n.is_empty()).count();
    let w = (1..)
        .find(|&w| w * w >= n_tiles)
        .expect("at least one tile");

    let cs = corners(&adj);
    if cs.len() != 4 {
        return None;
    }

    // Canonical frame: BFS from corner A, and from corner B sitting w-1 steps
    // away (an edge neighbour, not the diagonal one).
    let dist_a = bfs(&adj, cs[0]);
    let b = *cs.iter().find(|&&c| dist_a[c] == w - 1)?;
    let dist_b = bfs(&adj, b);

    let anchors = [u1_coord, u2_coord, u3_coord];
    let anchor_ids = [1, 2, 3]; // the anchors are always tiles 1, 2 and 3

    for &(swap, sx, sy) in &ORIENTATIONS {
        let p0 = orient(canonical(&dist_a, &dist_b, w, anchor_ids[0]), swap, sx, sy);
        // Anchor 1 fixes the translation; the other two only validate it.
        let tx = anchors[0].x as isize - p0[0];
        let ty = anchors[0].y as isize - p0[1];

        let fits = (1..3).all(|i| {
            let p = orient(canonical(&dist_a, &dist_b, w, anchor_ids[i]), swap, sx, sy);
            p[0] + tx == anchors[i].x as isize && p[1] + ty == anchors[i].y as isize
        });
        if !fits {
            continue;
        }

        // Found the placement: report `find_id` in the anchored frame.
        let p = orient(canonical(&dist_a, &dist_b, w, find_id), swap, sx, sy);
        return Some(Coord {
            x: (p[0] + tx) as usize,
            y: (p[1] + ty) as usize,
        });
    }
    None
}

/// Run both parts on the puzzle input, print the answers with their wall time,
/// then hand each part to the shared benchmark harness.
fn main() {
    // Puzzle anchors: tile 1 at (47, 30), tile 2 at (29, 59), tile 3 at (56, 35).
    let (a1, a2, a3) = (
        Coord { x: 47, y: 30 },
        Coord { x: 29, y: 59 },
        Coord { x: 56, y: 35 },
    );
    let start = Instant::now();
    let result_p1 = day06(INPUT);
    let after_p1 = Instant::now();
    let p1_time = start.elapsed().as_nanos();
    let result_p2 = day06p2(INPUT, a1, a2, a3, 2026)
        .expect("the puzzle grid has four corners and one fitting orientation");
    let p2_time = after_p1.elapsed().as_nanos();
    println!("day06 p1: {result_p1} in {p1_time}ns");
    println!(
        "day06 p2: ({}, {}) in {p2_time}ns",
        result_p2.x, result_p2.y
    );
    bench::run("day06 p1", || day06(INPUT));
    bench::run("day06 p2", || day06p2(INPUT, a1, a2, a3, 2026));
}

#[cfg(test)]
mod tests {
    use super::*;

    const INPUT_TEST: &str = inputs::DAY06_TEST;

    // The 3x3 example grid: its middle tile is 6.
    #[test]
    fn day06_test() {
        assert_eq!(day06(INPUT_TEST), 6);
    }

    // Same grid placed with tiles 1, 2 and 3 on (11, 20), (10, 22) and (12, 20):
    // tile 7 must then land on (12, 22).
    #[test]
    fn day06p2_test() {
        assert_eq!(
            day06p2(
                INPUT_TEST,
                Coord { x: 11, y: 20 },
                Coord { x: 10, y: 22 },
                Coord { x: 12, y: 20 },
                7,
            ),
            Some(Coord { x: 12, y: 22 })
        );
    }
}
