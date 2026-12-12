# Advent of code 2026

Two implementations of the same puzzles: the original Zig one in `src/`, and a
Rust one in `rust/` that reads the very same input files.

## Implementation details

We're studying both languages at their best:

- Zig memory allocation is pre-allocated or use stack memory.
- Zig parsing is optimized like hell.
- Rust usage is idiomatic.

**Why are we doing this? Why aren't we comparing apple to apple?**

Because Zig and Rust **aren't simply the same**, and we know about that already. Zig will be beaten if it uses naive memory safety. And Rust will be beaten explicitness-wise.

I want to judge Zig and Rust at their best:

- How good is Rust syntax compared to Zig?
- How good is Zig performance compared to Rust?

The benchmarks below shows the good color of Zig. But looking at the Rust implementations, and you would be appalled by Rust syntax for similar performance range.

I'm going to say very clearly: Zig has no future if it isn't as good as C "hacking" implementations. And Rust has no future if Rust syntax looks worse than Zig.

Many people still prefer Java, Kotlin and Go for their syntax, so am I.

## Run

```shell
zig build <dayX>
# zig build day01
```

## Run the Rust port

```shell
cd rust
cargo run --release --bin day01
cargo test --release
```

## Benchmark all days

Both implementations have a dedicated benchmark binary that runs all benchmarks
in one place, with flags to select a specific day or part:

```shell
# Zig: benchmark all 22 benchmarks
zig build bench_all
./zig-out/bin/bench_all

# Zig: benchmark only day06
./zig-out/bin/bench_all --day 6

# Zig: benchmark only day06 part 1
./zig-out/bin/bench_all --day 6 --part 1

# Rust: benchmark all 22 benchmarks
cd rust
cargo build --release
target/release/bench_all

# Rust: benchmark only day06
target/release/bench_all --day 6

# Rust: benchmark only day06 part 1
target/release/bench_all --day 6 --part 1
```

The benchmark binaries emit one JSON object per benchmark on stdout (machine-readable)
and the human-readable summary on stderr. This lets `tools/collect.py` gather
results without parsing the prose line.

## Plot the benchmarks

Two scripts, no third-party dependencies:

```shell
# 1. Run every benchmark (Zig + Rust) and write bench.jsonl
python3 tools/collect.py            # add --skip-build to reuse existing binaries

# 2. Render charts/*.svg and rewrite the README's Charts section
python3 tools/plot.py --readme      # without --readme it just prints the markdown
```

`tools/plot.py` reads `bench.jsonl`, regenerates `charts/avg.svg`,
`charts/ratio.svg` and `charts/spread.svg`, and (with `--readme`) replaces the
text between `### Charts` and `## Compatibility` in `README.md` with the fresh
chart embeds.

## Run with docker

```shell
zig() {
  docker run --ulimit=host --rm -it -v $(pwd):/work -w /work ghcr.io/darkness4/aoc-2026:base "$@"
}
zig build <dayX>
```

## Benchmark results

### Zig

