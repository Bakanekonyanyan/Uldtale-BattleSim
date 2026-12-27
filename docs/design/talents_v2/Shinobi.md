# Shinobi: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Kage = Smoke Bomb, Ninjutsu = Water Dragon Jutsu, Tools = Lightning Kunai. **Release** stays a core Shinobi skill outside the trees (the hand-seal mechanic needs it). The Tools tree keeps its tier-3 skill (Poison Blade) as an extra.

## Kage: "Shadow arts and assassination."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Smoke Bomb** (skill) | — | Vanish in a burst of smoke; foes lose sight of you and swing at shadows. (15 SP, cooldown 4) |  |
| 1 | Silent Steps [kept] | 3 | +2% dodge, +2% critical hit rate |  |
| 2 | **Shadow Mark** (skill) [kept] | 1 | Brand the target with Tsukuyomi's shadow; it cannot hide from you. (15 SP, cooldown 3) |  |
| 2 | Unseen Blade [new] | 2 | +8% damage against Blinded foes |  |
| 3 | Lethality [kept] | 3 | +5% damage (Pierce hits) |  |
| 3 | *fork* Veil [kept] | 1 | Shadow Mark: after use: self status EVASIVE, after use: self turns 2 |  |
| 3 | *fork* Death Mark [kept] | 1 | Shadow Mark: adds Blind |  |
| 4 | **Shadow Step** (skill) [new] | 1 | Vanish: you can't be targeted until your next turn, and your next attack deals +30%. 20 SP, cooldown 4. | `fx:untargetable` |
| 4 | *choice* Assassin [kept] | 2 | Assassinate combo +0.15× |  |
| 4 | *choice* Ghost Step [kept] | 2 | +3% dodge |  |
| 5 | *fork* Ambush [new] | 1 | Shadow Step's next attack is a critical hit | `fx:next_crit` |
| 5 | *fork* Body Flicker [new] | 1 | After Shadow Step you act first next round | `fx:self_turn` |
| 5 | Tsukuyomi's Veil [new] | 2 | +3% dodge; +5% critical chance while foes are in your smoke |  |
| 6 | **Shadow Puppet** (skill) [new] | 1 | Bind a Marked foe's shadow: its next attack hits another foe. 25 MP, cooldown 5. | `fx:redirect_foe` |
| 6 | Killing Silence [new] | 3 | +5% damage on your first hit against each foe | `fx:first_strike` |
| 7 | *capstone* Assassinate [new] | 2 | Your hits kill non-boss foes below 12% HP outright | `fx:execute` |
| 7 | *capstone* Night Walker [new] | 2 | A kill makes you untargetable until your next turn | `fx:on_kill`, `fx:untargetable` |
| 7 | *fork* (start) Choking Smoke [new] | 1 | Smoke Bomb also Poisons |  |
| 7 | *fork* (start) Smoke Screen [new] | 1 | Smoke Bomb also gives allies +10% dodge for 2 turns |  |
| 8 | **Moonless Night** (ultimate) [kept] | 1 | Vanish into darkness and strike once, perfectly. (50 SP, cooldown 8) |  |
| 8 | *fork* New Moon [kept] | 1 | +60% damage (Moonless Night, vs Marked) |  |
| 8 | *fork* Night of Knives [kept] | 1 | Moonless Night: hits every foe, 55% power |  |

