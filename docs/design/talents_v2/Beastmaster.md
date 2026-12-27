# Beastmaster: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Predator = Host: Fenrisulfr, Behemoth = Host: Behemoth, Spirit Rites = Manticore Sting. Spirit Hosting is the Beastmaster's mechanic (it lives in its own system, not class_mechanics.json).

## Predator: "Host the hunters: Fenrisulfr and the Manticore."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Host: Fenrisulfr** (skill) | — | Let the wolf spirit in: fast, bleeding strikes that crit more as Kinship grows. While it stays you can't Defend or use items. Cast again to release it. (15 MP, cooldown 1) |  |
| 1 | Feral Strength [kept] | 3 | +4% damage (physical attacks); +1 arcane |  |
| 2 | **Host: Manticore** (skill) [kept] | 1 | Let the Manticore in: venomous, armour-piercing strikes. While it stays magic hurts you more. Cast again to release it. (15 MP, cooldown 1) |  |
| 2 | Pack Instinct [new] | 2 | +3% critical chance while hosting Fenrisulfr | `mech` |
| 3 | *fork* Old Bond [kept] | 1 | Host: Manticore: kinship 2 |  |
| 3 | *fork* Barbed Spirit [kept] | 1 | Host: Manticore: potency 1.5 |  |
| 3 | Venom Glands [kept] | 3 | +5% damage (vs Poison) |  |
| 4 | **Savage Leap** (skill) [new] | 1 | Leap onto a foe: with Fenrisulfr it Bleeds, with the Manticore it Poisons. 25 SP, cooldown 3. | `mech` |
| 4 | *choice* Manticore Fury [kept] | 2 | Manticore Sting: +10 power; Manticores Venom combo +0.1× |  |
| 4 | *choice* Alpha [kept] | 2 | +6% damage (physical attacks) |  |
| 5 | *fork* Throat Tear [new] | 1 | Savage Leap +40% against foes below 50% HP |  |
| 5 | *fork* Leaping Hunt [new] | 1 | After Savage Leap you act first next round | `fx:self_turn` |
| 5 | Scent of Blood [new] | 2 | +5% damage against Bleeding or Poisoned foes |  |
| 6 | **Hunter's Mark** (skill) [new] | 1 | Mark a foe for the hunt: allies deal +10% to it, and its death restores 10% SP to the party. 20 MP, cooldown 4. | `fx:on_kill` |
| 6 | Venom Sacs [new] | 3 | Poisons you inflict deal +8% | `fx:status_source` |
| 7 | *capstone* Apex Predator [new] | 2 | A kill gives +2 Kinship | `mech` |
| 7 | *capstone* Twin Fang Spirit [new] | 2 | While hosting Fenrisulfr, 15% chance to strike twice | `fx:multi_hit`, `mech` |
| 7 | *fork* (start) Moon-Howl [new] | 1 | Host: Fenrisulfr also gives the party +5% critical chance | `fx:aura` |
| 7 | *fork* (start) Feral Bond [new] | 1 | Hosting Fenrisulfr heals you 10% |  |
| 8 | **Call of Fenrisulfr** (ultimate) [kept] | 1 | The Wild Father answers: spectral wolves tear through every foe. Stronger with Fenrisulfr's Kinship. (50 SP, cooldown 8) |  |
| 8 | *fork* Fenrisulfr's Chosen [kept] | 1 | Call of Fenrisulfr: one foe, 170% power |  |
| 8 | *fork* Endless Pack [kept] | 1 | Call of Fenrisulfr: adds Staggered, knocks back +1 |  |

