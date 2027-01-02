# Monk: talents v2 (DRAFT)

Format and rules: [../TALENTS_V2_PALADIN.md](../TALENTS_V2_PALADIN.md). Kept nodes are today's, moved into the 8-tier layout; **[new]** nodes are drafts. Tags: `fx:x` = an effect type, built or new (see [README](README.md)); `mech` = new class-mechanic code.

**Notes:** Starting skills: Tiger = Tiger Claw, Crane = Crane Stance, Verdant Heart = Mantis Strike.

## Tiger: "Power: the tiger's ferocity."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Tiger Claw** (skill) | — | Strike with the ferocity of a tiger, releasing all your Chi: fingers hooked into claws that tear and leave bleeding wounds. (25 SP, cooldown 2) |  |
| 1 | Tiger's Strength [kept] | 3 | +2 strength; +3% damage (physical attacks) |  |
| 2 | **Ox Kick** (skill) [kept] | 1 | A low, heavy kick that takes the legs out from under the foe. (15 SP, cooldown 2) |  |
| 2 | Hooked Claws [new] | 2 | Tiger Claw Bleeds when it releases 3+ Chi | `mech` |
| 3 | Ferocity [kept] | 3 | +3% critical hit rate |  |
| 3 | *fork* Ox Stomp [kept] | 1 | Ox Kick: hits every foe, 70% power, knocks back -1 |  |
| 3 | *fork* Bone Breaker [kept] | 1 | Ox Kick: 150% power, adds Bleed |  |
| 4 | **Tiger Pounce** (skill) [new] | 1 | Leap onto one foe; you act first next round. 20 SP, cooldown 3. | `fx:self_turn` |
| 4 | *choice* Rending Claws [kept] | 2 | Tiger Claw: +10 power; A second attack action each turn (80% damage) |  |
| 4 | *choice* Tiger Stance [kept] | 2 | +4% critical hit rate; Tiger stance +3% damage |  |
| 5 | *fork* Ambush Pounce [new] | 1 | Tiger Pounce +50% against a foe that hasn't acted this round | `fx:first_strike` |
| 5 | *fork* Mauling Pounce [new] | 1 | Tiger Pounce strikes twice at 60% | `fx:multi_hit` |
| 5 | Killer Instinct [new] | 2 | +6% critical chance against foes below 50% HP |  |
| 6 | **Raging Tiger** (skill) [new] | 1 | Four blows on one foe at 30% each; each builds 1 Chi. 30 SP, cooldown 3. | `fx:multi_hit`, `mech` |
| 6 | Iron Fist [new] | 3 | +4% blunt damage |  |
| 7 | *capstone* Apex [new] | 2 | A kill gives you an extra action at once (once a round) | `fx:self_turn` |
| 7 | *capstone* Tiger's Roar [new] | 2 | At 5 Chi, critical hits deal +25% damage | `mech` |
| 7 | *fork* (start) Twin Claw [new] | 1 | Tiger Claw strikes two foes | `fx:multi_target` |
| 7 | *fork* (start) Feral Claw [new] | 1 | Tiger Claw +30% power but releases only 3 Chi; the rest stays | `mech` |
| 8 | **Five Animal Fury** (ultimate) [kept] | 1 | Tiger, crane, mantis, ox and serpent in one devastating sequence that releases all your Chi. (50 SP, cooldown 8) |  |
| 8 | *fork* Sixth Animal [kept] | 1 | +50% damage (Five Animal Fury, vs Staggered) |  |
| 8 | *fork* Stampede [kept] | 1 | Five Animal Fury: hits every foe, 60% power |  |

