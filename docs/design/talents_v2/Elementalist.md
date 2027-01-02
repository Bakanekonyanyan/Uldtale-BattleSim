# Elementalist: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Conflux = Blazing Ice Spear, Stormcalling = Volcanic Thunder Storm, Fifth Element = Arcane Clarity. **Firebolt, Frost Shard and Spark** stay core Elementalist skills (attunement needs them).

## Conflux: "Fire and ice, the classic contradiction."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Blazing Ice Spear** (skill) | — | Fusion (Fire + Ice): hurl a blazing frozen spear at the enemy, exploding on impact. (20 MP / 5 SP, cooldown 1) |  |
| 1 | Searing Mind [kept] | 3 | +4% damage (Fire/Ice) |  |
| 2 | **Glacial Prison** (skill) [kept] | 1 | Encase the foe in ice. (20 MP, cooldown 3) |  |
| 2 | Thermal Flux [new] | 2 | +4% damage when you alternate Fire and Ice | `mech` |
| 3 | Thermodynamics [kept] | 3 | Thermal Shock combo +0.1×; Steam Burst combo +0.1×; Fusion spells +5% power |  |
| 3 | *fork* Permafrost [kept] | 1 | Glacial Prison: knocks back +1; Glacial Prison: +1 duration |  |
| 3 | *fork* Frostburn [kept] | 1 | Glacial Prison: adds Burn, becomes Fire |  |
| 4 | **Flash Freeze** (skill) [new] | 1 | Freeze a Burning foe solid: the Burn is consumed for +60% ice damage. 25 MP, cooldown 3. | `fx:detonate` |
| 4 | *choice* Spear Mastery [kept] | 2 | Blazing Ice Spear: +10 power |  |
| 4 | *choice* Searing Focus [kept] | 2 | +8% damage (Fire/Ice) |  |
| 5 | *fork* Shatter [new] | 1 | A foe Flash Frozen takes +30% from the next hit |  |
| 5 | *fork* Deep Freeze [new] | 1 | Flash Freeze's Freeze lasts 1 turn longer |  |
| 5 | Kindling [new] | 2 | Burns you inflict deal +10% | `fx:status_source` |
| 6 | **Cinder Storm** (skill) [new] | 1 | A storm of fire and ice over every foe; attunes both. 40 MP, cooldown 4. | `mech` |
| 6 | Heat Shield [new] | 3 | −3% fire and ice damage taken |  |
| 7 | *capstone* Perfect Contradiction [new] | 2 | Fire + Ice fusions are always critical hits | `mech` |
| 7 | *capstone* Wildfire [new] | 2 | When a Burning foe dies, its Burn spreads to another foe | `fx:dot_spread` |
| 7 | *fork* (start) Twin Spears [new] | 1 | Blazing Ice Spear hits two foes at 70% | `fx:multi_target` |
| 7 | *fork* (start) Lance of Winter [new] | 1 | Blazing Ice Spear also Freezes |  |
| 8 | **Meteor** (ultimate) [kept] | 1 | Pull a burning star down on every foe. (55 MP, cooldown 8) |  |
| 8 | *fork* Comet [kept] | 1 | Meteor: one foe, 170% power |  |
| 8 | *fork* Ice Meteor [kept] | 1 | Meteor: adds Freeze, becomes Ice |  |

