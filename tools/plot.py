#!/usr/bin/env python3
"""Turn bench.jsonl into SVG charts and a markdown snippet for README.md.

No third-party dependencies: the SVGs are written by hand so the repo stays
dependency-free (same rule as the Rust crate) and GitHub can render them
inline.

Usage:
    python3 tools/plot.py            # write charts/*.svg + print markdown
    python3 tools/plot.py --readme   # also rewrite the Benchmark charts section
"""
import argparse
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
IN = ROOT / "bench.jsonl"
OUT = ROOT / "charts"

# GitHub's muted text colour: legible on both light and dark themes.
INK = "#6e7781"
ZIG = "#e5a00d"
RUST = "#ce422b"
FONT = "-apple-system,Segoe UI,Helvetica,Arial,sans-serif"

DAY_ORDER = [f"day{i:02d}" for i in range(1, 13)]


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def fmt_ns(v):
    """Human-readable nanoseconds."""
    if v >= 1_000_000_000:
        return f"{v / 1_000_000_000:g}s"
    if v >= 1_000_000:
        return f"{v / 1_000_000:g}ms"
    if v >= 1_000:
        return f"{v / 1_000:g}µs"
    return f"{v:g}ns"


def load():
    rows = [json.loads(line) for line in IN.read_text().splitlines() if line.strip()]
    # group by benchmark name -> {zig: row, rust: row}
    grouped = {}
    for r in rows:
        grouped.setdefault(r["bench"], {})[r["lang"]] = r
    # order benchmarks by day then part
    def key(name):
        day, _, part = name.partition(" ")
        return (DAY_ORDER.index(day) if day in DAY_ORDER else 99, part)
    return {name: grouped[name] for name in sorted(grouped, key=key)}


# ---------------------------------------------------------------- SVG helpers

def svg_open(w, h, title):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
        f'viewBox="0 0 {w} {h}" font-family="{FONT}">'
        f"<title>{esc(title)}</title>"
    )


def text(x, y, s, size=12, anchor="start", fill=INK, weight="normal"):
    return (
        f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" text-anchor="{anchor}" '
        f'fill="{fill}" font-weight="{weight}">{esc(s)}</text>'
    )


def line(x1, y1, x2, y2, color=INK, width=1, dash=None, opacity=1):
    d = f' stroke-dasharray="{dash}"' if dash else ""
    return (
        f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
        f'stroke="{color}" stroke-width="{width}"{d} opacity="{opacity}"/>'
    )


def rect(x, y, w, h, color, rx=2, opacity=1):
    return (
        f'<rect x="{x:.1f}" y="{y:.1f}" width="{max(w, 0):.1f}" height="{h:.1f}" '
        f'rx="{rx}" fill="{color}" opacity="{opacity}"/>'
    )


# ------------------------------------------------------------------- charts

