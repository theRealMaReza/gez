#!/usr/bin/env python3
"""Phase 19: compare the monthly lockstep checksums printed on each platform.

Usage: compare_lockstep.py FILE [FILE ...]

Each file holds lines "LOCKSTEP <step> <date> <combined> <part> <part> ..."
from LockstepLongTests.testPrintLockstepFingerprints. All files must agree
line by line. On the first disagreement this prints the date and the name of
the first differing part (the same names as WorldChecksum.partNames) and
exits 1, so the CI job fails with a plain answer instead of a wall of hashes.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "Packages/GezCore/Sources/GezCore/Multiplayer/WorldChecksum.swift"


def part_names():
    text = SRC.read_text()
    block = re.search(r"partNames = \[(.*?)\]", text, re.S).group(1)
    return re.findall(r'"([^"]+)"', block)


def load(path):
    rows = []
    for line in Path(path).read_text().splitlines():
        if line.startswith("LOCKSTEP "):
            # LOCKSTEP <step> <year-month-day> <combined> <part> <part> ...
            f = line.split()
            if len(f) >= 5:
                rows.append((int(f[1]), f[2], f[3], f[4:]))
    return rows


def main(paths):
    names = part_names()
    files = [(p, load(p)) for p in paths if Path(p).exists()]
    files = [(p, r) for p, r in files if r]
    if len(files) < 2:
        print(f"Only {len(files)} printout(s) to compare; nothing to check.")
        return 0
    base_path, base = files[0]
    ok = True
    for path, rows in files[1:]:
        n = min(len(base), len(rows))
        for i in range(n):
            a, b = base[i], rows[i]
            if a[2] != b[2] or a[0] != b[0]:
                part = next((names[k] if k < len(names) else f"part {k}"
                             for k in range(min(len(a[3]), len(b[3]))) if a[3][k] != b[3][k]), "step numbers")
                print(f"DESYNC: {Path(path).name} differs from {Path(base_path).name} "
                      f"on {a[1]} (step {a[0]}): first in {part}.")
                ok = False
                break
        else:
            if len(base) != len(rows):
                print(f"DESYNC: {Path(path).name} has {len(rows)} months, {Path(base_path).name} has {len(base)}.")
                ok = False
            else:
                print(f"same: {Path(path).name} matches {Path(base_path).name} for all {n} months "
                      f"(to {a[1] if n else '-'}).")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
