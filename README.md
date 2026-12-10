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
# Zig: benchmark all 20 benchmarks
zig build bench_all
./zig-out/bin/bench_all

# Zig: benchmark only day06
./zig-out/bin/bench_all --day 6

# Zig: benchmark only day06 part 1
./zig-out/bin/bench_all --day 6 --part 1

# Rust: benchmark all 20 benchmarks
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
| day01 | p1   | 48241  | 21.6 ± 0.6 µs   | 21.1 µs  | 45.1 µs  | 21.6 µs  | 24.7 µs  | 25.5 µs  |
| day01 | p2   | 97375  | 19.0 ± 0.6 µs   | 18.5 µs  | 55.8 µs  | 19.0 µs  | 22.0 µs  | 22.8 µs  |
| day02 | p1   | 770712 | 0.91 ± 0.18 µs  | 0.83 µs  | 16.0 µs  | 0.85 µs  | 1.41 µs  | 1.44 µs  |
| day02 | p2   | 950570 | 1.41 ± 0.23 µs  | 1.19 µs  | 20.0 µs  | 1.48 µs  | 1.90 µs  | 1.99 µs  |
| day03 | p1   | 3082   | 590.2 ± 10.8 µs | 575.9 µs | 810.6 µs | 592.3 µs | 642.0 µs | 652.4 µs |
| day03 | p2   | 106    | 18.87 ± 0.24 ms | 18.59 ms | 19.74 ms | 18.99 ms | 19.58 ms | 19.74 ms |
| day04 | p1   | 21279  | 33.8 ± 1.1 µs   | 33.1 µs  | 113.7 µs | 33.7 µs  | 37.6 µs  | 37.7 µs  |
| day04 | p2   | 13779  | 37.2 ± 6.5 µs   | 35.4 µs  | 185.1 µs | 36.6 µs  | 71.0 µs  | 88.4 µs  |
| day05 | p1   | 98092  | 3.73 ± 0.18 µs  | 3.61 µs  | 8.86 µs  | 3.74 µs  | 3.83 µs  | 5.01 µs  |
| day05 | p2   | 5220   | 353.3 ± 5.0 µs  | 344.8 µs | 503.9 µs | 354.9 µs | 362.9 µs | 369.2 µs |
| day06 | p1   | 23101  | 26.4 ± 0.7 µs   | 25.9 µs  | 72.8 µs  | 26.4 µs  | 29.7 µs  | 30.2 µs  |
| day06 | p2   | 35935  | 20.3 ± 0.6 µs   | 19.9 µs  | 44.5 µs  | 20.2 µs  | 23.4 µs  | 24.2 µs  |
| day07 | p1   | 20902  | 15.4 ± 1.3 µs   | 14.9 µs  | 110.5 µs | 15.4 µs  | 19.1 µs  | 20.4 µs  |
| day07 | p2   | 110    | 12.65 ± 0.73 ms | 11.58 ms | 15.40 ms | 12.92 ms | 14.99 ms | 15.40 ms |
| day08 | p1   | 1000000 | 0.26 ± 0.30 µs | 0.22 µs  | 79.7 µs  | 0.25 µs  | 0.41 µs  | 0.42 µs  |
| day08 | p2   | 1000000 | 0.52 ± 0.36 µs | 0.48 µs  | 81.0 µs  | 0.51 µs  | 0.64 µs  | 0.70 µs  |
| day09 | p1   | 2833    | 662.0 ± 27.5 µs | 633.1 µs | 953.6 µs | 673.0 µs | 758.1 µs | 836.5 µs |
| day09 | p2   | 755     | 2.54 ± 0.03 ms  | 2.50 ms  | 2.74 ms  | 2.56 ms  | 2.62 ms  | 2.66 ms  |
| day10 | p1   | 33634   | 12.1 ± 0.8 µs   | 11.8 µs  | 58.2 µs  | 12.0 µs  | 15.3 µs  | 16.8 µs  |
| day10 | p2   | 54      | 27.44 ± 0.82 ms | 25.76 ms | 29.65 ms | 27.92 ms | 29.65 ms | 29.65 ms |

### Rust

Single run per day on the same machine, release profile
(`opt-level = 3`, `lto = "fat"`, `codegen-units = 1`).

