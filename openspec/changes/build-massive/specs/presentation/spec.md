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
