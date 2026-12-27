# Necromancer: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Curses = Curse of Weakness, Binder = Dark Bolt, Gravecaller = Raise Dead.

## Curses: "Hel's maledictions. A cursed foe that dies may rise for you."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Curse of Weakness** (skill) | — | Curse the enemy, reducing their strength and endurance. (30 MP / 5 SP, cooldown 4) |  |
| 1 | Malediction [kept] | 3 | +4% damage (Dark) |  |
| 2 | **Crippling Hex** (skill) [kept] | 1 | A devastating curse that weakens strength, agility, and fortitude while blinding the target. (50 MP / 10 SP, cooldown 6) |  |
| 2 | Lingering Doom [new] | 2 | Curses you inflict last 1 turn longer | `fx:status_duration` |
| 3 | Lingering Curse [kept] | 3 | Curse of Weakness: +8 power |  |
| 3 | *fork* Plague Hex [kept] | 1 | Crippling Hex: hits every foe, 60% power, kind curse_rise, turns 2 |  |
| 3 | *fork* Rotting Hex [kept] | 1 | Crippling Hex: adds Poison; Crippling Hex: +1 duration |  |
| 4 | **Curse of Agony** (skill) [new] | 1 | A curse of dark pain that grows 25% stronger each turn, for 4 turns. 30 MP, cooldown 3. | `fx:growing_dot` |
| 4 | *choice* Blight Mastery [kept] | 2 | Blight combo +0.15×; Dread combo +0.1× |  |
| 4 | *choice* Hexweaver [kept] | 2 | +12% status chance |  |
| 5 | *fork* Spreading Agony [new] | 1 | When its bearer dies, Agony passes to another foe | `fx:dot_spread` |
| 5 | *fork* Blinding Agony [new] | 1 | Curse of Agony also Blinds |  |
| 5 | Wither [new] | 2 | Foes under your curses deal 4% less damage to you | `fx:debuff_cond` |
| 6 | **Doom** (skill) [new] | 1 | Doom a foe: in 3 turns it takes heavy dark damage, plus 30% of all damage it took meanwhile. 40 MP, cooldown 6. | `fx:delayed` |
| 6 | Hexer's Reach [new] | 3 | +3% damage per curse on the target | `fx:debuff_count` |
| 7 | *capstone* Hel's Due [new] | 2 | A cursed foe that dies restores 6% HP and MP | `fx:on_kill` |
| 7 | *capstone* Contagion [new] | 2 | When a cursed foe dies, one of its curses jumps to another foe | `fx:dot_spread` |
| 7 | *fork* (start) Curse of Frailty [new] | 1 | Curse of Weakness also lowers defence |  |
| 7 | *fork* (start) Mass Weakness [new] | 1 | Curse of Weakness hits every foe at 60% |  |
| 8 | **Hel's Decree** (ultimate) [kept] | 1 | The Shadow Keeper's decree: every foe weakens and rots, and a foe that dies under it rises to fight for you for 2 turns. (50 MP, cooldown 8) |  |
| 8 | *fork* Hel's Shroud [kept] | 1 | Hel's Decree: adds Blind |  |
| 8 | *fork* Final Decree [kept] | 1 | Hel's Decree: one foe, 160% power |  |

