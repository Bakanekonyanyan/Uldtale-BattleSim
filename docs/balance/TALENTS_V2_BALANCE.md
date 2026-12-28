# Talents v2 balance pass

Status: **round 6b of an ongoing pass** (December 2026). Numbers are win rates from the simulator, not final; see "Open decisions" before the next round.

## Method

`tests/balance_sim.gd`, mode **trees**: every class × main tree, boss duels (and two wave fights) from full health, no potions, the smart auto-pilot, 30 fights per cell. Each class's three trees fight identical battles (same seeds). Heroes are auto-built at the level a careful player reaches each floor at (`CAREER_LEVELS` in `tools/balance/balance.py`): floor 3 → level 8, 5 → 15, 10 → 33, 15 → 53, 20 → 75, 24 → 91.

```
godot --headless res://tests/balance_sim.tscn -- trees --runs=30 --diag=1
godot --headless res://tests/balance_sim.tscn -- trees --classes=Druid --trees=purifier --checkpoints=10:6:33 --guard=off
```

`--diag=1` adds, per tree: damage per hero action, damage taken per foe action, the share of basic attacks and Defends, turns with too little MP, average max HP and power, and the most-cast skills. `--party=2` adds two companions (support trees), `--guard=off` disables Perfect Guards.

The boss target (docs/balance/DIFFICULTY.md) is 65% from floor 6. The tables average the six boss checkpoints (floors 3, 5, 10, 15, 20, 24).

## What changed in this pass

