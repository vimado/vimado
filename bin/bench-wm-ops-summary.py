#!/usr/bin/env python3
"""bin/bench-wm-ops-summary.py OUTDIR — markdown tables from bin/bench-wm-ops.sh.

Reads OUTDIR/<wm>.tsv for every wm present (vimado, vanilla, vivid; layer phase
op iter wall_us cpu_us tail_us [first_us [pass_us]]) and prints per-operation median /
p95 (ms) for each WM, the ratio of every WM's median to vanilla's, vimado's felt
scenarios (key to last and first repaint), plus the top sampler roots per op
from *-prof-*.txt. Under somewm (-b somewm, #772) wall is the key to the
next presented frame, pass_us the key to the end of the last Lua pass (what
wall is under X), and a "noframe" wall a pass that presented nothing new.
"""

import csv
import statistics
import sys
from collections import defaultdict
from pathlib import Path

TAIL_S = 0.35  # bench.run(..., tail) in bin/bench-wm-ops.sh
WMS = ("vimado", "vanilla", "vivid")  # order of the columns; vanilla is the baseline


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
            layer, phase, op, _it, wall, cpu, tail, first, pss = (row + [""] * 9)[:9]
            if layer == "key":
                # op is name#seqidx:keys; the keys differ per WM, the index doesn't
                op = op.split(":", 1)[0]
            key = (layer, phase, op)
            if wall in ("timeout", "noframe"):
                misses[key] += 1
                if wall == "timeout":
                    continue
            if wall != "noframe":
                data[key]["wall"].append(int(wall) / 1e3)
            if cpu:
                data[key]["cpu"].append(int(cpu) / 1e3)
            if tail:
                data[key]["tail"].append(int(tail) / 1e3)
            if first:
                data[key]["first"].append(int(first) / 1e3)
            if pss:
                data[key]["pass"].append(int(pss) / 1e3)
    return data, misses


def cell(xs, fn):
    return f"{fn(xs):.2f}" if xs else "–"


def mp(xs):
    """median / p95"""
    return f"{cell(xs, statistics.median)} / {cell(xs, lambda x: pct(x, 95))}" if xs else "–"


def ratio(a, b):
    return (
        f"{statistics.median(a) / statistics.median(b):.1f}x"
        if a and b and statistics.median(b)
        else "–"
    )


