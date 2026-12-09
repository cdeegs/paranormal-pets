"""Kit checker: ONE command for the whole kit (core + TableKit + builders), outside Studio.

    python -I -X utf8 kit/tools/check.py              # everything: analyze (new + old solver), boot plan, every spec,
                                                      #             every builder executed twice in a fake DataModel
    python -I -X utf8 kit/tools/check.py analyze      # luau-analyze --mode=strict only (both solvers; --solver=new|old for one)
    python -I -X utf8 kit/tools/check.py test         # every spec (core tests/, TableKit Tests/, sims) with luau.exe
    python -I -X utf8 kit/tools/check.py builders     # execute every edit-time builder twice (errors, <=1,200 instances, idempotent)
    python -I -X utf8 kit/tools/check.py boot         # Main.server / Main.client ORDER entries <-> modules
    python -I -X utf8 kit/tools/check.py order [--lua]  # src files in dependency order (install list for MCP/StudioSync)
    python -I -X utf8 kit/tools/check.py --game games/bid-or-steal   # the same checks on kit + a game folder overlaid

Options: --quick (new solver only), --game <dir> (overlay: <dir>/src replaces/extends kit/src file by file, <dir>/builders
are analyzed and executed after the kit builders), --keep-going is implied (every stage runs; exit 1 if any failed).

Why a build step: kit code uses Julian's Studio-style requires (`require(ReplicatedStorage.Shared.Util.Signal)`,
`require(script.Parent.DataService)`) and Roblox globals (`game`, `script`, `Enum`, `task`, ...). The standalone Luau
tools know neither. So this script copies every file into `kit/.build/<mode>/` (same layout) and:
  1. rewrites each static instance-path require to a relative string require of the mirrored file
     (`ReplicatedStorage/Packages/ProfileStore` maps to the typed stub `tests/stubs/ProfileStore.luau`);
  2. inserts ONE prelude line after `--!strict` that binds the Roblox globals and class types from
     `tests/stubs/Roblox.luau` + `tests/stubs/Enum.luau` (typed stubs; at test time they are a small fake engine).
Reported line numbers are mapped back to the original files (prelude = +1 line). Sources are never modified.
Builders (kit/builders/**, command-bar scripts) get the same typed prelude; `builders/tools/fake_studio.luau` is the
test harness that executes them and is not analyzed.

Specs: kit/tests/run.luau is THE spec manifest (core tests/*.spec, TableKit src/**/Tests/*.spec wrapped in T.plain,
sims last); `test` runs it and FAILS if any kit *.spec.luau / *.sim.luau file is missing from it. tools/oc/luau_ci.py
bundles the same list for Open Cloud. With --game, the game's own src/**/*.spec.luau run after the manifest.

Env: LUAU_BIN = folder with luau-analyze(.exe) and luau(.exe) (default D:/Buildpyramid/tools/luau).
Replaces kit/builders/tools/luau_check.py (kept as a shim that calls this file).
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

KIT = Path(__file__).resolve().parent.parent
REPO = KIT.parent
# KIT_BUILD_DIR: a private build folder, so parallel agents/CI jobs never clobber each other's kit/.build.
BUILD = Path(os.environ["KIT_BUILD_DIR"]).resolve() if os.environ.get("KIT_BUILD_DIR") else KIT / ".build"
LUAU_BIN = Path(os.environ.get("LUAU_BIN", "D:/Buildpyramid/tools/luau"))
EXE = ".exe" if os.name == "nt" else ""
ANALYZE = LUAU_BIN / f"luau-analyze{EXE}"
RUN = LUAU_BIN / f"luau{EXE}"

ROOTS = ["src", "tests", "tools", "builders"]
STUBS = Path("tests/stubs")
HARNESS = Path("builders/tools")  # fake_studio.luau: executes builders, never shipped, not analyzed

# Studio paths that are third-party or engine modules, mapped to stubs.
EXTERNAL = {
    "ReplicatedStorage/Packages/ProfileStore": "tests/stubs/ProfileStore.luau",
}

# Roblox class types bound in the prelude (must match `export type` names in tests/stubs/Roblox.luau).
CLASS_TYPES = [
    "Instance", "Player", "Players", "RemoteEvent", "UnreliableRemoteEvent", "RemoteFunction", "BindableEvent",
    "ModuleScript", "Folder", "Configuration", "PVInstance", "Model", "BasePart", "Seat", "Humanoid", "Camera", "Sound",
    "SoundGroup", "ProximityPrompt", "GuiObject", "GuiButton", "TextButton", "ImageButton", "TextLabel", "ImageLabel",
    "Frame", "ScreenGui", "LayerCollector", "PlayerGui", "UIScale", "UIGradient", "UIStroke", "UIListLayout",
    "BlurEffect", "ColorCorrectionEffect", "Tween", "TweenInfo", "TeleportOptions", "DataStore", "DataModel",
    "Workspace", "CollectionService", "ConfigService", "ConfigSnapshot", "StarterGui", "Lighting", "UserInputService",
    "GuiService", "RunService",
    "TweenService", "RBXScriptSignal", "RBXScriptConnection", "Color3", "Vector2", "Vector3", "UDim", "UDim2", "CFrame",
    "Font", "InputObject", "EnumItem", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberRange",
    "NumberSequenceKeypoint", "PhysicalProperties", "Attachment", "BallSocketConstraint", "Highlight", "PhysicsService",
    "RaycastParams", "Rect",
]
VALUE_GLOBALS = [
    "game", "workspace", "task", "warn", "Instance", "Color3", "Vector2", "Vector3", "UDim", "UDim2", "CFrame",
    "TweenInfo", "Font", "Random", "DateTime", "tick", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberRange",
    "NumberSequenceKeypoint", "PhysicalProperties", "RaycastParams", "Rect",
]
# Test builds also swap these for the fake engine's virtual-clock / fake-aware versions.
TEST_ONLY_GLOBALS = ["typeof", "os"]

# Builders run in this order (kit/TableKit.md section 5); a game's builders run after them, sorted by name.
BUILDER_ORDER = ["00_ui_lib", "10_hud", "20_templates", "30_screens", "31_screens", "40_hero_widgets", "40_tables",
                 "41_place_tables", "42_table_hud"]
MAX_INSTANCES = 1200
FAKE_GLOBALS = ["game", "workspace", "Instance", "Enum", "Color3", "Vector3", "Vector2", "CFrame", "UDim", "UDim2",
                "Font", "ColorSequence", "ColorSequenceKeypoint"]

LOCAL_RE = re.compile(r"^\s*local\s+(\w+)\s*(?::\s*[\w.]+\s*)?=\s*(.+?)\s*(?:--.*)?$")
STEP_RE = re.compile(
    r'\s*(?:\.(\w+)|:WaitForChild\("([^"]+)"(?:\s*,\s*[\d.]+)?\)|:FindFirstChild\("([^"]+)"\)|\[\s*"([^"]+)"\s*\])'
)


def flag_value(name: str) -> str | None:
    for i, a in enumerate(sys.argv):
        if a == name and i + 1 < len(sys.argv):
            return sys.argv[i + 1]
        if a.startswith(name + "="):
            return a.split("=", 1)[1]
    return None


GAME_ARG = flag_value("--game")
GAME = (Path(GAME_ARG) if Path(GAME_ARG).is_absolute() else (Path.cwd() / GAME_ARG)).resolve() if GAME_ARG else None


def studio_path(rel: Path) -> str | None:
    """Kit file -> its Studio path ("ServerScriptService/Services/DataService"). None for command-bar scripts."""
    parts = list(rel.parts)
    name = parts[-1]
    for suffix in (".server.luau", ".client.luau", ".luau"):
        if name.endswith(suffix):
            name = name[: -len(suffix)]
            break
    if parts[0] == "src":
        return "/".join(parts[1:-1] + [name])
    if parts[0] == "tests":
        return "/".join(["ReplicatedStorage", "Tests"] + parts[1:-1] + [name])
    return None


def eval_path(expr: str, aliases: dict[str, str], here: str | None) -> str | None:
    """Evaluate a static instance path expression to a Studio path string, or None if it isn't one."""
    expr = expr.strip()
    expr = re.sub(r"\s*::\s*[\w.]+\s*$", "", expr)  # trailing type cast
    m = re.match(r'game:GetService\("(\w+)"\)|game\.(\w+)|(\w+)', expr)
    if not m:
        return None
    if m.group(1) or m.group(2):
        base = m.group(1) or m.group(2)
    else:
        ident = m.group(3)
        if ident == "script":
            if here is None:
                return None
            base = here
        elif ident in aliases:
            base = aliases[ident]
        else:
            return None
    path = base.split("/") if base else []
    rest = expr[m.end():]
    while rest.strip():
        s = STEP_RE.match(rest)
        if not s:
            return None
        child = s.group(1) or s.group(2) or s.group(3) or s.group(4)
        if child == "Parent":
            if not path:
                return None
            path.pop()
        else:
            path.append(child)
        rest = rest[s.end():]
    return "/".join(path)