| Day   | Part | Runs   | Avg ± SD        | Min      | Max      | p75      | p99      | p995     |
| ----- | ---- | ------ | --------------- | -------- | -------- | -------- | -------- | -------- |
| day01 | p1   | 13676   | 22.7 ± 1.1 µs   | 22.0 µs  | 66.7 µs  | 22.7 µs  | 27.9 µs  | 29.5 µs  |
| day01 | p2   | 93764   | 19.3 ± 0.8 µs   | 18.7 µs  | 58.9 µs  | 19.3 µs  | 22.3 µs  | 23.6 µs  |
| day02 | p1   | 756143  | 0.8 ± 0.1 µs    | 0.8 µs   | 35.2 µs  | 0.8 µs   | 1.1 µs   | 1.3 µs   |
| day02 | p2   | 583771  | 1.3 ± 0.1 µs    | 1.2 µs   | 11.3 µs  | 1.3 µs   | 1.3 µs   | 1.8 µs   |
| day03 | p1   | 3023    | 567.2 ± 15.5 µs | 551.9 µs | 675.0 µs | 567.1 µs | 630.4 µs | 636.3 µs |
| day03 | p2   | 116     | 17.55 ± 0.64 ms | 17.09 ms | 19.89 ms | 17.42 ms | 19.51 ms | 19.89 ms |
| day04 | p1   | 21747   | 34.9 ± 0.9 µs   | 34.4 µs  | 83.4 µs  | 34.8 µs  | 38.8 µs  | 39.1 µs  |
| day04 | p2   | 13409   | 36.1 ± 6.2 µs   | 34.8 µs  | 166.9 µs | 35.4 µs  | 54.2 µs  | 87.2 µs  |
| day05 | p1   | 85711   | 3.7 ± 0.2 µs    | 3.6 µs   | 36.1 µs  | 3.7 µs   | 4.3 µs   | 5.5 µs   |
| day05 | p2   | 6175    | 298.5 ± 3.5 µs  | 292.0 µs | 361.6 µs | 300.0 µs | 308.3 µs | 312.2 µs |
| day06 | p1   | 23171   | 29.9 ± 0.9 µs   | 29.5 µs  | 66.9 µs  | 29.8 µs  | 33.6 µs  | 34.7 µs  |
| day06 | p2   | 36367   | 20.0 ± 0.8 µs   | 19.5 µs  | 44.4 µs  | 19.9 µs  | 23.8 µs  | 24.3 µs  |
| day07 | p1   | 21374   | 15.2 ± 0.6 µs   | 14.8 µs  | 36.6 µs  | 15.2 µs  | 18.5 µs  | 19.3 µs  |
| day07 | p2   | 106     | 12.13 ± 0.77 ms | 11.47 ms | 15.53 ms | 12.47 ms | 14.87 ms | 15.53 ms |
| day08 | p1   | 1000000 | 0.2 ± 0.0 µs    | 0.2 µs   | 8.8 µs   | 0.2 µs   | 0.2 µs   | 0.2 µs   |
| day08 | p2   | 1000000 | 0.5 ± 0.1 µs    | 0.5 µs   | 5.3 µs   | 0.5 µs   | 0.5 µs   | 0.5 µs   |
| day09 | p1   | 2879    | 665.3 ± 4.0 µs  | 654.8 µs | 710.5 µs | 667.6 µs | 675.4 µs | 677.4 µs |
| day09 | p2   | 787     | 2.47 ± 0.04 ms  | 2.42 ms  | 2.95 ms  | 2.47 ms  | 2.60 ms  | 2.78 ms  |
| day10 | p1   | 29692   | 11.6 ± 0.4 µs   | 11.4 µs  | 40.2 µs  | 11.6 µs  | 13.9 µs  | 14.4 µs  |
| day10 | p2   | 56      | 32.59 ± 0.41 ms | 31.85 ms | 33.78 ms | 32.80 ms | 33.78 ms | 33.78 ms |
| day11 | p1   | 346560  | 2.4 ± 0.2 µs    | 2.3 µs   | 21.3 µs  | 2.4 µs   | 2.4 µs   | 3.0 µs   |
| day11 | p2   | 6896    | 188.0 ± 4.6 µs  | 184.9 µs | 256.3 µs | 189.1 µs | 196.3 µs | 234.9 µs |
| day12 | p1   | 613     | 3.25 ± 0.02 ms  | 3.21 ms  | 3.42 ms  | 3.26 ms  | 3.33 ms  | 3.37 ms  |

### Rust

Single run per day on the same machine, release profile
(`opt-level = 3`, `lto = "fat"`, `codegen-units = 1`).