## Stormcalling: "Water, wind and lightning."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Volcanic Thunder Storm** (skill) | — | Fusion (Lightning + Fire): call down a storm of lightning that shocks and burns all enemies. (40 MP, cooldown 4) |  |
| 1 | Static Mind [kept] | 3 | +4% damage (Lightning/Water/Wind) |  |
| 2 | **Tidal Wave** (skill) [kept] | 1 | A wave crashes over every foe and leaves them drenched. (25 MP, cooldown 4) |  |
| 2 | Static Charge [new] | 2 | Each lightning hit gives your next lightning spell +2% (5 max) | `fx:focus_stack` |
| 3 | Conduction Mastery [kept] | 3 | Conduction combo +0.1×; Overload combo +0.1× |  |
| 3 | *fork* Riptide [kept] | 1 | Tidal Wave: knocks back +1 |  |
| 3 | *fork* Charged Rain [kept] | 1 | Tidal Wave: adds Shock, becomes Lightning |  |
| 4 | **Chain Lightning** (skill) [new] | 1 | Lightning leaps through 3 foes, 20% weaker each jump. 30 MP, cooldown 3. | `fx:bounce` |
| 4 | *choice* Storm Mastery [kept] | 2 | Volcanic Thunder Storm: +10 power |  |
| 4 | *choice* Storm Caller [kept] | 2 | +8% damage (Water/Lightning/Wind) |  |
| 5 | *fork* Forked Lightning [new] | 1 | Chain Lightning leaps 5 times at 60% |  |
| 5 | *fork* Grounding Arc [new] | 1 | Each leap of Chain Lightning Shocks |  |
| 5 | Eye of the Storm [new] | 2 | +4 speed |  |
| 6 | **Thunderhead** (skill) [new] | 1 | A storm cloud for 3 turns: it strikes every foe at the start of their turns. 40 MP, cooldown 5. | `fx:ground` |
| 6 | Downpour [new] | 3 | Soaked you inflict lasts 1 turn longer; +4% lightning damage to Soaked foes | `fx:status_duration` |
| 7 | *capstone* Superconductor [new] | 2 | Lightning on a Soaked foe leaps to another for free | `fx:bounce` |
| 7 | *capstone* Gale Force [new] | 2 | Wind hits have a 20% chance to delay the foe's turn |  |
| 7 | *fork* (start) Focused Storm [new] | 1 | Volcanic Thunder Storm hits one foe at 1.7× |  |
| 7 | *fork* (start) Lingering Storm [new] | 1 | Volcanic Thunder Storm leaves a Thunderhead for 2 turns | `fx:ground` |
| 8 | **Tempest** (ultimate) [kept] | 1 | A living storm of wind and lightning. (55 MP, cooldown 8) |  |
| 8 | *fork* Eye of the Tempest [kept] | 1 | Tempest: one foe, 170% power |  |
| 8 | *fork* Monsoon [kept] | 1 | Tempest: adds Soaked; Tempest: +1 duration |  |

## The Fifth Element: "Conversion of the four, toward Aether."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Arcane Clarity** (skill) | — | Enter a meditative state that boosts intelligence, mind, and arcane power. (30 MP / 10 SP, cooldown 5) |  |
| 1 | Arcane Study [kept] | 3 | +2 intelligence, +2 arcane |  |
| 2 | **Elemental Convergence** (skill) [kept] | 1 | Fire, ice, lightning and earth fused in one bolt; it answers any combo. Fusion: any two different elements attuned. (30 MP, cooldown 3) |  |
| 2 | Aether Sense [new] | 2 | +3% damage per element used this battle (4 max) | `mech` |
| 3 | Overflowing Mana [kept] | 3 | regen 3% MP/turn; Overcharge +10% |  |
| 3 | *fork* Prismatic Split [kept] | 1 | Elemental Convergence: hits every foe, 75% power |  |
| 3 | *fork* Unstable Core [kept] | 1 | Elemental Convergence: 135% power; Elemental Convergence: +10 mp cost |  |
| 4 | **Mana Shield** (skill) [new] | 1 | For 3 turns, half the damage you take comes from MP instead. 20 MP, cooldown 5. | `fx:mana_shield` |
| 4 | *choice* Eccentric Genius [kept] | 2 | +5% critical hit rate |  |
| 4 | *choice* Aether Tap [kept] | 2 | regen 3% MP/turn; Fusion spells refund 15% of their MP |  |
| 5 | *fork* Reflective Shield [new] | 1 | Mana Shield turns 20% of what it absorbs back on the attacker | `fx:shelter` |
| 5 | *fork* Deep Shield [new] | 1 | Mana Shield absorbs 70%, at a higher MP cost per point |  |
| 5 | Spell Echo [new] | 2 | 8% chance a spell casts twice | `fx:echo` |
| 6 | **Elemental Overload** (skill) [new] | 1 | Your next spell strikes as whichever element the foe resists least, +20%. 30 MP, cooldown 4. | `fx:best_element` |
| 6 | Infinite Well [new] | 3 | +3% max MP |  |
| 7 | *capstone* Aether Form [new] | 2 | +12% spell damage while at full MP | `fx:resource_cond` |
| 7 | *capstone* Overcharge Master [new] | 2 | Overcharge never backfires | `mech` |
| 7 | *fork* (start) Shared Clarity [new] | 1 | Arcane Clarity reaches every ally at 50% |  |
| 7 | *fork* (start) Burning Clarity [new] | 1 | Arcane Clarity +40% power, but costs 5% HP a turn while it lasts |  |
| 8 | **Aether Nova** (ultimate) [kept] | 1 | A glimpse of the fifth element: pure Aether, beyond any resistance. (60 MP, cooldown 8) |  |
| 8 | *fork* Singularity [kept] | 1 | Aether Nova: one foe, 170% power |  |
| 8 | *fork* Afterglow [kept] | 1 | Aether Nova: after use: mp pct 0.25 |  |

