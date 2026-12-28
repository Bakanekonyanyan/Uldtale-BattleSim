# Talents v2: main and secondary trees, overload, gear talents (DRAFT, Paladin first)

Status: **built for the Paladin** (design approved: one starting skill per tree; gear ranks can boost the secondary tree; draft numbers stand until balancing). The effect types (section 4), the v2 tree engine, overload, gear talent affixes and the Paladin's 63-node trees are in the game; see section 5. The other eleven classes are drafted ([talents_v2/](talents_v2/README.md)) and still on the old 5-tier trees until their data is written. Names, numbers and lines
are mine to be edited. Once the format is approved, the other eleven classes
follow the same template (drafted: [talents_v2/](talents_v2/README.md)), then the code.

Agreed so far:
- No level cap.
- Main tree picked at level 2. Secondary tree unlocks at level 20. The third tree is locked.
- The secondary tree stops short of the top tiers.
- Overload (main tree only) has diminishing returns, not a cap.
- Gear can carry talent ranks that don't count towards overload; higher rarity gives more, and top gear can boost more than one talent.

---

## 1. System rules

### Points
- **1 talent point per level from level 2** (as today).
- **Level 1:** you start with **one skill from each tree**, three in total. For Paladin that's Divine Shield (Bulwark), Holy Strike (Crusader) and Guardian's Vow (Sanctuary), so you can try every style before choosing.
  > ❓ You said "3 skills from each tree". I read that as three skills, one per tree. If you meant three skills **per** tree (nine at level 1), tell me; that's possible too, but each tree would need three tier-1 skills.
- **Level 2:** your first point **picks your main tree**. The starting skills from the other two trees stay usable.
- **Level 20:** the **secondary tree** unlocks. Your secondary can only reach **tier 5 of 8**: the utility and two skills, not the deep passives or the ultimate.
- The third tree stays locked (apart from its starting skill).
- **Respec** (Guild, gold, as now) can reset points. **Swapping which tree is main** costs more: draft 5× the normal respec.

### Tree shape (every class, every tree)

8 tiers. A tier-T node needs a number of points already spent in that tree:

| Tier | Points needed in the tree | Contents |
|---|---|---|
| 1 | 0 | a passive (3 ranks) |
| 2 | 2 | **skill** + a passive (2 ranks) |
| 3 | 5 | a **fork** that mutates the tier-2 skill (pick 1 of 2) + a passive (3 ranks) |
| 4 | 8 | **skill** + a **choice** of passive (pick 1 of 2, 2 ranks) |
| 5 | 11 | a **fork** that mutates the tier-4 skill (pick 1 of 2) + a passive (2 ranks) ← *secondary stops here* |
| 6 | 14 | **skill** + a passive (3 ranks) |
| 7 | 17 | a **capstone choice** (pick 1 of 2, 2 ranks) + a **fork** that mutates your starting skill (pick 1 of 2) |
| 8 | 20 | **ultimate** + a **fork** that mutates the ultimate (pick 1 of 2) |

- **Filling a tree:** the main tree takes **25 points**; the secondary (tiers 1 to 5) takes **16**.
- **Skills:** a main tree gives 5 (its starting skill, tiers 2, 4 and 6, and the ultimate); a secondary gives 3 (its starting skill and tiers 2 and 4). With the third tree's starting skill that's **9 skills for a 6-slot loadout**, so choosing still matters.
- **Pacing:**
  - **Level 20:** 19 points, all in the main tree, which gets you about to tier 6.
  - **About level 42:** everything is spent (41 points).
  - **From then on,** every point is an overload point: about 70 of them by level 112.
- Compared with today (3 trees × 10 nodes, 5 tiers, ~14 points each), a tree grows from 10 nodes to 21, about 11 new per tree, and the ultimate moves from tier 5 to tier 8.

### Overload (main tree only)
- **Unlocks** at **level 40** once your **main tree is full**.
- **Where points go:** an overload point adds a rank to any **passive or skill node** of your main tree, beyond its normal maximum. Forks and mutations can't be overloaded; they're a choice, not a strength.
- **Diminishing returns:** each overload rank on a node is worth **85% of the one before**.
  - 5 ranks ≈ 3.7× the per-rank value;
  - 10 ranks ≈ 5.3×;
  - it never passes **6.7×**.
  - Spreading points pays more than stacking one node, but stacking is never wasted.
