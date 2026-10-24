#!/usr/bin/env python3
"""Generate vimado's manga-* columns from manga (t)ui's tokens.json.

manga (t)ui is the upstream for the manga skin. vimado never hand-edits a
manga-* value that tools/manga-sync.json derives; it changes the rule or the
upstream token and regenerates.

    python3 tools/sync_manga.py --check <manga tokens.json> tokens.json   # CI: exit 1 on drift
    python3 tools/sync_manga.py <manga tokens.json> tokens.json           # apply

What it writes (nothing else is touched — nahui columns, usage notes, order):
  * color   every rule in manga-sync.json "color", per manga theme:
              "ink"                               the upstream value (aliases resolved)
              {"wash": "ansi-red", "alpha": 0.18} rgba() of an upstream colour
              {"mix": ["paper", "ink"], "toward": 0.45}  paper mixed 45% toward ink
              {"from": "paper-edge", "except": {"shiro": "#ffffff00"}}
            Tokens with no rule are vimado's own: their manga-* values are vimado
            aliases ({fg-1}). A new manga theme copies the alias when every
            existing manga theme agrees, else the script stops and names the token.
  * shadow  templates like "2px 2px 0 {ink}", per manga theme
  * type    upstream font families (renamed by "families") and ts-* styles
  * copyFamilies  same-named spacing / radius / size / weight / border tokens
  * themes  a new upstream theme becomes a manga-<id> theme; a theme that
            disappeared upstream is an error, never a silent delete.

Idempotent and exact: an in-sync file is left byte-for-byte unchanged.
"""
import argparse
import json
import re
import sys
from pathlib import Path

HEX = re.compile(r"^#([0-9a-fA-F]{6})$")


def die(msg):
    print(f"sync_manga: {msg}", file=sys.stderr)
    sys.exit(2)


