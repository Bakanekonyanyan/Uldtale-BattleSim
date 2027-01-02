# Berserker: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Carnage = Cleave, Bloodshed = Blood Feast, War Wolf = Wolf's Frenzy (today's three).

## Carnage: "Massive weapons, wide arcs."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Cleave** (skill) | — | A huge sweeping swing of your weapon that tears through every foe in reach. (20 SP, cooldown 2) |  |
| 1 | Heavy Hands [kept] | 3 | +5% damage (with a two handed); Bloodlust builds 10% faster |  |
| 2 | **Whirlwind** (skill) [kept] | 1 | Spin with your weapon, battering everything around you. (25 SP, cooldown 3) |  |
| 2 | Wide Grip [new] | 2 | +4% damage with area attacks | `fx:area_cond` |
| 3 | Sundering [kept] | 3 | +5% armor penetration |  |
| 3 | *fork* Maelstrom [kept] | 1 | Whirlwind: 125% power, costs 6% HP |  |
| 3 | *fork* Bloody Spin [kept] | 1 | Whirlwind: adds Bleed; lifesteal 15% (Whirlwind) |  |
| 4 | **Skullsplitter** (skill) [new] | 1 | An overhead blow on one foe that Staggers; +50% against a foe already Staggered. 30 SP, cooldown 3. |  |
| 4 | *choice* Cleave Mastery [kept] | 2 | Cleave: +10 power |  |
| 4 | *choice* Splitter [kept] | 2 | +4% armor penetration |  |
| 5 | *fork* Head Hunter [new] | 1 | A kill with Skullsplitter splashes the excess damage onto the other foes | `fx:overkill_splash` |
| 5 | *fork* Brain Rattle [new] | 1 | Skullsplitter also delays the foe's turn |  |
| 5 | Momentum [new] | 2 | Each foe hit by Cleave or Whirlwind gives +3 Bloodlust | `mech` |
| 6 | **Reaver's Arc** (skill) [new] | 1 | Three swings at random foes, 45% power each. 35 SP, cooldown 4. | `fx:random_hits` |
| 6 | Weight of Steel [new] | 3 | +4% critical damage with a two-handed weapon |  |
| 7 | *capstone* Unstoppable [new] | 2 | While at 50+ Bloodlust you can't be Staggered or Frozen | `fx:immune`, `mech` |
| 7 | *capstone* Butcher [new] | 2 | Each foe you kill with an area attack gives +6% damage for the rest of the battle (3 max) | `fx:on_kill_stack` |
| 7 | *fork* (start) Rending Cleave [new] | 1 | Cleave also Bleeds |  |
| 7 | *fork* (start) Heavy Cleave [new] | 1 | Cleave ×1.35 power, cooldown +1 |  |
| 8 | **Berserker Rage** (ultimate) [kept] | 1 | Enter a wild rage that massively boosts strength and endurance while becoming enraged. (60 SP, cooldown 8) |  |
| 8 | *fork* Red Mist [kept] | 1 | Berserker Rage: after use: heal pct 0.25 |  |
| 8 | *fork* Howling Rage [kept] | 1 | Berserker Rage: reaches every ally, 50% power |  |