- **What a rank gives:** every overloadable node lists its **overload value per rank** (below).
  - **Passives:** usually a smaller version of their normal rank.
  - **Skills:** +5% power or healing per rank, plus one skill-specific line.
- **Display** on the talent screen: `Bastion 3/3 +7` (the +7 shows its overload ranks, worth about 4.6 ranks at full value).

### Gear talents (talent affixes)
- **What they are:** weapons and armour can roll a **talent affix**, such as **+1 Bastion (Paladin)** or **+2 Shield Wall (Paladin)**.
- **How they work:**
  - They add ranks to a node **you have learned** (at least 1 rank), in your main *or* secondary tree.
  - They can go past the node's maximum, at **full value**, with no 85% decay, and they **don't count as overload**.
  - Forks and mutations can't roll.
- **By rarity:**

| Rarity | Talent affix |
|---|---|
| common, uncommon | none |
| magic | 20% chance: +1 to one node |
| rare | 40% chance: +1 to one node |
| epic | always: +1–2 to one node |
| legendary | always: +2 to one node **and** +1 to a second node (it can be in another tree of the same class) |

- **Which class:** the affix names a class. It rolls your class 60% of the time, otherwise a random class. Gear for another class is still worth keeping: **companions wear gear**, so a "+2 Sacred Ward (Paladin)" shield is a gift for your hired Paladin. It sells, too.
- **Names:** a talent affix can name the item: *Bulwark Kite Shield of Solara*, *Tower Greaves "of the Unbroken Line"*. EquipmentNamer already builds names from affixes.
- **Tiers:** to keep early drops sane, nodes in tiers 6 to 8 only roll on epic or legendary gear.

### NPCs, enemies, old saves
- **NPC adventurers:** main tree = their playstyle branch (already stored); secondary = their second-weighted style. They overload by personality (NpcBuilds weights) and wear talent gear like you.
- **Enemy archetypes:** they get a main tree and, from floor ~10, a secondary.
- **Old saves:** all talent points are refunded on load, and the talent screen opens to pick a main tree (one time).

---

## 2. Paladin

**Fantasy:** Solara's knight. **Signature: Guardian's Vow** (taking blows meant for allies).
- *Bulwark* holds the line.
- *Crusader* brings the Radiant Dawn down on foes.
- *Sanctuary* makes sure nobody falls.

**Legend:**
- **[kept]** today's node, moved;
- **[new]** a new node;
- **[new fx]** needs a new effect type or mechanic in code;
- **OL** overload value per rank.

### 2.1 Bulwark: "Sword and board: the shield of the party."