## Crane: "Grace: balance, evasion and counters."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Crane Stance** (skill) | — | Take the crane's stance: balanced, light, impossible to pin down. Raises Agility and grants evasion. (15 SP, cooldown 5) |  |
| 1 | Crane's Grace [kept] | 3 | +2 agility, +2% dodge |  |
| 2 | **Crane Wing Sweep** (skill) [kept] | 1 | Sweeping wing strikes that spin every foe around. (20 SP, cooldown 3) |  |
| 2 | Feather Step [new] | 2 | When you dodge, regain 3% SP | `fx:on_dodge` |
| 3 | Flowing Water [kept] | 3 | +2% dodge, +2% accuracy |  |
| 3 | *fork* Riverbend [kept] | 1 | Crane Wing Sweep: after use: self status EVASIVE, after use: self turns 2 |  |
| 3 | *fork* Crane Beak [kept] | 1 | Crane Wing Sweep: one foe, 160% power, knocks back +1 |  |
| 4 | **Crane Kick** (skill) [new] | 1 | A high kick; until your next turn, a dodge counters at full power. 20 SP, cooldown 3. | `fx:counter`, `fx:on_dodge` |
| 4 | *choice* Counterflow [kept] | 2 | +10% damage (vs Confused) |  |
| 4 | *choice* Still Water [kept] | 2 | −5% damage taken; Crane stance counters +10% |  |
| 5 | *fork* Rising Crane [new] | 1 | Crane Kick also makes you Evasive for 2 turns |  |
| 5 | *fork* Snapping Beak [new] | 1 | Crane Kick also Blinds |  |
| 5 | Unseen [new] | 2 | +3% dodge while above 70% HP | `fx:hp_above_cond` |
| 6 | **Redirect** (skill) [new] | 1 | The next blow aimed at you before your next turn is turned onto another foe. 25 SP, cooldown 4. | `fx:redirect_foe` |
| 6 | Crane's Patience [new] | 3 | Counters +6% damage |  |
| 7 | *capstone* Untouchable [new] | 2 | Dodging twice in a row gives 1 Chi and +20% on your next attack | `fx:on_dodge`, `mech` |
| 7 | *capstone* Guardian Crane [new] | 2 | In Crane stance, blows aimed at allies have a 10% chance to miss | `fx:ally_dodge`, `mech` |
| 7 | *fork* (start) Shared Grace [new] | 1 | Crane Stance also gives allies half its dodge |  |
| 7 | *fork* (start) Perched Crane [new] | 1 | Crane Stance also heals 5% a turn while it lasts |  |
| 8 | **Heavenly Crane** (ultimate) [kept] | 1 | Become untouchable: soaring agility and a body that mends itself. (40 SP, cooldown 8) |  |
| 8 | *fork* Flock [kept] | 1 | Heavenly Crane: reaches every ally, 60% power |  |
| 8 | *fork* Endless Sky [kept] | 1 | Heavenly Crane: -1 cooldown, +2 duration |  |

## Verdant Heart: "Harmony with Elandria, Nimue and Fenrisulfr."

| Tier | Node | Ranks | Effect | Tags |
|---|---|---|---|---|
| start | **Mantis Strike** (skill) | — | A precise mantis jab to the pressure points that leaves the target reeling and confused. (20 SP, cooldown 2) |  |
| 1 | Inner Harmony [kept] | 3 | regen 1% HP, 2% SP/turn; Verdant stance mends +0.5% max HP a turn |  |
| 2 | **Earth Mother's Palm** (skill) [kept] | 1 | A palm strike carrying Elandria's weight; it can shatter what is frozen. (20 SP, cooldown 2) |  |
| 2 | Rooted [new] | 2 | In Verdant stance, −4% damage taken | `mech` |
| 3 | Spirit Weave [kept] | 3 | +2 mind, +2 spell ward |  |
| 3 | *fork* Root and Branch [kept] | 1 | Earth Mother's Palm: after use: heal pct 0.1 |  |
| 3 | *fork* Rippling Palm [kept] | 1 | Earth Mother's Palm: adds Soaked, becomes Water |  |
| 4 | **Serpent Coil** (skill) [new] | 1 | Coil around a foe: for 3 turns it can't dodge and takes +10% from your strikes. 20 SP, cooldown 3. | `fx:no_dodge` |
| 4 | *choice* Balance [kept] | 2 | Mantis Strike: +10 power; At 2 ranks, hold one more Chi |  |
| 4 | *choice* Fenrisulfr's Breath [kept] | 2 | regen 3% SP/turn |  |
| 5 | *fork* Constrict [new] | 1 | Serpent Coil also crushes the foe each turn | `fx:ground` |
| 5 | *fork* Venom Coil [new] | 1 | Serpent Coil also Poisons |  |
| 5 | Five Breaths [new] | 2 | Changing stance restores 3% HP | `mech` |
| 6 | **Lotus Palm** (skill) [new] | 1 | Heal an ally 25% and cleanse one status; builds 1 Chi. 15 MP, cooldown 3. | `mech` |
| 6 | Still Pond [new] | 3 | +3% healing done and received |  |
| 7 | *capstone* Harmony of Three [new] | 2 | Once you have used all three stances in a battle: +10% damage, healing and defence | `mech` |
| 7 | *capstone* Nimue's Grace [new] | 2 | Your healing past full becomes a barrier | `fx:overheal_barrier` |
| 7 | *fork* (start) Praying Mantis [new] | 1 | Mantis Strike Confuses every foe at 50% power |  |
| 7 | *fork* (start) Mantis Fang [new] | 1 | +20% critical chance against Confused foes |  |
| 8 | **Nimue's Tide** (ultimate) [kept] | 1 | Let the Spirit Weaver's tide wash through you, healing deep wounds. (30 MP, cooldown 8) |  |
| 8 | *fork* Spring Tide [kept] | 1 | Nimue's Tide: reaches every ally, 60% power |  |
| 8 | *fork* Deep Current [kept] | 1 | Nimue's Tide: after use: mp pct 0.25, after use: sp pct 0.25 |  |

