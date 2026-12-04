#!/usr/bin/env python3
"""Measure unit line coverage against the complete Lua 5.1 bytecode listing."""

import argparse
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
INSTRUCTION = re.compile(r'^\s*\d+\s+\[(\d+)\]\s+([A-Z]+)\b')


def executable_lines(path, compiler):
    listing = subprocess.check_output([compiler, '-p', '-l', str(path)], cwd=ROOT, text=True)
    source = path.read_text().splitlines()
    lines = set()
    for row in listing.splitlines():
        instruction = INSTRUCTION.match(row)
        if instruction is None:
            continue
        line, op = int(instruction[1]), instruction[2]
        # Lua emits an implicit return on a function's closing line.
        if line > 0 and not (op == 'RETURN' and source[line-1].strip() == 'end'):
            lines.add(line)
    return lines


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--lua', default='lua5.1')
    parser.add_argument('--luac', default='luac5.1')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='massive-coverage-') as tmp:
        report = Path(tmp) / 'lines.txt'
        subprocess.run([args.lua, 'tests/unit.lua', str(report)], cwd=ROOT, check=True)
        counts = {}
        for entry in report.read_text().splitlines():
            name, line = entry.rsplit(':', 1)
            counts.setdefault(name, set()).add(int(line))
    covered = total = 0
    for path in sorted((ROOT / 'game/scripts').rglob('*.lua')):
        relative = path.relative_to(ROOT).as_posix()
        eligible = executable_lines(path, args.luac)
        missing = sorted(eligible - counts.get(relative, set()))
        hits = len(eligible) - len(missing)
        covered += hits
        total += len(eligible)
        print(f'{relative:<35} {hits:3}/{len(eligible):3}  missed {missing}')
    percentage = 100.0 * covered / total
    print(f'Massive Lua unit line coverage: {percentage:.2f}% ({covered}/{total})')
    raise SystemExit(percentage < 95)


if __name__ == '__main__':
    main()
