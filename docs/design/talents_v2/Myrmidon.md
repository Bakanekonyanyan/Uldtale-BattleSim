# Myrmidon: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Arms Master = Gauntlet Strike, Skirmisher = Backstab, Mercenary = Evasion.

## Arms Master: "Every weapon, used well."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Gauntlet Strike** (skill) | — | The Iron Gauntlet's first drill: a clean blow whose weapon's edge always fires (axe sunders, mace staggers, dagger bleeds, sword readies a counter). (12 SP, cooldown 1) |  |
| 1 | Weapon Training [kept] | 3 | +3% damage (physical attacks); carry a third weapon into battle |  |
| 2 | **Disarming Strike** (skill) [kept] | 1 | Knock the foe's weapon aside and leave it reeling. (15 SP, cooldown 2) |  |
| 2 | Quick Study [new] | 2 | +2% damage per weapon family used this battle (4 max) | `mech` |
| 3 | Exploit Weakness [kept] | 3 | +6% damage (on weak spots) |  |
| 3 | *fork* Disarm and Seize [kept] | 1 | Disarming Strike: after use: sp pct 0.15 |  |
| 3 | *fork* Break Guard [kept] | 1 | Disarming Strike: adds Marked |  |
| 4 | **Weapon Throw** (skill) [new] | 1 | Hurl the weapon in hand at one foe (+30%) and swap to the next. 15 SP, cooldown 2. | `mech` |
| 4 | *choice* Opportunist [kept] | 2 | Exploit Opening combo +0.15× |  |
| 4 | *choice* Drillmaster [kept] | 2 | Swap Strike +5% per weapon family used this battle (per rank) |  |
| 5 | *fork* Ricochet [new] | 1 | Weapon Throw also hits a second foe at 50% | `fx:bounce` |
| 5 | *fork* Pinning Throw [new] | 1 | Weapon Throw delays the foe's turn |  |
| 5 | Steel Memory [new] | 2 | Swap Strikes +5% critical chance | `mech` |
| 6 | **Armory Barrage** (skill) [new] | 1 | Strike once with every weapon you carry, 50% each; every edge fires. 35 SP, cooldown 4. | `fx:multi_hit`, `mech` |
| 6 | Master of Arms [new] | 3 | +2% damage and accuracy |  |
| 7 | *capstone* Grand Arsenal [new] | 2 | Carry a fourth weapon; one more free swap a turn | `mech` |
| 7 | *capstone* Perfect Form [new] | 2 | Each swap this turn gives your next attack +8% (3 max) | `fx:focus_stack`, `mech` |
| 7 | *fork* (start) Iron Fist [new] | 1 | Gauntlet Strike also Staggers |  |
| 7 | *fork* (start) Twin Gauntlet [new] | 1 | Gauntlet Strike strikes twice at 60% | `fx:multi_hit` |
| 8 | **Blade Storm** (ultimate) [kept] | 1 | A whirlwind of steel that cuts through every foe. (50 SP, cooldown 8) |  |
| 8 | *fork* Iron Tempest [kept] | 1 | Blade Storm: 125% power, adds Staggered |  |
| 8 | *fork* Duelist's Storm [kept] | 1 | Blade Storm: one foe, 170% power |  |

