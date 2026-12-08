"""Generate kit/src/ReplicatedStorage/Shared/Config/Theme.luau from data/tokens.json (the house design tokens).

    python -I -X utf8 kit/tools/gen_theme.py           # write Theme.luau
    python -I -X utf8 kit/tools/gen_theme.py --check   # exit 1 if Theme.luau is out of date (CI / before publish)

Rules (deterministic: same tokens.json -> byte-identical Theme.luau):
  * keys become PascalCase ("strokeThickness" -> "StrokeThickness"); keys starting with "$" are skipped
  * "#RRGGBB" strings become Color3.fromHex("#RRGGBB")
  * typography.fonts entries become Font.new(family, Enum.FontWeight.<weight>)
  * easing strings ("Quad Out") become <Prefix>Style = Enum.EasingStyle.Quad, <Prefix>Direction = Enum.EasingDirection.Out
  * gradient-like lists of [time, value] pairs become { Time = t, Color = Color3 } / { Time = t, Role = "tint" }
  * "UDim(a,b)" strings become UDim.new(a, b)
  * layout.autoScale.formula "clamp(min(vpX/W, vpY/H), MIN, MAX)" becomes RefWidth/RefHeight/Min/Max numbers
Never edit Theme.luau by hand: edit data/tokens.json, then run this.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

KIT = Path(__file__).resolve().parent.parent
VAULT = KIT.parent
TOKENS = VAULT / "data" / "tokens.json"
OUT = KIT / "src" / "ReplicatedStorage" / "Shared" / "Config" / "Theme.luau"

HEX = re.compile(r"^#[0-9A-Fa-f]{6}$")
UDIM = re.compile(r"^UDim\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)$")
EASING = re.compile(r"^(Linear|Sine|Back|Quad|Quart|Quint|Bounce|Elastic|Exponential|Circular|Cubic) (In|Out|InOut)$")
FORMULA = re.compile(r"clamp\(min\(vpX/(\d+), vpY/(\d+)\), ([\d.]+), ([\d.]+)\)")
IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def pascal(key: str) -> str:
    return key[:1].upper() + key[1:]


def num(n: float | int) -> str:
    if isinstance(n, bool):
        return "true" if n else "false"
    if isinstance(n, int):
        return str(n)
    text = repr(float(n))
    return text[:-2] if text.endswith(".0") else text


def lua_key(key: str) -> str:
    return key if IDENT.match(key) else f'["{key}"]'


def scalar(value) -> str:
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return num(value)
    if isinstance(value, str):
        if HEX.match(value):
            return f'Color3.fromHex("{value.upper()}")'
        m = UDIM.match(value)
        if m:
            return f"UDim.new({num(float(m.group(1)))}, {num(float(m.group(2)))})"
        escaped = value.replace("\\", "\\\\").replace('"', '\\"')
        return f'"{escaped}"'
    if value is None:
        return "nil"
    raise TypeError(f"unsupported token value {value!r}")


def is_pair_list(value) -> bool:
    return (
        isinstance(value, list)
        and len(value) > 0
        and all(isinstance(p, list) and len(p) == 2 and isinstance(p[0], (int, float)) and isinstance(p[1], str) for p in value)
    )


def emit(value, indent: int, path: tuple[str, ...]) -> str:
    pad = "\t" * (indent + 1)
    close = "\t" * indent
    if isinstance(value, dict):
        if path[:2] == ("typography", "fonts") and len(path) == 3:
            return f'Font.new("{value["family"]}", Enum.FontWeight.{value["weight"]})'
        lines = []
        for key, item in value.items():
            if key.startswith("$"):
                continue
            if key == "formula" and path[-1:] == ("autoScale",):
                m = FORMULA.match(item)
                if not m:
                    raise ValueError(f"layout.autoScale.formula not understood: {item}")
                lines.append(f"{pad}RefWidth = {m.group(1)},")
                lines.append(f"{pad}RefHeight = {m.group(2)},")
                lines.append(f"{pad}Min = {num(float(m.group(3)))},")
                lines.append(f"{pad}Max = {num(float(m.group(4)))},")
                continue
            if isinstance(item, str) and EASING.match(item) and key.lower().endswith("easing"):
                style, direction = item.split(" ")
                prefix = pascal(key[: -len("easing")]) if key.lower() != "easing" else ""
                lines.append(f"{pad}{prefix}Style = Enum.EasingStyle.{style},")
                lines.append(f"{pad}{prefix}Direction = Enum.EasingDirection.{direction},")
                continue
            lines.append(f"{pad}{lua_key(pascal(key))} = {emit(item, indent + 1, path + (key,))},")
        return "{\n" + "\n".join(lines) + f"\n{close}}}" if lines else "{}"
    if isinstance(value, list):
        if is_pair_list(value):
            items = []
            for t, v in value:
                if HEX.match(v):
                    items.append(f"{{ Time = {num(t)}, Color = {scalar(v)} }}")
                else:
                    items.append(f"{{ Time = {num(t)}, Role = {scalar(v)} }}")
            text = "{ " + ", ".join(items) + " }"
            if any(not HEX.match(v) for _, v in value):
                # mixed keypoints (a color, or a role like "tint"): one declared shape, so both type solvers accept it
                text += " :: { { Time: number, Color: Color3?, Role: string? } }"
            return text
        if all(not isinstance(v, (dict, list)) for v in value):
            return "{ " + ", ".join(scalar(v) for v in value) + " }" if value else "{}"
        if len({isinstance(v, (dict, list)) for v in value}) > 1:
            # a list mixing tables and plain values (e.g. viewports + a "console" note): typed as { any }
            lines = [f"{pad}{emit(v, indent + 1, path)}," for v in value]
            return "{\n" + "\n".join(lines) + f"\n{close}}} :: {{ any }}"
        lines = [f"{pad}{emit(v, indent + 1, path)}," for v in value]
        return "{\n" + "\n".join(lines) + f"\n{close}}}"
    return scalar(value)


def generate() -> str:
    tokens = json.loads(TOKENS.read_text(encoding="utf-8"))
    version = tokens.get("version", "unknown")
    body = emit(tokens, 0, ())
    header = (
        "--!strict\n"
        f"-- Shared/Config/Theme: GENERATED from data/tokens.json (version {version}) by kit/tools/gen_theme.py.\n"
        "-- Do not edit by hand: change data/tokens.json (the house design tokens, Julian's race-ducks look), then run\n"
        "--   python -I -X utf8 kit/tools/gen_theme.py\n"
        "-- Data only. Authored UI already carries these looks; code reads Theme for motion timings, scale rules and the\n"
        "-- few colors it sets at runtime (blocked buttons, toast accents, rarity text).\n"
    )
    return header + "local Theme = " + body + "\n\nexport type Theme = typeof(Theme)\n\nreturn Theme\n"


def main() -> int:
    text = generate()
    if "--check" in sys.argv:
        current = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
        if current != text:
            print(f"[gen_theme] {OUT.relative_to(VAULT).as_posix()} is out of date with data/tokens.json")
            return 1
        print(f"[gen_theme] {OUT.relative_to(VAULT).as_posix()} matches data/tokens.json")
        return 0
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(text, encoding="utf-8", newline="\n")
    print(f"[gen_theme] wrote {OUT.relative_to(VAULT).as_posix()} ({len(text.splitlines())} lines)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
