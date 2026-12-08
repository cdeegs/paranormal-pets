"""Copy the canonical House UI Library block into every builder, and keep it equal to data/tokens.json.

The library lives between the markers
    -- >>> UI_LIB BEGIN ...
    -- <<< UI_LIB END
in kit/builders/ui/00_ui_lib.luau. Each builder under kit/builders/** that carries the same markers gets an exact
copy, so every builder stays ONE self-contained execute_luau call (no ModuleScript, no loadstring, no _G).
The copies drop the block's full-line comments (the canonical file keeps them) to stay well under the ~50 KB
per-call budget Julian's Studio MCP handles (Tech - Edit-Time Builder Workflow rule 2).

Token parity: the block's `T` table (palette colors, rarity colors, tokens.buttons recipes, HUD zones) must equal
data/tokens.json (the single source of truth, Decision Register D9/D42). A mismatch is reported as drift; fix
tokens.json first, then the block, then run this script and kit/tools/gen_theme.py.

Usage (repo root):
    python kit/builders/tools/sync_ui_lib.py           # rewrite every builder's block (and report token drift)
    python kit/builders/tools/sync_ui_lib.py --check   # exit 1 if any builder's copy differs or the block drifted
                                                       # from data/tokens.json (CI / self-check)
"""
from __future__ import annotations

import json
import pathlib
import re
import sys

BUILDERS = pathlib.Path(__file__).resolve().parents[1]
CANONICAL = BUILDERS / "ui" / "00_ui_lib.luau"
TOKENS = BUILDERS.parents[1] / "data" / "tokens.json"
BLOCK = re.compile(r"-- >>> UI_LIB BEGIN.*?-- <<< UI_LIB END", re.S)
ZONE_KEYS = {"CurrencyStack": "currencyStack", "LeftRail": "leftRail", "RightRail": "rightRail",
             "TopCenterChips": "topCenterChips", "ToastStack": "toastStack", "GoalBar": "goalBar"}


def hexval(s: str) -> str:
    return s.lstrip("#").upper()


def token_drift(block: str) -> list[str]:
    """Differences between the UI_LIB `T` table and data/tokens.json (empty = in parity)."""
    tokens = json.loads(TOKENS.read_text(encoding="utf-8"))
    out: list[str] = []
    version = re.search(r"data/tokens\.json version ([\w-]+)", block)
    if not version or version.group(1) != tokens.get("version"):
        out.append(f"block says tokens version {version.group(1) if version else '?'}, tokens.json is {tokens.get('version')}")
    for name, value in tokens["colors"].items():
        m = re.search(rf'\b{name} = "([0-9A-Fa-f]{{6}})"', block)
        if not m or m.group(1).upper() != hexval(value):
            out.append(f"color {name}: block {m.group(1) if m else 'missing'} != tokens {value}")
    for name, value in tokens["rarity"]["colors"].items():
        m = re.search(rf'\b{name} = "([0-9A-Fa-f]{{6}})"', block.split("Rarity = {", 1)[-1])
        if not m or m.group(1).upper() != hexval(value):
            out.append(f"rarity {name}: block {m.group(1) if m else 'missing'} != tokens {value}")
    for name, r in tokens["buttons"].items():
        m = re.search(rf"\b{name} = \{{ fill = \"(\w+)\", grad = \"([^\"]+)\", stroke = \"(\w+)\", thick = ([\d.]+), "
                      rf"transp = ([\d.]+), corner = (\d+)", block)
        if not m:
            out.append(f"button {name}: missing from the block's Buttons")
            continue
        grad = ", ".join(f"{('%g' % t)} {hexval(c)}" for t, c in r["gradient"])
        want = (hexval(r["fill"]), grad, hexval(r["stroke"]), float(r["strokeThickness"]),
                float(r.get("strokeTransparency", 0)), int(r["corner"]))
        got = (m.group(1).upper(), m.group(2).upper(), m.group(3).upper(), float(m.group(4)), float(m.group(5)), int(m.group(6)))
        if got != want:
            out.append(f"button {name}: block {got} != tokens {want}")
    zones = tokens["layout"]["hudZones"]
    for lua_name, key in ZONE_KEYS.items():
        m = re.search(rf"\b{lua_name} = \{{ ([-\d.]+), ([-\d.]+), ([-\d.]+), ([-\d.]+) \}}", block)
        z = zones[key]
        want = (z["position"][0], z["position"][1], z["anchor"][0], z["anchor"][1])
        got = tuple(float(g) for g in m.groups()) if m else None
        if got is None or any(abs(a - b) > 1e-9 for a, b in zip(got, want)):
            out.append(f"zone {lua_name}: block {got} != tokens {want}")
    return out


def main() -> int:
    check = "--check" in sys.argv
    source = CANONICAL.read_text(encoding="utf-8")
    m = BLOCK.search(source)
    if not m:
        print(f"no UI_LIB block in {CANONICAL}")
        return 1
    lines = m.group(0).split("\n")
    kept = [lines[0]] + [ln for ln in lines[1:-1] if not ln.lstrip().startswith("--")] + [lines[-1]]
    block = "\n".join(kept)
    drift = 0
    for path in sorted(BUILDERS.rglob("*.luau")):
        if path == CANONICAL:
            continue
        text = path.read_text(encoding="utf-8")
        if not BLOCK.search(text):
            continue
        updated = BLOCK.sub(lambda _: block, text, count=1)
        if updated != text:
            drift += 1
            if check:
                print(f"out of sync: {path.relative_to(BUILDERS.parent)}")
            else:
                path.write_text(updated, encoding="utf-8", newline="\n")
                print(f"synced: {path.relative_to(BUILDERS.parent)}")
    tok = token_drift(m.group(0))
    for line in tok:
        print(f"token drift: {line}")
    if check:
        print("UI_LIB in sync" if drift == 0 else f"{drift} builder(s) out of sync")
        print("UI_LIB matches data/tokens.json" if not tok else f"{len(tok)} token difference(s) vs data/tokens.json")
        return 1 if drift or tok else 0
    print(f"done ({drift} updated)" + ("" if not tok else f"; {len(tok)} token difference(s) to fix by hand"))
    return 1 if tok else 0


if __name__ == "__main__":
    sys.exit(main())