def chart_avg(data, w=860):
    """Grouped horizontal bars: avg ns per benchmark, log x-axis."""
    names = list(data)
    row_h, bar_h, gap, group_gap = 16, 13, 3, 14
    left, right, top, bottom = 130, 70, 54, 46
    plot_h = len(names) * (row_h + gap + group_gap)
    h = top + plot_h + bottom
    plot_w = w - left - right

    vals = [data[n][lang]["avg_ns"] for n in names for lang in ("zig", "rust") if lang in data[n]]
    lo, hi = math.log10(min(vals)), math.log10(max(vals))
    span = hi - lo or 1

    def xpos(v):
        return left + (math.log10(v) - lo) / span * plot_w

    out = [svg_open(w, h, "Average runtime per benchmark (log scale)")]
    out.append(text(w / 2, 24, "Average runtime — Zig vs Rust", 15, "middle", INK, "600"))
    # legend
    lx = left
    out.append(rect(lx, 36, 12, 12, ZIG))
    out.append(text(lx + 17, 46, "Zig", 12))
    out.append(rect(lx + 60, 36, 12, 12, RUST))
    out.append(text(lx + 77, 46, "Rust", 12))

    # gridlines at powers of ten
    for e in range(math.ceil(lo), math.floor(hi) + 1):
        x = left + (e - lo) / span * plot_w
        out.append(line(x, top - 6, x, top + plot_h, INK, 1, None, 0.25))
        out.append(text(x, top + plot_h + 18, fmt_ns(10 ** e), 11, "middle"))

    for i, name in enumerate(names):
        y0 = top + i * (row_h + gap + group_gap)
        out.append(text(left - 8, y0 + row_h / 2 + 4, name, 12, "end"))
        for j, lang in enumerate(("zig", "rust")):
            if lang not in data[name]:
                continue
            r = data[name][lang]
            y = y0 + j * (bar_h + 2)
            x = xpos(r["avg_ns"])
            out.append(rect(left, y, x - left, bar_h, ZIG if lang == "zig" else RUST))
            out.append(text(x + 6, y + bar_h - 2, fmt_ns(r["avg_ns"]), 11))

    out.append(line(left, top + plot_h, left + plot_w, top + plot_h, INK, 1, None, 0.5))
    out.append("</svg>")
    return "\n".join(out)


def chart_ratio(data, w=860):
    """Speedup factor zig_avg/rust_avg per benchmark, log x-axis, 1.0 marker."""
    names = list(data)
    ratios = []
    for n in names:
        if "zig" in data[n] and "rust" in data[n]:
            ratios.append((n, data[n]["zig"]["avg_ns"] / data[n]["rust"]["avg_ns"]))
    row_h, bar_h, group_gap = 16, 14, 12
    left, right, top, bottom = 130, 70, 54, 46
    plot_h = len(ratios) * (row_h + group_gap)
    h = top + plot_h + bottom
    plot_w = w - left - right

    logs = [math.log10(r) for _, r in ratios]
    lo, hi = min(logs + [0]), max(logs + [0])
    span = hi - lo or 1

    def xpos(v):
        return left + (math.log10(v) - lo) / span * plot_w

    out = [svg_open(w, h, "Speedup factor Zig avg / Rust avg")]
    out.append(text(w / 2, 24, "Speedup factor (Zig avg ÷ Rust avg)", 15, "middle", INK, "600"))
    out.append(text(left, 46, "bar > 1.0 → Zig faster", 11))
    out.append(text(w - right, 46, "bar < 1.0 → Rust faster", 11, "end"))

    for e in range(math.ceil(lo), math.floor(hi) + 1):
        x = left + (e - lo) / span * plot_w
        out.append(line(x, top - 6, x, top + plot_h, INK, 1, None, 0.25))
        out.append(text(x, top + plot_h + 18, f"{10 ** e:g}×", 11, "middle"))
    # 1.0 reference
    x1 = xpos(1)
    out.append(line(x1, top - 6, x1, top + plot_h, INK, 1.5, "4 3", 0.7))

    for i, (name, ratio) in enumerate(ratios):
        y = top + i * (row_h + group_gap)
        out.append(text(left - 8, y + row_h / 2 + 4, name, 12, "end"))
        color = ZIG if ratio >= 1 else RUST
        x = xpos(ratio)
        out.append(rect(min(x, x1), y, abs(x - x1), bar_h, color))
        out.append(text(x + (6 if ratio >= 1 else -6), y + bar_h - 2, f"{ratio:.2f}×", 11,
                        "start" if ratio >= 1 else "end"))

    out.append(line(left, top + plot_h, left + plot_w, top + plot_h, INK, 1, None, 0.5))
    out.append("</svg>")
    return "\n".join(out)