## Bloodshed: "Fenrisulfr's hunger: lifesteal and frenzy."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Blood Feast** (skill) | — | Strike with Fenrisulfr's hunger, spending all your Bloodlust to tear life from your foe and mend your own wounds. (25 SP, cooldown 3) |  |
| 1 | Thirst [kept] | 3 | lifesteal 3%; Basic attacks heal +1% max HP more at full Bloodlust |  |
| 2 | **Rampage** (skill) [kept] | 1 | A savage flurry against one foe that spends all your Bloodlust; devastating on a bleeding target. (25 SP, cooldown 2) |  |
| 2 | Red Thirst [new] | 2 | Below 50% HP: lifesteal +4% |  |
| 3 | Frenzy [kept] | 3 | +4% damage (below 50% HP); +3% physical damage at full Bloodlust (scales with it) |  |
| 3 | *fork* Gorge [kept] | 1 | lifesteal 25% (Rampage) |  |
| 3 | *fork* Frenzied Flurry [kept] | 1 | Rampage: 85% power; Rampage: -1 cooldown |  |
| 4 | **Bloodletting** (skill) [new] | 1 | Open a deep wound: damage and Bleed; your next Blood Feast heals 30% more from a Bleeding foe. 20 SP, cooldown 2. | `mech` |
| 4 | *choice* Feast of Wolves [kept] | 2 | Blood Feast: +10 power |  |
| 4 | *choice* Blood Scent [kept] | 2 | +10% damage (vs foes below 50% HP) |  |
| 5 | *fork* Arterial [new] | 1 | Bloodletting's Bleed lasts 2 turns longer |  |
| 5 | *fork* Blood Price [new] | 1 | Bloodletting costs 5% HP instead of SP and hits 30% harder |  |
| 5 | Hemophage [new] | 2 | Bleeds you inflict deal +10% and heal you for 25% of their damage | `fx:status_source` |
| 6 | **Feeding Frenzy** (skill) [new] | 1 | Three savage bites on one foe, each with 30% lifesteal. 30 SP, cooldown 3. | `fx:multi_hit` |
| 6 | Never Sated [new] | 3 | A kill restores 4% HP and +10 Bloodlust | `fx:on_kill`, `mech` |
| 7 | *capstone* Blood Moon [new] | 2 | Lifesteal past full HP becomes a barrier (up to 20% of max HP) | `fx:overheal_barrier` |
| 7 | *capstone* Wolf's Gorge [new] | 2 | Blood Feast also heals each ally for 30% of what it heals you | `fx:party_leech` |
| 7 | *fork* (start) Bottomless [new] | 1 | Blood Feast keeps half your Bloodlust | `mech` |
| 7 | *fork* (start) Shared Feast [new] | 1 | Blood Feast hits every foe at 50% power |  |
| 8 | **Fenrisulfr's Maw** (ultimate) [kept] | 1 | The Wild Father's jaws close on every foe and drink deep, fed by all your Bloodlust. (50 SP, cooldown 8) |  |
| 8 | *fork* Wild Father's Hunger [kept] | 1 | Fenrisulfr's Maw: one foe, 180% power |  |
| 8 | *fork* Pack Feast [kept] | 1 | Fenrisulfr's Maw: adds Bleed; Fenrisulfr's Maw: +3 duration |  |

## War Wolf: "The tank that will not fall."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Wolf's Frenzy** (skill) | — | Let Arathorn's fury take hold: rage floods your body, your strength surges and Bloodlust rises. (20 SP, cooldown 5) |  |
| 1 | Thick Hide [kept] | 3 | +4% max hp pct, +2 toughness |  |
| 2 | **War Howl** (skill) [kept] | 1 | Howl like the war wolf: foes lose their nerve and footing, and turn on you for two rounds. (20 SP, cooldown 4) |  |
| 2 | Scarred [new] | 2 | −2% damage taken per status on you (3 max) | `fx:debuff_count` |
| 3 | Iron Will [kept] | 3 | −4% damage taken; While Dominant, take 2% less damage |  |
| 3 | *fork* Terrifying Howl [kept] | 1 | War Howl: knocks back +1 |  |
| 3 | *fork* Pack Howl [kept] | 1 | War Howl: after use: self status ENRAGED, after use: self turns 2 |  |
| 4 | **Alpha's Challenge** (skill) [new] | 1 | Roar at every foe: their single-target attacks are drawn to you for 2 turns, and you take 15% less. 25 SP, cooldown 4. | `fx:taunt`, `fx:self_reduce` |
| 4 | *choice* Last Stand [kept] | 2 | −12% damage taken (below 30% HP) |  |
| 4 | *choice* Wolf's Blood [kept] | 2 | regen 1.5% HP/turn |  |
| 5 | *fork* Pack Leader [new] | 1 | Alpha's Challenge also gives allies +10% damage |  |
| 5 | *fork* Bared Fangs [new] | 1 | While Alpha's Challenge lasts, attackers take 15% of their blow back | `fx:shelter` |
| 5 | Thick Skull [new] | 2 | +3% max HP; at 2 ranks, immune to Confused | `fx:immune` |
| 6 | **Howl of the Den** (skill) [new] | 1 | Heal the party 15% and cleanse one status from each ally. 40 SP, cooldown 5. |  |
| 6 | Den Mother [new] | 3 | When an ally would drop below 30% HP, you take 8% of that hit instead | `fx:intercept` |
| 7 | *capstone* Refuse to Die [new] | 2 | Once per battle, a killing blow leaves you at 1 HP and in Frenzy | `fx:save`, `mech` |
| 7 | *capstone* Blood for Blood [new] | 2 | When hit, 15% chance to counter at 70% | `fx:counter` |
| 7 | *fork* (start) Shared Frenzy [new] | 1 | Wolf's Frenzy also gives allies its Strength at 50% |  |
| 7 | *fork* (start) Endless Frenzy [new] | 1 | Wolf's Frenzy lasts 2 turns longer but costs 8% HP |  |
| 8 | **Second Wind** (ultimate) [kept] | 1 | Rise again from the brink with a roar. (40 SP, cooldown 8) |  |
| 8 | *fork* Unkillable [kept] | 1 | Second Wind: adds Reflect; Second Wind: +1 duration |  |
| 8 | *fork* Rally the Pack [kept] | 1 | Second Wind: reaches every ally, 50% power |  |