## Behemoth: "Host the great beasts: the Behemoth, the Roc and the old Bear."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Host: Behemoth** (skill) | — | Let the Behemoth in: stone-hard hide and heavy, staggering blows. While it stays you act last. Cast again to release it. (15 MP, cooldown 1) |  |
| 1 | Behemoth Blood [kept] | 3 | +2 vitality, +2 fortitude, +2% max hp pct |  |
| 2 | **Host: Roc** (skill) [kept] | 1 | Let the Roc in: speed, dodge and marking strikes from above. While it stays blows hurt you more. Cast again to release it. (15 MP, cooldown 1) |  |
| 2 | Mountain Hide [new] | 2 | −3% damage taken while hosting the Behemoth | `mech` |
| 3 | *fork* Great Bear [kept] | 1 | Host: Behemoth: spirit great_bear |  |
| 3 | *fork* Stone Hide [kept] | 1 | Host: Behemoth: potency 1.5 |  |
| 3 | Stone Skin [kept] | 3 | −4% damage taken |  |
| 4 | **Trample** (skill) [new] | 1 | Stamp on every foe; 30% chance to Stagger. 30 SP, cooldown 3. |  |
| 4 | *choice* Roc's Wings [kept] | 2 | +2 agility, +2% dodge |  |
| 4 | *choice* Behemoth's Patience [kept] | 2 | −5% damage taken |  |
| 5 | *fork* Stampede [new] | 1 | Trample delays every foe's turn |  |
| 5 | *fork* Crushing Trample [new] | 1 | Trample hits one foe at 1.7× |  |
| 5 | Bear's Endurance [new] | 2 | +4% max HP |  |
| 6 | **Roc's Dive** (skill) [new] | 1 | Dive on one foe from above and Mark it; you act first next round. 25 SP, cooldown 3. | `fx:self_turn` |
| 6 | Elder Hide [new] | 3 | Melee attackers take 4% of their blow back | `fx:passive_thorns` |
| 7 | *capstone* Living Mountain [new] | 2 | While hosting the Behemoth, single-target attacks are drawn to you half the time | `fx:taunt`, `mech` |
| 7 | *capstone* Unmoved [new] | 2 | While hosting the Behemoth, you can't be Staggered or delayed | `fx:immune`, `mech` |
| 7 | *fork* (start) Iron Behemoth [new] | 1 | Host: Behemoth gives more defence but slows you more | `mech` |
| 7 | *fork* (start) Raging Behemoth [new] | 1 | Host: Behemoth trades some defence for +15% damage | `mech` |
| 8 | **Earthshaker** (ultimate) [kept] | 1 | The Behemoth stamps; the ground breaks under every foe. (50 SP, cooldown 8) |  |
| 8 | *fork* Fault Line [kept] | 1 | Earthshaker: knocks back +1 |  |
| 8 | *fork* Elder Bear [kept] | 1 | Earthshaker: 120% power, adds Bleed |  |

## Spirit Rites: "Shaman rites: war paint, the spirit drum, offerings."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Manticore Sting** (skill) | — | A manticore's tail lashes out from your back and injects its venom. Stronger with every pip of Kinship while a spirit that knows it is hosted. (20 SP, cooldown 3) |  |
| 1 | War Paint [kept] | 3 | kinship start 1 |  |
| 2 | **Spirit Drum** (skill) [kept] | 1 | Beat the spirit drum: +2 Kinship now, and your allies share a little of your spirit's power for 2 turns. (15 MP, cooldown 4) |  |
| 2 | Drum Rhythm [new] | 2 | Spirit Drum gives +1 more Kinship | `mech` |
| 3 | Offering [kept] | 3 | upkeep 1 |  |
| 3 | *fork* Thunder Drum [kept] | 1 | Spirit Drum: stagger True |  |
| 3 | *fork* Calming Drum [kept] | 1 | Spirit Drum: calm 3 |  |
| 4 | **Spirit Totem** (skill) [new] | 1 | Plant a totem for 3 turns: allies regenerate 3% HP and SP a turn. 25 MP, cooldown 4. | `fx:ground` |
| 4 | *choice* Two Hearts [kept] | 2 | keep on switch 0.5, upkeep 1 |  |
| 4 | *choice* Spirit's Due [kept] | 1 | no drawback at 5 |  |
| 5 | *fork* War Totem [new] | 1 | The totem gives allies +10% damage instead | `fx:aura` |
| 5 | *fork* Ward Totem [new] | 1 | The totem cuts allies' damage taken by 10% instead | `fx:shelter` |
| 5 | Shaman's Paint [new] | 2 | Totems and the Spirit Drum last 1 turn longer |  |
| 6 | **Spirit Walk** (skill) [new] | 1 | Swap your hosted spirit with no drawback and keep all your Kinship. 15 MP, cooldown 3. | `mech` |
| 6 | Ancestral Hunt [new] | 3 | The party deals +2% damage while you host a spirit | `fx:aura`, `mech` |
| 7 | *capstone* Spirit Council [new] | 2 | Allies share 15% of your hosted spirit's bonuses | `mech` |
| 7 | *capstone* Sacred Sting [new] | 2 | Manticore Sting's venom stacks once more | `mech` |
| 7 | *fork* (start) Paralysing Sting [new] | 1 | Manticore Sting also delays the foe's turn |  |
| 7 | *fork* (start) Spreading Venom [new] | 1 | Manticore Sting hits every foe at 50% |  |
| 8 | **Great Hunt** (ultimate) [kept] | 1 | Host a second spirit beside the first for 3 turns. (40 MP, cooldown 8) |  |
| 8 | *fork* Avatar [kept] | 1 | Great Hunt: avatar True |  |
| 8 | *fork* Pack Spirit [kept] | 1 | Great Hunt: pack True |  |

