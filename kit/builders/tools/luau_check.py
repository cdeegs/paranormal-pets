"""Shim: TableKit + builder checks now live in the ONE kit checker, kit/tools/check.py.

    python kit/builders/tools/luau_check.py [--no-old] [--only-specs] [--no-builders] [--keep]

maps to `python -I -X utf8 kit/tools/check.py` (strict analysis of core + TableKit + builders with the typed stubs in
kit/tests/stubs under the new and the old solver, every spec, every builder executed twice in tools/fake_studio.luau):
  --no-old       -> --solver=new
  --only-specs   -> check.py test
  --no-builders  -> analyze + boot + test, builders skipped
  --keep         -> ignored (check.py always keeps its build in kit/.build/)
Exit code = check.py's exit code.
"""
from __future__ import annotations

import pathlib
import subprocess
import sys

CHECK = pathlib.Path(__file__).resolve().parents[2] / "tools" / "check.py"


def main() -> int:
    argv = sys.argv[1:]
    solver = ["--solver=new"] if "--no-old" in argv else []
    if "--only-specs" in argv:
        runs = [["test"]]
    elif "--no-builders" in argv:
        runs = [["analyze", *solver], ["boot"], ["test"]]
    else:
        runs = [[*solver]] if solver else [[]]
    code = 0
    for extra in runs:
        code |= subprocess.call([sys.executable, "-I", "-X", "utf8", str(CHECK), *extra])
    return code


if __name__ == "__main__":
    sys.exit(main())
