# Druid: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Grove = Thorn Lash, Bloom = Wild Protection, Purifier = Cleansing Rain. **Rebirth** stays a core Druid skill outside the trees, like the other revives. Druid has no class mechanic today; its depth comes from summons.

## Grove: "Call the spirits of the grove to guard and mend."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Thorn Lash** (skill) | — | Lash a foe with thorned vines: modest earth damage, and the thorns slow it (it acts later). (15 MP, cooldown 2) |  |
| 1 | Grove Kinship [kept] | 3 | summons turns 1 |  |
| 2 | **Call the Grove** (skill) [kept] | 1 | Wake a treant for 3 turns: it guards and draws the enemy's blows. (25 MP, cooldown 3) |  |
| 2 | Elder Roots [new] | 2 | Summons +3% HP; at 2 ranks they last 1 turn longer |  |
| 3 | Deep Roots [kept] | 3 | summons power 0.06 |  |
| 3 | *fork* Alraune Sprout [kept] | 1 | Call the Grove: id alraune_sprout |  |
| 3 | *fork* Thornbark [kept] | 1 | Call the Grove: id thornbark_treant |  |
| 4 | **Spirit of the Glade** (skill) [new] | 1 | Wake a dryad for 3 turns: it heals the most hurt ally each turn. 30 MP, cooldown 4. |  |
| 4 | *choice* Verdant Bond [kept] | 2 | summons heal share 0.4 |  |
| 4 | *choice* Wild Pact [kept] | 1 | summons fall cleanse 1 |  |
| 5 | *fork* Dryad's Song [new] | 1 | The dryad also cleanses one status a turn |  |
| 5 | *fork* Wild Dryad [new] | 1 | The dryad lashes foes with thorns instead of healing |  |
| 5 | Overgrowth [new] | 2 | Thorn Lash slows its foe further |  |
| 6 | **Entangling Roots** (skill) [new] | 1 | Roots grip every foe: −20 speed and no dodging for 2 turns. 35 MP, cooldown 4. | `fx:no_dodge` |
| 6 | Forest's Wrath [new] | 3 | Your summons deal +4% damage |  |
| 7 | *capstone* Elandria's Chosen [new] | 2 | When one of your summons falls, the party heals 8% | `fx:summon_fall` |
| 7 | *capstone* Living Wall [new] | 2 | Your summons take 10% of the blows aimed at allies | `fx:intercept` |
| 7 | *fork* (start) Grasping Thorns [new] | 1 | Thorn Lash also roots: the foe can't dodge for 2 turns | `fx:no_dodge` |
| 7 | *fork* (start) Thorn Whip [new] | 1 | Thorn Lash hits every foe at 50% |  |
| 8 | **Heart of the Forest** (ultimate) [kept] | 1 | Call the Elder Treant for the rest of the battle: it guards the party and cleanses one ill each turn. (50 MP, cooldown 8) |  |
| 8 | *fork* Wolves of Elandria [kept] | 1 | Heart of the Forest: id grove_wolf, count 2, no_limit True, turns -1 |  |
| 8 | *fork* Blooming Heart [kept] | 1 | Heart of the Forest: id blooming_heart |  |

