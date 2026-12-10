## ADDED Requirements

### Requirement: Seeded weapon loot
Each of the four proficiencies SHALL offer sixteen distinct subtypes. Ordinary kills SHALL have a one-in-twelve weapon chance. Champions and coffers SHALL take the better of two field rolls. Chapter bosses SHALL guarantee Rare or better. Field rarity odds SHALL be 60%, 28%, 10%, 1.8%, 0.19% and 0.01% from Common to Mythic. Boss odds SHALL be 72%, 23%, 4.8% and 0.2% from Rare to Mythic.

#### Scenario: Recover a drop
- **WHEN** a hero reopens a saved campaign before or after collecting a weapon
- **THEN** its exact rolled values persist and the source pays once

### Requirement: Proficiency and weapon combat
Subtypes SHALL define damage mix, attack geometry, timing, stagger, penetration and attribute weights. Ranged projectiles SHALL travel over time. Practice SHALL accrue once per connecting action in proportion to commitment time. Ranks zero through ten SHALL gate weapons at ranks zero, two, five and eight. Strength, Agility, proficiency and evasion SHALL affect full hits, grazes and damage.

#### Scenario: Strike a group
- **WHEN** a single swing connects with three foes
- **THEN** the hero gains one swing's worth of practice in the equipped weapon family

### Requirement: Weapon quality and rarity
Weapons SHALL carry one of four craftsmanship grades and six rarity grades. Increasing rarity SHALL increase a subtype's damage budget at the same item level and quality. Mythic weapons SHALL deliver a family signature.

#### Scenario: Use a Mythic pitchfork
- **WHEN** The Last Furrow lands its third full thrust
- **THEN** a spectral furrow continues through enemies along its line and respects solid geometry

### Requirement: Manage equipment in play
The armory SHALL allow inspecting, selecting and equipping owned weapons and spending two attribute points per newly reached power tier. A new hero SHALL start with a pitchfork and a basic weapon in every family. Existing campaigns SHALL retain mastery, currency and earned gear.

#### Scenario: Equip a weapon on mobile
- **WHEN** the player equips an eligible weapon, closes the armory and taps an enemy
- **THEN** the equipped weapon attacks the target and the choice survives reload

#### Scenario: Try The Last Furrow
- **WHEN** a player opens the web trial and collects the coffer at the farm
- **THEN** the world seed produces the Mythic pitchfork through ordinary coffer generation and trial progress uses a separate save