def find_requires(text: str):
    """Yield (start, end, argText) for each `require(<arg>)` with balanced parentheses."""
    for m in re.finditer(r"(?<![\w.:])require\(", text):
        line_start = text.rfind("\n", 0, m.start()) + 1
        if "--" in text[line_start: m.start()]:
            continue  # inside a comment
        depth, i = 1, m.end()
        while i < len(text) and depth:
            if text[i] == "(":
                depth += 1
            elif text[i] == ")":
                depth -= 1
            i += 1
        yield m.start(), i, text[m.end(): i - 1]


def rel_require(from_file: Path, to_file: Path) -> str:
    rel = os.path.relpath(to_file.with_suffix(""), from_file.parent).replace("\\", "/")
    if not rel.startswith("."):
        rel = "./" + rel
    return rel


def prelude(rel: Path, here: str | None, mode: str) -> str:
    stubs = rel_require(rel, STUBS / "Roblox.luau")
    enum = rel_require(rel, STUBS / "Enum.luau")
    parts = [f'local _RBX = require("{stubs}")', f'local Enum = require("{enum}")']
    parts += [f"type {t} = _RBX.{t}" for t in CLASS_TYPES]
    names = list(VALUE_GLOBALS)
    parts += [f"local {g} = _RBX.{g}" for g in VALUE_GLOBALS]
    script_path = here if here is not None else ""
    parts.append(f'local script: any = _RBX.scriptAt("{script_path}")')
    names.append("script")
    if mode == "test":
        parts += [f"local {g} = _RBX.{g}" for g in TEST_ONLY_GLOBALS]
        names += TEST_ONLY_GLOBALS
    parts.append("_RBX.use(Enum, " + ", ".join(names) + ")")  # marks every bound name used (no lint noise)
    return "; ".join(parts)