def main():
    out = Path(sys.argv[1])
    wms = [w for w in WMS if (out / f"{w}.tsv").exists()]
    if not wms:
        return
    d, miss = {}, {}
    for wm in wms:
        d[wm], miss[wm] = load(out, wm)
    base = "vanilla" if "vanilla" in wms else wms[0]
    ops = sorted(
        {key[2] for wm in wms for key in d[wm] if key[0] != "idle"},
        key=lambda o: [key[2] for wm in wms for key in d[wm]].index(o),
    )

    def idle_rate(dd):  # CPU ms per s while idle, over every baseline (tail, idle)
        row = dd.get(("idle", "baseline", "idle"))
        return sum(row["cpu"]) / (sum(row["wall"]) / 1e3) if row else 0.0

    ratios = [wm for wm in wms if wm != base]
    print("## warm: median / p95 (ms)\n")
    head = [f"{wm} wall" for wm in wms] + [f"{wm}/{base}" for wm in ratios] \
        + [f"{wm} cpu" for wm in wms]
    print("| layer | op | " + " | ".join(head) + " |")
    print("|---" * (2 + len(head)) + "|")
    for layer in ("api", "key"):
        for op in ops:
            rows = {wm: d[wm].get((layer, "warm", op), {}) for wm in wms}
            if not any(rows.values()):
                continue
            extra = ""
            for wm in wms:
                m = miss[wm].get((layer, "warm", op))
                if m:
                    extra += f" ({wm}: {m} timeouts)"
            cols = [mp(rows[wm].get("wall", [])) for wm in wms]
            cols += [ratio(rows[wm].get("wall", []), rows[base].get("wall", [])) for wm in ratios]
            cols += [mp(rows[wm].get("cpu", [])) for wm in wms]
            print(f"| {layer} | {op}{extra} | " + " | ".join(cols) + " |")

    print("\n## cold (first run in a fresh WM): median / max wall (ms), n = starts\n")
    print("| layer | op | " + " | ".join(wms) + " | "
          + " | ".join(f"{wm}/{base}" for wm in ratios) + (" | " if ratios else "") + "n |")
    print("|---" * (3 + len(wms) + len(ratios) + 1) + "|")
    for layer in ("api", "key"):
        for op in ops:
            rows = {wm: d[wm].get((layer, "cold", op), {}).get("wall", []) for wm in wms}
            if not any(rows.values()):
                continue
            cols = [f"{cell(rows[wm], statistics.median)} / {cell(rows[wm], max)}" for wm in wms]
            cols += [ratio(rows[wm], rows[base]) for wm in ratios]
            print(f"| {layer} | {op} | " + " | ".join(cols) + " | "
                  + "/".join(str(len(rows[wm])) for wm in wms) + " |")

    if "vimado" in wms:
        scroll(d["vimado"], miss["vimado"])

    print(
        f"\n## tail: awesome CPU from op start to +{int(TAIL_S * 1e3)} ms, idle baseline removed (median ms)\n"
    )
    print("idle CPU: " + ", ".join(f"{wm} {idle_rate(d[wm]):.2f} ms/s" for wm in wms) + "\n")
    print("| op | " + " | ".join(f"{wm} pass | {wm} tail" for wm in wms) + " |")
    print("|---" * (1 + 2 * len(wms)) + "|")
    for op in ops:
        rows = {wm: d[wm].get(("api", "tail", op)) for wm in wms}
        if not any(rows.values()):
            continue
        cols = []
        for wm in wms:
            dd = rows[wm] or {}
            tail = [t - idle_rate(d[wm]) * TAIL_S for t in dd.get("tail", [])]
            cols += [cell(dd.get("cpu", []), statistics.median), cell(tail, statistics.median)]
        print(f"| {op} | " + " | ".join(cols) + " |")

    if "vimado" in wms:
        felt(d["vimado"], miss["vimado"])
        scroll_idle(d["vimado"])

    for wm in wms:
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
        an = arr[sc].get("n", [])
        acnt = f"{statistics.median(an):.0f}" if an else "–"
        m = miss.get(("api", "scroll", t), 0) + miss.get(("api", "scroll", sc), 0)
        print(
            f"| {sc} | {t} | {mp(wsc)} | {mp(wt)} | {delta} | {acnt} | {m} |"
        )


def felt(k, miss):
    """vimado's felt scenarios: key -> last / first repaint, cold and warm"""
    ops = list(dict.fromkeys(key[2] for key in k if key[0] == "felt"))
    if not ops:
        return
    # somewm: last = the frame presented after the last pass, pass = that pass
    wl = any(d.get("pass") for d in k.values())
    print(
        "\n## felt: key to last repaint (first repaint), median / p95 ms;"
        " cold: median / max, n = starts"
        + ("; somewm: last = next presented frame, pass = last Lua pass" if wl else "")
        + "\n"
    )
    extra = " warm pass |" if wl else ""
    print(f"| scenario#key | warm last |{extra} warm first | cold last | n cold | misses |")
    print("|---|---|---|---|---|---|" + ("---|" if wl else ""))
    for op in ops:
        w, c = k.get(("felt", "warm", op), {}), k.get(("felt", "cold", op), {})
        if not w and not c:
            continue
        mm = lambda xs: (
            f"{cell(xs, statistics.median)} / {cell(xs, max)}" if xs else "–"
        )
        m = miss.get(("felt", "warm", op), 0) + miss.get(("felt", "cold", op), 0)
        print(
            f"| {op} | {mp(w.get('wall', []))} |"
            + (f" {mp(w.get('pass', []))} |" if wl else "")
            + f" {mp(w.get('first', []))} "
            f"| {mm(c.get('wall', []))} | {len(c.get('wall', []))} | {m} |"
        )


def scroll_idle(k):
    """parked-client idle cost (#612); vimado only"""
    tile_idle = k.get(("idle", "tile_visible", "idle"))
    parked = k.get(("idle", "scroll_parked", "idle"))
    if not (tile_idle or parked):
        return
    print("\n## idle CPU: tiled visible vs scroll parked (#612)\n")
    print("| state | wall (s) | cpu (ms) | ms/s |")
    print("|---|---|---|---|")
    for label, dd in (("tile_visible", tile_idle), ("scroll_parked", parked)):
        if not dd:
            continue
        wall = sum(dd.get("wall", [])) / 1e3
        cpu = sum(dd.get("cpu", []))
        print(f"| {label} | {wall:.1f} | {cpu:.2f} | {cpu / wall:.2f} |")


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
