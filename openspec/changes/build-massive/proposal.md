## Why

Massive makes the jump from defending a farm to fighting across a battlefield visible at one camera scale. A seeded farm attack gives each campaign a personal objective and carries its outcome through the enemy tiers.

## What Changes

- Build a four-chapter single-player action dungeon crawler with a checkpoint campaign and use-based sword and spell advancement.
- Present a distant isometric battlefield, lit 3D terrain, animated character sprites, articulated voxel giants and a low-resolution render.
- Ship the C11 SDL3/OpenGL runtime with external Lua and art, with native packages and a touch-enabled WebGL2 and WebXR build.
- Require engine conformity, automated gameplay, and independently measured unit coverage. Deploy the first chapter and subsequent campaign updates from `main` through GitHub Pages.

## Capabilities

### New Capabilities

- `combat` covers action input, enemy behavior and mastery.
- `campaign` covers seeded chapters and checkpoints.
- `presentation` covers the camera, actors, lighting and input surfaces.
- `release` covers the runtime contract, testing, licensing and deployment.

## Impact

The project tracks the upstream engine as a pinned submodule. The build prepares a downstream copy for the orthographic camera and the Lua bindings Massive needs. Packages carry scripts, scenes, art, sound and attribution as separate files.