def collect() -> dict[Path, Path]:
    """Build-relative path -> source file. A --game folder overlays kit/src file by file and adds builders/game/*."""
    files: dict[Path, Path] = {}
    for root in ROOTS:
        base = KIT / root
        if base.exists():
            for p in base.rglob("*.luau"):
                rel = p.relative_to(KIT)
                if HARNESS in rel.parents:
                    continue
                files[rel] = p
    if GAME is not None:
        src = GAME / "src"
        if src.exists():
            for p in src.rglob("*.luau"):
                files[Path("src") / p.relative_to(src)] = p
        builders = GAME / "builders"
        if builders.exists():
            for p in builders.rglob("*.luau"):
                files[Path("builders") / "game" / p.relative_to(builders)] = p
    return dict(sorted(files.items()))


def owner_of(path: str) -> str:
    """Which part of the build a reported file belongs to (for the summary line)."""
    path = path.split("(", 1)[0]  # a report line "file(line,col): ..." -> its file
    if path.startswith("builders/game/"):
        return "game"
    if GAME is not None and path.startswith("src/") and (GAME / path).exists():
        return "game"
    if path.startswith("builders/"):
        return "builders"
    if "TableKit" in path:
        return "tablekit"
    if "SimKit" in path:
        return "simkit"
    return "core"


