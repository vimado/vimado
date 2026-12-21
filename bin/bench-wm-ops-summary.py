#!/usr/bin/env python3
"""bin/bench-wm-ops-summary.py OUTDIR — markdown tables from bin/bench-wm-ops.sh.

Reads OUTDIR/{vimado,vanilla}.tsv (layer phase op iter wall_us cpu_us tail_us
[first_us]) and prints per-operation median / p95 (ms) for vimado vs vanilla and
the vimado / vanilla ratio of medians, vimado's felt scenarios (key to last and
first repaint), plus the top sampler roots per op from *-prof-*.txt.
"""

import csv
import statistics
import sys
from collections import defaultdict
from pathlib import Path

TAIL_S = 0.35  # bench.run(..., tail) in bin/bench-wm-ops.sh


def pct(xs, p):
    xs = sorted(xs)
    if not xs:
        return float("nan")
    k = (len(xs) - 1) * p / 100
    lo, hi = int(k), min(int(k) + 1, len(xs) - 1)
    return xs[lo] + (xs[hi] - xs[lo]) * (k - lo)


def load(out, wm):
    data = defaultdict(lambda: defaultdict(list))  # (layer, phase, op) -> col -> [ms]
    misses = defaultdict(int)
    path = out / f"{wm}.tsv"
    if not path.exists():
        return data, misses
    with path.open() as f:
        for row in csv.reader(f, delimiter="\t"):
            layer, phase, op, _it, wall, cpu, tail, first = (row + [""] * 8)[:8]
            if layer == "key":
                # op is name#seqidx:keys; the keys differ per WM, the index doesn't
                op = op.split(":", 1)[0]
            key = (layer, phase, op)
            if wall == "timeout":
                misses[key] += 1
                continue
            data[key]["wall"].append(int(wall) / 1e3)
            if cpu:
                data[key]["cpu"].append(int(cpu) / 1e3)
            if tail:
                data[key]["tail"].append(int(tail) / 1e3)
            if first:
                data[key]["first"].append(int(first) / 1e3)
    return data, misses


def cell(xs, fn):
    return f"{fn(xs):.2f}" if xs else "–"


def ratio(a, b):
    return (
        f"{statistics.median(a) / statistics.median(b):.1f}x"
        if a and b and statistics.median(b)
        else "–"
    )


def main():
    out = Path(sys.argv[1])
    d, miss = {}, {}
    for wm in ("vimado", "vanilla"):
        d[wm], miss[wm] = load(out, wm)
    k, v = d["vimado"], d["vanilla"]
    ops = sorted(
        {key[2] for wm in d for key in d[wm] if key[0] != "idle"},
        key=lambda o: [key[2] for wm in d for key in d[wm]].index(o),
    )

    def idle_rate(dd):  # CPU ms per s while idle, over every baseline (tail, idle)
        row = dd.get(("idle", "baseline", "idle"))
        return sum(row["cpu"]) / (sum(row["wall"]) / 1e3) if row else 0.0

    print("## warm: median / p95 (ms)\n")
    print(
        "| layer | op | vimado wall | vanilla wall | ratio | vimado cpu | vanilla cpu | cpu ratio |"
    )
    print("|---|---|---|---|---|---|---|---|")
    for layer in ("api", "key"):
        for op in ops:
            kk, vv = k.get((layer, "warm", op)), v.get((layer, "warm", op))
            if not kk and not vv:
                continue
            kk, vv = kk or {}, vv or {}
            kw, vw, kc, vc = (
                kk.get("wall", []),
                vv.get("wall", []),
                kk.get("cpu", []),
                vv.get("cpu", []),
            )
            fmt = lambda xs: (
                f"{cell(xs, statistics.median)} / {cell(xs, lambda x: pct(x, 95))}"
                if xs
                else "–"
            )
            extra = ""
            for wm in ("vimado", "vanilla"):
                m = miss[wm].get((layer, "warm", op))
                if m:
                    extra += f" ({wm}: {m} timeouts)"
            print(
                f"| {layer} | {op}{extra} | {fmt(kw)} | {fmt(vw)} | {ratio(kw, vw)} "
                f"| {fmt(kc)} | {fmt(vc)} | {ratio(kc, vc)} |"
            )

    print("\n## cold (first run in a fresh WM): median / max wall (ms), n = starts\n")
    print("| layer | op | vimado | vanilla | ratio | n |")
    print("|---|---|---|---|---|---|")
    for layer in ("api", "key"):
        for op in ops:
            kw = k.get((layer, "cold", op), {}).get("wall", [])
            vw = v.get((layer, "cold", op), {}).get("wall", [])
            if not kw and not vw:
                continue
            fmt = lambda xs: (
                f"{cell(xs, statistics.median)} / {cell(xs, max)}" if xs else "–"
            )
            print(
                f"| {layer} | {op} | {fmt(kw)} | {fmt(vw)} | {ratio(kw, vw)} | {len(kw)}/{len(vw)} |"
            )

    scroll(k, miss["vimado"])

    print(
        f"\n## tail: awesome CPU from op start to +{int(TAIL_S * 1e3)} ms, idle baseline removed (median ms)\n"
    )
    print(f"idle CPU: vimado {idle_rate(k):.2f} ms/s, vanilla {idle_rate(v):.2f} ms/s\n")
    print(
        "| op | vimado pass cpu | vimado tail cpu | vanilla pass cpu | vanilla tail cpu |"
    )
    print("|---|---|---|---|---|")
    for op in ops:
        kk, vv = k.get(("api", "tail", op)), v.get(("api", "tail", op))
        if not kk and not vv:
            continue
        row = [op]
        for dd, r in ((kk or {}, idle_rate(k)), (vv or {}, idle_rate(v))):
            tail = [t - r * TAIL_S for t in dd.get("tail", [])]
            row += [
                cell(dd.get("cpu", []), statistics.median),
                cell(tail, statistics.median),
            ]
        print("| " + " | ".join(row) + " |")

    felt(k, miss["vimado"])

    # parked-client idle cost (#612)
    tile_idle = k.get(("idle", "tile_visible", "idle"))
    scroll_idle = k.get(("idle", "scroll_parked", "idle"))
    if tile_idle or scroll_idle:
        print("\n## idle CPU: tiled visible vs scroll parked (#612)\n")
        print("| state | wall (s) | cpu (ms) | ms/s |")
        print("|---|---|---|---|")
        for label, dd in (("tile_visible", tile_idle), ("scroll_parked", scroll_idle)):
            if not dd:
                continue
            wall = sum(dd.get("wall", [])) / 1e3
            cpu = sum(dd.get("cpu", []))
            print(f"| {label} | {wall:.1f} | {cpu:.2f} | {cpu / wall:.2f} |")

    for wm in ("vimado", "vanilla"):
        profs = sorted(out.glob(f"{wm}-prof-*.txt"))
        if not profs:
            continue
        print(
            f"\n## {wm} sampler: top roots (handler / delayed call owning the CPU)"
            " and redrawn drawables (WxH+X+Y) per op\n"
        )
        for p in profs:
            sections = prof_sections(p)
            op = p.stem.removeprefix(f"{wm}-prof-")
            what = (
                "idle"
                if op == "idle"
                else "15 rounds"
                if op.startswith("felt_")
                else "40 runs + tails"
            )
            print(f"- **{op}** (sampled CPU {sections['total']} ms, {what})")
            for sec, n in (("root", 4), ("draw", 3)):
                for share, ms, where in sections.get(sec, [])[:n]:
                    print(f"  - {sec} {share} {ms} `{where}`")