def load(p):
    try:
        return json.loads(Path(p).read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        die(f"cannot read {p}: {e}")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    ap.add_argument("upstream", help="manga (t)ui tokens.json")
    ap.add_argument("vimado", help="vimado tokens.json (rewritten in place unless --check)")
    ap.add_argument("--map", default=None, help="rules file (default: manga-sync.json next to this script)")
    ap.add_argument("--check", action="store_true", help="report drift and exit 1; write nothing")
    a = ap.parse_args()

    rules = load(a.map or Path(__file__).with_name("manga-sync.json"))
    up = load(a.upstream)
    vimado_path = Path(a.vimado)
    original = vimado_path.read_text(encoding="utf-8")
    vimado = json.loads(original)

    prefix = rules["themePrefix"]
    up_themes = up["color"]["themes"]
    up_ids = [t["id"] for t in up_themes]
    up_tok = {t["name"]: t["value"] for t in up["color"]["tokens"]}

    def resolve(name, theme, depth=0):
        if depth > 16 or name not in up_tok:
            die(f"upstream token {name!r} missing or alias chain too deep")
        v = up_tok[name]
        v = v.get(theme, v.get(up_ids[0])) if isinstance(v, dict) else v
        if v.startswith("{") and v.endswith("}"):
            return resolve(v[1:-1], theme, depth + 1)
        if not HEX.match(v):
            die(f"upstream {name} in {theme} is {v!r}; rules need #rrggbb")
        return v.lower()

    def rgb(h):
        return [int(h[i:i + 2], 16) for i in (1, 3, 5)]

    def derive(rule, theme):
        if isinstance(rule, str):
            return resolve(rule, theme)
        if "wash" in rule:
            r, g, b = rgb(resolve(rule["wash"], theme))
            return f"rgba({r}, {g}, {b}, {rule['alpha']})"
        if "mix" in rule:
            x, y = (rgb(resolve(n, theme)) for n in rule["mix"])
            w = float(rule["toward"])
            return "#" + "".join("%02x" % round(p * (1 - w) + q * w) for p, q in zip(x, y))
        if "from" in rule:
            return rule.get("except", {}).get(theme) or resolve(rule["from"], theme)
        die(f"unknown rule {rule!r}")

    changes = []

    # ── themes ──────────────────────────────────────────────────────────
    k_themes = vimado["color"]["themes"]
    k_manga = [t["id"][len(prefix):] for t in k_themes if t["id"].startswith(prefix)]
    gone = [i for i in k_manga if i not in up_ids]
    if gone:
        die(f"themes {gone} are gone upstream; remove or rename them in vimado by hand first")
    for t in up_themes:
        if t["id"] not in k_manga:
            k_themes.append({"id": prefix + t["id"], "name": rules["themeName"].format(name=t["name"])})
            changes.append(f"theme {prefix + t['id']} added")

    # ── colour ──────────────────────────────────────────────────────────
    color_rules = rules["color"]
    k_names = {t["name"] for t in vimado["color"]["tokens"]}
    missing = sorted(set(color_rules) - k_names)
    if missing:
        die(f"rules name tokens vimado doesn't have: {missing}")

    def put(tok, theme, val, where):
        key = prefix + theme
        if not isinstance(tok["value"], dict):
            die(f"{where} {tok['name']} has a single value; give it per-theme values first")
        if tok["value"].get(key) != val:
            changes.append(f"{where} {tok['name']} {key}: {tok['value'].get(key)} → {val}")
            tok["value"][key] = val

    for tok in vimado["color"]["tokens"]:
        rule = color_rules.get(tok["name"])
        if rule is not None:
            for th in up_ids:
                put(tok, th, derive(rule, th), "color")
            continue
        if not isinstance(tok["value"], dict):
            continue
        have = {th: tok["value"].get(prefix + th) for th in up_ids if tok["value"].get(prefix + th) is not None}
        if len(have) == len(up_ids):
            continue
        kinds = set(have.values())
        if len(kinds) == 1 and next(iter(kinds)).startswith("{"):
            for th in up_ids:
                put(tok, th, next(iter(kinds)), "color")
        else:
            die(f"vimado-owned token {tok['name']} has no value for a new manga theme and its existing "
                f"values differ by theme; add a rule for it in manga-sync.json or set it by hand")

    # ── shadow ──────────────────────────────────────────────────────────
    k_shadow = {t["name"]: t for t in vimado.get("shadow", {}).get("tokens", [])}
    for name, tmpl in rules.get("shadow", {}).items():
        if name not in k_shadow:
            die(f"shadow rule for missing token {name}")
        for th in up_ids:
            val = re.sub(r"\{([A-Za-z0-9_.-]+)\}", lambda m: resolve(m.group(1), th), tmpl)
            put(k_shadow[name], th, val, "shadow")

    # ── type ────────────────────────────────────────────────────────────
    fams = vimado["type"]["families"]
    for src, dst in rules.get("families", {}).items():
        v = up["type"]["families"].get(src)
        if v is None:
            die(f"upstream font family {src!r} missing")
        if fams.get(dst) != v:
            changes.append(f"family {dst}: {fams.get(dst)} → {v}")
            fams[dst] = v
    k_fonts = {f["family"]: f for f in vimado["type"]["fonts"]}
    for f in up["type"]["fonts"]:
        if k_fonts.get(f["family"]) != f:
            changes.append(f"font {f['family']} → {f}  (copy the file into fonts/ too)")
            if f["family"] in k_fonts:
                k_fonts[f["family"]].clear()
                k_fonts[f["family"]].update(f)
            else:
                vimado["type"]["fonts"].append(dict(f))
    if rules.get("typeStyles"):
        k_styles = {s["name"]: s for g in vimado["type"]["groups"] for s in g["styles"]}
        for g in up["type"]["groups"]:
            for s in g["styles"]:
                ks = k_styles.get(s["name"])
                if ks is None:
                    die(f"upstream type style {s['name']} has no vimado counterpart; add it to a 'manga · …' group")
                for field, v in s.items():
                    if field == "family":
                        v = rules["families"].get(v, v)
                    if ks.get(field) != v:
                        changes.append(f"style {s['name']}.{field}: {ks.get(field)} → {v}")
                        ks[field] = v

    # ── other families, by name ─────────────────────────────────────────
    k_other = {t["name"]: t for f, o in vimado.items() if isinstance(o, dict) and f not in ("color", "type")
               for t in o.get("tokens", [])}
    for fam in rules.get("copyFamilies", []):
        for t in up.get(fam, {}).get("tokens", []):
            kt = k_other.get(t["name"])
            if kt is None:
                die(f"upstream {fam} token {t['name']} has no vimado counterpart")
            if kt["value"] != t["value"]:
                changes.append(f"{fam} {t['name']}: {kt['value']} → {t['value']}")
                kt["value"] = t["value"]

    out = json.dumps(vimado, ensure_ascii=False, indent=2) + "\n"
    for c in changes:
        print(c)
    if a.check:
        print(f"{len(changes)} change(s) pending" if changes else "in sync")
        sys.exit(1 if changes else 0)
    if out != original:
        vimado_path.write_text(out, encoding="utf-8")
        print(f"wrote {vimado_path} ({len(changes)} change(s))")
    else:
        print("in sync; nothing written")


if __name__ == "__main__":
    main()
