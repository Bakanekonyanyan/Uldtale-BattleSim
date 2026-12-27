# Cleric: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Battle Priest = Bless, Restoration = Healing Light, Inquisitor = Smite. **Dawn's Return** stays a core Cleric skill. Smite Mastery stays in Battle Priest (Smite is usable by every Cleric).

## Battle Priest: "Mace, mail and divine wrath."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Bless** (skill) | — | Bestow a blessing that increases strength. (30 MP / 5 SP, cooldown 5) |  |
| 1 | Holy Might [kept] | 3 | +2 strength; +3% damage (physical attacks) |  |
| 2 | **Hammer of Dawn** (skill) [kept] | 1 | A blessed blow that rocks the foe on its feet. (5 MP / 20 SP, cooldown 2) |  |
| 2 | Armoured Faith [new] | 2 | +3 Toughness in heavy armour | `fx:cond_stats` |
| 3 | Crushing Faith [kept] | 3 | +5% damage (Blunt hits) |  |
| 3 | *fork* Ringing Blow [kept] | 1 | Hammer of Dawn: knocks back +1 |  |
| 3 | *fork* Blessed Hammer [kept] | 1 | Hammer of Dawn: after use: heal pct 0.08; hammer skills store +1 Grace |  |
| 4 | **Shatter** (skill) [new] | 1 | A crushing blow that breaks the foe's armour: −20% defence for 3 turns. 25 SP, cooldown 3. |  |
| 4 | *choice* Smite Mastery [kept] | 2 | Smite: +10 power |  |
| 4 | *choice* Mail of Faith [kept] | 2 | -2% damage taken per Grace pip (per rank) |  |
| 5 | *fork* Shattering Faith [new] | 1 | Shatter stores 2 Grace | `mech` |
| 5 | *fork* Ringing Shatter [new] | 1 | Shatter hits every foe at 60% |  |
| 5 | Holy Retaliation [new] | 2 | When hit, 10% chance to answer with a Smite | `fx:counter` |
| 6 | **Righteous Charge** (skill) [new] | 1 | Charge one foe; half the damage dealt becomes your barrier. 30 SP, cooldown 4. | `fx:damage_to_barrier` |
| 6 | Templar [new] | 3 | +3% damage and healing while above 50% HP | `fx:hp_above_cond` |
| 7 | *capstone* Avatar of Dawn [new] | 2 | At 5 Grace, your attacks heal the most hurt ally for 8% of the damage | `fx:party_leech`, `mech` |
| 7 | *capstone* Unbowed [new] | 2 | Once per battle, a killing blow leaves you at 1 HP with 2 Grace | `fx:save`, `mech` |
| 7 | *fork* (start) War Blessing [new] | 1 | Bless reaches every ally at 50% and also raises Agility |  |
| 7 | *fork* (start) Blessing of Grace [new] | 1 | Bless stores 1 Grace | `mech` |
| 8 | **Solara's Hammer** (ultimate) [kept] | 1 | Bring down the Radiant Dawn's hammer on one foe. Spends all Grace: +15% damage per pip. (10 MP / 40 SP, cooldown 8) |  |
| 8 | *fork* Hammerfall [kept] | 1 | Solara's Hammer: hits every foe, 60% power |  |
| 8 | *fork* Anvil of Dawn [kept] | 1 | +50% damage (Solara's Hammer, vs Staggered) |  |

## Restoration: "Healing that can mend the gravest wound."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Healing Light** (skill) | — | Cast healing light to restore health. Spends all Grace for a bigger heal. (35 MP / 5 SP, cooldown 3) |  |
| 1 | Healing Hands [kept] | 3 | +6% healing |  |
| 2 | **Divine Blessing** (skill) [kept] | 1 | Grant divine protection, greatly boosting fortitude and endurance while regenerating health. (45 MP / 5 SP, cooldown 6) |  |
| 2 | Radiance [new] | 2 | +6% healing on allies below 50% HP | `fx:heal_cond` |
| 3 | Devout [kept] | 3 | +2 faith, +2 mind |  |
| 3 | *fork* Choir [kept] | 1 | Divine Blessing: reaches every ally, 60% power |  |
| 3 | *fork* Sanctified [kept] | 1 | Divine Blessing: adds Reflect; Divine Blessing: +1 duration |  |
| 4 | **Prayer of Mending** (skill) [new] | 1 | A prayer that leaps 3 times, healing whoever is most hurt each time. 35 MP, cooldown 3. | `fx:bounce` |
| 4 | *choice* Blessed Light [kept] | 2 | Healing Light: +10 power |  |
| 4 | *choice* Abundant Grace [kept] | 2 | +1 max Grace (per rank); regen 1.5% MP/turn |  |
| 5 | *fork* Long Prayer [new] | 1 | Prayer of Mending leaps 5 times at 70% |  |
| 5 | *fork* Shielding Prayer [new] | 1 | Each leap also leaves a small ward |  |
| 5 | Overflowing Grace [new] | 2 | 20% of your overhealing becomes a barrier | `fx:overheal_barrier` |
| 6 | **Guardian Angel** (skill) [new] | 1 | Watch over an ally: the next blow that would fell them in 3 turns heals them 40% instead. 40 MP, cooldown 6. | `fx:pre_revive` |
| 6 | Gentle Hands [new] | 3 | Heals cost 4% less | `fx:cost_pct` |
| 7 | *capstone* Font of Grace [new] | 2 | Healing an ally to full gives 1 more Grace and restores 3% MP | `mech` |
| 7 | *capstone* Shared Light [new] | 2 | Healing Light also heals the second most hurt ally for 30% | `fx:multi_target` |
| 7 | *fork* (start) Swift Light [new] | 1 | Healing Light cooldown −1, ×0.8 power |  |
| 7 | *fork* (start) Burning Light [new] | 1 | Healing Light's overhealing burns the weakest foe | `fx:overheal_damage` |
| 8 | **Miracle** (ultimate) [kept] | 1 | A true miracle of the Dawn: an enormous heal. With 5+ Grace it reaches the whole party. (50 MP, cooldown 8) |  |
| 8 | *fork* Mass Miracle [kept] | 1 | Miracle: reaches every ally, 60% power |  |
| 8 | *fork* Lasting Miracle [kept] | 1 | Miracle: adds Regeneration; Miracle: +3 duration |  |

## Inquisitor: "Purging fire and judgement."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Smite** (skill) | — | Call down holy power to damage foes. Stores 1 Grace when it hits. (20 MP / 5 SP, cooldown 2) |  |
| 1 | Zeal of the Dawn [kept] | 3 | +4% damage (Holy) |  |
| 2 | **Purifying Flame** (skill) [kept] | 1 | Holy fire that sears the unclean. (25 MP, cooldown 3) |  |
| 2 | Hunt the Heretic [new] | 2 | +5% damage against Marked or Branded foes |  |
| 3 | Judgement Mastery [kept] | 3 | Judgement combo +0.1×; Purge combo +0.1× |  |
| 3 | *fork* Pyre [kept] | 1 | Purifying Flame: hits every foe, 60% power |  |
| 3 | *fork* Branding [kept] | 1 | Purifying Flame: adds Marked; hitting a Marked foe stores +1 Grace |  |
| 4 | **Condemn** (skill) [new] | 1 | Brand a foe and Seal it for 2 turns. 25 MP, cooldown 4. | `fx:no_dodge` |
| 4 | *choice* Heretic Bane [kept] | 2 | +10% damage (vs Burn) |  |
| 4 | *choice* Zealotry [kept] | 2 | +6% damage (magical attacks); a heal spending 3+ Grace burns the weakest foe |  |
| 5 | *fork* Mass Condemnation [new] | 1 | Condemn hits every foe for 1 turn |  |
| 5 | *fork* Penance [new] | 1 | A Condemned foe takes holy damage each time it acts | `fx:act_punish` |
| 5 | Burning Faith [new] | 2 | Burns you inflict deal +10% | `fx:status_source` |
| 6 | **Pyre of Judgement** (skill) [new] | 1 | Every Burn on the foes flares at once: their remaining damage lands now, +20%. 35 MP, cooldown 4. | `fx:detonate` |
| 6 | Inquisition [new] | 3 | +3% critical chance with holy damage |  |
| 7 | *capstone* Witch Hunter [new] | 2 | +12% damage against foes with 2+ statuses | `fx:debuff_count` |
| 7 | *capstone* Light Purges [new] | 2 | Holy hits have a 15% chance to strip a buff | `fx:dispel` |
| 7 | *fork* (start) Smite the Wicked [new] | 1 | Smite +40% against Burning foes |  |
| 7 | *fork* (start) Chain Smite [new] | 1 | Smite leaps to a second foe at 50% | `fx:bounce` |
| 8 | **Dawnfire** (ultimate) [kept] | 1 | The sky ignites with the first light: holy fire on every foe. +8% damage per Grace held (not spent). (50 MP, cooldown 8) |  |
| 8 | *fork* Burning Dawn [kept] | 1 | Dawnfire: adds Burn |  |
| 8 | *fork* Sun's Eye [kept] | 1 | Dawnfire: one foe, 170% power |  |

