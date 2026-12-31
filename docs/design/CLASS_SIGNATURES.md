# Class signatures: the other eight classes

Paladin, Necromancer, Druid and Beastmaster got their signature mechanics in the
class rework (CLASS_REWORK.md). This plan gives the other eight one each.
Agreed plan (Claude Doc): "Class signatures: the other eight classes".

Code: `scripts/resources/ClassMechanic.gd` (dispatcher) and
`scripts/resources/mechanics/*.gd` (one script per kind, extending `ClassMech`).
Data: `data/class_mechanics.json` (per class: kind, name, description, rules).
Talents: `{"type": "mechanic", <key>: n, "text": "..."}` effects, summed per rank.
Skills: a `"mech"` block that the class's mechanic reads.

The signatures also give the basic Attack a job: several build or spend through
attacks, so a good turn is often an Attack. The Myrmidon has a second attack
action as a class trait. The Monk (Empty Hand, Tiger T2, bare-handed), Shinobi
(Twin Fangs, Kage T4, a blade in each hand) and Samurai (Two Heavens, Kenjutsu
T6, a katana in each hand) instead strike twice automatically: the talent
effect `double_strike` lands a second hit on the same target (75% / 70% / 70%),
with the off-hand weapon's damage when dual wielding, for half the usual Break
points. Monks' fists scale like a weapon of their level, plus half their
gloves' Armor (combat.json `double_strike`).

| Class | Category | Signature | Status |
| --- | --- | --- | --- |
| Cleric | Mender | Grace | done |
| Myrmidon | Martialist | Arsenal | done |
| Samurai | Warden | Draw and Parry | done |
| Berserker | Warden | Bloodlust | done |
| Monk | Martialist | Stances and Chi | done |
| Shinobi | Martialist | Hand Seals | done |
| Kannagi | Mender | Talismans and Kotodama | done |
| Elementalist | Sorcerer | Attunement | done |

## Shared engine

- State lives in `cm_*` metas on the character; `ClassMechanic.start` clears and
  sets it when a battle starts (BattleRules).
- Hooks: on_turn_start (CombatEngine), blocks_skill (Skill.can_afford),
  before_skill / after_skill (Skill.use), on_attack_hit (CombatEngine attack),
  on_damaged and ally events (CharacterData.take_damage), damage and taken
  multipliers (BattleFormulas.hit_damage), flat stats, forbids, describe (HUD).
- Second attack: `extra_attacks`; after an Attack the player may Attack again
  or End Turn (BattleOrchestrator); AutoBattler.follow_up_attack for sims.
- Free actions (swap, sheathe, stance): `free_actions` / `do_free_action`,
  shown as green buttons; once each per turn.
- Draw fire (Dominance, Provoke) and intercepts (Samurai parry) for targeting.
- AI: `ai_pick` (a skill, or "@attack") and `ai_free` per mechanic.

## Ties to the rest of combat

- Surge (ClassMech.surge): when the party Breaks a foe, every hero's
  mechanic gains a little; a Perfect Guard does the same for the guard.
  Cleric Grace +1, Myrmidon a free swap, Samurai a parry, Berserker Bloodlust
  +15, Monk Chi +1, Shinobi a free Release, Kannagi a Struck talisman on the
  most wounded ally, Elementalist the next fusion or Overcharge +15%.
- Peak (ClassMechanic.peak): a hero's mechanic at its best fills the party's
  Link gauge (data/class_mechanics.json ties.peak_link, 10): a full-Grace
  heal, a Swap Strike kill, Zanshin, Frenzy, a 4+ Chi release, a three-seal
  jutsu, a word of power landing, a fusion, a companion covering a blow
  (BattleBonds.cover).
- Bonds in battle (scripts/resources/BattleBonds.gd, data/bonds.json
  "battle"): a Trusted companion may cover a blow that would leave you under
  35% HP (once a battle); friends cover each other and take 6% less while both
  stand; rivals deal 6% more. Covers are remembered (rapport, affinity,
  "saved_me" memories). Hooked in through ClassMechanic.resolve_hit and
  damage_mult.