## Binder: "Bind creatures as partners; your drain feeds the bond."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Dark Bolt** (skill) | — | Fire a bolt of dark energy that blinds the target. (28 MP / 5 SP, cooldown 2) |  |
| 1 | Dark Pact [kept] | 3 | lifesteal 3% |  |
| 2 | **Bind Soul** (skill) [kept] | 1 | Bind a foe at or below 30% HP: it leaves the enemy side and fights for you until the battle ends. (30 MP, cooldown 4) |  |
| 2 | Soul Tether [new] | 2 | Your drains also heal your bound partner for 30% | `fx:party_leech` |
| 3 | Sanguine Bond [kept] | 2 | summons drain share 0.5 |  |
| 3 | *fork* Shackle [kept] | 1 | Bind Soul: below 0.5, weaken 0.7 |  |
| 3 | *fork* Soul Harvest [kept] | 1 | Bind Soul: harvest 0.25 |  |
| 4 | **Life Tap** (skill) [new] | 1 | Trade 10% of your HP for 25% MP. Cooldown 3. |  |
| 4 | *choice* Undying [kept] | 2 | −14% damage taken (below 30% HP) |  |
| 4 | *choice* Master's Due [kept] | 1 | summons guard share 0.2 |  |
| 5 | *fork* Blood Tap [new] | 1 | After Life Tap, your next dark spell deals +15% |  |
| 5 | *fork* Soul Tap [new] | 1 | Life Tap takes the HP from one of your summons instead |  |
| 5 | Hungering Dark [new] | 2 | Dark Bolt gains 10% lifesteal |  |
| 6 | **Soul Chain** (skill) [new] | 1 | Chain a foe to your partner: 30% of the damage your partner takes is dealt to the foe as well. 30 MP, cooldown 4. | `fx:damage_link` |
| 6 | Binding Mastery [new] | 3 | Bound partners deal +5% damage |  |
| 7 | *capstone* Eternal Bond [new] | 2 | When a bound partner falls, you heal 20% and deal +15% for 3 turns | `fx:summon_fall` |
| 7 | *capstone* Soul Eater [new] | 2 | Killing a cursed or bound foe restores 8% MP | `fx:on_kill` |
| 7 | *fork* (start) Shadow Bolt [new] | 1 | Dark Bolt leaps to a second foe at 50% | `fx:bounce` |
| 7 | *fork* (start) Draining Bolt [new] | 1 | Dark Bolt drains: half its damage heals you |  |
| 8 | **Call of Hel** (ultimate) [kept] | 1 | Hel lends you one of her hounds: a Hel-hound fights beside you for the rest of the battle. (50 MP, cooldown 8) |  |
| 8 | *fork* Hounds of Hel [kept] | 1 | Call of Hel: id hel_pup, count 2, no_limit True |  |
| 8 | *fork* Hel's Chosen [kept] | 1 | Call of Hel: id hel_chosen |  |

## Gravecaller: "Raise and command the dead."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Raise Dead** (skill) | — | Raise a skeleton warrior that fights for 3 turns. Costs 10% of your HP, or nothing when a fallen foe's corpse lies on the field. (15 MP, cooldown 2) |  |
| 1 | Death's Embrace [kept] | 3 | summons power 0.08 |  |
| 2 | **Bone Spear** (skill) [kept] | 1 | A lance of bone that tears and bleeds. Your summons strike the same foe next. (20 MP, cooldown 2) |  |
| 2 | Bone Harvest [new] | 2 | Summons +3% HP; at 2 ranks they last 1 turn longer |  |
| 3 | Grave Chill [kept] | 2 | summons skill Chilling Claw, summons power 0.04 |  |
| 3 | *fork* Bone Volley [kept] | 1 | Bone Spear: hits every foe, 60% power |  |
| 3 | *fork* Marrow Lance [kept] | 1 | Bone Spear: sacrifice 3.0 |  |
| 4 | **Corpse Explosion** (skill) [new] | 1 | Detonate a corpse on the field: dark damage to every foe. 25 MP, cooldown 3. | `fx:corpse` |
| 4 | *choice* Legion [kept] | 1 | summons bonus 1 |  |
| 4 | *choice* Bone Armor [kept] | 2 | summons armor 0.04 |  |
| 5 | *fork* Plague Burst [new] | 1 | Corpse Explosion also Poisons |  |
| 5 | *fork* Bone Shrapnel [new] | 1 | Corpse Explosion Bleeds and hits 20% harder |  |
| 5 | Unholy Vigour [new] | 2 | Your summons regenerate 3% HP a turn |  |
| 6 | **Bone Wall** (skill) [new] | 1 | Raise a wall of bones that draws single-target attacks for 2 turns. 30 MP, cooldown 4. | `fx:taunt` |
| 6 | Army of the Dead [new] | 3 | +3% damage per active summon (4 max) | `fx:summon_count` |
| 7 | *capstone* Lich Form [new] | 2 | Once per battle, when you fall you rise as a lich for 2 turns (+30% dark damage), then fall | `fx:last_stand_form` |
| 7 | *capstone* Death Commands [new] | 2 | Raised summons act at once | `fx:self_turn` |
| 7 | *fork* (start) Skeletal Archer [new] | 1 | Raise Dead raises an archer whose arrows Poison |  |
| 7 | *fork* (start) Bone Knight [new] | 1 | Raise Dead raises a knight that draws attacks | `fx:taunt` |
| 8 | **Danse Macabre** (ultimate) [kept] | 1 | Every corpse on the field rises and dances for 3 turns (at least two rise from the ground, at most four). (55 MP, cooldown 8) |  |
| 8 | *fork* Grand Danse [kept] | 1 | Danse Macabre: explode 0.3 |  |
| 8 | *fork* Death's Partner [kept] | 1 | Danse Macabre: id death_knight, per_corpse False, no_limit False, turns -1 |  |

