# Samurai: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Iai = Iaido, Bushido = Bushido, Kenjutsu = Mystic Transfusion.

## Iai: "The art of the draw: one perfect cut."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Iaido** (skill) | — | A quick draw strike for massive damage. (10 MP / 30 SP, cooldown 3) |  |
| 1 | Swift Draw [kept] | 3 | Iai strikes +5% damage; +2 speed while Drawn |  |
| 2 | **Flash Draw** (skill) [kept] | 1 | A lightning-quick draw cut that opens a bleeding wound. (15 SP, cooldown 1) |  |
| 2 | Clean Edge [new] | 2 | Iai strikes +4% critical chance | `mech` |
| 3 | Iai Mastery [kept] | 3 | Iaido: +10 power |  |
| 3 | *fork* Sheathed Thunder [kept] | 1 | Flash Draw: 140% power; Flash Draw: +1 cooldown |  |
| 3 | *fork* Crescent Draw [kept] | 1 | Flash Draw: hits every foe, 60% power |  |
| 4 | **Moonlit Cut** (skill) [new] | 1 | A wide draw across every foe that opens bleeding wounds. From Sheathed it counts as an Iai strike. 30 SP, cooldown 3. | `mech` |
| 4 | *choice* Killing Intent [kept] | 2 | +8% damage (Slash hits, vs Bleed) |  |
| 4 | *choice* Zanshin [kept] | 2 | −5% damage taken; An Iai strike that kills leaves you Sheathed again |  |
| 5 | *fork* Full Moon [new] | 1 | Moonlit Cut hits one foe at 1.7× power |  |
| 5 | *fork* Waning Moon [new] | 1 | Moonlit Cut returns you to Sheathed after it lands | `mech` |
| 5 | Quickened Breath [new] | 2 | An Iai strike that kills restores 8% SP | `fx:on_kill` |
| 6 | **Ghost Draw** (skill) [new] | 1 | A draw so fast it's over before it began: damage to one foe and you act first next round. 25 SP, cooldown 4. | `fx:self_turn` |
| 6 | Steel Focus [new] | 3 | +3% damage against the foe you hit last turn, stacking up to 3 turns | `fx:focus_stack` |
| 7 | *capstone* Ichi-no-Tachi [new] | 2 | The first Iai strike of each battle is a critical hit and deals +15% | `fx:first_strike`, `fx:next_crit` |
| 7 | *capstone* Flowing Sheath [new] | 2 | A critical hit has a 25% chance to return you to Sheathed | `fx:on_crit`, `mech` |
| 7 | *fork* (start) Blood Draw [new] | 1 | Iaido also Bleeds |  |
| 7 | *fork* (start) Echoing Draw [new] | 1 | Iaido cooldown −1, and a kill with it resets it | `fx:on_kill_reset` |
| 8 | **Thousand Cuts** (ultimate) [kept] | 1 | A storm of draws too fast to see, cutting every foe. (50 SP, cooldown 8) |  |
| 8 | *fork* Single Petal [kept] | 1 | Thousand Cuts: one foe, 170% power |  |
| 8 | *fork* Scattering Blossoms [kept] | 1 | Thousand Cuts: adds Staggered, knocks back +1 |  |

