# Talents v2 balance pass

Status: **round 2 of an ongoing pass** (December 2026). Numbers are win rates from the simulator, not final; see "Open decisions" before the next round.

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

## Open decisions (for you)

- **HP from the main stat.** Options: casters' main stat (intelligence, faith, arcane) adds HP like strength does; strength adds less; or a per-class `hp_multiplier`. Any of these needs a new difficulty calibration (`balance.py calibrate-floors` / `calibrate-bosses`).
- **Solo or party targets for support trees.** Should Purifier, Alraune, Ancestral Spirits and Rites be viable solo, or judged in a party?
- **Mechanic classes and guarding.** Let `mech_action` defer to a Perfect Guard against big telegraphed hits.

## Next steps

1. Decide the three questions above.
2. Round 3 on the remaining tree outliers: Purifier, Rites, Fifth Element, Gravecaller (late), Inquisitor and Crusader (late) at the bottom; War Wolf, Kenjutsu, Barrier Arts, Bloodlust at the top.
3. Per-node overload lists, then a career run (`balance.py career --floors 25`) against the first-try targets.