- Morale (BattleBonds, data/bonds.json battle.morale): each companion brings
  morale (0-100) into a fight: 50 + rapport x 0.4 (hired hands a flat 55) +
  traits (reckless/loyal up, cowardly/cautious down, worse against a boss) +
  grudges about you (robbed, bullied, betrayed, abandoned...: -20 each, at
  most -40) + debts (saved, helped, taught...: +8 each) + clan-mate +10 +
  your apprentice +10. Tiers: Breaking (<20, -15% damage), Shaken (<40,
  -8%), Steady, Inspired (80+, +10%). It moves in the fight: you fall -25, a
  companion falls -10 (-20 if a friend; a rival falling +3), a foe +4, a
  boss +15, being covered +10. Cover needs morale 30+, and each point over
  50 adds 0.5% to the chance (a "Protect me" order +25%). A Breaking
  companion under 40% HP may run (40% a turn): gone for the rest of the
  expedition, and you remember it ("abandoned_me", Tavern talk, news). The
  log shows everyone's morale at the start and each tier change.
- Class bonds (battle.class_bonds): you and a Trusted companion are
  bonded, and so are two companions who are friends. When a bonded ally
  falls, each of their bonded allies surges (their class mechanic, as on a
  Break: Grace +1, Bloodlust +15, Chi +1...) and gains vengeance: +8% damage
  (+15% for a Berserker), two stacks at most. Grief pulls the other way:
  morale still drops. Being covered by a bonded ally surges you too. A
  healer heals bonded allies more (Cleric +15%, others +5%); a Paladin's vow
  on a bonded ward takes 15% more of the blow and gives the ward 15% more of
  the vow's damage bonus.
- Oath parry (battle.class_bonds.oath_parry): a Samurai's parry for a
  bonded ally cuts 15% more (75% instead of 60%), and even Drawn they break
  stance once a round to turn a blow from a bonded ally (a 45% cut, no
  counter). It comes back each round.
- Apprentice echo: your apprentice in the party may follow up your attack
  (30%, half a basic hit).
- Clan banner: with two or more of your clan fighting (you included), each
  deals 2% more and takes 2% less, +2% per clan rank (Fledgling 0 to
  Legendary 4: up to 10%). A gang's banner hits 1.5x harder and guards
  nothing.
- After the fight (battle.aftermath): when you beat adventurers (bounty
  hunters, a rival clan, a saboteur), you choose. Help them up: +10 rapport
  (+6 more if honourable), a "made_peace" memory, a mercy deed. Take their
  purse: 20-50 x their level each, -20 rapport (-30 for the boastful,
  ambitious or honourable), a "shamed_me" memory, +3 notoriety, a cruel
  deed. Or walk away. Companions react by trait (opinions spare_foe,
  humiliate_foe). Outlaws aren't offered it: you bring them in instead.
- Steal (battle.steal): a Steal button (your action; once per foe):
  35% + Dexterity and class skill (as in town) + 15% more for a Shinobi
  (about 80% for a Shinobi, 35% for a Paladin), -25% against a boss, -10%
  an elite; at most 90%. A monster gives coin or a potion, flask or smoke
  bomb; an adventurer gives coin x their level, remembers it, and the back
  rooms hear of it.
- These apply only in your own battles: NPC fights (and the balance
  harness) run without them.
- Lines from memory (battle.lines): as a fight starts, companions speak from
  what they remember of you (a grudge, a debt, or their morale), and an
  adventurer facing you (bounty hunter, outlaw, clan battle, saboteur) does
  too: someone you robbed, beat, betrayed or helped.
- Press On: with the party's Momentum at 2 or more (ties.momentum_surge_at),
  every hero's mechanic starts the battle with a surge.
- Nerve (PartyManager.why_stay_home, data/adventurers.json party.nerve): a
  recruit under 30 rapport won't start an expedition on floor 6 or deeper; a
  cautious or cowardly one balks from floor 4 until rapport 60. Hired hands
  always go.
- Map tips (MapManager.companion_tip, data/bonds.json tips): the first time
  you enter a floor, your closest non-hired companion, if Trusted or more,
  may mark an unfound Elite, chest or campfire on your map (60% chance).