def build(mode: str) -> tuple[Path, list[str], dict[Path, Path]]:
    out = BUILD / mode
    if out.exists():
        shutil.rmtree(out)
    files = collect()
    index: dict[str, Path] = {}
    for rel in files:
        sp = studio_path(rel) if rel.parts[0] in ("src", "tests") else None
        if sp is not None and STUBS not in rel.parents:
            index.setdefault(sp, rel)
    for sp, target in EXTERNAL.items():
        index[sp] = Path(target)
    problems: list[str] = []
    manifest: list[str] = []
    for rel, source in files.items():
        text = source.read_text(encoding="utf-8")
        dest = out / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        if STUBS in rel.parents:
            dest.write_text(text, encoding="utf-8")
            continue
        here = studio_path(rel) if rel.parts[0] in ("src", "tests") else None
        if here and rel.parts[0] == "src":
            manifest.append(here)
        lines = text.split("\n")
        if not lines[0].startswith("--!strict"):
            problems.append(f"{rel.as_posix()}(1,1): Kit: first line must be --!strict")
        aliases: dict[str, str] = {}
        for line in lines:
            lm = LOCAL_RE.match(line)
            if lm and "require(" not in lm.group(2):
                value = eval_path(lm.group(2), aliases, here)
                if value is not None:
                    aliases[lm.group(1)] = value
        new_text, last = [], 0
        for start, end, arg in find_requires(text):
            if arg.strip().startswith('"'):
                continue  # already a string require (tests/run.luau, sims)
            target_path = eval_path(arg, aliases, here)
            if target_path is None:
                line_no = text.count("\n", 0, start) + 1
                problems.append(f"{rel.as_posix()}({line_no},1): Kit: require({arg.strip()}) is not a static instance path")
                continue
            target = index.get(target_path)
            if target is None:
                line_no = text.count("\n", 0, start) + 1
                problems.append(f"{rel.as_posix()}({line_no},1): Kit: require target {target_path} has no file in kit/")
                continue
            new_text.append(text[last:start])
            new_text.append(f'require("{rel_require(rel, target)}")')
            last = end
        new_text.append(text[last:])
        body = "".join(new_text).split("\n")
        # A service or instance-path local (`local Shared = script.Parent.Parent`) used ONLY inside the rewritten
        # requires is a real use in Studio but looks unused here: mark it used on its own line (no line shift).
        for i, line in enumerate(body):
            dm = re.match(r"^local\s+(\w+)\s*=\s*(?:game:GetService\(|script\.Parent\b)", line)
            if dm:
                name = dm.group(1)
                rest = "\n".join(re.sub(r"--.*$", "", other) for other in body[:i] + body[i + 1:])
                if not re.search(rf"(?<![\w./\"]){name}\b", rest):
                    body[i] = line + f"; local _ = {name}"
        # game:GetService("X") -> _RBX.services.X: a typed record in tests/stubs/Roblox.luau (much cheaper to check
        # than a 20-way GetService overload, which this luau-analyze rejects as too complex).
        body = [re.sub(r'game:GetService\("(\w+)"\)', r"_RBX.services.\1", line) for line in body]
        body.insert(1, prelude(rel, here, mode))
        dest.write_text("\n".join(body), encoding="utf-8")
    man = out / STUBS / "_Manifest.luau"
    man.parent.mkdir(parents=True, exist_ok=True)
    entries = "\n".join(f'\t"{p}",' for p in sorted(manifest + list(EXTERNAL)))
    man.write_text(f"--!strict\n-- Generated by kit/tools/check.py: Studio paths of every kit module.\nreturn {{\n{entries}\n}}\n", encoding="utf-8")
    return out, problems, files


