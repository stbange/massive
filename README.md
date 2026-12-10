[Play Massive](https://stbange.github.io/massive/)

# Massive

A retro 3D action dungeon crawler set in an endless, seeded world. Pursue the raiders who struck your farm along a four-chapter campaign, or leave the road to explore ruined cloisters, vaults and warrens. The isometric camera pulls back as your power grows.

## Play

The red Life globe and blue Focus globe flank the skill belt. Sword and Spell show their mastery rank and progress toward the next one. A dark sweep shows recovery, and a dimmed spell shows insufficient Focus. Hover over a foe or tap it to highlight it and see its name and remaining health. The area map shows the actual rooms, roads and crossings, with nearby enemies and story objectives.

| Action | Keyboard and mouse | Gamepad | WebXR |
| --- | --- | --- | --- |
| Move | Left-click a destination, or use WASD / arrows | Left stick | Left stick |
| Sword | Left-click a foe to approach and strike. Hold to repeat. Use 1 or Enter to swing in place | West face button | Right trigger |
| Spell | Right click, Q or 2 | Right shoulder | Left trigger |
| Dodge | Space or Shift | South face button | Right grip or primary face button |
| Interact | E or click a cleared story marker | East face button | Left grip or primary face button |
| Area map | M or click the minimap | Back / Select | — |

Manual movement and dodging cancel a mouse order. On mobile web, move with the stick and tap an enemy to use the selected Sword or Spell. Tap an attack button and then the ground to force one attack. **Map** opens the area map. Press H or use the browser's **Menu** button to pause and open the field guide.

Clear a story site and interact at its gold marker to advance the objective. Follow the gold sparks to walk to the next site. At the tollhouse, the two markers offer different choices. You can explore in any direction from the farm and keep walking after the ending.

The world grows in 144-meter chunks. Each generated dungeon chunk has nine connected chambers, branching passages and entrances that meet its neighbors. Crossing into a new chunk saves a travel checkpoint. Returning restores its layout and the roaming enemies you defeated stay cleared. Press R twice or open **Menu → New seed** and confirm to begin a different campaign.

## Encounters and treasure

Each procedural dungeon chunk contains **36–45 enemies** spread across nine rooms. Story landmarks have four additional guard posts. Packs combine frontline fighters with specialists. A knifeman circles your flank, a pikeman commits to a straight thrust, and a sapper marks the ground before the blast. Bonecallers and cantors can heal a wounded ally during an interruptible channel. The Barrow Bell Ogre and Glasshorn Colossus bring these tactics to the larger voxel enemies. On quiet stretches, patrols intercept your route and signal their arrival.

Every defeated enemy leaves crowns and supplies. Three coffers per chunk hold larger rewards. Walk near a coffer to open it and near the spilled loot to collect it. Iron edges strengthen swords, ember seals strengthen spells, and grave wards reduce incoming damage. The strongest piece of each type equips automatically. Use an opened coffer to spend 12 crowns and refill Life and Focus.

Layered ash fog parts around what the hero can see. The map remembers explored ground and discovered coffers. Enemies stay visible and targetable only while in sight. Your purse, equipment, uncollected loot and explored terrain persist for each campaign seed.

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

- `game/scripts/content.lua` defines chapter palettes, story motives and enemies. `campaign.lua` connects the story sites, `chunks.lua` generates the dungeon layouts, and `stream.lua` loads terrain and encounters as the hero moves.
- `content.lua` defines pack roles and variant art. `encounters.lua` controls travel pacing, `spoils.lua` handles drops and coffers, and `sight.lua` tracks exploration. `tools/draw_encounters.py` rebuilds the external warband and loot art.
- `game/scripts/hud.lua` lays out the combat interface. `tools/draw_hud.py` rebuilds its external atlas using Pillow and the fonts in `web/fonts/`.
- `game/assets/` contains the sprite atlas, textures, OBJ props, articulated voxel parts and WAV sounds. Content edits take effect when the game restarts. Web distributables use `manifest.json` to fetch the external files.
- `game/saves/` contains two alternating campaign checkpoints and a small record for each chunk with defeated roaming enemies. Back up the folder to keep a native campaign.
- `openspec/` tracks requirements and acceptance scenarios. Ponytail and engine skills are wired through `.agents/skills/`.

## Check the build

```sh
openspec validate --all --strict
python3 tests/coverage_lua.py
python3 build-engine/.agents/skills/engine-conformity-check/scripts/check_conformity.py --strict game
python3 tests/run_game.py build-native/engine
```

GitHub Actions checks C and Lua coverage, dungeon connectivity, four complete campaigns, crowd combat, three measured out-and-back patrol routes, click-to-move across a ford and long-distance streaming. The Chromium game test exercises WebGL2, mouse targeting, the combat HUD, the area map, pause, mobile attacks, travel checkpoints and a simulated XR session.

## Licenses

Massive code is MIT. Original art and sounds are CC BY 4.0. Distributions carry editor credits and the upstream engine's third-party notices. [Asset credits](game/assets/CREDITS.txt)
