[Play Massive](https://stbange.github.io/massive/)

# Massive

A four-chapter retro 3D action dungeon crawler. Pursue the raiders who struck your farm, practice swordplay or spellcasting, then carry your choices from the orc crossing to the gate beyond the Horn Vaults. The orthographic camera keeps a steep fixed angle and pulls back as your power grows.

## Play

| Action | Keyboard and mouse | Gamepad | WebXR |
| --- | --- | --- | --- |
| Move and aim | WASD or arrows and mouse | Left and right sticks | Left and right sticks |
| Sword | Left click or Enter | West face button | Right trigger |
| Spell | Right click or Q | Right shoulder | Left trigger |
| Dodge | Space or Shift | South face button | Right grip or primary face button |
| Interact | E | East face button | Left grip or primary face button |

On mobile web, use the movement stick and tap an enemy to attack with the selected Sword or Spell. Sword is selected at the start. Tap an attack button and then the ground to use that attack once in that direction. In the first chapter, interact at an exit after clearing the area. At the tollhouse, choose the left or right objective marker to decide where the pursuit leads. Checkpoints save at area transitions. Press R twice or use **New seed** twice to begin a different campaign.

## Native and web builds

Initialize the pinned engine and prepare Massive's additions. CMake builds the C11 SDL3 and OpenGL runtime.

```sh
git submodule update --init --recursive
python3 tools/prepare_engine.py
cmake -S build-engine -B build-native -DCMAKE_BUILD_TYPE=Release -DENG_BUILD_TESTS=OFF
cmake --build build-native --config Release --parallel
./build-native/engine --repo-root build-engine --game game
```

On Windows with the default Visual Studio generator use `build-native/Release/engine.exe`. Linux build dependencies are listed in the [engine installation guide](https://github.com/stbange/engine/blob/main/install.md).

Package a native download with `python3 tools/package.py --runner build-native/engine --out dist-native`. From a packaged copy, launch `massive` or `massive.exe`. The executable looks for the adjacent `game/` folder. Add `--seed 42` for a reproducible fresh campaign in a package without a checkpoint.

For Web and WebXR, activate Emscripten 4.0.23 and run:

```sh
emcmake cmake -S build-engine -B build-web -DCMAKE_BUILD_TYPE=Release
cmake --build build-web --parallel
python3 tools/package.py --runner build-web --web --out dist
python3 -m http.server 3000 --directory dist
```

The web build loads assets relative to its page and stores checkpoints in IndexedDB. A supported WebXR browser uses **Enter VR** over HTTPS or localhost. The GitHub Actions workflow publishes only from `main` and uploads native packages under its run artifacts.

## Edit the game

- `game/scripts/content.lua` defines chapter palettes, story motives, enemies and their attacks. `campaign.lua` connects the rooms and choices.
- `game/assets/` contains the sprite atlas, textures, OBJ props, articulated voxel parts and WAV sounds. Content edits take effect when the game restarts. Web distributables use `manifest.json` to fetch the external files.
- `game/saves/` contains two alternating checkpoint slots. Back up the folder to keep a native campaign.
- `openspec/` tracks requirements and acceptance scenarios. Ponytail and engine skills are wired through `.agents/skills/`.

## Check the build

```sh
openspec validate --all --strict
python3 tests/coverage_lua.py
python3 build-engine/.agents/skills/engine-conformity-check/scripts/check_conformity.py --strict game
python3 tests/run_game.py build-native/engine
```

The CI workflow runs the C projection unit, Lua 5.1 unit line coverage, engine coverage, four full campaign playtests, including sword-only and spell-only routes, a crowd stress test, and a Chromium smoke test. The browser test exercises WebGL2, touch input, save restoration and a simulated XR session.

## Licenses

Massive code is MIT. Original art and sounds are CC BY 4.0. Distributions carry editor credits and the upstream engine's third-party notices. [Asset credits](game/assets/CREDITS.txt)