| Day   | Part | Runs    | Avg ± SD        | Min      | Max      | p75      | p99      | p995     |
| ----- | ---- | ------- | --------------- | -------- | -------- | -------- | -------- | -------- |
| day01 | p1   | 20915   | 37.2 ± 6.0 µs   | 34.7 µs  | 130.5 µs | 36.0 µs  | 64.5 µs  | 80.4 µs  |
| day01 | p2   | 48640   | 37.2 ± 4.5 µs   | 35.2 µs  | 138.1 µs | 36.3 µs  | 57.6 µs  | 61.6 µs  |
| day02 | p1   | 788954  | 0.7 ± 0.2 µs    | 0.7 µs   | 96.5 µs  | 0.7 µs   | 1.1 µs   | 1.2 µs   |
| day02 | p2   | 919963  | 1.2 ± 0.3 µs    | 1.1 µs   | 289.6 µs | 1.2 µs   | 1.6 µs   | 1.7 µs   |
| day03 | p1   | 2782    | 668.8 ± 25.6 µs | 646.9 µs | 995.5 µs | 666.5 µs | 789.3 µs | 822.3 µs |
| day03 | p2   | 95      | 20.95 ± 0.60 ms | 17.71 ms | 22.19 ms | 21.08 ms | 22.19 ms | 22.19 ms |
| day04 | p1   | 13311   | 46.8 ± 3.1 µs   | 44.0 µs  | 157.5 µs | 46.7 µs  | 52.3 µs  | 60.5 µs  |
| day04 | p2   | 17612   | 53.3 ± 9.8 µs   | 50.6 µs  | 1131.3 µs | 53.2 µs  | 78.7 µs  | 88.7 µs  |
| day05 | p1   | 43979   | 3.8 ± 0.4 µs    | 3.5 µs   | 21.8 µs  | 3.8 µs   | 5.6 µs   | 6.2 µs   |
| day05 | p2   | 2421    | 805.9 ± 40.1 µs | 767.7 µs | 1218.7 µs | 809.4 µs | 992.7 µs | 1118.5 µs |
| day06 | p1   | 10881   | 109.2 ± 7.1 µs  | 99.2 µs  | 229.3 µs | 109.7 µs | 141.8 µs | 155.6 µs |
| day06 | p2   | 19073   | 87.0 ± 5.5 µs   | 81.7 µs  | 203.1 µs | 87.2 µs  | 106.7 µs | 122.7 µs |
| day07 | p1   | 14030   | 111.8 ± 2.6 µs  | 107.3 µs | 249.0 µs | 112.3 µs | 119.3 µs | 121.4 µs |
| day07 | p2   | 90      | 14.52 ± 0.61 ms | 13.99 ms | 19.33 ms | 14.68 ms | 19.33 ms | 19.33 ms |
| day08 | p1   | 739371  | 0.9 ± 0.1 µs    | 0.8 µs   | 24.2 µs  | 1.0 µs   | 1.1 µs   | 1.6 µs   |
| day08 | p2   | 1000000 | 0.7 ± 0.1 µs    | 0.7 µs   | 19.8 µs  | 0.7 µs   | 0.9 µs   | 0.9 µs   |
| day09 | p1   | 1595    | 1.22 ± 0.03 ms  | 1.19 ms  | 1.72 ms  | 1.22 ms  | 1.34 ms  | 1.47 ms  |
| day09 | p2   | 725     | 2.74 ± 0.04 ms  | 2.69 ms  | 3.07 ms  | 2.75 ms  | 2.93 ms  | 3.02 ms  |
| day10 | p1   | 38095   | 17.1 ± 1.2 µs   | 16.5 µs  | 89.7 µs  | 16.9 µs  | 23.6 µs  | 26.6 µs  |
| day10 | p2   | 46      | 41.87 ± 1.43 ms | 40.17 ms | 46.07 ms | 42.68 ms | 46.07 ms | 46.07 ms |
| day11 | p1   | 169606  | 5.3 ± 0.4 µs    | 4.9 µs   | 48.3 µs  | 5.3 µs   | 7.6 µs   | 8.3 µs   |
| day11 | p2   | 10427   | 150.3 ± 6.4 µs  | 144.5 µs | 244.6 µs | 150.7 µs | 187.3 µs | 205.3 µs |
| day12 | p1   | 460     | 4.25 ± 0.07 ms  | 4.12 ms  | 4.74 ms  | 4.25 ms  | 4.55 ms  | 4.60 ms  |

### Charts

Generated by `tools/plot.py` from `bench.jsonl` (collected with `tools/collect.py`). Log-scale x-axes.

![Average runtime](charts/avg.svg)

![Speedup factor](charts/ratio.svg)

![Tail spike](charts/spread.svg)

## Compatibility

Zig: tested on `0.17.1`.

Rust: tested on `1.99.1`.