- Campfire meetings (CampfireMeet.gd, data/encounters.json campfire): an
  adventurer on a job in this dungeon within a floor of yours may be camped at
  a campfire (35% per floor). Share a potion (+5 rapport, "helped me") or
  compare maps (they mark something if rapport >= 0, +1). Battle encounters
  favour adventurers on a job in that dungeon (settings.on_job_weight, x3).

## Cleric: Grace

Holy damage skills and basic attacks store Grace (0-5, starts at 1). A heal
spends all of it: +12% healing per pip; at 3+ it cleanses the targets, at 5 it
leaves a shield of 20% of the heal. Topping an ally to full gives 1 back.

- Battle Priest: Blessed Hammer (hammer skills store +1), Mail of Faith (-2%
  damage taken per pip per rank), Solara's Hammer spends Grace for +15% damage
  per pip.
- Restoration: Abundant Grace (+1 max per rank, light MP regen), Miracle reaches
  the whole party at 5+ Grace.
- Inquisitor: Branding (hitting a Marked foe stores +1), Zealotry (a heal
  spending 3+ burns the weakest foe), Dawnfire grows with Grace held.
- AI: heal an ally under 50% HP (or under 70% with 3+ Grace); otherwise strike.

## Myrmidon: Arsenal

Two attack actions a turn (the second at 80%; full with Skirmisher's Light
Feet). The arsenal is picked when a battle starts: the weapon in hand plus the
best carried weapon of each other family (two in all; three with Weapon
Training). No new equipment screen: carry the weapons in the bag. Swapping is a
free action once per turn (Light Step at 2 ranks: twice). Family edges while
held (data/class_mechanics.json "families"): sword and katana counter, axe
sunders armour for the whole party, spear is quick, dagger crits and bleeds,
mace staggers. Swap Strike: the first attack after a swap deals +20% and its
edge always fires. Gauntlet Strike (starting skill) always fires the edge.

- Arms Master: Weapon Training (third weapon), Drillmaster (Swap Strike +5%
  per family used this battle, per rank).
- Skirmisher: Light Feet (second attack at full damage), Light Step (dodge on a
  swap turn; a second swap at 2 ranks), Serrated Fangs (was Venom Fangs).