| Tier | Node | Ranks | Effect (per rank) | OL per rank |
|---|---|---|---|---|
| start | **Divine Shield** (skill) [kept] | — | Greatly raise your defences for a few turns and reflect damage. | — |
| 1 | Shield Discipline [kept] | 3 | +3 Toughness; −2% damage taken with a shield | −0.8% damage taken with a shield |
| 2 | **Shield Bash** (skill) [kept] | 1 | Slam the foe with your shield: blunt damage, Staggered. | +5% power; +3% Stagger chance |
| 2 | Iron Stance [new] | 2 | While Defending: −4% damage taken, and regain 3% SP | −1.5% damage taken while Defending |
| 3 | *fork* Concussive Rim [kept] | 1 | Shield Bash delays the foe's turn, Staggered lasts 1 turn longer | — |
| 3 | *fork* Rebuke [kept] | 1 | Shield Bash also gives you Reflect for 2 turns | — |
| 3 | Bastion [kept] | 3 | −4% damage taken with a shield; +1 Fortitude | −1.5% damage taken with a shield |
| 4 | **Shield Wall** (skill) [new] [new fx: taunt] | 1 | Plant your shield: for 2 turns every ally takes 20% less damage, and single-target enemy attacks are drawn to you. 30 SP, cooldown 4. | +5% reduction power; +1% reduction |
| 4 | *choice* Unbreakable [kept] | 2 | Below 40% HP: −10% damage taken | −3% below 40% HP |
| 4 | *choice* Retribution [kept] | 2 | Below 70% HP: +8% damage | +2.5% damage below 70% HP |
| 5 | *fork* Phalanx [new] | 1 | Shield Wall lasts 1 turn longer, but no longer draws attacks | — |
| 5 | *fork* Wall of Thorns [new] | 1 | Attackers who hit a Shield-Walled ally take 15% of the blow back as holy damage | — |
| 5 | Tower [new] | 2 | +2 Vitality; with a shield, +5% Break resistance | +1 Vitality |
| 6 | **Dawnbreaker Charge** (skill) [new] [new fx: power from Toughness] | 1 | Charge one foe behind your shield: physical damage that scales with your Toughness, Staggered, and you count as Defending until your next turn. 25 SP, cooldown 3. | +5% power; +2% Toughness scaling |
| 6 | Last Wall [new] [new fx: auto-intercept] | 3 | When an ally would drop below 25% HP, you take 10% of that hit instead (an automatic vow) | +3% of the hit |
| 7 | *capstone* Immovable [new] | 2 | You can't be Staggered; −4% damage taken | −1% damage taken |
| 7 | *capstone* Reprisal [new] [new fx: on block] | 2 | After a hit while Defending, your next attack deals +20% damage | +5% |
| 7 | *fork* Radiant Shield [new] | 1 | Divine Shield also covers the ally under your Guardian's Vow | — |
| 7 | *fork* Sun's Rebuke [new] | 1 | Divine Shield reflects twice as much but lasts 1 turn less | — |
| 8 | **Aegis of Dawn** (ultimate) [kept] | 1 | Solara's light hardens into a radiant aegis that heals and turns blows back. | +5% power; +1% heal per turn |
| 8 | *fork* Dawn Bulwark [kept] | 1 | The aegis covers every ally (at 60% power) | — |
| 8 | *fork* Unyielding Dawn [kept] | 1 | The aegis lasts 2 turns longer and heals you 15% as it rises | — |

### 2.2 Crusader: "Holy offence; two-handers welcome."

| Tier | Node | Ranks | Effect (per rank) | OL per rank |
|---|---|---|---|---|
| start | **Holy Strike** (skill) [kept] | — | Holy and fire damage to all foes; can Burn and Blind. | — |
| 1 | Righteous Fury [kept] | 3 | +4% holy damage; +3% damage while you shield an ally | +1.5% holy damage |
| 2 | **Radiant Cleave** (skill) [kept] | 1 | A sweeping blow trailing holy light; Blinds every foe. | +5% power; +3% Blind chance |
| 2 | Momentum of Faith [new] [new fx: on kill] | 2 | When you defeat a foe, regain 4% MP and SP | +1.5% MP and SP |
| 3 | *fork* Focused Radiance [kept] | 1 | Radiant Cleave hits one foe at 1.6× power | — |
| 3 | *fork* Searing Arc [kept] | 1 | Radiant Cleave also Burns and turns holy | — |
| 3 | Zeal [kept] | 3 | +5% physical damage with a two-handed weapon | +2% |
| 4 | **Crusader's Brand** (skill) [new] [new fx: Branded status] | 1 | Brand one foe with Solara's mark: for 3 turns it takes +15% holy damage from everyone. 20 MP, cooldown 3. | +5% duration power; +1.5% holy damage taken |
| 4 | *choice* Sanctified Blows [kept] | 2 | Combo bonus: Sanctified Strike +15%, Judgement +10% | +4% / +3% |
| 4 | *choice* Zealot's Charge [kept] | 2 | +6% damage with a two-handed weapon | +2% |
| 5 | *fork* Brand of Ash [new] | 1 | When a Branded foe dies, the brand jumps to another foe | — |
| 5 | *fork* Brand of Truth [new] | 1 | Branded foes can't dodge and lose one buff when branded | — |
| 5 | Holy Fervor [new] | 2 | +3% critical chance with a two-handed weapon | +1% |
| 6 | **Dawnfall** (skill) [new] | 1 | Leap and bring the blade down: heavy holy-physical damage to one foe, 50% splash to the rest; +30% against Branded foes. 35 SP, cooldown 3. | +5% power; +2% splash |
| 6 | Burning Zeal [new] | 3 | Burn you inflict deals +10% damage | +3% |
| 7 | *capstone* Avenging Light [new] [new fx: ally low trigger] | 2 | When an ally drops below 30% HP, you deal +15% damage for 3 turns | +4% |
| 7 | *capstone* Unrelenting [new] | 2 | Radiant Cleave and Dawnfall: rank 1 costs −20%; rank 2 also cooldown −1 | −4% cost |
| 7 | *fork* Hammer of Dawn [new] | 1 | Holy Strike hits one foe at 2.2× power | — |
| 7 | *fork* Wildfire Strike [new] | 1 | Holy Strike's Burn spreads to a second foe when it ticks | — |
| 8 | **Solara's Verdict** (ultimate) [kept] | 1 | Call down the full judgement of the Radiant Dawn on one foe. | +5% power |
| 8 | *fork* Verdict of Many [kept] | 1 | Judgement falls on every foe (at 60% power) | — |
| 8 | *fork* Final Judgement [kept] | 1 | +40% against foes below 40% HP; cooldown −1 | — |