## Bloom: "Healing that grows: the flower spirit Alraune."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Wild Protection** (skill) | — | Elandria's grace protects you and restores your health (35 MP / 10 SP, cooldown 5) |  |
| 1 | Verdant Bloom [kept] | 3 | +6% healing |  |
| 2 | **Alraune's Kiss** (skill) [kept] | 1 | A blossom's kiss that heals and keeps healing. (25 MP, cooldown 3) |  |
| 2 | Sap Flow [new] | 2 | Your heals-over-time are 8% stronger | `fx:status_source` |
| 3 | Lifesap [kept] | 3 | Alraune's Kiss: +8 power |  |
| 3 | *fork* Pollen Cloud [kept] | 1 | Alraune's Kiss: reaches every ally, 55% power |  |
| 3 | *fork* Thorned Kiss [kept] | 1 | Alraune's Kiss: adds Reflect |  |
| 4 | **Blossom Shield** (skill) [new] | 1 | A barrier of petals on an ally (20% of your max MP); when it breaks, it heals 10%. 25 MP, cooldown 3. |  |
| 4 | *choice* Perennial [kept] | 2 | Alraune's Kiss: +1 duration |  |
| 4 | *choice* Bloom [kept] | 2 | +7% healing |  |
| 5 | *fork* Petal Storm [new] | 1 | When the Blossom Shield breaks, it cuts the attacker | `fx:passive_thorns` |
| 5 | *fork* Full Bloom [new] | 1 | Blossom Shield covers every ally at 50% |  |
| 5 | Photosynthesis [new] | 2 | +2% MP a turn while every ally is above 50% HP | `fx:hp_above_cond` |
| 6 | **Seed of Life** (skill) [new] | 1 | Plant a seed in an ally: if they fall in the next 4 turns, they rise at 30% HP. 40 MP, cooldown 6. | `fx:pre_revive` |
| 6 | Green Thumb [new] | 3 | +3% healing; at 3 ranks, 25% of overhealing becomes a barrier | `fx:overheal_barrier` |
| 7 | *capstone* Evergreen [new] | 2 | Your heals-over-time spread to a second ally at 50% | `fx:dot_spread` |
| 7 | *capstone* Alraune's Favour [new] | 2 | +20% healing on allies below 30% HP | `fx:heal_cond` |
| 7 | *fork* (start) Shared Protection [new] | 1 | Wild Protection also covers the most hurt ally | `fx:multi_target` |
| 7 | *fork* (start) Bark Skin [new] | 1 | Wild Protection gives much more defence but no longer heals |  |
| 8 | **Garden of Elandria** (ultimate) [kept] | 1 | Raise a living garden that heals and shields. (50 MP, cooldown 8) |  |
| 8 | *fork* Eternal Garden [kept] | 1 | Garden of Elandria: reaches every ally, 60% power |  |
| 8 | *fork* Living Garden [kept] | 1 | Garden of Elandria: +1 duration; Garden of Elandria: after use: mp pct 0.2 |  |

## Purifier: "Cleanse allies, purge blight, slow foes with thorns."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Cleansing Rain** (skill) | — | A gentle rain washes poison, bleeding, burns and curses from the party, with a small heal. (30 MP, cooldown 4) |  |
| 1 | Spring Water [kept] | 3 | +1 faith, +1 mind |  |
| 2 | **Bramble Lash** (skill) [kept] | 1 | Whip the foe with thorned brambles that leave it bleeding. (20 MP, cooldown 2) |  |
| 2 | Clear Water [new] | 2 | Each status you cleanse heals its bearer 3% | `fx:on_cleanse` |
| 3 | Nature's Grasp [kept] | 3 | +5% status chance |  |
| 3 | *fork* Bramble Field [kept] | 1 | Bramble Lash: hits every foe, 60% power |  |
| 3 | *fork* Strangling Briar [kept] | 1 | Bramble Lash: adds Poison, knocks back +1 |  |
| 4 | **Purge** (skill) [new] | 1 | Strip up to 2 buffs from a foe; earth damage for each removed. 25 MP, cooldown 4. | `fx:dispel` |
| 4 | *choice* Purity [kept] | 2 | Cleansing Rain: +10 power |  |
| 4 | *choice* Wellspring [kept] | 1 | Cleansing Rain: -1 cooldown |  |
| 5 | *fork* Absorb [new] | 1 | A buff Purge strips moves to you | `fx:buff_steal` |
| 5 | *fork* Mass Purge [new] | 1 | Purge strips 1 buff from every foe |  |
| 5 | Thorned Mind [new] | 2 | Bleed and Poison you inflict last 1 turn longer | `fx:status_duration` |
| 6 | **Briar Cage** (skill) [new] | 1 | Cage a foe in briars: for 3 turns it takes earth damage each time it acts. 30 MP, cooldown 4. | `fx:act_punish` |
| 6 | Pure Spring [new] | 3 | The party resists statuses 4% better | `fx:status_resist` |
| 7 | *capstone* Elandria's Ward [new] | 2 | An ally you cleanse is immune to that status for 2 turns | `fx:grant_immune` |
| 7 | *capstone* Withering Rain [new] | 2 | Cleansing Rain also deals earth damage to every foe |  |
| 7 | *fork* (start) Healing Rain [new] | 1 | Cleansing Rain ×1.5 healing but no cleanse |  |
| 7 | *fork* (start) Acid Rain [new] | 1 | Cleansing Rain also Poisons every foe |  |
| 8 | **Elandria's Renewal** (ultimate) [kept] | 1 | Elandria's spring runs through the party: a strong heal that also washes away every harmful status, and keeps mending. (50 MP, cooldown 8) |  |
| 8 | *fork* Lasting Renewal [kept] | 1 | Elandria's Renewal: +1 duration; Elandria's Renewal:  |  |
| 8 | *fork* Flowing Renewal [kept] | 1 | Elandria's Renewal: after use: mp pct 0.2 |  |