def chart_spread(data, w=860):
    """Tail spike: max/avg ratio per benchmark, log x-axis, grouped."""
    names = list(data)
    row_h, bar_h, gap, group_gap = 15, 12, 3, 14
    left, right, top, bottom = 130, 70, 54, 46
    plot_h = len(names) * (row_h + gap + group_gap)
    h = top + plot_h + bottom
    plot_w = w - left - right

    vals = [data[n][lang]["max_ns"] / data[n][lang]["avg_ns"]
            for n in names for lang in ("zig", "rust") if lang in data[n]]
    lo, hi = math.log10(min(vals + [1])), math.log10(max(vals + [1]))
    span = hi - lo or 1

    def xpos(v):
        return left + (math.log10(v) - lo) / span * plot_w

    out = [svg_open(w, h, "Tail spike: max divided by average")]
    out.append(text(w / 2, 24, "Tail spike — max ÷ avg (how far the worst run drifts)", 15, "middle", INK, "600"))
    lx = left
    out.append(rect(lx, 36, 12, 12, ZIG))
    out.append(text(lx + 17, 46, "Zig", 12))
    out.append(rect(lx + 60, 36, 12, 12, RUST))
    out.append(text(lx + 77, 46, "Rust", 12))

    for e in range(math.ceil(lo), math.floor(hi) + 1):
        x = left + (e - lo) / span * plot_w
        out.append(line(x, top - 6, x, top + plot_h, INK, 1, None, 0.25))
        out.append(text(x, top + plot_h + 18, f"{10 ** e:g}×", 11, "middle"))

    for i, name in enumerate(names):
        y0 = top + i * (row_h + gap + group_gap)
        out.append(text(left - 8, y0 + row_h / 2 + 4, name, 12, "end"))
        for j, lang in enumerate(("zig", "rust")):
            if lang not in data[name]:
                continue
            r = data[name][lang]
            ratio = r["max_ns"] / r["avg_ns"]
            y = y0 + j * (bar_h + 2)
            x = xpos(ratio)
            out.append(rect(left, y, x - left, bar_h, ZIG if lang == "zig" else RUST))
            out.append(text(x + 6, y + bar_h - 2, f"{ratio:.1f}×", 11))

    out.append(line(left, top + plot_h, left + plot_w, top + plot_h, INK, 1, None, 0.5))
    out.append("</svg>")
    return "\n".join(out)


def markdown_snippet():
    return (
        "### Charts\n\n"
        "Generated by `tools/plot.py` from `bench.jsonl` "
        "(collected with `tools/collect.py`). Log-scale x-axes.\n\n"
        "![Average runtime](charts/avg.svg)\n\n"
        "![Speedup factor](charts/ratio.svg)\n\n"
        "![Tail spike](charts/spread.svg)\n"
    )


def update_readme(snippet):
    readme = ROOT / "README.md"
    text_ = readme.read_text()
    # Anchor on line-start headings: the prose above also mentions both names
    # inside inline code spans, and a bare find() would match those instead.
    start = text_.find("\n### Charts\n")
    end = text_.find("\n## Compatibility\n")
    if start == -1 or end == -1 or end < start:
        print("README.md: no '### Charts' section to update", file=sys.stderr)
        return False
    new = text_[: start + 1] + snippet + "\n" + text_[end + 1 :]
    readme.write_text(new)
    return True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--readme", action="store_true", help="rewrite the Charts section of README.md")
    args = ap.parse_args()

    if not IN.exists():
        print(f"{IN} missing — run tools/collect.py first", file=sys.stderr)
        sys.exit(1)

    data = load()
    OUT.mkdir(exist_ok=True)
    for fname, fn in (("avg.svg", chart_avg), ("ratio.svg", chart_ratio), ("spread.svg", chart_spread)):
        (OUT / fname).write_text(fn(data) + "\n")
        print(f"wrote charts/{fname}", file=sys.stderr)

    snippet = markdown_snippet()
    if args.readme:
        if update_readme(snippet):
            print("updated README.md Charts section", file=sys.stderr)
    else:
        print(snippet)


if __name__ == "__main__":
    main()