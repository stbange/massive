#!/usr/bin/env python3
"""Package the pinned runtime and Massive's external files for native or Web."""

import argparse
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]


def copy_game(destination):
    shutil.copytree(ROOT / 'game', destination, dirs_exist_ok=True,
                    ignore=shutil.ignore_patterns('saves', 'user_saves', 'tests', '__pycache__'))


def package(engine, runner, dest, web):
    dest.mkdir(parents=True, exist_ok=True)
    files = []
    for relative in ('shaders', 'lua/eng', 'assets/shared/fonts'):
        shutil.copytree(engine / relative, dest / relative, dirs_exist_ok=True)
        files += [p.relative_to(dest).as_posix() for p in (dest / relative).rglob('*') if p.is_file()]
    for name in ('LICENSE', 'THIRD_PARTY_NOTICES.md'):
        shutil.copyfile(engine / name, dest / ('ENGINE_' + name))
    shutil.copyfile(ROOT / 'LICENSE', dest / 'LICENSE')
    shutil.copyfile(ROOT / 'game/assets/CREDITS.txt', dest / 'credits.txt')
    if web:
        for name in ('engine.js', 'engine.wasm'):
            shutil.copyfile(runner / name, dest / name)
        shutil.copytree(ROOT / 'web', dest, dirs_exist_ok=True)
        game = dest / 'games/massive'
        copy_game(game)
        files += [p.relative_to(dest).as_posix() for p in game.rglob('*') if p.is_file() and 'saves' not in p.parts]
        (dest / 'manifest.json').write_text(json.dumps({'files': sorted(files)}, indent=2) + '\n')
        (dest / '.nojekyll').touch()
    else:
        name = 'massive.exe' if runner.suffix == '.exe' else 'massive'
        shutil.copy2(runner, dest / name)
        shutil.copyfile(ROOT / 'README.md', dest / 'README.md')
        copy_game(dest / 'game')


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('--engine', type=Path, default=ROOT / 'build-engine')
    args.add_argument('--runner', type=Path, required=True)
    args.add_argument('--out', type=Path, required=True)
    args.add_argument('--web', action='store_true')
    ns = args.parse_args()
    package(ns.engine, ns.runner, ns.out, ns.web)


if __name__ == '__main__':
    main()
