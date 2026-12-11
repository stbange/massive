## Context

The pinned engine supplies C11, SDL3, OpenGL/WebGL2, Lua 5.1, collision, seeded randomness, voxel meshing, sprites, and WebXR. Its flat view is perspective. Its native Lua coverage hook reports only engine library scripts. Massive needs a flat orthographic camera and independently instrumented first-party Lua tests.

## Goals / Non-Goals

Deliver a four-chapter offline campaign, opening variations with consequences, action combat that gains reach and power with practice, and a single presentation that adapts to mouse, gamepad, touch and XR.

## Decisions

- Use −45 degrees of yaw and approximately 48 degrees of downward pitch. Ease the orthographic vertical span between 46, 54, 64 and 76 meters as campaign and mastery tiers rise. The road recedes toward the upper left. Use cool slate, desaturated materials and warm firelight. XR uses the headset's stereo projections on a seated diorama rig. Native and browser world aiming share the camera transform.
- Compose each chapter from a seeded outdoor approach and a connected keep or vault, with an authored progression spine, generated route details and authored encounter patterns. The chapter-one choice changes the crossing in chapter two and the resolution later in the campaign.
- Place the eight story sites along a continuous road. Derive each 144 m chunk and its shared entrances from the campaign seed and coordinates. Carve rooms and corridors into a grid and use the same voxel data for walls and collision. Stream neighboring chunks ahead of travel, recycle their mesh and collision slots, and move the engine origin near the hero on long journeys.
- Save travel position, seed, chapter, area, mastery and active quest progress in two alternating checkpoints. On defeat, restore the latest valid checkpoint. Older saves resume at their story site. Store defeated roaming enemies separately by chunk and seed.
- On mobile web, Sword is the initial primary attack. The Sword and Spell buttons select their attack and arm one ground tap. Enemy taps use the selected attack and the same camera projection as the rendered scene. Attack range, cooldown and focus use the shared combat rules.
- Draw an original brass-and-iron combat belt from a single external atlas at display resolution. The map uses the same chunk layout and story landmarks as the world. Mouse commands pathfind across collision geometry, while the touch layout keeps the stick and single-tap attacks. Both display the same resources and skill mastery.
- Run an engine-pinned build prepared in a disposable directory. Gameplay, level palettes, enemy definitions, sprite atlases, model files and audio live beside the runner. The browser fetches these files through a relative manifest and restores checkpoints from IndexedDB.
- Validate combat, generation and save logic with Lua 5.1 unit line instrumentation. Exercise C projection and picking with a native test. Run upstream coverage independently and play the campaign with injected engine actions.

- Preserve the original roaming encounter IDs while adding the other room packs. Use actual walking time, short clear approach rays and a wind-up to place intercepts. Cap simultaneous hostile attacks to leave openings in dense crowds.
- Track discovery in a 24-by-24 bit grid per chunk. Stream two consecutive visibility samples to a small GPU texture and interpolate them at draw time. Draw the veil in each camera view before the low-resolution lens and the HUD.
- Store loose loot and opened coffers by campaign seed and chunk. Save the purse and its last paid source together. Finish that receipt before paying another source, including after a failed write or a reload.

## Weapon generation

A stable subtype ID identifies each of the 64 entries in the external Lua catalog. Each source seeds its own generator with the campaign seed, source ID and drop index. Exact rolled stats are persisted on the ground and in the armory. The existing purse receipt makes a weapon, crowns and supplies one pickup transaction. Older saves seed Blades proficiency from sword practice.

Resolve weapon geometry and projectile travel before rolling a full hit or graze. Share physical mastery across weapons, train each family from effective attack time, and apply the exponential mastery multiplier once. The armory pauses simulation and routes desktop, touch and XR selections to the same equipment commands.

## Risks / Trade-offs

- A far view reduces character pixels. Raise contrast through readable silhouettes, persistent ground marks, distinct attack shapes and native-resolution UI. Verify on desktop and a mobile viewport.
- Renderer depth linearization differs in orthographic projection. Keep the existing perspective behavior for XR and test water, shadows and smoke in a rendered scene.
- Physical-device frame targets depend on the laptop, phone and headset selected for acceptance. Software rendering verifies the pipeline and visuals.

## Grimoires

The external catalog preserves school and chapter order as stable spell IDs. Each seed's purse holds its book discoveries, independent school and spell practice, chosen forms and prepared spell. A cast carries its original parameters while its traps, statuses, servants and echoes resolve. Successful actions grant practice once. Presentation and input share the same Lua decisions on every platform. The library demonstration has a separate browser save directory.