| Day   | Part | Runs    | Avg ± SD        | Min      | Max      | p75      | p99      | p995     |
| ----- | ---- | ------- | --------------- | -------- | -------- | -------- | -------- | -------- |
| day01 | p1   | 38307   | 38.0 ± 3.0 µs   | 36.6 µs  | 131.1 µs | 37.6 µs  | 51.8 µs  | 61.9 µs  |
| day01 | p2   | 46947   | 38.1 ± 2.3 µs   | 37.0 µs  | 120.4 µs | 37.8 µs  | 47.4 µs  | 51.3 µs  |
| day02 | p1   | 1000000 | 0.62 ± 0.18 µs  | 0.56 µs  | 77.8 µs  | 0.62 µs  | 1.01 µs  | 1.12 µs  |
| day02 | p2   | 1000000 | 1.22 ± 0.33 µs  | 1.09 µs  | 77.7 µs  | 1.21 µs  | 1.60 µs  | 1.72 µs  |
| day03 | p1   | 2718    | 690.7 ± 23.0 µs | 667.8 µs | 976.4 µs | 691.5 µs | 814.0 µs | 847.4 µs |
| day03 | p2   | 90      | 22.27 ± 0.75 ms | 18.88 ms | 22.98 ms | 22.51 ms | 22.98 ms | 22.98 ms |
| day04 | p1   | 15926   | 49.6 ± 4.1 µs   | 46.5 µs  | 159.6 µs | 49.2 µs  | 63.7 µs  | 70.3 µs  |
| day04 | p2   | 16697   | 53.5 ± 2.3 µs   | 52.3 µs  | 112.4 µs | 53.2 µs  | 61.4 µs  | 71.2 µs  |
| day05 | p1   | 345363  | 3.55 ± 0.35 µs  | 3.28 µs  | 34.3 µs  | 3.55 µs  | 5.43 µs  | 5.81 µs  |
| day05 | p2   | 2472    | 777.5 ± 25.3 µs | 751.2 µs | 1.27 ms  | 777.5 µs | 882.5 µs | 929.8 µs |
| day06 | p1   | 11720   | 109.4 ± 12.1 µs | 97.6 µs  | 272.0 µs | 109.0 µs | 163.6 µs | 185.8 µs |
| day06 | p2   | 18486   | 87.2 ± 9.9 µs   | 80.2 µs  | 235.2 µs | 86.4 µs  | 141.1 µs | 153.1 µs |
| day07 | p1   | 14416   | 116.3 ± 4.5 µs  | 109.5 µs | 256.9 µs | 116.8 µs | 132.0 µs | 139.3 µs |
| day07 | p2   | 69      | 15.22 ± 0.99 ms | 14.41 ms | 23.06 ms | 15.24 ms | 23.06 ms | 23.06 ms |
| day08 | p1   | 835073  | 0.86 ± 1.01 µs  | 0.74 µs  | 105.9 µs | 0.86 µs  | 1.20 µs  | 1.38 µs  |
| day08 | p2   | 1000000 | 0.74 ± 0.91 µs  | 0.70 µs  | 140.4 µs | 0.72 µs  | 0.73 µs  | 0.77 µs  |
| day09 | p1   | 1581    | 1.26 ± 0.08 ms  | 1.19 ms  | 1.99 ms  | 1.27 ms  | 1.53 ms  | 1.64 ms  |
| day09 | p2   | 722     | 2.80 ± 0.10 ms  | 2.71 ms  | 3.75 ms  | 2.82 ms  | 3.27 ms  | 3.36 ms  |
| day10 | p1   | 39034   | 17.0 ± 1.6 µs   | 16.2 µs  | 101.4 µs | 16.9 µs  | 21.1 µs  | 24.2 µs  |
| day10 | p2   | 49      | 42.64 ± 1.57 ms | 39.66 ms | 49.01 ms | 43.43 ms | 49.01 ms | 49.01 ms |

### Charts

Generated by `tools/plot.py` from `bench.jsonl` (collected with `tools/collect.py`). Log-scale x-axes.

![Average runtime](charts/avg.svg)

![Speedup factor](charts/ratio.svg)

![Tail spike](charts/spread.svg)

## Compatibility

Zig: tested on `0.17.1`.

Rust: tested on `1.99.1`.