LINE_RE = re.compile(r"^(?P<file>[^()\n]+)\((?P<line>\d+),(?P<col>\d+)(?P<rest>.*)$")
OWNERS = ["core", "tablekit", "simkit", "builders", "game"]


def analyze(solver: str) -> int:
    out, problems, _ = build("analyze")
    files = [str(p) for p in out.rglob("*.luau")]
    proc = subprocess.run(
        [str(ANALYZE), "--mode=strict", f"--solver={solver}", *files], capture_output=True, text=True, encoding="utf-8"
    )
    report = list(problems)
    for raw in (proc.stdout + proc.stderr).splitlines():
        m = LINE_RE.match(raw)
        if not m:
            if raw.strip():
                report.append(raw)
            continue
        try:
            rel = Path(m.group("file")).resolve().relative_to(out.resolve())
        except ValueError:
            report.append(raw)
            continue
        line = int(m.group("line"))
        raw_rest = m.group("rest")
        if STUBS not in rel.parents:
            if line == 2:
                raw_rest += "  [prelude line]"
            elif line > 2:
                line -= 1
        report.append(f"{rel.as_posix()}({line},{m.group('col')}{raw_rest}")
    for line in report:
        print(line)
    by_owner = {k: 0 for k in OWNERS}
    totals = {k: 0 for k in OWNERS}
    for f in files:
        totals[owner_of(Path(f).resolve().relative_to(out.resolve()).as_posix())] += 1
    current = "core"
    for line in report:
        if LINE_RE.match(line):
            current = owner_of(line)
            by_owner[current] += 1
        # continuation lines of a multi-line message belong to the error above: not counted again
    def status(n: int) -> str:
        return "clean" if n == 0 else f"{n} problem(s)"
    parts = [f"kit core {totals['core']} files {status(by_owner['core'])}",
             f"TableKit {totals['tablekit']} files {status(by_owner['tablekit'])}",
             f"SimKit {totals['simkit']} files {status(by_owner['simkit'])}",
             f"builders {totals['builders']} files {status(by_owner['builders'])}"]
    if GAME is not None:
        parts.append(f"game {GAME.name} {totals['game']} files {status(by_owner['game'])}")
    print(f"[analyze] luau-analyze --mode=strict --solver={solver}: " + "; ".join(parts))
    return 0 if not report else 1


MANIFEST = Path("tests") / "run.luau"
MANIFEST_RE = re.compile(r'\{\s*name\s*=\s*"([^"]+)"\s*,\s*spec\s*=\s*(T\.plain\()?require\("([^"]+)"\)\)?\s*\}')


def manifest_specs() -> list[tuple[str, Path, bool]]:
    """(name, kit-relative path, plain?) for every spec listed in kit/tests/run.luau, in run order. tools/oc/luau_ci.py
    reads the same list."""
    text = (KIT / MANIFEST).read_text(encoding="utf-8")
    out = []
    for name, plain, req in MANIFEST_RE.findall(text):
        rel = Path(os.path.normpath(Path("tests") / (req + ".luau"))).as_posix()
        out.append((name, Path(rel), bool(plain)))
    return out


def kit_data_specs() -> set[str]:
    """Manifest entries tagged `-- kit-data`: they assert the kit's example Config, so --game skips them."""
    text = (KIT / MANIFEST).read_text(encoding="utf-8")
    return {m.group(1) for m in re.finditer(r'name\s*=\s*"([^"]+)"[^\n]*--\s*kit-data', text)}


def unlisted_specs(files: dict[Path, Path], listed: list[tuple[str, Path, bool]]) -> list[Path]:
    """Kit spec/sim files that tests/run.luau does not list (a game's own specs are run separately)."""
    paths = {rel for _, rel, _ in listed}
    out = []
    for rel, src in files.items():
        if not (rel.name.endswith(".spec.luau") or rel.name.endswith(".sim.luau")) or rel.parts[0] not in ("src", "tests"):
            continue
        if GAME is not None and GAME in src.parents:
            continue
        if rel not in paths:
            out.append(rel)
    return out


