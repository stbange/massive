#!/usr/bin/env python3
"""Run seeded playtests with isolated checkpoint folders."""

import argparse
import re
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('runner', type=Path)
    parser.add_argument('--engine', type=Path, default=ROOT / 'build-engine')
    parser.add_argument('--quick', action='store_true')
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix='massive-playtest-') as tmp:
        base = [str(args.runner.resolve()), '--repo-root', str(args.engine.resolve()), '--headless']
        tests = [(42, ['--doctor', '--fuzz-seeds', '3']),
                 (42, ['--test', 'tests/playtest.lua', '--max-frames', '300'])]
        if not args.quick:
            tests += [(seed, ['--test', 'tests/campaign.lua', '--max-frames', '60000']) for seed in (42,43,44,45)]
            tests.append((662047, ['--test', 'tests/weapon_loot.lua', '--max-frames', '400']))
            tests.append((42, ['--test', 'tests/armory.lua', '--max-frames', '430']))
            tests.append((42, ['--test', 'tests/grimoires.lua', '--max-frames', '420']))
            tests.append((42, ['--test', 'tests/library.lua', '--max-frames', '7550']))
            tests.append((42, ['--test', 'tests/stress.lua', '--max-frames', '90']))
            tests.append((42, ['--test', 'tests/interface.lua', '--max-frames', '1850']))
            tests += [(seed, ['--test', 'tests/pace.lua', '--max-frames', '4900']) for seed in (42,43,59)]
            tests.append((42, ['--test', 'tests/streaming.lua', '--max-frames', '2800']))
        for i, (seed, flags) in enumerate(tests):
            target = Path(tmp) / str(i)
            shutil.copytree(ROOT / 'game', target, ignore=shutil.ignore_patterns('saves', 'user_saves'))
            subprocess.run([*base, '--game', str(target), '--seed', str(seed), *flags], check=True, timeout=360)
            if 'tests/pace.lua' in flags:
                report = (target / 'saves/pace-report.engb').read_bytes()
                measured = re.search(rb'PACE seed [^\x00]+? s', report)
                assert measured, 'Missing measured encounter interval'
                print(measured[0].decode(), flush=True)


if __name__ == '__main__':
    main()