### 2.3 Sanctuary: "Wards, vows and holy ground: no ally falls while you stand."

| Tier | Node | Ranks | Effect (per rank) | OL per rank |
|---|---|---|---|---|
| start | **Guardian's Vow** (skill, signature) [kept] | — | Swear to shield an ally: for a few turns, half of every blow meant for them falls on you. | — |
| 1 | Steadfast Faith [kept] | 3 | +2 Toughness, +1 Faith | +1 Toughness |
| 2 | **Sacred Ward** (skill) [kept] | 1 | A barrier of Solara's light around an ally soaks up the next blows. | +5% ward power |
| 2 | Devoted [new] [new fx: vow damage taken] | 2 | Damage you take through Guardian's Vow is reduced by 6% | −2% |
| 3 | *fork* Shared Ward [kept] | 1 | Sacred Ward covers every ally (at 50% power) | — |
| 3 | *fork* Searing Ward [kept] | 1 | Whoever breaks the ward catches Solara's fire | — |
| 3 | Warding Light [kept] | 3 | Sacred Ward +5 power | +2 power |
| 4 | **Consecration** (skill) [new] [new fx: ground effect] | 1 | Hallow the ground for 3 turns: foes take holy damage at the start of each of their turns; allies take 5% less damage. 30 MP, cooldown 4. | +5% power; +1% reduction |
| 4 | *choice* Shield of the Faithful [kept] | 2 | Guardian's Vow lasts +1 turn | +3% vow share taken off the ally |
| 4 | *choice* Martyr's Resolve [kept] | 2 | While you shield another, −8% damage taken | −2.5% |
| 5 | *fork* Hallowed Ground [new] | 1 | Consecration also restores 3% HP to allies each turn | — |
| 5 | *fork* Searing Ground [new] | 1 | Consecration's damage ×1.5 and it can Blind | — |
| 5 | Aegis Bond [new] | 2 | Allies under your Vow or Ward deal +4% damage | +1.5% |
| 6 | **Intercession** (skill) [new] | 1 | Throw yourself before everyone: until your next turn every ally is under a 30% vow, and you take 20% less damage. 40 MP, cooldown 5. | +5% power; +1% reduction |
| 6 | Martyr's Grace [new] | 3 | While an ally is under your Vow, regenerate 2% HP per turn | +0.7% |
| 7 | *capstone* Unfailing [new] [new fx: once-per-battle save] | 2 | Once per battle, an ally who would fall is left at 1 HP instead (rank 2: twice) | +5% HP left on a save |
| 7 | *capstone* Radiant Bond [new] | 2 | Damage you take through vows restores 3% MP | +1% |
| 7 | *fork* Oath of Two [new] [new fx: two vow targets] | 1 | Guardian's Vow binds two allies | — |
| 7 | *fork* Blood Oath [new] | 1 | Guardian's Vow shares 70% of the blows, but you take 20% less from them | — |
| 8 | **Sanctuary** (ultimate) [kept] | 1 | Consecrate the ground under the party: for two turns, no ally can fall. | +5% power |
| 8 | *fork* Lasting Sanctuary [kept] | 1 | The holy ground holds a turn longer | — |
| 8 | *fork* Judgement Ground [kept] | 1 | Foes that strike inside the holy ground reel | — |

