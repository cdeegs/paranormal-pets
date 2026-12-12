"""Print length and a simple checksum (sum of bytes mod 1e9, LF line ends) for repo scripts, to compare with Studio.

Usage: python -I -X utf8 tools/sync/sums.py <path relative to src> [...]
Studio side: #Source and the same byte sum.
"""
import sys, pathlib

root = pathlib.Path(__file__).resolve().parents[2] / "games" / "paranormal-pets" / "src"
for rel in sys.argv[1:]:
    data = (root / rel).read_bytes().replace(b"\r\n", b"\n")
    print(rel, len(data), sum(data) % 1000000007)