def scroll(k, miss):
    """scroll-vs-tile interleaved rounds (#612): median / p95 ms and arrange count"""
    pairs = (
        ("tile_focus", "scroll_focus"),
        ("tile_swap", "scroll_swap"),
        ("scroll_set", "scroll_right"),
        ("scroll_set", "scroll_align"),
    )
    rows = []
    for t, sc in pairs:
        dt = k.get(("api", "scroll", t), {})
        dsc = k.get(("api", "scroll", sc), {})
        if not dt.get("wall") and not dsc.get("wall"):
            continue
        rows.append((t, sc, dt, dsc))
    if not rows:
        return

    # arrange counts live in OUTDIR/arranges.tsv
    arr = defaultdict(lambda: defaultdict(list))
    arr_path = Path(sys.argv[1]) / "arranges.tsv"
    if arr_path.exists():
        with arr_path.open() as f:
            for row in csv.reader(f, delimiter="\t"):
                if len(row) < 4:
                    continue
                phase, op, _it, n = row
                if phase == "scroll":
                    arr[op]["n"].append(int(n))

    print("\n## scroll vs tile: interleaved rounds, median / p95 ms (#612)\n")
    print("| scroll op | baseline op | scroll | baseline | Δ scroll – baseline | arranges (scroll) | misses |")
    print("|---|---|---|---|---|---|---|")
    for t, sc, dt, dsc in rows:
        wt, wsc = dt.get("wall", []), dsc.get("wall", [])
        mt = statistics.median(wt) if wt else float("nan")
        msc = statistics.median(wsc) if wsc else float("nan")
        delta = f"{msc - mt:+.2f}" if wt and wsc else "–"
        fmt = lambda xs: (
            f"{cell(xs, statistics.median)} / {cell(xs, lambda x: pct(x, 95))}"
            if xs
            else "–"
        )
        an = arr[sc].get("n", [])
        acnt = f"{statistics.median(an):.0f}" if an else "–"
        m = miss.get(("api", "scroll", t), 0) + miss.get(("api", "scroll", sc), 0)
        print(
            f"| {sc} | {t} | {fmt(wsc)} | {fmt(wt)} | {delta} | {acnt} | {m} |"
        )


def felt(k, miss):
    """vimado's felt scenarios: key -> last / first repaint, cold and warm"""
    ops = list(dict.fromkeys(key[2] for key in k if key[0] == "felt"))
    if not ops:
        return
    print(
        "\n## felt: key to last repaint (first repaint), median / p95 ms;"
        " cold: median / max, n = starts\n"
    )
    print("| scenario#key | warm last | warm first | cold last | n cold | misses |")
    print("|---|---|---|---|---|---|")
    for op in ops:
        w, c = k.get(("felt", "warm", op), {}), k.get(("felt", "cold", op), {})
        if not w and not c:
            continue
        mp = lambda xs: (
            f"{cell(xs, statistics.median)} / {cell(xs, lambda x: pct(x, 95))}"
            if xs
            else "–"
        )
        mm = lambda xs: (
            f"{cell(xs, statistics.median)} / {cell(xs, max)}" if xs else "–"
        )
        m = miss.get(("felt", "warm", op), 0) + miss.get(("felt", "cold", op), 0)
        print(
            f"| {op} | {mp(w.get('wall', []))} | {mp(w.get('first', []))} "
            f"| {mm(c.get('wall', []))} | {len(c.get('wall', []))} | {m} |"
        )


def prof_sections(path):
    """*-prof-*.txt -> {"total": ms, section: [(share, ms, where)]}"""
    out, cur = {}, None
    for ln in path.read_text().splitlines():
        if ln.startswith("total_cpu_ms"):
            out["total"] = ln.split("\t")[1]
        elif ln.startswith("## "):
            cur = out.setdefault(ln[3:], [])
        elif cur is not None:
            cur.append(tuple(f.strip() for f in ln.split("\t")))
    return out


if __name__ == "__main__":
    main()