- Mercenary: Battle Hardened (steady: +1.5% per turn without a swap, per rank,
  5 turns max), Iron Gauntlet (one swap doesn't break it), Weapon Expertise
  (was Toxic Expertise), Barbed Tip (was Poisoned Tip).
- Starting skills: Gauntlet Strike, Backstab, Evasion. Poison Blade is retired
  for the Myrmidon and moves to the Shinobi.
- AI: attack, swap, attack (Mercenary never swaps); Backstab a foe under 40%;
  the ultimate when ready.

## Samurai: Draw and Parry

The speed, dodge and counter Warden; never heals. Battles start Sheathed.

- Sheathed: +10% dodge; a dodge answers with a 40% counter; one single-target
  blow a round aimed at the Samurai or an ally is parried (cut by 40%, then
  countered at 50%). Basic attacks keep the blade sheathed.
- Drawn: +10 speed. The first damage skill used from Sheathed is an Iai strike
  (+35% damage, +15% crit) and draws the blade.
- Sheathe is a free action, but not on the turn the blade was drawn. The
  choice each turn: strike with Iai and face the foe's turn Drawn, or attack
  and keep the guard.
- Iai: Swift Draw (Iai +5%, +2 speed Drawn, per rank), Zanshin (an Iai kill
  sheathes again).
- Kenjutsu: Parry (parries stop 5% more per rank; a second parry at 3 ranks),
  Patient Blade (counters +10% per round Sheathed, 3 max).
- Bushido (party): the Bushido skill now raises the whole party's Dexterity;
  Way of the Blade (party +5% damage per rank while Drawn), Code of Honor
  (party takes 4% less per rank while Sheathed).
- Hooks: ClassMechanic.resolve_hit (before a single blow lands, in
  CombatEngine and Skill.deal_damage) and on_dodged; party auras through
  aura_damage / aura_taken.
- AI: sheathe whenever it may; open with the strongest Iai strike; hold the
  guard (attack) while anyone on the side is under 35% HP.

## Berserker: Bloodlust

Bloodlust (0-100) builds from HP lost (+1 per 1% of max HP), an ally hit (+3)
or falling (+20), basic attacks (+8) and damage skills (+5 per foe struck).
At the start of a turn it drains 10 if nobody touched the Berserker since the
last one. It raises physical damage (+30% at 100) and every basic attack
heals with it (8% of max HP at 100). Frenzy at 100: Enraged for 2 turns.

- Spenders (mech "bloodlust": "spend"): Blood Feast (+0.4% power per point),
  Rampage (+0.6%), Fenrisulfr's Maw (+0.5%). Builders: Wolf's Frenzy (+30),
  War Howl (+20, and provokes for 2 rounds).
- Dominance: at 50+ foes are drawn to attack the Berserker (25% of their
  single-target picks at 50, 75% at 100); provoking pulls 75%. EnemyAI
  consults ClassMechanic.draw_fire after guardian summons.
- The old Bloodlust branch is now Bloodshed (key unchanged). Heavy Hands
  (builds 10% faster per rank), Thirst (attacks heal +1% more at full),
  Frenzy (+3% damage at full per rank), Iron Will (-2% damage taken while
  Dominant per rank).
- AI: attack to heal when under 50% HP with 40+ Bloodlust; spend at 70+;
  build with Wolf's Frenzy or War Howl under 30.

## Monk: Stances and Chi

Tiger (+15% physical damage, +5% crit), Crane (+10% dodge; a dodge counters
at 50%) and Verdant (mend 5% max HP each turn, take 8% less). Battles start in
Tiger; changing stance is a free action once per turn. Crane Stance and
Heavenly Crane take Crane; Nimue's Tide takes Verdant.

- Chi (0-5): a basic attack, or a damage or debuff skill, that differs from
  the last strike builds 1. Tiger Claw (+12% per Chi) and Five Animal Fury
  (+15%) release it all. Riders: in Crane, a release at 3+ Chi leaves the Monk
  Evasive; in Verdant it heals 3% max HP per Chi.
- Empty Hand (Tiger T2): bare-handed, Attack strikes twice (second hit 75%).
  Rending Claws (Tiger T4) is now Tiger Claw +10 and Bleed +5%. Tiger
  Stance (+3% Tiger damage), Still Water (+10% Crane counters), Inner Harmony
  (+0.5% Verdant mending), Balance (one more Chi at 2 ranks).
- AI: Verdant under 40% HP, Crane under 65%, otherwise Tiger; release at 4+
  Chi; after an attack, use a different strike skill to build Chi.

## Shinobi: Hand Seals

Tiger, Dragon, Bird and Rat seals are free actions (two a turn; Chakra Control
adds one) that fill a row of three; a fourth pushes the oldest out. Release (a
new starting skill) fires the jutsu the row spells, checking the whole row,
then its last two seals, for half the jutsu's MP cost, and clears the row. An
order that spells nothing fizzles.

- Orders (data/class_mechanics.json "jutsu"): Tiger-Tiger Phoenix Flower and
  Tiger-Dragon-Bird Raijin's Descent are known from the start. Six more are
  found by releasing them; each discovery is kept in
  town_state["seal_orders"] and listed in the Compendium ({list:seal_orders}).
- Twin Fangs (Kage T4, fork against Assassin; replaces Ghost Step): a blade in
  each hand, Attack strikes twice (70%, off-hand damage), +3% dodge. Poisoned
  Tools (Tools T4) is now status chance only. Vanishing (Tools T3)
  now teaches Poison Blade. Chakra Flow: released jutsu +4% per rank.
- AI: weave toward the longest known damage order the MP allows; release it
  when the row is complete; act normally in between.

## Kannagi: Talismans and Kotodama

Every heal, buff or revive leaves a talisman on each ally it touches (one per
ally; a new one replaces the old). It fires once:

- Struck: the bearer's next hit heals it (8% of the bearer's max HP).
- Faltering: the bearer dropping below 40% HP heals it (15% of the bearer's max HP).
- Fouled: at the start of the Kannagi's turn, an afflicted bearer is cleansed.

The ink (which kind the next cast leaves) is a free action once a turn.
Damage the Kannagi deals leaves Spite on foes: their next blow is cut by 30%
and burns them for 40% of what was cut (ClassMechanic.resolve_hit).

- Kotodama: Wrath of the Ancients, Spirit Lance and Voice of Nyxara are words
  of power: spoken now (cost and cooldown paid), they land at the start of
  the Kannagi's next turn at +30%.
- Barrier Arts' Sanctuary talent is renamed Inner Shrine (Faltering fires 5%
  higher per rank). Warding (+5% talismans), Spirit Ward (Spite +5%), Word of
  Power (words +10%).
