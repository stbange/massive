#!/usr/bin/env python3
"""Prepare Massive's engine source without writing into the pinned submodule."""

import argparse
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--destination", default="build-engine")
    args = parser.parse_args()
    destination = (ROOT / args.destination).resolve()
    if destination.parent != ROOT or not destination.name.startswith("build-"):
        parser.error("The destination must be a build-* directory at the repository root")
    source = ROOT / "engine"
    if not (source / "CMakeLists.txt").is_file():
        parser.error("Initialize the engine submodule first")
    if destination.exists():
        parser.error(f"{destination.name} already exists. Use a fresh build directory.")
    shutil.copytree(source, destination, ignore=shutil.ignore_patterns(".git", "build", "build-*"))
    patch = (ROOT / "native/massive-engine.patch").read_text(encoding="utf-8")
    for line in patch.splitlines():
        if line.startswith("--- a/"):
            path = destination / line[6:]
            original = path.read_bytes()
            if b"\r\n" in original:
                path.write_bytes(original.replace(b"\r\n", b"\n"))
    subprocess.run(["git", "apply", "--directory=" + destination.name, "-"],
                   input=patch.encode("utf-8"), cwd=ROOT, check=True)
    shutil.copyfile(ROOT / "native/massive_view.c", destination / "src/massive_view.c")
    shutil.copyfile(ROOT / "native/veil.frag", destination / "shaders/veil.frag")


if __name__ == "__main__":
    main()
