use std::collections::HashMap;
use aoc2026::inputs;

const N: usize = 21;
const MAX_EX: usize = 8;

#[derive(Clone, Copy, Default)]
struct ExitDist {
    dir: u8,
    distance: u64,
}

#[derive(Clone, Copy, Default)]
struct Level {
    d: [[ExitDist; MAX_EX]; 4],
    n: [usize; 4],
}

#[derive(Clone)]
struct Room {
    name: char,
    width: usize,
    height: usize,
    rec: [[u8; N]; N],
    mun: [[u8; N]; N],
    levels: Vec<Level>,
}

const DIRS: [(i64, i64); 4] = [(0, -1), (0, 1), (-1, 0), (1, 0)];
fn opposite(d: u8) -> u8 {
    [1, 0, 3, 2][d as usize]
}

fn exits(r: &Room) -> [(i64, i64); 4] {
    [
        (r.width as i64 / 2, 0),
        (r.width as i64 / 2, r.height as i64 - 1),
        (0, r.height as i64 / 2),
        (r.width as i64 - 1, r.height as i64 / 2),
    ]
}

fn parse(input: &str) -> HashMap<char, Room> {
    let mut rooms = HashMap::new();
    let mut cur: Option<Room> = None;
    let mut mode = 0u8;
    let mut h = 0usize;
    for line in input.lines() {
        if mode == 0 && line.starts_with("Room \"") {
            let name = line.as_bytes()[6] as char;
            cur = Some(Room {
                name,
                width: 0,
                height: 0,
                rec: [[0; N]; N],
                mun: [[0; N]; N],
                levels: Vec::new(),
            });
            mode = 1;
            h = 0;
        } else if mode == 1 {
            if h > 0 && line.is_empty() {
                mode = 2;
                h = 0;
            } else if !line.is_empty() {
                let r = cur.as_mut().unwrap();
                for (w, c) in line.bytes().enumerate() {
                    r.rec[w][h] = c;
                }
                r.width = line.len();
                h += 1;
            }
        } else if mode == 2 {
            if h > 0 && line.is_empty() {
                let mut r = cur.take().unwrap();
                r.height = h;
                let name = r.name;
                rooms.insert(name, r);
                mode = 0;
            } else if !line.is_empty() {
                let r = cur.as_mut().unwrap();
                for (w, c) in line.bytes().enumerate() {
                    r.mun[w][h] = c;
                }
                h += 1;
            }
        }
    }
    if mode == 2 {
        if let Some(mut r) = cur.take() {
            r.height = h;
            let name = r.name;
            rooms.insert(name, r);
        }
    }
    rooms
}

fn solve_mundane(room: &mut Room) {
    let ex = exits(room);
    let mut lv = Level::default();
    for i in 0..4 {
        let mut grid = [[0u32; N]; N];
        let mut stack: Vec<(i64, i64)> = Vec::new();
        grid[ex[i].0 as usize][ex[i].1 as usize] = 1;
        stack.push(ex[i]);
        while let Some(cur) = stack.pop() {
            let offset = grid[cur.0 as usize][cur.1 as usize];
            for d in DIRS {
                let nx = cur.0 + d.0;
                let ny = cur.1 + d.1;
                if nx < 0 || ny < 0 || nx >= room.width as i64 || ny >= room.height as i64 {
                    if offset != 1 {
                        for k in 0..4 {
                            if cur.0 == ex[k].0 && cur.1 == ex[k].1 {
                                lv.d[i][lv.n[i]] = ExitDist { dir: k as u8, distance: offset as u64 };
                                lv.n[i] += 1;
                            }
                        }
                    }
                } else if room.mun[nx as usize][ny as usize] != b'#' as u8 && grid[nx as usize][ny as usize] == 0 {
                    grid[nx as usize][ny as usize] = offset + 1;
                    stack.push((nx, ny));
                }
            }
        }
    }
    room.levels.push(lv);
}

fn solve_recursive(rooms: &HashMap<char, Room>, room: &mut Room, depth: usize) {
    let ex = exits(room);
    let mut lv = Level::default();
    for i in 0..4 {
        let mut grid = [[0u64; N]; N];
        let mut stack: Vec<(u8, i64, i64)> = Vec::new();
        grid[ex[i].0 as usize][ex[i].1 as usize] = 1;
        stack.push((i as u8, ex[i].0, ex[i].1));
        while let Some(cur) = stack.pop() {
            let ch = room.rec[cur.1 as usize][cur.2 as usize];
            let sub = rooms.get(&(ch as char)).unwrap_or_else(|| panic!("missing room {}", ch as char));
            let (dists, nd) = {
                let l = &sub.levels[depth - 1];
                (&l.d[cur.0 as usize], l.n[cur.0 as usize])
            };
            let curdist = grid[cur.1 as usize][cur.2 as usize];
            for e in 0..nd {
                let ed = dists[e];
                let nx = cur.1 + DIRS[ed.dir as usize].0;
                let ny = cur.2 + DIRS[ed.dir as usize].1;
                if nx < 0 || ny < 0 || nx >= room.width as i64 || ny >= room.height as i64 {
                    if curdist != 1 {
                        for k in 0..4 {
                            if cur.1 == ex[k].0 && cur.2 == ex[k].1 {
                                lv.d[i][lv.n[i]] = ExitDist { dir: k as u8, distance: curdist + ed.distance - 1 };
                                lv.n[i] += 1;
                            }
                        }
                    }
                } else if grid[nx as usize][ny as usize] == 0 {
                    grid[nx as usize][ny as usize] = curdist + ed.distance;
                    stack.push((opposite(ed.dir), nx, ny));
                }
            }
        }
    }
    room.levels.push(lv);
}

pub fn day12(input: &str) -> u64 {
    let mut rooms = parse(input);
    for r in rooms.values_mut() {
        solve_mundane(r);
    }
    for level in 1..=9 {
        // collect keys first to satisfy borrow checker
        let names: Vec<char> = rooms.keys().copied().collect();
        for name in names {
            let mut r = rooms[&name].clone();
            solve_recursive(&rooms, &mut r, level);
            rooms.insert(name, r);
        }
    }
    let t = &rooms[&'T'];
    t.levels[t.levels.len() - 1].d[2][0].distance - 1
}

pub const INPUT: &str = inputs::DAY12;

fn main() {
    let r = day12(INPUT);
    println!("day12 p1: {r}");
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn example() {
        assert_eq!(day12(include_str!("../../../src/day12_test.txt")), 19472200);
    }
}
#[cfg(test)]
mod parse_test {
    #[test]
    fn t() {
        let rooms = super::parse(super::INPUT);
        eprintln!("count {} hasM {} hasK {}", rooms.len(), rooms.contains_key(&'M'), rooms.contains_key(&'k'));
    }
}