- Talisman firings reach the battle log through ClassMechanic.note, which
  CombatEngine appends to the action's message.
- AI: Faltering ink while an ally is under 50%, Fouled while one is afflicted,
  otherwise Struck.

## Elementalist: Attunement

One-element spells attune their element into two slots (a third pushes the
oldest out): the new Firebolt (Fire), Frost Shard (Ice) and Spark
(Lightning), plus Glacial Prison (Ice) and Tidal Wave (Water). Fusion spells
need both of their elements attuned, deal +20% and clear the slots:

- Blazing Ice Spear = Fire + Ice; Volcanic Thunder Storm = Lightning + Fire;
  Elemental Convergence = any two different elements (mech fusion ["ANY"]).
- Overcharge: the same element in both slots. The next spell of that element
  deals +30% and clears the slots.
- The starting loadout is all six: Firebolt, Frost Shard, Spark, Blazing Ice
  Spear, Volcanic Thunder Storm, Arcane Clarity. The ultimates (Meteor,
  Tempest, Aether Nova) stay ungated.
- Thermodynamics (fusions +5% per rank), Overflowing Mana (Overcharge +10%
  per rank), Aether Tap (fusions refund 15% of their MP per rank).
- AI: cast a ready fusion; spend an Overcharge; otherwise attune the element
  the strongest fusion still lacks.

## Balance pass (floor-1 solo full-run clear %, balance_sim classes / tool)

Before: Samurai 53, Kannagi 46, Shinobi 30, Elementalist 21, Paladin 20,
Myrmidon 16, Cleric 15, Monk 8, Berserker 6, Necromancer 6, Druid 5,
Beastmaster 2.

Changes: Samurai can't sheathe on the turn it drew (no more Iai every turn
plus the guard on every enemy turn), Sheathed dodge 10%, counters 40%,
parries cut 40% and counter at 50%. Kannagi: see below. Berserker base stats 71 -> 79 (it had the smallest
budget), Bloodlust +30% damage and 8% heals at 100, attacks build 10. Monk
Tiger +15%, Verdant mends 5%.

After: Samurai 35, Kannagi 28, Berserker 25, Monk 15.

Kannagi: the auto-pilot never speaks a word at floor 1; it casts Ancestral
Mending and attacks. Its edge (47% with the mechanic, 7-12% without) was
the talismans: a talisman healed with the full heal formula (power plus
spell power), so each Mending healed about twice. Talismans now heal a share
of the bearer's max HP (Struck 8%, Faltering 15%, x talisman talents), and
Spite (30% cut, 40% recoil) and words (+30%) went back up part way.

In a party of three (tool --party=2 --floor=1 --runs=100, set-up on; the
two companions are random from Cleric, Berserker, Elementalist, Samurai,
Druid, Shinobi): Kannagi 61, Samurai 51, Cleric 49, Druid 48, Paladin 45,
Berserker 40, Necromancer 39, Myrmidon 39, Monk 38, Beastmaster 37,
Elementalist 35, Shinobi 34. The summoners, low solo, sit in the pack with a
party, so they're left as they are. Kannagi leads (its talismans land on the
whole party); Beastmaster loses more runs early (wave 2) than the others.
(Floor 3 from level 1 is a wipe for every class, so it isn't a useful test.)
