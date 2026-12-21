# Class rework: Paladin, Necromancer, Druid, Beastmaster

The four classes that broke their category's philosophy
([CLASS_PHILOSOPHIES.md](../lore/CLASS_PHILOSOPHIES.md)) were reworked so each
has one job and at most one branch of a second flavour. The plan the author
approved is the "Class rework" design doc; this page says what the code does.
Every talent is listed in [TALENTS.md](TALENTS.md) (generated).

| Class | Category | Branches | Starting skills |
|---|---|---|---|
| Paladin | Warden | Bulwark, Crusader, Sanctuary | Holy Strike, Divine Shield, Guardian's Vow |
| Necromancer | Sorcerer | Curses, Binder, Gravecaller | Dark Bolt, Raise Dead, Curse of Weakness |
| Druid | Mender | Grove, Bloom, Purifier | Thorn Lash, Cleansing Rain, Wild Protection, Rebirth |
| Beastmaster | Sorcerer | Predator, Behemoth, Spirit Rites | Host: Fenrisulfr, Manticore Sting, Host: Behemoth |

Old saves: skills listed in `data/talents.json` `settings.retired_skills` are
removed on load, the class's new starting skills are learned, and points in
removed talent nodes come back (TalentManager.load_save_data).

## Skill specials (SkillSpecials.gd)

A skill's `"special"` block does what damage, healing and statuses can't.
A skill that is only its special (a BUFF with no attributes or statuses) skips
the normal effect. Talent mutations can add keys (`"special": {...}`).

| kind | What it does | Used by |
|---|---|---|
| ward | barrier of power% of the caster's max HP (burn) | Sacred Ward |
| vow | the caster takes `share` of the target's damage | Guardian's Vow |
| sanctuary | targets can't drop below 1 HP (stagger) | Sanctuary |
| summon | call creatures from `data/summons.json` (corpse, per_corpse, no_limit, turns, explode) | Raise Dead, Danse Macabre, Call of Hel, Call the Grove, Heart of the Forest |
| cleanse | remove harmful statuses | Cleansing Rain, Elandria's Renewal, Purifying Sap |
| bind | a foe at or below `below` HP fights for the caster (weaken, harvest) | Bind Soul |
| command | the caster's summons strike the target next (sacrifice) | Bone Spear |
| curse_rise | a target that dies under it rises as a summon | Hel's Decree, Plague Hex |
| host / drum / great_hunt | Spirit Hosting | Host skills, Spirit Drum, Great Hunt |

## Summons (Summons.gd, data/summons.json)

- Summons stand on the heroes' side (`BattleContext.summons`) but are not party
  members: no XP, no injuries, and they never decide a win or a loss.
- A summon acts right after its caster, every round. The HUD's summons line
  shows each one's HP, turns left and next move (its intent).
- Its attributes are the caster's power attribute times its `attrs` values, so
  summons grow with the caster. Talents of type `summons` add power, turns,
  extra skills, the limit (Legion), drain and heal sharing, damage sharing
  (Master's Due) and armor per summon (Bone Armor).
- Limit 2 per caster: calling another sends the oldest away.
- Behaviours: attack (the caster's Bone Spear target, else the party's focus,
  else the weakest foe), guard (Defend and taunt), heal, cleanse.
- Enemies attack a taunting summon 75% of the time.
- Fallen foes leave corpses (Raise Dead is free with one; Danse Macabre raises
  them all). Bound foes and risen foes use their corpse up.

## Spirit Hosting (SpiritHost.gd, data/spirits.json)

- A host skill lets one beast spirit into the body. Hosting another ends the
  first; casting the same host skill releases it for MP (4% of max MP per pip).
- Kinship: +1 pip at the start of each of the host's turns, up to 5. Gifts work
  at half strength at 0 Kinship and full strength at 5; the spirit's listed
  skills deal +6% per pip.
- Upkeep: MP every turn (a spirit you can't feed leaves).

| Spirit | Gifts | Drawback |
|---|---|---|
| Fenrisulfr | physical damage, agility, crit; strikes bleed | can't Defend or use items |
| Manticore | damage, armour penetration; strikes poison | magic damage taken +25% |
| Behemoth | physical damage, toughness, damage taken -25%; strikes stagger | acts last |
| Roc | damage, agility, dodge; strikes mark | physical damage taken +25% |
| Great Bear (Behemoth mutation) | toughness, damage taken -20%, regenerates | acts last |

Spirit Rites talents (type `spirit`): War Paint (starting Kinship), Offering
(less upkeep), Two Hearts (keep Kinship when switching), Spirit's Due (no
drawback at 5 Kinship). Spirit Drum adds Kinship and lends allies some of the
spirit's damage; Great Hunt hosts a second spirit for 3 turns.

## Balance notes

Numbers are first drafts. Run the Balance sim after tuning `data/summons.json`,
`data/spirits.json` and the new skills.