def test() -> int:
    out, problems, files = build("test")
    listed = manifest_specs()
    for rel in unlisted_specs(files, listed):
        problems.append(f"{rel.as_posix()}: spec not listed in kit/tests/run.luau (the one spec manifest; add it there)")
    for name, rel, _ in listed:
        if rel not in files:
            problems.append(f"kit/tests/run.luau: {name} -> {rel.as_posix()} has no file")
    for p in problems:
        print(p)
    game_specs = [(rel.name[: -len(".spec.luau")], rel) for rel, src in files.items()
                  if GAME is not None and GAME in src.parents and rel.name.endswith(".spec.luau")]
    if not game_specs:
        runner = out / MANIFEST  # the manifest IS the runner
    else:
        # kit manifest + the game's own specs (both shapes; a game's Mode spec usually returns a summary string)
        runner_rel = Path("tests") / "_check_game.luau"
        lines = ["--!nonstrict", "-- Generated by kit/tools/check.py: tests/run.luau + the game's specs.",
                 'local T = require("./T")', "local function adapt(fn)", "\treturn function(t)",
                 "\t\tlocal res = fn(t)", '\t\tif type(res) == "string" then',
                 '\t\t\tt.count += tonumber(string.match(res, "%((%d+) checks")) or 1', "\t\tend", "\tend", "end",
                 "local specs = {"]
        skipped = kit_data_specs()
        if skipped:
            print(f"[test] --game: skipping kit-data specs (they assert the kit's example Config): {', '.join(sorted(skipped))}")
        for name, rel, _ in listed:
            if name in skipped:
                continue
            lines.append(f'\t{{ name = "{name}", spec = adapt(require("{rel_require(runner_rel, rel)}")) }},')
        for name, rel in game_specs:
            lines.append(f'\t{{ name = "{name} (game)", spec = adapt(require("{rel_require(runner_rel, rel)}")) }},')
        lines += ["}", "local passed, failed = T.runAll(specs)",
                  'print(string.format("%d specs, %d checks passed, %d specs failed", #specs, passed, failed))',
                  "if failed > 0 then error(`{failed} spec(s) failed`, 0) end"]
        runner = out / runner_rel
        runner.write_text("\n".join(lines) + "\n", encoding="utf-8")
    proc = subprocess.run([str(RUN), str(runner)], capture_output=True, text=True, encoding="utf-8", cwd=str(out))
    print((proc.stdout + proc.stderr).rstrip())
    ok = proc.returncode == 0 and not problems
    n_core = sum(1 for _, r, _ in listed if r.parts[0] == "tests" and r.name.endswith(".spec.luau"))
    n_tk = sum(1 for _, r, _ in listed if r.parts[0] == "src" and "TableKit" in r.parts)
    n_sk = sum(1 for _, r, _ in listed if r.parts[0] == "src" and "SimKit" in r.parts)
    n_sim = len(listed) - n_core - n_tk - n_sk
    extra = f" + {len(game_specs)} game spec(s)" if game_specs else ""
    print(f"[test] {'green' if ok else 'FAILED'}: tests/run.luau lists {n_core} core + {n_tk} TableKit + {n_sk} SimKit specs + {n_sim} sim(s){extra}")
    return 0 if ok else 1


