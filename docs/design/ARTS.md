# Weapon arts and armour arts

Reference generated from `data/weapon_arts.json`, `data/armor_arts.json` and `data/skills.json` (numbers as of this commit; edit the data, not this page). In game: **Status → Proficiencies** lists your arts, what's learned and what's next.

## How proficiency works

- Every hit with a weapon adds a **use** to that weapon type; a weapon **family** (sword, axe...) sums its types' uses. Armour gains a use per worn piece, per turn.
- Levels: Lv 2 at 10 uses, Lv 3 at 50, Lv 4 at 250, Lv 5 at 1250, Lv 6 at 3000. Each level also gives the old flat bonus (+5% to +30% weapon damage / armour value).

## Weapon arts

Active skills a weapon family teaches. They join your skill list and loadout like class skills, but **only work with that family's weapon in hand**. Unlocks: **signature** art at family Lv 2 (10 uses), **first** art at Lv 3 (50 uses), **second** at Lv 4 (250 uses). NPC adventurers get them by level instead (signature 5, first 15, second 30).

### Signature arts (one per class, for its specialty family)

| Class | Family | Art | Cost | Effect | Description |
|---|---|---|---|---|---|
| Paladin | Sword | **Dawnblade** | 10 MP + 20 SP, cd 3 | Slash damage, power 48, one foe; inflicts Blind (3 turns) | The sword catches the first light of Solara's dawn and burns. |
| Cleric | Mace and hammer | **Vow of Iron** | 10 MP + 18 SP, cd 3 | Blunt damage, power 44, one foe; inflicts Staggered (2 turns) | A blessed blow that rings like a temple bell. |
| Samurai | Katana | **Moonlit Draw** | 22 SP, cd 3 | Slash damage, power 52, one foe; inflicts Bleed (3 turns) | The Amakiri secret cut, faster than the eye. |
| Berserker | Axe | **Wolfjaw Cleave** | 26 SP, cd 3 | Slash damage, power 34, all foes; inflicts Bleed (3 turns) | Fenrisulfr's jaws in iron: a cleave through every foe. |
| Monk | Staff | **Whirling Bo** | 22 SP, cd 3 | Blunt damage, power 28, all foes; inflicts Confused (2 turns) | The staff becomes a blur of the five animals. |
| Shinobi | Dagger | **Shadow Fang** | 20 SP, cd 3 | Pierce damage, power 46, one foe; inflicts Marked (3 turns) | Tsukuyomi's fang: from the shadow, into the vitals. |
| Druid | Staff | **Rootcall Staff** | 20 MP + 15 SP, cd 3 | Magical damage, power 40, one foe; inflicts Poison (3 turns); delays the target's turn | Strike the ground; Elandria's roots answer. |
| Kannagi | Spear | **Spirit Naginata** | 10 MP + 16 SP, cd 3 | Slash damage, power 42, one foe; inflicts Sealed (3 turns) | A shrine-maiden's blade, guided by the Ancient Ones. |
| Elementalist | Staff | **Elemental Conduit** | 26 MP, cd 3 | Magical damage, power 32, all foes | The staff becomes a lightning rod for every element at once. |
| Beastmaster | Spear | **Hunter's Lance** | 20 SP, cd 3 | Pierce damage, power 46, one foe; inflicts Marked (3 turns); delays the target's turn | The pack's charge, on the point of a spear. |
| Necromancer | Focus | **Grimoire of Hel** | 24 MP, cd 3 | Magical damage, power 46, one foe; inflicts Poison (3 turns) | Read one line from the Shadow Keeper's book aloud. |
| Myrmidon | Sword | **Gauntlet Blade** | 20 SP, cd 3 | Slash damage, power 44, one foe; inflicts Bleed (3 turns) | The Iron Gauntlet's sword form, ten thousand times drilled. |
| Myrmidon | Axe | **Gauntlet Axe** | 20 SP, cd 3 | Slash damage, power 44, one foe; delays the target's turn | Hook, pull, chop: the Iron Gauntlet's axe form. |
| Myrmidon | Spear | **Gauntlet Spear** | 20 SP, cd 3 | Pierce damage, power 40, one foe; inflicts Marked (3 turns) | Keep them at the point, then strike. |
| Myrmidon | Dagger | **Gauntlet Knife** | 18 SP, cd 3 | Pierce damage, power 40, one foe; inflicts Poison (3 turns) | A mercenary's knife, where armour isn't. |
| Myrmidon | Mace and hammer | **Gauntlet Hammer** | 20 SP, cd 3 | Blunt damage, power 44, one foe; inflicts Staggered (2 turns) | Break the guard, then the bones. |

### Family arts (anyone who trains the family)

