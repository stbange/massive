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