- **Auto loadout** (`AutoBattler.auto_loadout`). Auto-built heroes (the sim, companions, adventurers, Ascension foes) used to keep their first six skills, so classes whose core skills fill the loadout (the Elementalist's bolts) never cast their tree skills. They now take the main tree's skills (deepest first) and starting skill, then the secondary tree's, with the cheapest damage skill always in and at most three non-damage skills. Players still pick their own loadout.
- **Round 1** (`tools/balance/tune_round1.py`, 58 number changes): weak trees up (Elementalist, Druid, Necromancer, Rites, Crusader, Inquisitor, Ninjutsu), small trims at the top (Berserker, Kenjutsu, Barrier Arts, Monk). Crusader's Zealot's Charge and Holy Fervor no longer need a two-hander.
- **Round 2** (`tools/balance/tune_round2.py`, 22 changes): debuff skills the AI only cast once a fight now deal damage (Purge, Briar Cage, Manticore Sting, Spirit Walk, Elemental Overload); Necromancer and Druid vitality up; trims to Berserker lifesteal and HP talents, Counter Stance, Kekkai and Raging Tiger.

Each script lists every old and new value and refuses to run if the data has changed since.

## Results (boss win %)

| Class | Tree | v1 | v2 as converted | Now | Early (F3–10) | Late (F15–24) |
|---|---|---|---|---|---|---|
| Paladin | bulwark | 52 | 56 | 64 | 59 | 68 |
| Paladin | crusader | 64 | 45 | 51 | 66 | 37 |
| Paladin | sanctuary | 47 | 62 | 59 | 51 | 67 |
| **Paladin** | **class** | **54** | **54** | **58** | | |
| Necromancer | curses | 46 | 27 | 47 | 39 | 54 |
| Necromancer | binder | 30 | 40 | 44 | 56 | 31 |
| Necromancer | gravecaller | 55 | 40 | 37 | 61 | 12 |
| **Necromancer** | **class** | **44** | **36** | **43** | | |
| Myrmidon | arms_master | 71 | 68 | 64 | 68 | 61 |
| Myrmidon | skirmisher | 75 | 78 | 81 | 74 | 88 |
| Myrmidon | mercenary | 68 | 73 | 74 | 71 | 78 |
| **Myrmidon** | **class** | **71** | **73** | **73** | | |
| Cleric | battle_priest | 59 | 70 | 73 | 71 | 76 |
| Cleric | restoration | 68 | 64 | 58 | 53 | 62 |
| Cleric | inquisitor | 59 | 50 | 46 | 55 | 38 |
| **Cleric** | **class** | **62** | **61** | **59** | | |
| Samurai | iai | 84 | 74 | 77 | 77 | 78 |
| Samurai | bushido | 77 | 60 | 60 | 52 | 67 |
| Samurai | kenjutsu | 88 | 96 | 91 | 93 | 89 |
| **Samurai** | **class** | **83** | **77** | **76** | | |
| Elementalist | conflux | 37 | 38 | 42 | 48 | 37 |
| Elementalist | stormcalling | 36 | 33 | 53 | 52 | 54 |
| Elementalist | fifth_element | 29 | 26 | 31 | 45 | 17 |
| **Elementalist** | **class** | **34** | **32** | **42** | | |
| Druid | grove | 33 | 52 | 64 | 52 | 76 |
| Druid | alraune | 20 | 24 | 38 | 31 | 44 |
| Druid | purifier | 20 | 22 | 13 | 14 | 11 |
| **Druid** | **class** | **24** | **33** | **38** | | |
| Monk | tiger | 83 | 82 | 86 | 73 | 98 |
| Monk | crane | 84 | 85 | 82 | 66 | 99 |
| Monk | verdant_heart | 68 | 71 | 73 | 67 | 79 |
| **Monk** | **class** | **78** | **79** | **80** | | |
| Berserker | carnage | 92 | 85 | 75 | 82 | 68 |
| Berserker | bloodlust | 92 | 91 | 87 | 83 | 90 |
| Berserker | war_wolf | 95 | 94 | 94 | 88 | 100 |
| **Berserker** | **class** | **93** | **90** | **85** | | |
| Shinobi | kage | 76 | 74 | 70 | 60 | 81 |
| Shinobi | ninjutsu | 72 | 63 | 51 | 62 | 40 |
| Shinobi | tools | 74 | 72 | 69 | 55 | 83 |
| **Shinobi** | **class** | **74** | **70** | **63** | | |
| Kannagi | barrier_arts | 89 | 88 | 88 | 78 | 98 |
| Kannagi | ancestral_spirits | 82 | 68 | 61 | 61 | 60 |
| Kannagi | kotodama | 82 | 79 | 83 | 72 | 93 |
| **Kannagi** | **class** | **84** | **78** | **77** | | |
| Beastmaster | predator | 56 | 58 | 71 | 74 | 67 |
| Beastmaster | behemoth | 60 | 64 | 70 | 72 | 67 |
| Beastmaster | rites | 24 | 19 | 27 | 43 | 10 |
| **Beastmaster** | **class** | **47** | **47** | **56** | | |
| **All** | | **62.4** | **60.9** | **62.6** | | |

v1 is the last build before the v2 trees (989d861); "v2 as converted" is the conversion commit before this pass.

## Findings

1. **v2 kept the overall power level.** The average boss win rate is about the same on the old trees, the converted trees and after tuning (~61–63%), so enemy calibration still holds.
2. **The class spread predates v2.** Berserker, Kannagi, Monk and Samurai win 75–85%; Druid, Elementalist and Necromancer about 40%. Number changes of 10–20% move a tree by only a few points.
3. **The main cause is max HP.** `max_hp = (vitality × 8 + strength × 3) × level multiplier`: strength classes (Berserker, Paladin) get HP from their main stat, dexterity and caster classes don't. At level 75 auto-built heroes range from ~1,250 HP (Elementalist, Shinobi, Kannagi Ancestral, Druid Purifier) to ~2,700 (Berserker War Wolf).
4. **Low HP feeds the guard rule.** The auto-pilot Perfect Guards a hit worth 45% of its current HP. Fragile heroes Defend on 30–49% of their turns; Berserkers on 4–6%. Guarding is still the right call: with `--guard=off` those classes do worse.
5. **Classes with a mechanic move never guard.** Monk and Myrmidon take their class-mechanic action first (`AutoBattler.mech_action`), so they never reach the guard check (0% Defends). This may flatter them.
6. **Support trees are weak solo by design.** Druid Purifier and Alraune, Kannagi Ancestral Spirits and Beastmaster Rites have few damage skills; they need a party check (`--party=2`) before judging them.
7. **Damage over time isn't counted** in damage per action (ticks happen outside actions), which undersells Poison and Burn trees a little in the diagnostics, not in the win rates.

## Class stat sheets (measured, no changes made)

`godot --headless res://tests/balance_sim.tscn -- sheet --runs=10`: auto-built heroes averaged over their three main trees, geared for floors 5, 10 and 20, plus 30 boss fights each. "Phys / magic taken" is the share of a hit that gets through defense. "Physical share" is how much of the damage the hero took was physical. Dodge and crit are the stat values; "dodged" is the share of enemy attacks avoided in the fights (dodge counted up to 75%).


### Level 15

| Class | Main stat | HP | MP | Attack | Spell | Phys taken | Magic taken | Dodge | Crit | Physical share | Dodged | Boss win |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Berserker | strength | 517 | 162 | 141 | 62 | 56% | 71% | 5.5% | 19.2% | 69% | 5.6% | 70% |
| Paladin | strength | 464 | 199 | 114 | 98 | 57% | 68% | 10.3% | 19.5% | 60% | 8.2% | 60% |
| Cleric | strength / faith | 360 | 250 | 99 | 119 | 68% | 70% | 14.6% | 17.4% | 79% | 12.7% | 43% |
| Monk | dexterity | 360 | 208 | 109 | 89 | 71% | 74% | 28.4% | 35.0% | 63% | 30.6% | 57% |
| Samurai | dexterity | 386 | 194 | 124 | 67 | 59% | 69% | 26.5% | 31.9% | 68% | 22.4% | 80% |
| Myrmidon | dexterity | 359 | 173 | 128 | 67 | 69% | 78% | 23.9% | 27.8% | 78% | 20.9% | 60% |
| Shinobi | dexterity / int | 295 | 220 | 124 | 97 | 74% | 78% | 36.7% | 38.8% | 73% | 35.8% | 50% |
| Kannagi | arcane | 321 | 257 | 113 | 125 | 71% | 70% | 17.2% | 21.0% | 78% | 15.9% | 57% |
| Beastmaster | arcane | 393 | 199 | 117 | 115 | 67% | 72% | 15.8% | 23.6% | 83% | 16.5% | 57% |
| Druid | arcane / faith | 361 | 238 | 97 | 119 | 71% | 71% | 18.0% | 19.2% | 82% | 17.5% | 43% |
| Necromancer | intelligence | 346 | 339 | 69 | 131 | 72% | 73% | 17.7% | 27.1% | 71% | 15.9% | 47% |
| Elementalist | intelligence | 328 | 323 | 67 | 145 | 73% | 74% | 16.1% | 22.4% | 79% | 14.3% | 30% |

### Level 33

| Class | Main stat | HP | MP | Attack | Spell | Phys taken | Magic taken | Dodge | Crit | Physical share | Dodged | Boss win |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Berserker | strength | 1027 | 306 | 247 | 116 | 46% | 63% | 16.0% | 28.8% | 70% | 13.3% | 97% |
| Paladin | strength | 880 | 367 | 201 | 182 | 46% | 59% | 20.9% | 28.7% | 60% | 17.2% | 80% |
| Cleric | strength / faith | 726 | 444 | 179 | 213 | 54% | 58% | 24.6% | 26.8% | 81% | 23.1% | 70% |
| Monk | dexterity | 687 | 377 | 199 | 160 | 59% | 63% | 49.9% | 51.1% | 78% | 48.0% | 93% |
| Samurai | dexterity | 750 | 360 | 224 | 119 | 47% | 58% | 43.5% | 48.5% | 70% | 39.7% | 80% |
| Myrmidon | dexterity | 725 | 317 | 230 | 120 | 55% | 67% | 43.5% | 46.0% | 71% | 39.6% | 83% |
| Shinobi | dexterity / int | 587 | 409 | 221 | 175 | 62% | 66% | 58.1% | 59.6% | 69% | 53.8% | 63% |
| Kannagi | arcane | 648 | 461 | 216 | 230 | 58% | 56% | 30.3% | 31.1% | 75% | 29.0% | 73% |
| Beastmaster | arcane | 772 | 370 | 219 | 218 | 56% | 61% | 31.0% | 35.2% | 70% | 32.1% | 80% |
| Druid | arcane / faith | 693 | 425 | 179 | 212 | 58% | 58% | 29.4% | 27.9% | 81% | 27.6% | 50% |
| Necromancer | intelligence | 676 | 638 | 121 | 236 | 60% | 61% | 30.0% | 37.6% | 74% | 27.2% | 77% |
| Elementalist | intelligence | 642 | 601 | 122 | 254 | 62% | 61% | 27.6% | 34.0% | 70% | 24.1% | 53% |

### Level 75

| Class | Main stat | HP | MP | Attack | Spell | Phys taken | Magic taken | Dodge | Crit | Physical share | Dodged | Boss win |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Berserker | strength | 2428 | 642 | 505 | 245 | 32% | 45% | 45.2% | 59.1% | 82% | 45.3% | 83% |
| Paladin | strength | 2031 | 756 | 406 | 373 | 33% | 41% | 46.3% | 58.1% | 80% | 45.2% | 40% |
| Cleric | strength / faith | 1658 | 898 | 362 | 437 | 39% | 39% | 49.8% | 55.0% | 82% | 48.3% | 57% |
| Monk | dexterity | 1509 | 773 | 408 | 321 | 43% | 45% | 86.3% | 92.8% | 88% | 64.8% | 90% |
| Samurai | dexterity | 1685 | 744 | 451 | 248 | 36% | 43% | 80.3% | 81.6% | 64% | 71.7% | 80% |
| Myrmidon | dexterity | 1673 | 653 | 465 | 249 | 40% | 49% | 78.4% | 83.3% | 71% | 66.7% | 73% |
| Shinobi | dexterity / int | 1280 | 853 | 450 | 347 | 45% | 48% | 98.1% | 98.2% | 72% | 73.5% | 67% |
| Kannagi | arcane | 1485 | 937 | 449 | 463 | 42% | 39% | 55.8% | 61.9% | 82% | 53.7% | 77% |
| Beastmaster | arcane | 1766 | 771 | 450 | 451 | 40% | 43% | 60.4% | 65.4% | 88% | 58.4% | 37% |
| Druid | arcane / faith | 1579 | 861 | 370 | 424 | 43% | 40% | 54.1% | 55.5% | 74% | 51.4% | 43% |
| Necromancer | intelligence | 1553 | 1337 | 251 | 487 | 43% | 43% | 54.9% | 69.5% | 73% | 52.0% | 43% |
| Elementalist | intelligence | 1405 | 1257 | 254 | 506 | 45% | 43% | 54.9% | 67.9% | 81% | 52.3% | 33% |

### What the sheets show

- **Dodge and crit grow without limit.** Both are linear in raw stats (`/ 200`), and with no level cap every class ends up a dodge tank: at level 75 even the Berserker has 45% dodge, dexterity classes 78–98%, and crit is 55–98% everywhere. Dexterity classes do dodge more, but the gap shrinks as everyone approaches the ceiling.
- **The 75% dodge cap leaks (bug).** `calculate_secondary_attributes` clamps dodge before adding gear and talent dodge, so final dodge can pass 75% (Shinobi ~98% at level 75).
- **Casters don't resist magic better.** Their magic-taken share is about the same as their physical one (~43% at level 75); only strength classes resist magic worse than physical. And 64–88% of the damage heroes take is physical, so spell ward matters little as things stand.
- **Casters don't hit harder.** Spell power at level 75 (Elementalist 506, Necromancer 487) equals the Berserker's attack power (505).
- **MP does follow the fantasy for intelligence casters** (~1,300 at level 75 vs 640–900), but faith and arcane casters (Cleric, Druid, Kannagi) sit with the melee classes.
- **The HP gap is about 1.9×** at level 75 (Shinobi 1,280 to Berserker 2,428).

## Class categories (stat redesign, round 3)

Your direction: wardens have the most HP and shrug hits off; dexterity classes dodge more as they level; casters have less HP but more MP, much more damage, better spell resistance and utility, and dodge more than wardens (no heavy gear) but less than dexterity classes. The categories are the ones the character creator already shows (`data/creation.json`).

| Category | Classes | Dodge ceiling | Other |
|---|---|---|---|
| Warden | Berserker, Paladin | 25% | Physical defense ×1.8, magical ×1.3, armour included |
| Warden (exception) | Samurai | 60% | Dodges like a martialist; no extra defense |
| Martialist | Monk, Myrmidon, Shinobi | 60% | +1.5 HP per point of dexterity |
| Sorcerer | Elementalist, Necromancer, Beastmaster | 40% | Spell power ×1.25; spell ward +0.3 per spell-stat point; +3 MP per faith/arcane point; +1.5 HP per spell-stat point |
| Mender | Cleric, Druid, Kannagi | 40% | Same as Sorcerer with spell power ×1.15 (their heals scale too) |

- **Dodge ceiling.** Dodge is unchanged up to half the ceiling, then bends toward it and never reaches it, so more agility always helps a little. The hard 75% cap now applies last, after gear, talents and statuses; it used to be applied before gear and talent dodge, so it leaked (a level-75 Shinobi dodged 98%).
- **Monsters** have no category: only the fixed 75% cap changes for them.
- All numbers are in `data/combat.json` → `class_profiles` (Content Manager → Combat → Class categories / Class overrides), read by `scripts/resources/ClassProfile.gd`. A class override (like the Samurai's) replaces its category's numbers.
- **Crit** (55–98% at level 75) got its own ceilings in round 4, below.

**Difficulty recalibrated** afterwards (the late floors had been tuned around heroes dodging 50–98%): `calibrate-bosses` (3 rounds) and `calibrate-floors` (2 rounds) against the current targets (bosses 50% / 55% / 65%; first-try floor clears 60% / 55% / 50%). Floors 1–12 got slightly tougher (the casters' gains raised the average), late bosses about 10–15% softer.

| | Floors 1–10 | 11–20 | 21–25 |
|---|---|---|---|
| Boss duel wins (target 50–65%) | 53–66% | 60–67% | 65% |
| First-try floor clears (target 60 / 55 / 50%) | 51–74% | 42–70% | 49–58% |

**Per class, boss duels** (trees report; early = floors 3–10, late = 15–24; "before" is round 2, before the categories):

| Class | Category | Before: early / late / all | After: early / late / all |
|---|---|---|---|
| Berserker | Warden | 84 / 86 / **85** | 80 / 80 / **80** |
| Paladin | Warden | 59 / 57 / **58** | 46 / 53 / **50** |
| Samurai | Warden* | 74 / 78 / **76** | 52 / 60 / **56** |
| Monk | Martialist | 69 / 92 / **80** | 51 / 75 / **63** |
| Myrmidon | Martialist | 71 / 75 / **73** | 61 / 50 / **55** |
| Shinobi | Martialist | 59 / 68 / **63** | 46 / 34 / **40** |
| Elementalist | Sorcerer | 48 / 36 / **42** | 48 / 43 / **45** |
| Necromancer | Sorcerer | 52 / 33 / **42** | 46 / 49 / **47** |
| Beastmaster | Sorcerer | 63 / 48 / **56** | 49 / 36 / **42** |
| Cleric | Mender | 60 / 59 / **59** | 70 / 67 / **69** |
| Druid | Mender | 33 / 44 / **38** | 41 / 53 / **47** |
| Kannagi | Mender | 70 / 84 / **77** | 71 / 90 / **81** |

- The shape matches the intent: Wardens hold up evenly early and late, casters (Necromancer, Elementalist, Druid) are no longer worst late, dexterity classes no longer coast on near-total dodge.
- **Dexterity classes fell the most** (Shinobi 63 → 40, Myrmidon 73 → 55, Samurai 76 → 56): their talents and skills were costed when they dodged nearly everything.
- **Still apart:** Kannagi (81) and Berserker (80) at the top; Shinobi, Beastmaster, Elementalist, Druid and Necromancer at 40–47.


## Round 4: every class at 65–80% (your target)

1. **Crit ceilings**, same curve as dodge: Martialist and Samurai 60%, Sorcerer 45%, Warden 40%, Mender 35%. Martialist dodge ceiling 60% → 65%, Sorcerer spell power ×1.25 → ×1.4, Mender ×1.15 → ×1.2. These alone barely moved anything: the crit ceiling cancelled the extra spell power.
2. **Per-class factor** (`class_profiles.classes`): one number per class, written as attack power ×(1 + f), spell power ×(category bonus) × (1 + f), max HP ×(1 + f/2). Two passes. A +20% power / +10% HP change was worth about 15 points.
3. **Bosses eased** from floor 3: `boss_floor_mult` ×0.88, then ×1.04 (net about −8.5%). Floors 1–2 unchanged.

Boss win %, average of floors 3, 5, 10, 15, 20, 24:

| Class | Round 4 start | Now | Early / late | Class factor | Trees now |
|---|---|---|---|---|---|
| Paladin | 45 | **70** | 78 / 62 | +20% | bulwark 73, crusader 64, sanctuary 73 |
| Necromancer | 47 | **72** | 72 / 72 | +27% | curses 79, binder 78, gravecaller 59 |
| Myrmidon | 56 | **73** | 78 / 69 | +8% | arms master 65, skirmisher 78, mercenary 77 |
| Cleric | 68 | **71** | 70 / 71 | -11% | battle priest 74, restoration 73, inquisitor 65 |
| Samurai | 55 | **74** | 74 / 74 | +9% | iai 72, bushido 58, kenjutsu 91 |
| Elementalist | 47 | **69** | 80 / 58 | +24% | conflux 77, stormcalling 68, fifth element 63 |
| Druid | 50 | **71** | 72 / 71 | +20% | grove 86, alraune 79, purifier 49 |
| Monk | 61 | **72** | 64 / 80 | +1% | tiger 70, crane 73, verdant heart 72 |
| Berserker | 80 | **68** | 66 / 70 | -37% | carnage 54, bloodlust 60, war wolf 90 |
| Shinobi | 39 | **76** | 80 / 72 | +35% | kage 75, ninjutsu 72, tools 80 |
| Kannagi | 79 | **68** | 59 / 77 | -33% | barrier arts 87, ancestral spirits 43, kotodama 73 |
| Beastmaster | 41 | **73** | 79 / 67 | +36% | predator 81, behemoth 83, rites 54 |

- **All twelve classes are at 68–76%.**
- **Trees inside a class still differ a lot.** The class average is in range, but some trees aren't: Kannagi Ancestral Spirits 43, Druid Purifier 49, Berserker Carnage 54, Beastmaster Rites 54, Samurai Bushido 58, Gravecaller 59 at the bottom; Samurai Kenjutsu 91, Berserker War Wolf 90, Kannagi Barrier Arts 87 at the top. The class factor can't fix that; it's tree-node work (round 5).
- **Whole floors** (career check, 8 careers × 12 classes, no edits): first-try clears 57–76% on floors 1–14 (target 60%), 41–54% on 19–25 (target 50%), 35% of careers reach floor 25. Floors 15–16 dip to 37–40%; the dip was there before (44–46%) and is worth a hand-smoothing of `enemy_floor_mult` there.
- The factors are blunt by design, one dial per class. Berserker −37% and Kannagi −33% are large: their strength is concentrated in one tree (War Wolf, Barrier Arts), so trimming those trees and walking the factor back is the better end state.

## Round 5: trees inside each class

1. **The factor moved from class to main tree.** `class_profiles.trees`, keyed `Class:branch`, applies once that tree is the hero's main tree (`ClassProfile.of_character`; `TalentManager.choose_main` now recalculates stats). The class factors are gone. Each tree's factor is its class factor plus its own correction, which also removes the big class-wide cuts (Berserker −37%, Kannagi −33%).
2. **Node trims where power can't reach** (`tools/balance/tune_round5.py`, 9 changes):
   - War Wolf and Barrier Arts win through damage reduction, regeneration and barriers, not damage.
   - War Wolf: Iron Will 3% → 2%, Last Stand 12% → 8%, Wolf's Blood regen 1.5% → 1%, Thick Hide HP 3% → 2.5%.
   - Barrier Arts: Barrier Mastery +10 → +6, Sanctuary 5% → 3%, Spirit Ward regen 1.5% → 1%, Sacred Ground 0.33% → 0.25%, Unbreakable Seal reform 15% → 10%.
3. **Summons grow with the caster's level** where a profile says so (`summon_power_per_level`, Summons.gd). Summons wear no gear, so they fell behind late. Gravecaller (summons 1.2% per level) went from 83–97% early and 27–43% late to 79 / 71.

Boss win %, average of floors 3, 5, 10, 15, 20, 24:

| Class | Tree | Round 5 start | Now | Early / late | Tree factor |
|---|---|---|---|---|---|
| Paladin | bulwark | 73 | **74** | 86 / 63 | +18% |
| Paladin | crusader | 64 | **73** | 88 / 59 | +31% |
| Paladin | sanctuary | 73 | **75** | 75 / 74 | +18% |
| Necromancer | curses | 79 | **72** | 59 / 86 | +14% |
| Necromancer | binder | 78 | **74** | 73 / 74 | +16% |
| Necromancer | gravecaller | 59 | **75** | 79 / 71 | +20% |
| Myrmidon | arms master | 65 | **74** | 83 / 66 | +21% |
| Myrmidon | skirmisher | 78 | **74** | 81 / 68 | +5% |
| Myrmidon | mercenary | 77 | **71** | 75 / 67 | -1% |
| Cleric | battle priest | 74 | **70** | 63 / 77 | -15% |
| Cleric | restoration | 73 | **71** | 70 / 72 | -13% |
| Cleric | inquisitor | 65 | **71** | 73 / 69 | -2% |
| Samurai | iai | 72 | **72** | 76 / 68 | +9% |
| Samurai | bushido | 58 | **69** | 68 / 70 | +28% |
| Samurai | kenjutsu | 91 | **70** | 68 / 73 | -26% |
| Elementalist | conflux | 77 | **72** | 81 / 62 | +15% |
| Elementalist | stormcalling | 68 | **71** | 88 / 54 | +29% |
| Elementalist | fifth element | 63 | **70** | 85 / 55 | +44% |
| Druid | grove | 86 | **74** | 67 / 80 | -5% |
| Druid | alraune | 79 | **70** | 66 / 73 | +7% |
| Druid | purifier | 49 | **74** | 78 / 70 | +51% |
| Monk | tiger | 70 | **70** | 68 / 72 | +4% |
| Monk | crane | 73 | **71** | 61 / 81 | -1% |
| Monk | verdant heart | 72 | **72** | 61 / 84 | +1% |
| Berserker | carnage | 54 | **72** | 77 / 68 | -17% |
| Berserker | bloodlust | 60 | **68** | 74 / 61 | -21% |
| Berserker | war wolf | 90 | **72** | 61 / 83 | -50% |
| Shinobi | kage | 75 | **71** | 77 / 66 | +30% |
| Shinobi | ninjutsu | 72 | **72** | 81 / 62 | +35% |
| Shinobi | tools | 80 | **71** | 70 / 72 | +20% |
| Kannagi | barrier arts | 87 | **77** | 62 / 92 | -50% |
| Kannagi | ancestral spirits | 43 | **78** | 83 / 73 | -5% |
| Kannagi | kotodama | 73 | **72** | 53 / 91 | -35% |
| Beastmaster | predator | 81 | **75** | 77 / 73 | +20% |
| Beastmaster | behemoth | 83 | **71** | 80 / 61 | +16% |
| Beastmaster | rites | 54 | **71** | 83 / 59 | +67% |

- **All 36 trees: 68–78%. Classes: 70–76%. No class has more than 6 points between its trees.**
- **Early/late shape still varies within that average.** Barrier Arts goes 62 early to 92 late, Kotodama 53 to 91, Stormcalling 88 to 54, Bloodlust 74 to 61. A tree that's weak early and dominant late, or the reverse, averages fine but feels uneven. Next round: a level slope on the tree factor, or node work on the early or late tiers.
- **Whole floors** (career check): first-try 51–82% on floors 1–13, 40–50% on 14–17 (the old dip), 36–73% on 18–25; 34% of careers reach floor 25.
- The diagnostics undercount damage that lands outside an action (Kannagi's words of power, damage over time); the win rates are unaffected.

## Round 6: early/late shape, floors 13–17

1. **Level slope per main tree** (`power_per_level` in `class_profiles.trees`). Power ×(1 + slope × (level − 45)), HP half as much; never below ×0.5. Level 45 (`level_pivot`) is the middle of the measured levels, so a tree's average barely moves. Positive = stronger late. Set on the 19 trees whose early and late win rates differed by 12+ points, then a damped second pass on four.
2. **Floors 13–17 smoothed by hand.** `enemy_floor_mult` 1.76 / 1.77 / 1.78 / 1.79 / 1.83 → 1.75 / 1.75 / 1.75 / 1.76 / 1.79, still never easier deeper.

Boss win %, early = floors 3–10, late = 15–24:

| Class | Tree | Before: avg (early / late) | Now: avg (early / late) | Slope per level |
|---|---|---|---|---|
| Paladin | bulwark | 74 (86 / 63) | **78** (80 / 75) | +0.39% |
| Paladin | crusader | 73 (88 / 59) | **72** (76 / 68) | +0.50% |
| Paladin | sanctuary | 75 (75 / 74) | **75** (75 / 75) | – |
| Necromancer | curses | 72 (59 / 86) | **70** (67 / 73) | -0.66% |
| Necromancer | binder | 74 (73 / 74) | **74** (73 / 75) | – |
| Necromancer | gravecaller | 75 (79 / 71) | **74** (79 / 70) | – |
| Myrmidon | arms master | 74 (83 / 66) | **74** (79 / 69) | +0.31% |
| Myrmidon | skirmisher | 74 (81 / 68) | **77** (78 / 77) | +0.23% |
| Myrmidon | mercenary | 71 (75 / 67) | **72** (75 / 68) | – |
| Cleric | battle priest | 70 (63 / 77) | **71** (71 / 70) | -0.23% |
| Cleric | restoration | 71 (70 / 72) | **72** (70 / 73) | – |
| Cleric | inquisitor | 71 (73 / 69) | **71** (73 / 69) | – |
| Samurai | iai | 72 (76 / 68) | **72** (76 / 69) | – |
| Samurai | bushido | 69 (68 / 70) | **70** (68 / 72) | – |
| Samurai | kenjutsu | 70 (68 / 73) | **73** (68 / 78) | – |
| Elementalist | conflux | 72 (81 / 62) | **72** (75 / 70) | +0.32% |
| Elementalist | stormcalling | 71 (88 / 54) | **71** (75 / 68) | +0.80% |
| Elementalist | fifth element | 70 (85 / 55) | **68** (71 / 66) | +0.52% |
| Druid | grove | 74 (67 / 80) | **75** (70 / 80) | -0.22% |
| Druid | alraune | 70 (66 / 73) | **72** (66 / 78) | – |
| Druid | purifier | 74 (78 / 70) | **72** (78 / 67) | – |
| Monk | tiger | 70 (68 / 72) | **71** (68 / 73) | – |
| Monk | crane | 71 (61 / 81) | **79** (74 / 83) | -0.34% |
| Monk | verdant heart | 72 (61 / 84) | **72** (66 / 79) | -0.55% |
| Berserker | carnage | 72 (77 / 68) | **72** (77 / 68) | – |
| Berserker | bloodlust | 68 (74 / 61) | **67** (71 / 62) | +0.23% |
| Berserker | war wolf | 72 (61 / 83) | **72** (68 / 77) | -0.38% |
| Shinobi | kage | 71 (77 / 66) | **70** (77 / 64) | – |
| Shinobi | ninjutsu | 72 (81 / 62) | **74** (77 / 71) | +0.33% |
| Shinobi | tools | 71 (70 / 72) | **71** (70 / 72) | – |
| Kannagi | barrier arts | 77 (62 / 92) | **74** (59 / 89) | -0.52% |
| Kannagi | ancestral spirits | 78 (83 / 73) | **79** (83 / 75) | – |
| Kannagi | kotodama | 72 (53 / 91) | **72** (61 / 83) | -0.92% |
| Beastmaster | predator | 75 (77 / 73) | **76** (77 / 74) | – |
| Beastmaster | behemoth | 71 (80 / 61) | **72** (75 / 70) | +0.32% |
| Beastmaster | rites | 71 (83 / 59) | **68** (68 / 68) | +0.42% |

- **The average early/late gap halved, 14.5 → 7.5 points.** Trees swinging more than 15 points: 15 → 2.
- **Trees 67–79%, classes 70–75%.**
- **Still uneven: Kannagi Barrier Arts (59 early / 89 late) and Kotodama (61 / 83).** Their late strength is barrier and talisman sustain, which a power slope can't reach. They need node work on their late tiers (Kekkai, Torii, the talisman nodes).
- **Whole floors** (career check): first-try 57–79% on floors 1–12, 45–63% on 13–17 (was 40–64%), 42–61% on 18–25; 44% of careers reach floor 25 (was 34%).

## Round 6b: Kannagi's early/late shape

Barrier Arts (59 early / 89 late) and Kotodama (61 / 83).

- **The cause was early fragility, not late sustain.** A Kannagi takes about half the damage per foe action a Restoration Cleric does, early and late alike, so its mitigation doesn't grow late. But at level 15 it had ~330 HP and Defended on 44–54% of its turns (Perfect Guard triggers on a hit worth 45% of current HP), so early fights dragged and timed out.
- **Fix:** `hp_per_level`, a tree's own HP slope (replacing half the power slope): Barrier Arts −1.2% per level, Kotodama −0.7%, with Barrier Arts' power slope −0.52% → −0.75%. They're sturdier early, frailer late, and their percentage heals shrink with them.
- **Spite capped:** Spite (a damaged foe's next blow is blunted) stacked toward a 90% cap. Now `spite_cut_max` 45% (class_mechanics.json), with Spite Mastery +5% → +3%, Wrath of Ages +10% → +5%, Spirit Ward +5% → +3% (tune_round5.py). Small effect on win rates; it's a guard against stacking.
- **Sealed now blocks skills** (see "Sealed" below).

| Tree | Before: avg (early / late) | Now |
|---|---|---|
| Barrier Arts | 74 (59 / 89) | **76 (74 / 77)** |
| Kotodama | 72 (61 / 83) | **74 (68 / 80)** |
| Ancestral Spirits | 75 (83 / 68) | 75 (83 / 68) |

No tree now swings more than 15 points between early and late.

## Sealed blocks skills

Sealed used to lower intelligence and mind by 3 and set up Kotodama's Exorcism combo; nothing else.

- **A Sealed character can't use skills.** A skill turns into a basic attack on its target, or a Defend if it was aimed at an ally. A boss charging a big attack loses the charge. The enemy AI picks a basic attack while sealed, and a sealed player's skill buttons are greyed out. Enforced in `CombatEngine._check_sealed`, so it covers every battle and the simulator.
- **Bosses and the player's side:** a seal lasts at most 1 turn, and then the target can't be re-sealed for 3 turns. Regular foes get the full duration. Without this, Sacred Seal (3 turns, cooldown 3) would lock a boss out of its skills permanently. Numbers: `data/combat.json` → `seal` (`blocks_skills`, `boss_max_turns`, `boss_immune_turns`; Content Manager → Combat → Sealed).
- **Who can seal:** Kannagi (Sacred Seal, Word of Binding, Spirit Naginata, Binding Word, Seal of Silence). No regular enemy has a sealing skill. Hero-built opponents (Ascension Trial, title defense) can seal a player; the player's side (player, companions, summons) gets the same limit as bosses.
- **Balance:** Kotodama lost its near-constant Exorcism bonus against bosses (74 → 66%); its tree factor went up 10% (→ 73%, 66 early / 80 late). Barrier Arts 77% (74 / 79), Ancestral Spirits 74% (83 / 66).

## Open decisions (for you)

- **HP from the main stat.** Options: casters' main stat (intelligence, faith, arcane) adds HP like strength does; strength adds less; or a per-class `hp_multiplier`. Any of these needs a new difficulty calibration (`balance.py calibrate-floors` / `calibrate-bosses`).
- **Solo or party targets for support trees.** Should Purifier, Alraune, Ancestral Spirits and Rites be viable solo, or judged in a party?
- **Mechanic classes and guarding.** Let `mech_action` defer to a Perfect Guard against big telegraphed hits.

## Next steps

1. Playtest. The simulator plays one fixed policy; how the classes feel is the next real test.
2. Decide the open questions above (the HP question is answered by the class categories).
2. Round 3 on the remaining tree outliers: Purifier, Rites, Fifth Element, Gravecaller (late), Inquisitor and Crusader (late) at the bottom; War Wolf, Kenjutsu, Barrier Arts, Bloodlust at the top.
3. Per-node overload lists, then a career run (`balance.py career --floors 25`) against the first-try targets.