## Skirmisher: "Two blades and quick feet."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Backstab** (skill) | — | Strike where they can't guard for massive damage. A weapon master's opener and finisher. (10 MP / 45 SP, cooldown 5) |  |
| 1 | Light Feet [kept] | 3 | +1 agility, +2% dodge; the second attack deals full damage |  |
| 2 | **Twin Fangs** (skill) [kept] | 1 | Two quick thrusts that link into your next move. (20 SP, cooldown 1) |  |
| 2 | Dancer's Feet [new] | 2 | +3% dodge on a turn you attack twice | `mech` |
| 3 | Ambidextrous [kept] | 3 | +4% damage (with a one handed) |  |
| 3 | *fork* Fang Volley [kept] | 1 | Twin Fangs: hits every foe, 60% power |  |
| 3 | *fork* Serrated Fangs [kept] | 1 | Twin Fangs: 115% power, adds Bleed |  |
| 4 | **Feint** (skill) [new] | 1 | Fake out one foe: for 2 turns it can't dodge, and your next hit is a critical. 15 SP, cooldown 3. | `fx:no_dodge`, `fx:next_crit` |
| 4 | *choice* Backstab Mastery [kept] | 2 | Backstab: +12 power |  |
| 4 | *choice* Light Step [kept] | 2 | +8% dodge on a turn you swap weapons (per rank); one more free swap a turn (at 2 ranks) |  |
| 5 | *fork* Double Feint [new] | 1 | Feint affects two foes | `fx:multi_target` |
| 5 | *fork* Lure [new] | 1 | Feint also draws the foe's next attack, which you counter | `fx:taunt`, `fx:counter` |
| 5 | Opening Flurry [new] | 2 | +15% damage in the first round of battle | `fx:first_strike` |
| 6 | **Crossing Fangs** (skill) [new] | 1 | Cut two different foes at 70% each. 25 SP, cooldown 2. | `fx:multi_target` |
| 6 | Blade Dance [new] | 3 | +2% damage for each turn in a row you attack (5 max) | `fx:focus_stack` |
| 7 | *capstone* Shadowstep [new] | 2 | After a kill, your next attack can't be dodged and you become Evasive | `fx:on_kill` |
| 7 | *capstone* Flurry of Steel [new] | 2 | 15% chance to make a third attack | `fx:multi_hit`, `mech` |
| 7 | *fork* (start) Opportunist's Knife [new] | 1 | Backstab cooldown −2 against a Staggered or Marked foe |  |
| 7 | *fork* (start) Assassin's Draw [new] | 1 | Backstab +50% as your first action of a battle | `fx:first_strike` |
| 8 | **Hundred Blades** (ultimate) [kept] | 1 | An unbroken torrent of strikes on one foe. (55 SP, cooldown 8) |  |
| 8 | *fork* Thousand Paths [kept] | 1 | Hundred Blades: hits every foe, 60% power |  |
| 8 | *fork* Final Blade [kept] | 1 | +60% damage (Hundred Blades, vs foes below 40% HP) |  |

## Mercenary: "Professional grit and dirty tricks."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Evasion** (skill) | — | Increase dodge chance significantly. (10 MP / 30 SP, cooldown 4) |  |
| 1 | Battle Hardened [kept] | 3 | +2 vitality, +2 endurance; +1.5% physical damage per turn without swapping, up to 5 turns (per rank) |  |
| 2 | **Pinning Thrust** (skill) [kept] | 1 | Pin the target in place and mark it for the kill. (15 SP, cooldown 3) |  |
| 2 | Bounty [new] | 2 | Battles you win pay +5% gold | `fx:battle_reward` |
| 3 | Weapon Expertise [kept] | 3 | +5% damage (vs Marked); +3% damage (physical attacks) |  |
| 3 | *fork* Nail Down [kept] | 1 | Pinning Thrust: knocks back +1; Pinning Thrust: +1 duration |  |
| 3 | *fork* Barbed Tip [kept] | 1 | Pinning Thrust: adds Bleed |  |
| 4 | **Dirty Trick** (skill) [new] | 1 | Sand in the eyes: Blind and −10% accuracy for 2 turns. 15 SP, cooldown 3. |  |
| 4 | *choice* Contract Killer [kept] | 2 | +10% damage (vs Marked) |  |
| 4 | *choice* Blood Money [kept] | 2 | lifesteal 3% |  |
| 5 | *fork* Pocket Sand [new] | 1 | Dirty Trick hits every foe at a shorter duration |  |
| 5 | *fork* Knee Shot [new] | 1 | Dirty Trick also delays the foe's turn |  |
| 5 | Hard Bargain [new] | 2 | −6% damage taken while above 50% HP | `fx:hp_above_cond` |
| 6 | **Execution Order** (skill) [new] | 1 | Strike a Marked foe hard; a kill resets the cooldown. 30 SP, cooldown 4. | `fx:on_kill_reset` |
| 6 | Veteran [new] | 3 | −1% damage taken per round of battle (5 max) | `fx:turn_stack` |
| 7 | *capstone* Contract Clause [new] | 2 | Once per battle, a killing blow leaves you at 1 HP and Evasive | `fx:save` |
| 7 | *capstone* War Profiteer [new] | 2 | Critical hits restore 4% SP | `fx:on_crit` |
| 7 | *fork* (start) Smoke Screen [new] | 1 | Evasion also covers an ally at 50% | `fx:multi_target` |
| 7 | *fork* (start) Riposte [new] | 1 | While Evasion lasts, every dodge counters | `fx:on_dodge`, `fx:counter` |
| 8 | **Iron Gauntlet** (ultimate) [kept] | 1 | The guild's creed made flesh: strength, precision and resolve. (40 SP, cooldown 8) |  |
| 8 | *fork* Iron Company [kept] | 1 | Iron Gauntlet: reaches every ally, 60% power |  |
| 8 | *fork* Veteran's Resolve [kept] | 1 | Iron Gauntlet: after use: heal pct 0.2 |  |

