## ADDED Requirements

### Requirement: Distant isometric scenes
The flat-screen game SHALL use a fixed-angle orthographic camera with a wider opening and larger spans as power grows. Human-sized and smaller actors SHALL use animated directional sprites. Larger monsters SHALL use articulated animated voxels. Lighting, shadows, fog, smoke, fire and water SHALL render through a low-resolution scene lens with muted gothic materials and warm environmental light.

#### Scenario: Fight across the ford
- **WHEN** the hero crosses the bridge or fights a giant
- **THEN** the default frame shows the route, the nearby threat and its attack cue at a stable angle. Its span SHALL widen at chapter and mastery milestones

### Requirement: Adapted web controls
The web build SHALL show touch movement, aim, attack, spell, dodge and interaction on touch-screen devices and offer seated diorama play through supported WebXR sessions.

#### Scenario: Play on a phone
- **WHEN** a touch device opens the game
- **THEN** the player can move, aim and use all five combat and interaction actions with touch

#### Scenario: Enter and leave VR
- **WHEN** a compatible headset starts and ends an immersive session
- **THEN** the same campaign can be played from the diorama and returned to the flat view