## Ninjutsu: "Fire, water and lightning techniques."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Water Dragon Jutsu** (skill) | — | A serpent of water crashes over the target, leaving it drenched and sluggish. (25 MP, cooldown 3) |  |
| 1 | Chakra Flow [kept] | 3 | +2 intelligence, +2 spell power; Released jutsu +4% power |  |
| 2 | **Phoenix Flower** (skill) [kept] | 1 | Fire release: a spray of burning flowers. (25 MP, cooldown 3) |  |
| 2 | Hand Speed [new] | 2 | Released jutsu +3% per seal in the row | `mech` |
| 3 | Elemental Affinity [kept] | 3 | +5% damage (Fire/Water/Lightning) |  |
| 3 | *fork* Phoenix Bloom [kept] | 1 | Phoenix Flower: one foe, 160% power |  |
| 3 | *fork* Water Release [kept] | 1 | Phoenix Flower: inflicts Soaked, becomes Water |  |
| 4 | **Earth Wall Jutsu** (skill) [new] | 1 | Raise an earth wall before the party: −15% damage taken for 2 turns. 25 MP, cooldown 4. | `fx:shelter` |
| 4 | *choice* Conductor [kept] | 2 | Conduction combo +0.15× |  |
| 4 | *choice* Chakra Control [kept] | 2 | regen 3% MP/turn; One more seal a turn |  |
| 5 | *fork* Mud Wall [new] | 1 | Attackers who hit the wall are Slowed | `fx:thorns_status` |
| 5 | *fork* Spiked Wall [new] | 1 | Attackers take 15% of the blow back | `fx:shelter` |
| 5 | Elemental Chain [new] | 2 | +8% damage when a jutsu uses a different element from your last | `fx:focus_stack` |
| 6 | **Chain Lightning Jutsu** (skill) [new] | 1 | Lightning that leaps through 3 foes, 20% weaker each jump. 30 MP, cooldown 3. | `fx:bounce` |
| 6 | Chakra Reserve [new] | 3 | +3% max MP; jutsu cost 3% less | `fx:cost_pct` |
| 7 | *capstone* Forbidden Jutsu [new] | 2 | Once per battle, a Release costs no MP and deals +40% | `mech` |
| 7 | *capstone* Elemental Mastery [new] | 2 | Combo bonus: Conduction and Steam Burst +10% |  |
| 7 | *fork* (start) Twin Dragons [new] | 1 | Water Dragon Jutsu hits two foes | `fx:multi_target` |
| 7 | *fork* (start) Drowning Dragon [new] | 1 | Water Dragon's Soaked lasts 2 turns longer and drains 5% MP a turn | `fx:status_source` |
| 8 | **Raijin's Descent** (ultimate) [kept] | 1 | Lightning release: the storm god's strike falls on every foe. (50 MP, cooldown 8) |  |
| 8 | *fork* Raijin's Spear [kept] | 1 | Raijin's Descent: one foe, 170% power |  |
| 8 | *fork* Thunder Cloud [kept] | 1 | Raijin's Descent: knocks back +1 |  |

## Shinobi Tools: "Kunai, shuriken and smoke."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Lightning Kunai** (skill) | — | Hurl a kunai wreathed in lightning that finds the gaps in any guard. (20 SP, cooldown 2) |  |
| 1 | Quick Hands [kept] | 3 | Lightning Kunai: +5 power, -2 sp cost |  |
| 2 | **Shuriken Storm** (skill) [kept] | 1 | A fan of shuriken across every foe. (15 SP, cooldown 2) |  |
| 2 | Sharpened Steel [new] | 2 | +4% critical chance with pierce damage |  |
| 3 | **Vanishing** (skill) [kept] | 1 | Coat your weapon in venom, dealing damage over time. (5 MP / 30 SP, cooldown 4) |  |
| 3 | *fork* Caltrops [kept] | 1 | Shuriken Storm: knocks back +1 |  |
| 3 | *fork* Blinding Powder [kept] | 1 | Shuriken Storm: adds Blind |  |
| 4 | **Explosive Tag** (skill) [new] | 1 | Plant a tag on a foe: at the start of its next turn it explodes for heavy fire damage, 30% to the other foes. 20 SP, cooldown 3. | `fx:delayed` |
| 4 | *choice* Poisoned Tools [kept] | 2 | +10% status chance; A second attack action each turn (80% damage) |  |
| 4 | *choice* Smoke and Mirrors [kept] | 2 | −4% damage taken |  |
| 5 | *fork* Chain Tags [new] | 1 | When the tag explodes it plants a new one on another foe | `fx:bounce` |
| 5 | *fork* Paper Bomb [new] | 1 | Explosive Tag ×1.5 power, no splash |  |
| 5 | Poison Mastery [new] | 2 | Poisons you inflict deal +12% | `fx:status_source` |
| 6 | **Wire Snare** (skill) [new] | 1 | Wire wraps a foe: it loses its next turn (bosses are only delayed). 30 SP, cooldown 5. |  |
| 6 | Toolbelt [new] | 3 | +4% damage with Lightning Kunai, Shuriken Storm and Explosive Tag |  |
| 7 | *capstone* Hidden Arsenal [new] | 2 | Your second attack has a 15% chance to inflict a random status | `mech` |
| 7 | *capstone* Kunai Rain [new] | 2 | Lightning Kunai also hits a second foe at 50% | `fx:bounce` |
| 7 | *fork* (start) Conductive Kunai [new] | 1 | Lightning Kunai +40% against Soaked foes, and Shocks |  |
| 7 | *fork* (start) Twin Kunai [new] | 1 | Lightning Kunai hits two foes at 70% | `fx:multi_target` |
| 8 | **Shadow Clone** (ultimate) [kept] | 1 | Split into shadow clones; foes strike the wrong you. (40 SP, cooldown 8) |  |
| 8 | *fork* Clone Assault [kept] | 1 | Shadow Clone: adds Enraged |  |
| 8 | *fork* Body Replacement [kept] | 1 | Shadow Clone: +2 duration; Shadow Clone: after use: heal pct 0.15 |  |