## Bushido: "Discipline and inner spirit."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Bushido** (skill) | — | Recite the creed: the whole party gains Dexterity. (10 MP / 30 SP, cooldown 5) |  |
| 1 | Discipline [kept] | 3 | +2 endurance, +2 mind |  |
| 2 | **Kiai** (skill) [kept] | 1 | A spirit shout that shakes the enemy's footing. (20 SP, cooldown 4) |  |
| 2 | Calm Mind [new] | 2 | +2 Mind; at 2 ranks, Bushido lasts 1 turn longer |  |
| 3 | Unshaken [kept] | 3 | +2 toughness, +2 spell ward |  |
| 3 | *fork* Spirit Shout [kept] | 1 | Kiai: after use: sp pct 0.15 |  |
| 3 | *fork* Piercing Kiai [kept] | 1 | Kiai: one foe, 150% power, knocks back +1 |  |
| 4 | **Unbroken Line** (skill) [new] | 1 | The party takes the samurai's stance: +10% damage and immune to Stagger for 2 turns. 30 SP, cooldown 4. | `fx:grant_immune` |
| 4 | *choice* Code of Honor [kept] | 2 | Bushido: +10 power, +1 duration; While you're Sheathed, the party takes 4% less damage |  |
| 4 | *choice* Way of the Blade [kept] | 2 | While you're Drawn, the party deals +5% damage |  |
| 5 | *fork* Line of Steel [new] | 1 | Unbroken Line also cuts damage taken by 10% | `fx:shelter` |
| 5 | *fork* Charging Line [new] | 1 | Unbroken Line also gives +10 speed |  |
| 5 | Retainer's Duty [new] | 2 | When an ally drops below 30% HP, +10% damage for 2 turns | `fx:ally_low` |
| 6 | **Final Oath** (skill) [new] | 1 | Spend 25% of your HP: the party gains +20% damage and +10% critical chance for 2 turns. Cooldown 6. |  |
| 6 | Code of the Sword [new] | 3 | While you're above 50% HP, the party deals +2% damage | `fx:aura`, `fx:hp_above_cond` |
| 7 | *capstone* Death Before Dishonour [new] | 2 | Once per battle, a killing blow leaves you at 1 HP, Drawn, with +20% damage for 2 turns | `fx:save` |
| 7 | *capstone* Master's Example [new] | 2 | Your critical hits restore 5% SP to the party | `fx:on_crit` |
| 7 | *fork* (start) Way of the Retainer [new] | 1 | Bushido also raises the party's Toughness |  |
| 7 | *fork* (start) Way of the Ronin [new] | 1 | Bushido affects only you, at 2× power |  |
| 8 | **Spirit of Amakiri** (ultimate) [kept] | 1 | Channel the founder's spirit: speed, strength and a blade no one can touch. (50 SP, cooldown 8) |  |
| 8 | *fork* Founder's Lesson [kept] | 1 | Spirit of Amakiri: reaches every ally, 60% power |  |
| 8 | *fork* Final Stance [kept] | 1 | Spirit of Amakiri: +2 duration; Spirit of Amakiri: after use: heal pct 0.2 |  |

## Kenjutsu: "Reading the opponent; the great katana."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Mystic Transfusion** (skill) | — | Channel enemy mana directly into your physical reserves. (15 MP, cooldown 4) |  |
| 1 | Blade Form [kept] | 3 | +4% damage (Slash hits) |  |
| 2 | **Read the Opponent** (skill) [kept] | 1 | Study the foe and find the opening for a decisive cut. (15 SP, cooldown 3) |  |
| 2 | Measured Breath [new] | 2 | Mystic Transfusion converts 10% more into SP |  |
| 3 | Parry [kept] | 3 | +3% dodge; Parries stop 5% more of the blow; at 3 ranks, parry twice a round |  |
| 3 | *fork* Mirror Stance [kept] | 1 | Read the Opponent: after use: self status EVASIVE, after use: self turns 2 |  |
| 3 | *fork* Exposed Opening [kept] | 1 | Read the Opponent: adds Staggered; Read the Opponent: +1 duration |  |
| 4 | **Counter Stance** (skill) [new] | 1 | Until your next turn, every blow aimed at you is answered with a counter at 60%. 20 SP, cooldown 4. | `fx:counter` |
| 4 | *choice* Decisive Strike [kept] | 2 | Decisive Cut combo +0.15× |  |
| 4 | *choice* Patient Blade [kept] | 2 | regen 3% SP/turn; Counters +10% per round spent Sheathed (3 max) |  |
| 5 | *fork* Iron Mirror [new] | 1 | Counter Stance also halves the first blow | `fx:self_reduce` |
| 5 | *fork* Open Gate [new] | 1 | Counter Stance's counters Stagger |  |
| 5 | Sword Reading [new] | 2 | +3% dodge; Read the Opponent lasts 1 turn longer |  |
| 6 | **Odachi Sweep** (skill) [new] | 1 | A great two-handed sweep across every foe; +25% against Staggered foes. 35 SP, cooldown 3. |  |
| 6 | Odachi Training [new] | 3 | +4% damage with a two-handed weapon |  |
| 7 | *capstone* Perfect Parry [new] | 2 | A parry restores 10% SP and Staggers the attacker | `mech` |
| 7 | *capstone* One Cut, One Kill [new] | 2 | +20% damage against foes below 25% HP; a kill cuts Heaven Splitter's cooldown by 2 | `fx:on_kill_reset` |
| 7 | *fork* (start) Soul Transfusion [new] | 1 | Mystic Transfusion also heals 10% HP |  |
| 7 | *fork* (start) Draining Edge [new] | 1 | Mystic Transfusion becomes a Slash strike that Bleeds |  |
| 8 | **Heaven Splitter** (ultimate) [kept] | 1 | One overhead cut said to split the sky. (55 SP, cooldown 8) |  |
| 8 | *fork* Heaven and Earth [kept] | 1 | +50% damage (Heaven Splitter, vs Marked) |  |
| 8 | *fork* Sky-Rending Arc [kept] | 1 | Heaven Splitter: hits every foe, 60% power |  |

