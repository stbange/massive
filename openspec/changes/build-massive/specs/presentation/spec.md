## ADDED Requirements

### Requirement: Distant isometric scenes
The flat-screen game SHALL use a fixed-angle orthographic camera with a wider opening and larger spans as power grows. Human-sized and smaller actors SHALL use animated directional sprites. Larger monsters SHALL use articulated animated voxels. Lighting, shadows, fog, smoke, fire and water SHALL render through a low-resolution scene lens with muted gothic materials and warm environmental light.

#### Scenario: Fight across the ford
- **WHEN** the hero crosses the bridge or fights a giant
- **THEN** the default frame shows the route, the nearby threat and its attack cue at a stable angle. Its span SHALL widen at chapter and mastery milestones

### Requirement: Adapted web controls
The web build SHALL show touch movement, primary attack selection, dodge and interaction on touch-screen devices and offer seated diorama play through supported WebXR sessions. Touch combat SHALL resolve target taps with automatic facing.

#### Scenario: Play on a phone
- **WHEN** a touch device opens the game
- **THEN** the player can move, select Sword or Spell, dodge and interact using touch controls
- **AND** Sword is selected at the start of the session

#### Scenario: Choose a primary attack
- **WHEN** the player taps Sword or Spell
- **THEN** that attack is selected for future enemy taps and armed for the next tap on the field

#### Scenario: Tap an enemy
- **WHEN** the player taps a living enemy with a primary attack selected
- **THEN** the hero faces the enemy and attempts the selected attack once using its ordinary combat rules

#### Scenario: Tap an empty spot
- **WHEN** the player taps empty ground with an attack armed by its button
- **THEN** the hero attempts the attack toward that spot once and consumes the armed state
- **AND** an ordinary tap on empty ground leaves combat idle

#### Scenario: Enter and leave VR
- **WHEN** a compatible headset starts and ends an immersive session
- **THEN** the same campaign can be played from the diorama and returned to the flat view

### Requirement: Gothic combat interface
The game SHALL present Life and Focus as labeled, live resource globes, show actionable skills and their availability, and distinguish the current objective from the health of a targeted foe. Native and browser builds SHALL load the interface art from the game folder.

#### Scenario: Read a fight
- **WHEN** a hero takes damage, spends Focus, dodges, or practices a skill
- **THEN** the globes, cooldowns and mastery indicators reflect the gameplay values
- **AND** a targeted living enemy shows its name and remaining health

#### Scenario: Issue a mouse command
- **WHEN** a desktop player clicks reachable ground or a living enemy
- **THEN** the hero walks to the destination or approaches and strikes the target
- **AND** manual movement or a dodge cancels the command

#### Scenario: Use a smaller screen
- **WHEN** touch controls are active
- **THEN** the resource display leaves room for movement, readable primary-attack selection, dodge and interaction
- **AND** tapping a control does not issue a field command

#### Scenario: Consult the area map
- **WHEN** a player opens the area map with M, the minimap, the gamepad Back button or the mobile Map control
- **THEN** it shows nearby foes, the hero and story markers on the current chunk's generated passages or authored roads, walls and crossings
- **AND** closing the map returns to the same scene

### Requirement: Animated fog of war
Unexplored terrain SHALL be concealed by textured world-space fog. Fog SHALL dissolve as the hero gains sight of the terrain. Previously discovered areas SHALL remain recognizable on the map across chunk eviction, checkpoints and browser reloads.

#### Scenario: Approach a new chamber
- **WHEN** a moving hero gains line of sight around a corner
- **THEN** layered wisps recede over time to reveal the chamber
- **AND** enemies outside sight cannot be picked, tracked or read on the area map

#### Scenario: Look back or enter XR
- **WHEN** a hero leaves a previously seen area or looks at it through the two headset views
- **THEN** discovered ground outside sight is dimmed, with fog anchored to the same world location in both eyes
