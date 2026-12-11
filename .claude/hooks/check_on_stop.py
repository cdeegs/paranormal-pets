"""Stop hook: run `kit/tools/check.py --quick` when Claude finishes a turn that changed Luau code.

Wired in .claude/settings.json. It never fails the turn by itself:
  - no Luau change since the last passing check -> skip
  - no luau-analyze binary (LUAU_BIN unset or wrong, e.g. on the Studio PC) -> skip with a note
  - check passes -> remember this state, done
  - check fails -> ask Claude (once) to fix it or explain why, with the tail of the output
"""
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path


def git(root: Path, *args: str) -> str:
    try:
        return subprocess.run(["git", *args], cwd=root, capture_output=True, text=True, timeout=30).stdout
    except Exception:
        return ""


def main() -> int:
    try:
        event = json.load(sys.stdin)
    except Exception:
        event = {}
    if event.get("stop_hook_active"):
        return 0  # we already asked once this turn; never loop

    root = Path(os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd()).resolve()
    check = root / "kit" / "tools" / "check.py"
    if not check.exists():
        return 0

    # State key: HEAD plus the uncommitted Luau diff and untracked Luau files.
    head = git(root, "rev-parse", "HEAD").strip()
    porcelain = [l for l in git(root, "status", "--porcelain").splitlines() if l.rstrip().endswith(".luau")]
    diff = git(root, "diff", "HEAD", "--", "*.luau") if porcelain else ""
    key = hashlib.sha256((head + "\n".join(porcelain) + diff).encode()).hexdigest()
    git_dir = git(root, "rev-parse", "--absolute-git-dir").strip()
    stamp = Path(git_dir) / "claude-check-passed" if git_dir else None
    if stamp and stamp.exists() and stamp.read_text().strip() == key:
        return 0

    luau_bin = Path(os.environ.get("LUAU_BIN", "D:/Buildpyramid/tools/luau"))
    exe = ".exe" if os.name == "nt" else ""
    if not (luau_bin / f"luau-analyze{exe}").exists():
        print(f"check hook skipped: no luau-analyze in {luau_bin} (set LUAU_BIN)", file=sys.stderr)
        return 0

    cmd = [sys.executable, "-I", "-X", "utf8", str(check), "--quick"]
    game = root / "games" / "paranormal-pets"
    if game.is_dir():
        cmd += ["--game", str(game)]
    try:
        run = subprocess.run(cmd, cwd=root, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=840)
    except subprocess.TimeoutExpired:
        print("check hook: check.py --quick timed out", file=sys.stderr)
        return 0

    if run.returncode == 0:
        if stamp:
            try:
                stamp.write_text(key)
            except OSError:
                pass
        return 0

    tail = "\n".join((run.stdout + run.stderr).splitlines()[-60:])
    reason = (
        "kit/tools/check.py --quick failed after this turn's Luau changes. Fix the errors below, "
        "or tell Charlie why they are expected, before finishing.\n\n" + tail
    )
    print(json.dumps({"decision": "block", "reason": reason}))
    return 0


if __name__ == "__main__":
    sys.exit(main())