### 2.4 Paladin, by the numbers
- **Content:** 63 nodes (21 per tree): **30 kept** (all of today's), **33 new**, including **6 new skills** (Shield Wall, Dawnbreaker Charge, Crusader's Brand, Dawnfall, Consecration, Intercession).
- **New effects in code** (reusable by other classes): taunt, power from a stat, auto-intercept, on-block, on-kill, a Branded status, ground effects, an ally-low trigger, a once-per-battle save, and a vow with two targets.
  - Several already exist in some form: Sanctuary's no-fall rule, Guardian's Vow's sharing, and on-kill hooks in the class mechanics.
- **Example builds:**
  - **Bulwark main + Sanctuary secondary:** the classic tank. Shield Wall plus Sacred Ward and Consecration, overload in Bastion, Iron Stance and Shield Wall.
  - **Crusader main + Bulwark secondary:** a holy bruiser with Shield Bash and Shield Wall for safety. Overload in Righteous Fury and Dawnfall.
  - **Sanctuary main + Crusader secondary:** the support who still hits, Radiant Cleave and Crusader's Brand set up the party's damage.

---

## 3. Open questions for you
1. **Starting skills:** is it 3 skills (one per tree), as drafted, or 3 per tree?
2. **The numbers:** overload at level 40 with the main tree full; the 85% decay per rank; the respec cost for swapping the main tree; the 60% chance a talent affix rolls your own class.
3. **Can gear ranks boost the secondary tree?** Drafted as yes. They don't overload it; gear just adds ranks to nodes you've learned. If you'd rather gear only boost the main tree, it's a one-line rule.
4. **The node list itself:** anything to cut, rename or swap before I use this template for the other eleven classes?

---

## 4. Built: the new effect types

These are general building blocks, usable by any class's data. Code:
- `TalentManager.gd` (talent effects);
- `SkillSpecials.gd` (skill specials and modifiers);
- `BattleRules._talent_triggers` (triggers after each action);
- `BattleFormulas.hit_damage` (the damage hooks).

Tests: `_talent_fx_checks` in `tests/smoke/signature_checks.gd`.