def builders() -> int:
    files = collect()
    out = BUILD / "builders"
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    shutil.copy(KIT / HARNESS / "fake_studio.luau", out / "fake_studio.luau")
    named: dict[str, Path] = {}
    for rel, src in files.items():
        if rel.parts[0] == "builders":
            named[rel.relative_to("builders").as_posix().replace("/", "__")[: -len(".luau")]] = src
    order = []
    for base in BUILDER_ORDER:
        for key in named:
            if key.split("__")[-1] == base and not key.startswith("game__"):
                order.append(key)
    order += sorted(k for k in named if k not in order and not k.startswith("game__") and k.split("__")[-1] != "99_preview")
    order += sorted(k for k in named if k.startswith("game__"))
    header = 'local __F = require("./fake_studio")\nlocal ' + ", ".join(FAKE_GLOBALS) + " = " + ", ".join(
        f"__F.env.{g}" for g in FAKE_GLOBALS) + "\n"
    for key in order:
        text = named[key].read_text(encoding="utf-8")
        for run in (1, 2):
            (out / f"run_{key}_{run}.luau").write_text(header + text, encoding="utf-8")
    # Census = every instance the builders own. ServerStorage.UIBackup is excluded: builders keep ONE backup per
    # replaced screen there by design (tools/vision/ui_spec_to_builder.py backs up its own previous build).
    lines = ['local F = require("./fake_studio")', "local bad = 0", "local census = {}",
             "local function owned(): number",
             '\tlocal backups = F.env.game:GetService("ServerStorage"):FindFirstChild("UIBackup")',
             "\treturn F.census() - (if backups then #backups:GetDescendants() + 1 else 0)",
             "end"]
    for run in (1, 2):
        for key in order:
            label = key.replace("__", "/")
            lines.append(
                f'do local before = F.created() local ok, msg = pcall(function() return require("./run_{key}_{run}") end) '
                f'local made = F.created() - before '
                f'if not ok then bad += 1 print("FAIL {label} (pass {run}): " .. tostring(msg)) '
                f'elseif made > {MAX_INSTANCES} then bad += 1 print("FAIL {label}: " .. made .. " instances > {MAX_INSTANCES}") '
                f'else print(("ok   %-28s pass {run}: %4d instances  %s"):format("{label}", made, tostring(msg))) end end'
            )
        lines.append(f"census[{run}] = owned()")
    lines.append('print(("census after pass 1: %d, after pass 2: %d"):format(census[1], census[2]))')
    lines.append('if census[1] ~= census[2] then bad += 1 print("FAIL: re-running the builders changed the instance count (not idempotent)") end')
    lines.append('if bad > 0 then error(bad .. " builder problem(s)") end')
    (out / "__run_builders.luau").write_text("\n".join(lines), encoding="utf-8")
    proc = subprocess.run([str(RUN), "__run_builders.luau"], cwd=out, capture_output=True, text=True, encoding="utf-8")
    print((proc.stdout + proc.stderr).rstrip())
    ok = proc.returncode == 0
    print(f"[builders] {'green' if ok else 'FAILED'}: {len(order)} builders executed twice in builders/tools/fake_studio.luau")
    return 0 if ok else 1


def boot() -> int:
    """Main.server / Main.client ORDER <-> modules (what Shared/Boot warns about in Studio, checked here first)."""
    files = collect()
    problems: list[str] = []
    sides = [("src/ServerScriptService/Main.server.luau", "src/ServerScriptService/Services"),
             ("src/StarterPlayer/StarterPlayerScripts/Main.client.luau", "src/StarterPlayer/StarterPlayerScripts/Controllers")]
    summary = []
    for main_rel, folder in sides:
        main = files.get(Path(main_rel))
        if main is None:
            problems.append(f"{main_rel}: missing")
            continue
        text = main.read_text(encoding="utf-8")
        m = re.search(r"local ORDER = \{(.*?)\n\}", text, re.S)
        if not m:
            problems.append(f"{main_rel}: no ORDER table")
            continue
        entries = re.findall(r'^\s*"([\w/]+)"', m.group(1), re.M)
        for entry in entries:
            if Path(folder) / f"{entry}.luau" not in files:
                problems.append(f"{main_rel}: ORDER entry {entry!r} has no module {folder}/{entry}.luau")
        direct = sorted(rel.name[: -len(".luau")] for rel in files
                        if rel.parent == Path(folder) and rel.name.endswith(".luau") and ".spec." not in rel.name)
        for name in direct:
            if name not in entries:
                problems.append(f"{folder}/{name}.luau is not in {main_rel} ORDER (Boot warns; add it in the same commit)")
        if len(set(entries)) != len(entries):
            problems.append(f"{main_rel}: duplicate ORDER entries")
        summary.append(f"{Path(main_rel).name} {len(entries)} entries")
    for p in problems:
        print(p)
    print(f"[boot] {'green' if not problems else 'FAILED'}: " + ", ".join(summary))
    return 0 if not problems else 1


