## ADDED Requirements

### Requirement: Immediate action combat
The game SHALL expose movement, a sword, a spell, a dodge and interaction through shared engine actions. Mouse, gamepad and XR controls SHALL provide independent aim. Mobile web taps SHALL determine the attack direction automatically.

#### Scenario: An enemy commits to a strike
- **WHEN** a hero is in range of an enemy's active hit and fails to evade it
- **THEN** the hit damages the hero and the enemy enters recovery

#### Scenario: The hero dodges during a hit
- **WHEN** a committed attack resolves during the hero's dodge window
- **THEN** the hero avoids damage and observes a dodge cooldown

### Requirement: Practice advances mastery
Successful attacks SHALL grant practice once per action to the skill used. Mastery SHALL widen the move set and scale combat power by tiers. Earlier enemies SHALL retain the stats of their authored tier.

#### Scenario: A spell hits several enemies
- **WHEN** a resolved spell hits multiple valid targets
- **THEN** the hero gains one spell practice credit and sword practice stays at its current value

### Requirement: Mixed warbands and travel pacing
Each procedural dungeon chunk SHALL populate all nine rooms with mixed frontline, pressure and support roles. Role silhouettes, wind-ups and recovery SHALL communicate how to counter an attack. While the living hero walks through playable terrain, an actionable hostile encounter SHALL occur within ten seconds of uninterrupted walking, including on cleared routes. A threat is actionable when it is visible and within fighting distance or has committed to an attack that can reach the hero.

#### Scenario: Backtrack along an emptied road
- **WHEN** a traveling hero leaves the last actionable enemy behind
- **THEN** a patrol intercepts a traversable part of the route before ten walking seconds have elapsed
- **AND** reinforcements give an arrival cue before attacking

#### Scenario: Read a specialist
- **WHEN** a sapper marks the hero's ground, a lancer sets its line, or a bonecaller channels into a wounded ally
- **THEN** moving away from the mark, stepping sideways, or interrupting the channel changes the outcome