| Family | Weapons | Art (unlock) | Cost | Effect | Description |
|---|---|---|---|---|---|
| Sword | short sword, greatsword | **Riposte** (Lv 3, 50 uses) | 15 SP, cd 2 | Slash damage, power 30, one foe; delays the target's turn | Turn their blow aside and answer with a clean cut. |
| Sword | short sword, greatsword | **Crosscut** (Lv 4, 250 uses) | 18 SP, cd 2 | Slash damage, power 34, one foe; inflicts Bleed (3 turns) | Two cuts in an X that open a bleeding wound. |
| Katana | katana, great katana | **Iai Slash** (Lv 3, 50 uses) | 16 SP, cd 2 | Slash damage, power 36, one foe; inflicts Bleed (3 turns) | Draw and cut in a single motion. |
| Katana | katana, great katana | **Swallow Cut** (Lv 4, 250 uses) | 18 SP, cd 3 | Slash damage, power 32, one foe; delays the target's turn | A rising cut that knocks the foe off rhythm. |
| Axe | axe, great axe | **Hack** (Lv 3, 50 uses) | 16 SP, cd 2 | Slash damage, power 36, one foe; inflicts Bleed (3 turns) | A brutal chop that leaves a ragged wound. |
| Axe | axe, great axe | **Splitting Blow** (Lv 4, 250 uses) | 22 SP, cd 3 | Slash damage, power 22, all foes | A wide swing that bites into every foe in reach. |
| Mace and hammer | mace, great hammer | **Skullcrack** (Lv 3, 50 uses) | 16 SP, cd 2 | Blunt damage, power 30, one foe; inflicts Staggered (2 turns) | A blow to the head that leaves them reeling. |
| Mace and hammer | mace, great hammer | **Crushing Swing** (Lv 4, 250 uses) | 22 SP, cd 3 | Blunt damage, power 42, one foe; delays the target's turn | All your weight behind one swing. |
| Dagger | dagger | **Quick Stab** (Lv 3, 50 uses) | 10 SP | Pierce damage, power 22, one foe | In and out before they notice. |
| Dagger | dagger | **Hamstring** (Lv 4, 250 uses) | 15 SP, cd 3 | debuff Agility on one foe (power 20, 3 turns), plus a light hit; inflicts Bleed (3 turns); delays the target's turn | Cut the tendon; they won't be running anywhere. |
| Spear | spear | **Impale** (Lv 3, 50 uses) | 18 SP, cd 2 | Pierce damage, power 34, one foe; inflicts Marked (3 turns) | Drive the point through and mark the wound. |
| Spear | spear | **Sweeping Haft** (Lv 4, 250 uses) | 20 SP, cd 3 | Blunt damage, power 20, all foes; inflicts Staggered (2 turns) | Swing the shaft through the whole line. |
| Staff | staff | **Staff Strike** (Lv 3, 50 uses) | 14 SP, cd 2 | Blunt damage, power 28, one foe; inflicts Staggered (2 turns) | A heavy blow with the staff's end. |
| Staff | staff | **Channel** (Lv 4, 250 uses) | free, cd 4 | restore MP/SP (power 20), self | Draw power up through the staff. |
| Shield | buckler, great shield | **Rim Strike** (Lv 3, 50 uses) | 14 SP, cd 2 | Blunt damage, power 24, one foe; delays the target's turn | Strike with the shield's edge. |
| Shield | buckler, great shield | **Shield Wall** (Lv 4, 250 uses) | 18 SP, cd 4 | buff Fortitude, Endurance on self (power 30, 3 turns) | Plant the shield and hold. |
| Focus | tome, talisman, fetish, relic | **Arcane Bolt** (Lv 3, 50 uses) | 18 MP, cd 2 | Magical damage, power 30, one foe | Loose the focus's stored power. |
| Focus | tome, talisman, fetish, relic | **Warding Sigil** (Lv 4, 250 uses) | 20 MP, cd 4 | buff Fortitude, Mind on an ally (power 28, 3 turns) | Draw a protective sigil over an ally. |

## Armour arts

Passive bonuses for the armour weight you wear: the weight most of your armour pieces are (at least 2 pieces; a tie goes to the heavier). Each tier replaces the one before. NPC adventurers get tiers by character level (5, 15, 30); enemies have none. A tier unlocking is announced in the battle log.

| Weight | Art | Novice | Adept | Master | Description |
|---|---|---|---|---|---|
| Plate | **Iron Skin** | Lv 2 (10 uses): -4% damage taken | Lv 4 (250 uses): -7% damage taken | Lv 6 (3000 uses): -10% damage taken | Steel takes the edge off every blow. |
| Mail | **Second Wind** | Lv 2 (10 uses): +3% max SP each turn | Lv 4 (250 uses): +5% max SP each turn | Lv 6 (3000 uses): +7% max SP each turn | Used to the weight: breath comes back between blows. |
| Leather | **Light Step** | Lv 2 (10 uses): +2% dodge | Lv 4 (250 uses): +4% dodge | Lv 6 (3000 uses): +6% dodge | Nothing to slow you down. |
| Cloth | **Mana Weave** | Lv 2 (10 uses): +3% max MP each turn | Lv 4 (250 uses): +5% max MP each turn | Lv 6 (3000 uses): +7% max MP each turn | Threads that drink the ambient mana and pass it on. |

Bonuses an armour art tier can have (mix freely in the data): `damage_reduction` (share of damage taken, applied after defence), `dodge` (added to dodge), `sp_regen` / `mp_regen` (share of max SP / MP restored at the start of each of your turns). Content Manager → **Armour Arts**.