**Talent effects** (`"type"` in a node's effects; values are per rank):

| Type | Fields | Drafted for |
|---|---|---|
| `on_kill` | `hp`, `mp`, `sp` (share of max) | Momentum of Faith |
| `on_defend` | `hp`, `mp`, `sp` | Iron Stance |
| `on_block` | `next_damage` | Reprisal |
| `ally_low` | `below`, `mult`, `turns` | Avenging Light |
| `intercept` | `below`, `share` | Last Wall |
| `save` | `count`, `hp` (once per battle per count) | Unfailing |
| `vow` | `taken`, `share`, `mp_on_taken`, `regen_hp`, `ally_damage` | Devoted, Radiant Bond, Martyr's Grace, Aegis Bond |
| `immune` | `statuses` | Immovable |
| `skill` + `cost_pct` | e.g. −0.2 = 20% cheaper | Unrelenting |
| `stats` + `with` | only while wielding it | Holy Fervor, Tower |
| condition `"defending": true` | on damage/defense effects | Iron Stance |

**Skill specials** (in `special`; talent mutations can add them too):

| Special | What it does | Drafted for |
|---|---|---|
| `"kind": "shelter"`, `reduce`, `thorns` | targets take less damage; attackers take a share back | Shield Wall, Wall of Thorns |
| `"kind": "ground"`, `reduce`, `heal`, `damage_mult`, `blind` | foes are seared each turn; allies take less and mend | Consecration, Hallowed/Searing Ground |
| vow `targets: 2` / `all: true` | binds a second (most hurt) ally / every ally | Oath of Two, Intercession |
| modifier `taunt` | the caster draws single-target attacks | Shield Wall (Phalanx sets it false) |
| modifier `self_reduce` | the caster braces until their next turn | Intercession |
| modifier `defend` | the caster counts as Defending | Dawnbreaker Charge |
| `stat_power` {`stat`, `per`} | skill power grows with a stat | Dawnbreaker Charge |
| modifiers `brand_jump`, `brand_truth` | the brand passes on / no dodging, and a buff burns away | Brand of Ash, Brand of Truth |

**New status: BRANDED.** The bearer takes +15% holy damage (`holy_taken` in `data/status_effects.json`).

**Not built yet:**
- **Wildfire Strike** (Burn spreads *when it ticks*): statuses now record who applied them, and `dot_spread` passes a status on when its bearer dies; spreading on a tick is a small addition still to make. **Burning Zeal** is now buildable as `status_power` (see the core effects in [talents_v2/README.md](talents_v2/README.md)).
- **Tower's Break resistance.**

---

## 5. Built: the v2 tree engine

**Switch:** `data/talents.json` → `settings.v2` (`classes`, `tier_points`, `secondary_level`, `secondary_max_tier`, `overload_level`, `overload_decay`, `main_swap_mult`, `gear_low_tiers`). A class listed in `v2.classes` uses the rules below; every other class keeps the old trees untouched. Each v2 branch names its `start_skill`.

**Code:** `TalentManager.gd`:
- `main_branch`, `secondary_branch`, `overload`, `gear`;
- `why_not` / `_tree_why_not` / `overload_why_not`, `main_full`, `choose_main`, `swap_main`, `spend_overload_evenly`;
- `_rebuild` / `_add_overload` (ranks + gear + overload), `decay_sum`;
- `roll_gear_talents`, `gear_ranks` / `refresh_gear`.

**Node fields:**
- `fork: true` marks a mutation (never overloaded, never rolled on gear);
- `overload` lists effects per overload rank. Without it: +5% power for a skill node, else the node's effects × `overload_scale` (0.35);
- choice groups: `mut2` (tier 3), `t4`, `mut4` (tier 5), `cap7`, `mutS` (tier 7 start-skill forks), `mut8`.

**Rules as built:**
- **Starting skills:** every tree's starting skill from level 1 (`learn_class_skills`).
- **Main tree:** the first point picks it.
- **Secondary tree:** the first point in another tree at level 20 or later makes it the secondary. It stops at tier 5; the third tree is locked.
- **Respec** keeps the main tree and frees the secondary. **Make X main** costs 5× and refunds everything.
- **Overload:** level 40 and a full main tree (25 points; one pick per choice). Each point goes into a maxed passive or skill node of the main tree; ranks decay at 85% (never past 6.7×).
- **Gear talent affixes:** `Equipment.talent_affixes`, rolled in `generate_for_floor`, saved everywhere `secondary_modifiers` is saved, and listed in the tooltip.
  - They add ranks to learned nodes, past the max at full value, and never count as overload.
  - Rolls: magic 20% +1, rare 40% +1, epic +1–2, legendary +2 and +1. 60% your class (if it has v2 trees, else a random v2 class). Tiers 6–8 only on epic or legendary.
- **Old saves:** a v2 class without the `_v2` save block has its points and talent skills refunded once. The talent screen says so; the first point picks the new main tree.
- **NPCs and auto-builds:** `AutoBattler._spend_talents`. Main = the playstyle branch; then the next branch as secondary from level 20; then overload spread evenly.
- **Enemy archetypes:** they spend in one branch, so it becomes their main. The ultimate is read from the top tier (`max_tier_for`).
- **Talent screen:** one row per tier; tabs marked ★ (main) and 2nd, the locked tree greyed; `3 / 3 +7` for overload and `(gear +2)` for gear ranks; an Overload button; Make X main.

**Changes from the draft (for you to review):**
- **Shield Wall → Wall of Dawn.** "Shield Wall" is already a shield weapon art, so the Paladin skill needed another name.
- **Radiant Shield:** Divine Shield covers the whole party at 70% power. Covering only the vowed ally needs new code.
- **Tower:** +2 Vitality per rank. The Break resistance isn't built (there's no Break stat yet).
- **Unrelenting:** −15% cost per rank. The draft's "rank 2 also −1 cooldown" needs a per-rank effect.
- **Wildfire Strike:** a 50% chance per tick to spread.

**Not built yet:**
- Enemy secondary trees from floor ~10.
- NPC overload weighted by personality (today it's an even spread).
- Item names that use the talent affix ("of the Unbroken Line").