def dependency_order() -> list[str]:
    """kit/src files (paths relative to src/) with every file after the files it requires; Main scripts last."""
    files = [rel for rel in collect() if rel.parts[0] == "src"]
    sources = collect()
    index = {studio_path(rel): rel for rel in files}
    deps: dict[Path, set[Path]] = {}
    for rel in files:
        text = sources[rel].read_text(encoding="utf-8")
        here = studio_path(rel)
        aliases: dict[str, str] = {}
        for line in text.splitlines():
            lm = LOCAL_RE.match(line)
            if lm and "require(" not in lm.group(2):
                value = eval_path(lm.group(2), aliases, here)
                if value is not None:
                    aliases[lm.group(1)] = value
        found: set[Path] = set()
        for _, _, arg in find_requires(text):
            target = index.get(eval_path(arg, aliases, here) or "")
            if target is not None and target != rel:
                found.add(target)
        deps[rel] = found
    ordered: list[Path] = []
    state: dict[Path, int] = {}

    def visit(node: Path):
        if state.get(node) == 2:
            return
        if state.get(node) == 1:
            return  # cycle: Luau would fail at require time too; keep going
        state[node] = 1
        for dep in sorted(deps[node]):
            visit(dep)
        state[node] = 2
        ordered.append(node)

    mains = [rel for rel in files if rel.name.startswith("Main.")]
    for rel in sorted(files):
        if rel not in mains:
            visit(rel)
    ordered += sorted(mains)
    return [Path(*rel.parts[1:]).as_posix() for rel in ordered]


def main() -> int:
    skip = {"--game"}
    args = []
    it = iter(sys.argv[1:])
    for a in it:
        if a in skip:
            next(it, None)
            continue
        if not a.startswith("--"):
            args.append(a)
    what = args[0] if args else "all"
    if GAME is not None and not GAME.exists():
        print(f"--game: no such folder {GAME}")
        return 2
    if what == "order":
        paths = dependency_order()
        if "--lua" in sys.argv:
            print("\n".join(["local FILES = {"] + [f'\t"{p}",' for p in paths] + ["}"]))
        else:
            print("\n".join(paths))
        return 0
    if "--solver=old" in sys.argv:
        solvers = ["old"]
    elif "--solver=new" in sys.argv or "--quick" in sys.argv:
        solvers = ["new"]
    else:
        solvers = ["new", "old"]
    results: list[tuple[str, int]] = []
    if what in ("all", "analyze"):
        for solver in solvers:
            results.append((f"analyze/{solver}", analyze(solver)))
    if what in ("all", "boot"):
        results.append(("boot", boot()))
    if what in ("all", "test"):
        results.append(("test", test()))
    if what in ("all", "builders"):
        results.append(("builders", builders()))
    if not results:
        print(f"unknown command {what!r} (all | analyze | test | builders | boot | order)")
        return 2
    target = f"kit + {GAME.relative_to(REPO).as_posix() if GAME.is_relative_to(REPO) else GAME}" if GAME else "kit"
    verdict = "GREEN" if all(code == 0 for _, code in results) else "RED"
    print(f"[check] {target}: {verdict} (" + ", ".join(f"{n} {'ok' if c == 0 else 'FAILED'}" for n, c in results) + ")")
    return 0 if verdict == "GREEN" else 1


if __name__ == "__main__":
    sys.exit(main())
