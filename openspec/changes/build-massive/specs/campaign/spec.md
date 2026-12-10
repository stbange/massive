## ADDED Requirements

### Requirement: Seeded farm crisis and four chapters
A campaign SHALL begin on a farm attacked by humans. The seed SHALL choose a motive and reproducible layout. Humans, orcs, minotaurs and demons SHALL define successive chapters with their own enemies, objectives and areas.

#### Scenario: Repeat an opening seed
- **WHEN** two campaigns start from the same seed
- **THEN** the opening threat, objective and generated route match

#### Scenario: Choose whom to follow
- **WHEN** the farmboy secures the immediate loss or follows the convoy in the first chapter
- **THEN** the choice determines a playable route in the orc chapter and affects the ending

### Requirement: Checkpoint campaign
The runtime SHALL preserve the seed, practice, chapter, area, and choices on disk or in browser storage and restore them on continue.

#### Scenario: Return after defeat
- **WHEN** the hero falls and uses the continue action
- **THEN** the last checkpoint restores the campaign with its saved seed, upgrades and quest flags

### Requirement: Continuous procedural world
The world SHALL extend in every horizontal direction. The seed and signed chunk coordinates SHALL determine rooms, corridors, entrances and roaming encounters. Adjacent chunks SHALL share traversable entrances. The engine SHALL keep a bounded neighborhood resident and preserve stable geometry on return.

#### Scenario: Cross a boundary while playing
- **WHEN** a player walks or dodges across a chunk edge
- **THEN** movement, combat and the camera continue in the same scene, neighboring terrain is already available, and lighting and fog blend when the region changes

#### Scenario: Retrace a long journey
- **WHEN** a player returns to an evicted chunk
- **THEN** its paths reconnect at the same locations and previously defeated roaming enemies stay cleared

#### Scenario: Follow or leave the story road
- **WHEN** a story objective advances
- **THEN** the next site can be reached on foot, the hero stays at the completed objective, and exploration continues after the ending

#### Scenario: Continue an expedition
- **WHEN** a campaign resumes from a travel checkpoint or an older area checkpoint
- **THEN** it restores the saved world position or places the player at the corresponding story site for an older checkpoint

### Requirement: Enemy spoils and treasure
Defeated enemies SHALL leave collectible rewards. Each generated dungeon chunk and story site SHALL contain treasure coffers. The hero SHALL carry crowns and the best earned blade, ward and seal bonuses between sessions.

#### Scenario: Collect a coffer or a fallen enemy's spoils
- **WHEN** the player approaches a coffer or an accessible dropped pile
- **THEN** the coffer opens or the rewards are collected, the hero sees what was found, and applicable resources and equipment update
- **AND** returning to the site or resuming a checkpoint cannot pay the same reward twice

#### Scenario: Restock on the road
- **WHEN** a hero uses an opened coffer while short of Life or Focus and has at least twelve crowns
- **THEN** the coffer restores both resources and deducts twelve crowns
