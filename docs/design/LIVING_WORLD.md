# Living world and class depth (design draft - for workshopping)

Goal: the Guild simulation is the heart of the game. Stories should come out of
it the way they do in Dwarf Fortress: the world **remembers**, people are
**connected to each other** (not just to you), and what happened is
**surfaced** so you can retell it. Classes should be deep enough that two
Paladins - yours or an NPC's - play differently.

Everything below is a proposal. Numbers are starting points for the sims.
**Open questions** at the end of each section are for us to decide.

---

## A. NPC-to-NPC relationships

Today rapport and rivalry only point at the player. NPCs should also relate
to each other.

### Data
- A **relation** exists between two adventurers once they've interacted:
  `{a, b, affinity: -100..100, tags: [...], since: day}`.
- Stored in `town_state.adventurers.relations`, keyed `"<low id>:<high id>"`.
- Each NPC keeps at most **8** relations (the weakest |affinity| is forgotten),
  so the world stays bounded.

### What changes affinity (daily sim)

| Event | Change |
|---|---|
| Ran a job together, succeeded | +6 |
| Ran a job together, failed (shared hardship) | +2; but -4 if either is Boastful or Cruel (blame) |
| One rescued the other (a success in the same place/day as the other's failure) | +20 to the rescued, +5 to the rescuer |
| Both in town and idle (Tavern time), per day | traits: each compatible pair +1, each clashing pair -1 |
| Both Ambitious and within 3 places on the Ledger, per week | -3 |
| One promoted past the other (if the other is Ambitious/Boastful) | -5 |
| One robbed or sabotaged the other | -25 |
| One gave the other a share of loot / bought drinks (Kind, Cheerful, Loyal) | +3 |

Compatible traits (examples): Kind–Kind, Devout–Devout, Scholarly–Scholarly,
Loyal–Honorable, Cheerful–anything except Aloof. Clashing: Honorable–Cruel,
Cautious–Reckless, Greedy–Kind, Lazy–Ambitious. (Data table, editable.)

### Thresholds

| Affinity | Becomes | Effect |
|---|---|---|
| ≥ 40 | **Friends** | prefer jobs together (+50% chance to pair up) |
| ≥ 70 | **Sworn companions** | form a named NPC party ("The Ashpelt Wardens"): always job together, combined power, climb the Ledger together, share renown |
| ≤ -40 | **Rivals** | compete: race for the same World Firsts, sour news |
| ≤ -70 | **Feud** | may sabotage each other off-screen (news), duel at the Guild, or drag you in (see storylets) |

### NPC parties
- Sworn companions (2-3 people) take jobs as a party: success uses their
  combined level and gear (the same job-success formula, summed power).
- A party has a generated name, a leader (highest renown) and a shared history.
- A party breaks up on a death, a feud inside it, or retirement.

### Grief and its paths
When an NPC's friend or companion dies, the survivor gets **grief** for
14-28 days, then one outcome weighted by traits:

| Outcome | Weighted by |
|---|---|
| **Vengeance**: gets the goal "slay the boss of <place, floor>"; takes riskier jobs there | Reckless, Loyal, Honorable |
| **Withdraws**: retires or leaves the Guild | Cautious, Cowardly, Kind |
| **Hardens**: gains a trait (Aloof or Cruel) | Ambitious, Cruel |
| **Carries on**: a memorial line in the Chronicle, nothing more | Cheerful, Devout |

A vengeance goal fulfilled (by them, or by **you**, if you kill that boss) is a
story moment: big affinity/rapport, a Chronicle entry, maybe a storylet.

### You in the web
- **Ripple:** when your rapport with someone changes, their friends' rapport
  with you changes by 25% of it (rivals: -25%). Help Kara, and Kara's friends
  warm to you; Kara's rival cools.
- Recruiting someone into your party counts as "ran a job together" for you.

### Built (Phase 2): relationships core
`RelationsManager.gd` + `data/social.json` "relations":
- Affinity, thresholds and the 8-relation cap as above; crossing a threshold
  writes both histories (and news for sworn companions and feuds).
- Town chemistry: each day a few random pairs in town meet (compatible/clashing
  trait pairs from the data table, +2 if either is generous). Weekly, Ambitious
  adventurers within 3 Ledger places resent each other.
- Friends pair up for jobs (50%; sworn 90%). A shared job uses the average
  success chance +8% per extra member, or a real AutoBattler fight with allies
  for boss jobs. Success +6, failure +2 (or -4 with a Boastful/Cruel blamer);
  both remember fighting side by side.
- Rescue: when a partner would die, another member drags them out 35% of the
  time (injured instead; `saved_me` memory, +20/+5 affinity, news).
- A death gives the dead's friends a core `lost_companion` memory (grief in
  Phase 3). Relations to the dead are kept until they leave the roster.
- Promotions: Ambitious/Boastful adventurers at the rank just left behind -5.
- Ripple to your rapport (friends +25%, rivals -25%, changes of 4+ only).
- Gossip goes to friends first (75%).
- The Tavern shows each adventurer's bonds.
- Bonds need tending: every relation drifts 1 toward 0 each week (forgotten
  at 0). Half of town meetings are with someone already known, and
  acquaintances (15+) sometimes come along on jobs, which is how friendships
  start.
- Tuning (one simulated year, ~20 adventurers, 3 seeds): 2-3 friend pairs,
  3-7 sworn pairs, 0-2 rivals, 1-2 feuds. Long-run tuning is Phase 4.
- Not yet: named NPC parties, romance, feuds that kill, invitations (Phase 3).

### Decided (A): all four - NPC parties, romance, lethal feuds, invitations

**Built (Phase 3):** `DramaManager.gd` + `data/social.json` "drama" (tab Social).
- **Companies:** each week sworn pairs with no company found one ("The Ember
  Wardens"); a sworn friend of a member joins if they're friends (40+) with
  everyone (max 3). Companies take jobs together. A death, retirement or
  rivalry inside (the member with fewer points walks out) breaks them; under 2
  members they disband.
- **Invitations:** 4% a day, a company of 1-2 with a member at rapport 40+ and
  no grudge invites you if there's room beside your party (3 heroes in all).
  Tavern "Invitation!" button (Join / Decline / Later) and a Journal entry,
  valid 3 days. Accepted members join as guests for your next expedition (they
  go back to work after 4 days if you don't set out), then go home with a
  `shared_victory` / `shared_hardship` memory of you (and you of them).
  Declining 3 times: -3 rapport each.
- **Romance:** as decided; partners pair for jobs x1.5. A partner's death
  leaves the survivor "widowed" and doubles grief (two outcomes).
- **Grief:** friends (40+) of the dead get a core memory and 14-28 days of
  grief (job chance x0.4), then an outcome weighted by traits. Vengeance
  targets the boss where they died (60% of their jobs go there, 120 days), or
  the killer (feud set to -80, confrontations x3). If **you** kill that boss
  they gain `avenged_me` and +25 rapport.
- **Feuds:** 8% a week for idle feuding pairs (x2 per Cruel, x0.5 per
  Honorable/Kind). The duel is a real AutoBattler fight; lethal at 25% if
  either is Cruel or the level gap is 5+. Killers get 3 demerits and drop a
  rank (`honourable_conduct`); mourners get `killed_my_friend` and -50
  affinity to the killer; you remember it if they were your friend.
- **Jealousy:** see Decided (F-H). Weekly, a Yandere in their Jealousy stage
  resents whoever has rapport with you at least theirs (`jealous_of`, -8
  affinity); at -20 they slander them to two others; at -40, 25% a week, the
  rival is beaten in an alley (3-6 days), and 50% of the time works out who
  did it. Rapport 95 reaches the new "Let Go" stage; below 20 they break and
  become a nemesis (rivalry 5).
- Tuning (3 simulated years, ~20 adventurers, 3 seeds): ~8 companies founded,
  5-6 romances, 10-15 feuds, 1-6 brawls (0-1 lethal), 2-4 vengeance oaths
  (most fulfilled), 1-2 grieving retirements.

**Built (Phase 4): long-run tuning.** `tests/world_sim.tscn` runs the Guild
for years; see `docs/balance/WORLD_SIM.md`. Careers now end (veterans retire
after ~4 years), veterans can still fail (success cap 93%), clashing traits
and Ledger neighbours create friction, and anyone at affinity 30+ grieves.
Ten-year runs show steady turnover, a different temperament per world, and
rare but real grief, vengeance and killings, at ~30 ms per simulated day and
a ~80 KB world state.

**Romance**
- Two adventurers who are sworn companions (affinity ≥ 70) and neither in a
  romance may become **partners**: a weekly 10% chance, x2 with a compatible
  trait pair, x0 if either is Aloof (unless both are). No restrictions by race
  or gender.
- Partners: +50% chance to job together, shared grief is doubled (the grief
  outcome is picked twice and both apply), and a partner's death is always a
  core memory and a Chronicle entry.
- A partner who ends up in a feud with the other (affinity ≤ -40) **separates**
  (news, Chronicle).
- With you (later): the same rules on your rapport, at the Tavern, opt-in.

**Lethal feuds**
- A feud (affinity ≤ -70) has a weekly chance of a **confrontation**: 5%, x2 if
  either is Cruel, x0.5 if either is Honorable or Kind.
- A confrontation is an off-screen duel (the AutoBattler, real builds). The
  loser is injured; if either is Cruel or the gap in level is 5+, there's a
  25% chance it's **lethal**. Witnesses' friends gain memories of the killer
  (`killed_my_friend`, core) - a killer can become a pariah, or someone's
  vengeance target.
- The Guild reacts: a killer gets 3 demerits and drops 1 rank (if
  "honourable conduct" world setting is on - default on).

**Parties invite you**
- An NPC party with a friend of yours (rapport ≥ 40) may **invite you** to its
  next job (news + a Journal entry, valid 3 days).
- Accept: you join their expedition (they fight beside you; you share loot by
  their split), and every member gains `shared_victory` or `shared_hardship`
  memories of you. Decline: no penalty, unless you decline the same party
  three times (a small cool-down).

---

## B. Consequential memory

NPCs already keep a history list. Make it **drive behaviour**.

### Data
A memory: `{day, kind, about: "you" | npc id, weight, core: bool}`.
- Each NPC keeps its **20 strongest** memories.
- Weight **fades** 2% per day (half-life ~35 days), except **core** memories
  (weight ≥ 50, or anything involving a death), which never fade.
- An NPC's opinion of someone = the sum of its memory weights about them.
  Rapport (you) and affinity (NPCs) move with it.

### Memory kinds (examples)

| Kind | Weight | Made when |
|---|---|---|
| saved_me | +30 | you gave a potion when they were dying, rescued them |
| abandoned_me | -30 | you refused the wounded with a potion in your pack |
| robbed_me / robbed_by_me | -25 / ±0 (guilt if Honorable: -5 on self-opinion) | thefts |
| beat_me / beaten_by | -15 / +5 (respect if Honorable) | duels, ambushes, nemesis fights |
| shared_victory | +8 | a job or wave won together |
| saw_them_die | core | a companion died beside them |
| heard_of | ×0.3 of the original | gossip (below) |

### Behaviour rules
1. **Grudges:** a remembered `abandoned_me` or `robbed_me` about you (weight ≥ 20)
   → won't join your party, can be a saboteur even if rapport isn't low,
   and tells their friends (gossip).
2. **Debts:** `saved_me` ≥ 20 → appears as a helper twice as often, and once
   can be **called in**: join you for a whole expedition without a loot share,
   or carry you home on a defeat (no Guild fee or lost gear).
3. **Learning:** a nemesis who has lost to you twice **studies you**: they
   switch to armor that resists your main damage type and favour skills that
   hit your weaknesses. The third fight is genuinely harder.
4. **Gossip:** each day one NPC in town shares one strong memory with a
   friend, who gets a `heard_of` copy at 30% weight (with the source). Your
   reputation spreads through the social graph - for good and ill.
5. **Admiration:** an NPC whose vengeance goal *you* fulfilled gets a core
   `saved_me`-sized memory of you.

### Visible to the player
The Tavern details panel shows what someone remembers about you ("Kara
remembers you left her in the Troll Caves - day 34"), and what they've heard
("Dao heard from Kara that you…").

### Decided (B): hints first, full once you're friends
- Below rapport 40: the Tavern shows only a **mood** from their opinion of you
  ("warm", "wary", "cold", "hostile") and one hint line ("Kara won't meet your
  eye").
- From rapport 40 (Friend): the full list - what they remember about you and
  what they've heard (with who told them).

### Decided (B): the player has memories too - see section G.

---

## C. The Chronicle (Legends mode)

The world's history, browsable, so emergent stories become retellable.

### Recorded (append-only, with an importance score)
Named adventurer deaths and retirements; Crownings; World Firsts; NPC parties
formed and broken; friendships, feuds and how they ended; vengeance sworn and
fulfilled; nemesis duels; your promotions, bosses and rescues; world events.
Capped at ~500 entries (low-importance ones pruned first).

### Views
- **Timeline** by year and season.
- **People**: a generated biography per adventurer from their memories and
  Chronicle entries ("Kara Ashpelt, Elvarian Cleric. Joined in Year 1.
  Sworn companion of Dao Vale. Swore vengeance on the Troll King after Dao fell
  on floor 9 (Year 2, Frostmere). Retired as a B-rank in Year 3.").
- **Places**: who died where, first clears, the deepest anyone has gone.
- **Bonds and feuds**: the social web over time.
- **Hall of the fallen**: epitaphs written from traits.

### Decided (C): it carries over as a Legend - see section H.

**Built (C + H, first pass):** `ChronicleManager.gd`, `LegendManager.gd`,
`ChronicleScreen.gd`, `data/chronicle.json` (tab Chronicle).
- Every news line is weighed (importance by kind + keyword boosts, some
  negative for routine Ledger moves and low-rank promotions) and kept at 3+,
  linked to the adventurers it names and to you; 500 entries max. Your new
  deepest floors are recorded too.
- Chronicle screen (town): Timeline by year (the 25 most important entries
  of each), People (a biography for everyone, and you), the Fallen (epitaphs
  by trait), Legends (the Hall of Legends).
- Epithets from deeds (crowns, feud kills, vengeance, rescues, World Firsts,
  near-deaths, depth, bosses, top rank) for NPCs and you.
- Retire (Guild): your Chronicle becomes a Legend in the third person
  (origin, your most important deeds, a bond, a rival, crowns, the end) saved
  to `user://legends.json`. In later worlds: a bard at the Tavern, the Hall of
  Legends, heirs (5% of new adventurers take a legend's or companion's family
  name and stories) and relics (4% per boss floor, once per legend, an Epic
  named after its owner).
- Places view (Chronicle): per location your progress, the deepest boss the
  Chronicle remembers and who felled it, who fell there, and recent deeds.
- NPCs quote Legends in Tavern chat (20%; heirs 50%, about their ancestor;
  "you fight like..." when you share a legend's class).
- **World generation** (`WorldGen.gd`, `world.json` "prehistory"): a new
  game runs 224 days (two years) of the real Guild simulation before you
  arrive - deaths, companies, feuds, a crowned champion - with you left out
  of everything (Ledger, invitations, scenes, the Chronicle's "you"). Your
  rivals sign up the day you do. About 15 s with a progress screen on the
  first town visit; "Start new game" now really starts a new world.
- **Permadeath** (checkbox at creation): a defeat with no one in your debt
  to drag you out is death - the Legend is written ending with your fall
  (where), the save is deleted, and a memorial screen returns you to the
  title. Retired characters can't be loaded again.
- Not yet: storylets.

---

## D. Class depth and customization

Today: 12 classes; each has 3 talent branches (5 tiers, an ultimate at tier 5),
a 6-skill loadout, skills that level with use, weapon proficiency and gear.

Proposed layers (each optional - pick what we build):

1. **Choice nodes.** Some talent tiers become "pick one of two"
   (mutually exclusive), so builds diverge inside a branch. E.g. Paladin
   Bulwark tier 3: *Bastion* (shield wall) or *Retribution* (counter when hit).
2. **Skill augments.** Skills gain augment slots as they level (level 3, 6, 9).
   Augments change how a skill plays, not just its numbers: Fireball →
   *Twin Flame* (two targets at 60%), *Steam Burst* (also Soaks), *Quickcast*
   (-1 cooldown). Augments drop, come from bounties, or are taught by trainers.
3. **Secondary discipline (subclass).** At C rank, pick a second class and
   spend points in tiers 1-3 of one of its branches (up to 12 points).
   Hybrid builds: a Paladin with Elementalist fire, a Shinobi with Druid roots.
4. **Weapon arts.** Weapon proficiency milestones unlock weapon-specific
   skills, so a Samurai with a bow and a Samurai with a katana play
   differently.
5. **Attribute thresholds.** Passives unlocked by raw attributes
   (e.g. 60 Agility: *Fleetfoot*, act first in the opening round).
6. **Mastery (S rank).** A prestige specialization per class with a signature
   mechanic (Paladin → Templar or Sentinel).
7. **Build loadouts.** Save several talent + skill + gear sets; respec has a
   gold cost.

**NPCs use the same system.** Their builds follow their traits (Reckless →
offense branches, Cautious → defense), so every Guild Paladin is different and
the Ledger's top adventurers have recognisable builds - and a nemesis can
re-spec against you (rule B3).

### Decided (D): first layers 1, 2, 4 and 5; respec cheap, rising with level

**1. Choice nodes**
- Tiers 2 and 4 of every branch get a **pair** of mutually exclusive nodes
  (`"choice": "<group id>"` in talents.json); learning one locks the other
  until a respec. 12 classes x 3 branches x 2 tiers = 72 pairs to write.
- Rule of thumb for each pair: one option deepens the branch's identity, the
  other bends it toward another play style (offense <-> defense, single <->
  area, self <-> party).

**2. Skill augments**
- Skills already level with use. Augment slots open at skill level 3, 6 and 9.
- An augment is data: `{id, name, applies_to: [skill names or tags],
  effects: [...]}` using the same effect kinds as talents plus skill-shape
  changes: `extra_targets`, `add_status`, `cooldown_delta`, `cost_delta`,
  `power_mult`, `element`, `turn_delay`.
- Sources: boss and elite drops, Guild bounties, and **trainers** (a class
  trainer NPC per school in town, later).
- Swapping augments is free in town.

**4. Weapon arts**
- Weapon proficiency (already tracked) unlocks a weapon art at proficiency
  levels 3 and 6 for each weapon family (sword, katana, bow, staff, tome...):
  `{family, level, skill}`. They join the skill pool and the 6-slot loadout.
- So a Samurai with a bow and one with a katana really play differently.

**5. Attribute thresholds**
- Passives at raw (base + gear) attribute thresholds: 40 / 80 / 120. Two per
  attribute to start (e.g. Agility 40: *Fleetfoot* - act first in the opening
  round; Faith 80: *Grace* - heals +15%; Fortitude 80: *Unshaken* - one free
  Break pip each fight).
- Data-driven; shown on the Status screen with progress.

**Respec**
- Talents and choice nodes: gold = level x 20 (cheap early, a commitment
  late). Attribute points: not refundable (thresholds stay meaningful).
- Augments: free to swap in town.

**Built (class depth, first pass):** every branch has three forks of two
options - a tier-3 mutation of the branch's skill, a tier-4 passive choice and
a tier-5 mutation of the ultimate (180 new nodes; catalogue in
`docs/design/TALENTS.md`). Mutations are talent forks rather than loot
(decided): always available, swapped by a respec. 30 attribute passives at
40 / 80 / 120 (`data/thresholds.json`, heroes only). NPC builds pick forks by
temperament. Healing skills now also apply their listed statuses (they never
did - e.g. Dawn's Embrace's Regeneration). Not yet: weapon arts.

**Later layers:** secondary discipline, mastery, saved loadouts.

**NPC builds:** generated NPCs pick branches, choice nodes and augments by
traits, so the Ledger's top adventurers have recognisable builds.

---

## F. Personality depth: archetypes, drives and arcs (built - first pass)

Built: `PersonalityManager` + `data/personalities.json` (tab Personalities). 18 archetypes with voices (10 contexts) and arcs, 12 drives, 8 flaws, 20 quirks; mods feed the existing trait helpers; Tavern shows personality, mood, arc, quirks, drive/flaw reveals and a greeting; voice lines in chat, gifts, joining/refusing and companion battle barks; arcs advance with rapport (news); drives fulfilled by the sim (avenge, S-rank, Champion); phobias steer job choice; your reputation (archetype from your choices) in the Journal. Not yet: event-triggered arc stages and storylets, drive-specific job logic beyond avenge. (Yandere jealousy: built in Phase 3, see A.)

Traits alone (Reckless, Kind, Greedy...) make NPCs act differently; they don't
make them feel like *characters*. Each adventurer gets five layers, so two
Kind Clerics can still be completely different people:

| Layer | What it is | Example |
|---|---|---|
| **Archetype** | a recognisable anime/manga trope: how they present and how they grow | Tsundere, Hot-blooded Rival, Kuudere |
| **Traits** (2-3, existing) | how they behave | Reckless, Loyal |
| **Drive** | what they want - a long-term goal the sim pursues | become Champion, avenge a sibling, pay a family debt, find a lost mentor |
| **Flaw / fear** | what can break them | pride, fear of abandonment, fear of deep water (a location they avoid) |
| **Quirks** (1-2) | small, memorable, sometimes mechanical | always orders milk at the Tavern; names every attack; collects goblin teeth |

### Archetypes (first set - data, editable)

Each archetype defines: trait weights (what traits it tends to roll with),
a **voice** (lines for contexts), behaviour hooks, and an **arc** (stages
unlocked by memories and rapport).

| Archetype | Presents as | Behaviour hooks | Arc |
|---|---|---|---|
| **Tsundere** | prickly, denies caring | their *mood* reads colder than their real opinion until rapport 60; gifts "rejected" but still count | Denial → Slip (a storylet where they let it show) → Honest |
| **Kuudere** | cool, quiet, logical | slow rapport gains from chat; big ones from shared victories | Distant → Trusting → Fiercely loyal (never leaves your party) |
| **Dandere** | shy, says little | needs 2x chats; once a friend, the most loyal | Silent → Opens up → Speaks up for you (defends you in gossip) |
| **Genki** | bursting with energy | cheers the party (small Link gain at battle start) | Reckless joy → learns from a loss → steady light |
| **Hot-blooded Rival** | loud, competitive, honest | rivalry grows when you're ahead on the Ledger; challenges you to duels | Rival → Respect (2 duels each way) → **Rival-friend** (a special duo tech) |
| **Stoic Swordmaster** | few words, all discipline | prefers solo jobs; respects strength | Lone wolf → Accepts a party → Mentor to a younger NPC |
| **Noble Heir** (ojou-sama / young lord) | proud, refined, generous with money | spends gold freely; looks down on low ranks | Arrogant → Humbled (a defeat) → Noblesse oblige |
| **Chuunibyou** | dramatic, grand titles, secret "dark powers" | names attacks in the combat log; gives themself epithets | Delusion → a real moment of greatness → embraces it, half-joking |
| **Battle Maniac** | lives for a strong opponent | seeks the deepest floors and the Ledger's top; may challenge the Champion | Thrill-seeker → finds a worthy foe (you or a boss) → dies fighting, or settles |
| **Lazy Genius** | naps, shirks, brilliant when it counts | takes few jobs; very high success on the ones it takes | Coasting → something they care about is threatened → full power |
| **Big Sibling** (aniki / aneki) | protective, teasing | helps low-rank adventurers; shows up when you're at low HP | Protector → loses someone → over-protective, or lets go |
| **Mysterious Stranger** | secretive past | hidden drive revealed in stages | Secret → Clue → Revelation (a storylet) |
| **Comic Coward** | scared of everything | flees jobs often; somehow survives | Coward → one brave moment (a big story beat) → still scared, but stays |
| **Airhead** (tennen) | cheerful, oblivious | random harmless mishaps in the news | — (a constant; their arc is everyone else's) |
| **Veteran Mentor** | older, tired, wise | teaches: friends gain XP faster | Retired spirit → one last job → passes the torch (or falls) |
| **Gap Character** | scary-looking, soft inside | "intimidating" first impression lowers starting rapport; gifts of sweets x2 | Feared → Understood |
| **Devoted Admirer** | idolises the top adventurer | follows the Ledger #1 (could be you) | Fan → Disciple → Rival to their idol |
| **Yandere** *(optional, off by default)* | sweet, possessive | jealous of your other bonds; may sabotage them | — (a dark trope; a world setting) |

### Voice
Lines per archetype per **context**: greeting, chat, join party, battle start,
low HP, ally down, victory, gift (liked / disliked), refuse, grief, taunt
(rivals / nemeses), farewell. 3 lines per context to start (~40 lines per
archetype). Used in the Tavern, as companion barks in the combat log, in the
news and in storylets. `{name}`, `{you}`, `{place}` placeholders.

### Drives and flaws drive the simulation
- A **drive** biases job choice and decisions (an avenger takes jobs at the
  place their sibling died; a debtor takes the best-paying work and may steal
  when desperate).
- Reaching a drive is a Chronicle moment and changes them (a new drive, or
  retirement).
- A **flaw** can trigger under pressure: Pride → refuses help / won't retreat;
  Fear of abandonment → a huge grudge if a friend leaves them; a phobia →
  avoids a location, or panics there (job failure chance up).

### Arcs
- Each arc stage has a **trigger** (memory, rapport, event) and a **change**:
  new voice lines, a behaviour change, sometimes a trait swap or a new skill.
- Some stage changes are staged as **storylets** (the Tsundere's slip, the
  Stranger's revelation, the Coward's brave moment).
- Arcs are why the same archetype is a different story each time: *who* they
  meet and *what* happens to them decides how far they get.

---

## G. Player memory

The player keeps memories too, with the same structure as NPCs:
- `helped_me`, `saved_me`, `robbed_me`, `betrayed_me`, `beat_me`,
  `killed_my_friend`, `stood_by_me`, `my_first_crown`... about NPCs, places
  and bosses.
- Core memories never fade; others fade like an NPC's.

Used by:
- **A "People" page in the Journal**: allies, debts owed (to and by you),
  grudges, the fallen.
- **Storylets and story mode**: "confront the one who killed your companion",
  "repay the debt to Kara".
- **Dialogue choices**: forgive or hold a grudge - which shapes your
  reputation (honour, mercy, boldness) and how NPC archetypes see you.
- **The Legend** (below).

---

## H. Legends: the Chronicle carried into the next world

When your character's story ends (retirement, or death in a hardcore world),
the world's Chronicle is distilled into a **Legend**: your story retold in a
mythic voice, kept across playthroughs.

### Writing the Legend
- Picks the most important beats by score: origin, first rival, bonds, great
  deeds, tragedies, crowns, the end.
- Each beat type has legend-voice templates:
  "In the {year} year of {season}, when {boss} still ruled {place}, there came
  a {race} {class} named {name}..."; "{name} and {friend} swore an oath beneath
  the Guild's lamps..."; "But {rival} would not be outdone...".
- **Epithets** earned from deeds become part of the name: *the Unbroken*,
  *Trollbane*, *Kingslayer*, *the Twice-Crowned*. NPCs earn them too.

### Carrying it over
- Legends are stored outside the save (`user://legends.json`) and kept
  across worlds.
- In a new world:
  - **Bards** at the Tavern tell your past Legends (and your past
    companions' and rivals').
  - A **Hall of Legends** in the Guild: statues and their stories.
  - NPCs reference them ("You fight like Mira the Unbroken").
  - **Heirs**: sometimes a generated adventurer is the descendant or
    apprentice of a past legend's companion or rival - with a drive tied to
    that story (e.g. surpass their grandmother's record).
  - **Relics**: a past legend's signature item can be found as a named relic
    (flavour first, power modest).

---

## Decided (F-H)

**Yandere: always possible** (like any archetype), with limits so it's drama,
not griefing:
- Rolls rarely (weight 0.3 vs 1.0 for most archetypes).
- Their jealousy targets **your bonds**, not you: when your rapport with
  someone else rises above theirs, they gain a `jealous_of` memory; past a
  threshold they spread bad gossip about that person, then may sabotage them
  (an ambush on *that NPC*, off-screen, injury only).
- Lethal only through the normal lethal-feud rules, never directly.
- Their arc: Infatuation → Jealousy → either **Let go** (you keep their
  rapport high and stay honest in a confrontation storylet) or **Break**
  (they become a nemesis).

**Writing: I draft, you edit.** Voices, storylets and legend templates are
data files (Content Manager tabs) with my first drafts for you to revise.

**Your voice: defined by your choices.**
- You start **neutral** (plain lines).
- Choices carry archetype tags: confronting the thief (+Hot-blooded,
  +Battle Maniac), sparing a nemesis (+Big Sibling, +Gap), sharing loot
  (+Genki, +Big Sibling), refusing help (+Kuudere, +Stoic), taking every
  Omen (+Chuunibyou, +Battle Maniac), naming your party something grand
  (+Chuunibyou)...
- Once your top archetype has 10+ points and leads the next by 3, your lines
  and barks use its voice; it can still drift if you change how you play.
- NPC archetypes react to yours (a Hot-blooded Rival seeks out a fellow
  hot-blood; a Kuudere respects a quiet one; a Tsundere clashes with a Genki).
- The Status screen shows how you're seen ("The Guild thinks you're a
  hot-blooded fighter").

**Relics: modest heirlooms.** A past legend's signature item, found as a named
relic: about an Epic of its level plus one small unique property tied to the
story (e.g. *Mira's Prayer Beads: +10% healing received when below half HP*).
At most one relic per past legend per world.

## E. How it fits together

- Relationships and memory make the simulation **produce** stories.
- The Chronicle **surfaces** them.
- Storylets (next design step) **stage** the best moments as small scenes:
  a rescue request when a friend's party doesn't return, an Infirmary visit
  to your injured nemesis, a public duel between two rivals near the top.
- Story mode (later) **casts** its roles from this living population.
- Class depth makes every adventurer - you and the NPCs - a distinct person
  in a fight, not just a name.

---

## I. Temperament: traits that act, fight, grow and speak (built)

`TemperamentManager.gd` + `data/temperament.json` (tab Temperament). Traits used
to nudge job odds and town chemistry; now each one does something.

**Town scenes** (2 a day among adventurers in town; one per actor):

| Trait | Scene | What happens |
|---|---|---|
| Kind | tend the wounded / tend you | an injured adventurer heals sooner (memory: helped_me); if you're injured and they like you (25+), your injury heals a day sooner |
| Greedy | pickpocket / pickpocket you | 40% caught: robbed_me, -25 affinity; if they dislike you (-10 or less) they lift 2% of your coin (50% you notice) |
| Boastful | brag | Ambitious/Aloof/Honorable listeners -3, Cheerful/Kind +2 |
| Scholarly | teach | a lower-level friend gains XP (taught_me) |
| Devout | vigil | for a recent death: mourners grow closer to them and grieve 3 days less |
| Cheerful | celebrate | a party for a recent promotion or boss kill: guests grow closer |
| Cruel | bully | the weakest suffer (bullied_me); a Kind/Honorable/Loyal witness may stand up for them (stood_up_for_me) |
| Honorable | mediate | bitter rivals (-55 or worse) are made to talk (+8) |
| Loyal | defend a name | erases a listener's second-hand slander about a friend |
| Ambitious | spar | challenges someone just above them on the Ledger; winner gains points; sore losers resent it |
| Reckless | carouse | a drinking contest; sometimes the loser is out for a day |
| Lazy | freeload | drinks on someone's tab: the stingy mind, the generous don't |
| Cowardly | seek protection | attaches to a stronger adventurer |
| Cautious | fuss | lectures the Reckless (friends like it, strangers don't) |
| Aloof | train alone | a little XP |

Scenes go to **Tavern talk** (the Rumours dialog at the Tavern); headline
moments (someone standing up to a bully, a mediation, a vigil, a theft,
anything involving you) also reach the town news.

**Battle temperament** (companions on Auto and NPCs in real fights): Cowardly
may freeze below 30% HP (35%); Loyal heals you below 45%; Kind heals any ally
below 55%; Cautious guards when hurt; Reckless never guards; Cruel finishes the
weakest foe; Lazy sometimes just swings.

**Growth**: experiences are counted per adventurer (rescued someone, was
saved, near death, boss kills, wronged, a friend died, passed over, weeks in a
company, lost a spar, reached the top rank, taught, bullied). Data rules turn
them into trait changes: a Coward who rescues a friend becomes Cautious; two
near-deaths make the Reckless careful; the Kind wronged too often turn Aloof;
the Cruel saved by someone they mocked soften; the bullied may pass it on.
Exclusive traits are respected; if you knew the old trait you notice the new.

**Voice**: every trait has lines for greeting, chat, battle start, victory and
low HP; 40% of lines come from a trait instead of the archetype.

Tuning (5 simulated years, 3 seeds): ~2 scenes a day, 15-35 headline items a
year, 23-31 trait changes over 5 years (most adventurers change at most once),
and each world keeps its own temperament (one quarrelsome, one close-knit).

---

## J. Weapon arts and armour training (built)

**Weapon arts**
- Any class can gain proficiency in any weapon family through use.
- Each family has two generic arts, unlocked at proficiency 3 and 6
  (proficiency alone, no trainer). Arts are skills in the 6-slot loadout and
  need a weapon of their family in hand (greyed out otherwise).
- Families (check against weapon data): sword, greatsword, katana, axe,
  mace/hammer, spear, dagger, fist, bow, staff, tome, shield.
- **Signature art: one per class**, for the family it specialises in (e.g.
  Samurai/katana *Moonlit Draw*, Paladin/mace *Dawnbreaker*, Shinobi/dagger
  *Shadow Fang*). **Exception: the Myrmidon**, the weapon master, gets a
  signature art for every family it masters.
- Arts can take talent mutations later (same `mutate` effect).

**Armour training**
- Weights: Cloth, Leather, Mail, Plate, plus Shields as its own proficiency.
- Starting training by school: Wardens Mail + Plate (Paladin + Shields);
  Martialists Leather (Myrmidon + Mail); Menders Cloth + Leather (Cleric +
  Mail + Shields); Sorcerers Cloth (Beastmaster + Leather, raised to Mail
  after the balance check - it always wore mail).
- **Untrained armour can be worn with penalties** (decided): -accuracy,
  -dodge, +SP costs, no set bonus - so no drop is ever useless.
- **Extra training comes from rank-ups** (decided): a promotion grants a
  proficiency choice (another armour weight or Shields), a Guild perk rather
  than a talent fork.
- Each weight has a feel: Cloth +spell power/MP regen, Leather +dodge/crit,
  Mail balanced, Plate big toughness but -dodge and +SP costs.
- NPCs and enemies follow the same rules (gear generation and AutoBattler
  builds respect training).

**Built:** `WeaponArts.gd` + `data/weapon_arts.json`, `ArmorTraining.gd` +
`data/armor_training.json` (both Content Manager tabs).
- Families from the item data: sword, katana, axe, mace, dagger, spear, staff,
  shield, focus (no bows or fists exist yet). Uses of every item in a family
  add up. Proficiency levels are at 10 / 50 / 250 / 1250 / 3000 uses, so arts
  unlock at family level 2 (signature, 10 uses), 3 (first art, 50) and 4
  (second, 250). Off-hand shields and foci are trained on basic attacks, and
  a focus also on every spell.
- 18 generic arts and 16 signatures (11 classes + 5 for the Myrmidon:
  sword, axe, spear, dagger, mace). Arts are skills (category ART,
  `weapon_family`) greyed out without the weapon; generated adventurers get
  theirs by level.
- Armour: trained up to a weight (lighter ones included) + shields; mail and
  plate are no longer class-locked. Untrained pieces: -2% accuracy, -1.5% dodge,
  +5% SP costs each (shield: -3% / -2% / +5%). A point per promotion, spent at
  the Guild (Training). Enemies are unaffected; NPC gear still follows class.
- Not done: weight "feel" bonuses (cloth spell power, plate toughness) - the
  items' own stats carry that for now.


## K. Social life: adventurers make the first move (built)

Before this, social life was one-way: you chatted, bought drinks and gave
gifts; adventurers' bonds with each other came from shared jobs and a few
generic "meetings" a day. Now they act too. Code: `SocialLife.gd`
(`data/social.json` → `life`) and `Clans.gd` (→ `clans`); both are Content
Manager sections (Social tab).

### They approach you
Each day, anyone in town may come looking for you; it waits in the Tavern
(at most 3, for 3 days) and plays as a scene when you walk in. The chance
grows with their rapport, if they owe you a favour, if your rank is at least
theirs, for your clan-mates, and by temperament (the cheerful far more, the
aloof rarely; a grudge stops it).
- **Introduce** (strangers who've never chatted): "Pull up a chair" (rapport,
  may reveal a trait) or "Not now".
- **Drink**: "Cheers!", "Next round's on me" (costs a round, more rapport),
  or "Not tonight" (the proud take it badly).
- **Gift**: a real item for your pack, from a pool by their level (consumables,
  materials; close friends sometimes give gear for your class). "Thank them",
  "Give something back..." (opens your gift menu on them) or "I can't accept
  this" (the kind and honourable respect it; others are hurt).
- **Toast**: for a few days after you kill a boss. "Raise your glass" or "Buy
  the house a round" (rapport with everyone in town).
- **Clan invitation** (below).

### Favours
A drink or a gift leaves the receiver owing the giver. Adventurers who owe
you come looking for you (and lean toward drinks and gifts). If one gave you
something, returning the favour within a week (a drink or a gift) adds a
bonus. Between adventurers the same: whoever owes seeks out their creditor
and repays, and the Tavern talk says so.

### They befriend each other
A few acts a day (on top of the old meetings, now 3 a day): buying rounds,
gifts, shared meals, repaying a kindness, and snubs between clashing
temperaments. The sociable act more, and anyone with fewer than two friends
seeks company harder. They look for someone they owe, someone they know,
a friend's friend, or a stranger they might get on with. Lines go to the
Tavern talk (Rumours), with a line when two become friends.

Measured over 140 days (two seeds): the old world reached 1 friendship and
8 rivalries; now about 9-10 friendships (4-8 sworn), 4-7 rivalries, and the
first clan around days 70-110.

### Clans
Bigger and longer-lived than a company (max 6). Weekly:
- **Found**: someone with a leader's temperament (ambitious, honourable,
  loyal, cheerful, boastful) and 2+ friends outside clans may found one with
  them (one a week, at most 5 clans). Name and motto from lists; news and a
  Chronicle entry.
- **Recruit**: members bring in friends; a company joins together.
- **Bond**: every pair of clan-mates +1 affinity a week.
- **Leave**: whoever falls out with the clan or its leader walks out.
- **Rivals**: clans whose leaders are rivals or clash grate on each other.
- **Succession**: a fallen or retired leader is replaced by the highest-ranked
  member; a clan of one dissolves.
- **You**: a leader with rapport 45+ (members averaging 10+) may invite you.
  Clan-mates hire for 50% less, approach you more and gain 1 rapport a week;
  leaving costs 10 rapport with each. Turn one down and it won't ask again
  for 3 weeks.
- **Tavern**: a Clans tab (name, motto, Leader and Sub Leader, renown and
  glory, rivals, members, a pending battle, your clan's business log, and
  your actions) and a clan line (Leader / Sub Leader / Member) on each
  adventurer.

### Leader and Sub Leader
Every clan has a Leader and a Sub Leader (founders pick their closest
friend; you appoint yours). Clan business - taking in members, settling one
quarrel a week between members - is the leader's. While the leader is away
on a Guild request (an adventurer on a job; you on an expedition, for the
days it takes) the Sub Leader handles it; if both are away it waits. A
fallen or retired leader is succeeded by the Sub Leader. The Clans tab says
who is handling business and keeps a "Clan business" log for your clan.

### Your own clan
- **Found** (Clans tab): rank D or better, a Guild charter fee (5 gold),
  and 2+ friends outside clans (rapport 40+), who found it with you. You
  name it (or take a suggestion) and pick a motto. You lead; your closest
  friend is Sub Leader.
- **Invite** (Get involved... on an adventurer): rapport decides (40+: 90%,
  20+: 50%, 5+: 15%; loyal +10%, aloof -20%); once a week per person.
- **Members' friends ask to join**: in town they come to you (a Tavern scene:
  welcome them or not); while you're away your Sub Leader decides, and you
  hear about it ("While you were away, ...").
- **Appoint Sub Leader**, **Hand over** (your Sub Leader leads, you stay a
  member), **Disband** (members take it badly).
- Members whose rapport with you falls to -20 walk out.

### Clan battles: never in town
Guild rules and town law forbid clan battles in town; they happen in the
field.
- Rival NPC clans clash weekly (30%): 2-3 fighters a side, the stronger side
  more likely to win (level and rank). The winner gains glory (part of
  renown), the losers' fighters are hurt for a few days. News says where.
- Against your clan: a rival may **challenge** you (25% a week), or you
  challenge any clan as its leader (they become rivals). The battle comes on
  your next expedition within 14 days, at the first eligible wave: after the
  wave, 2-3 of their members bar the way (encounter "clan_battle"). Fight
  or withdraw (glory lost). A clan-mate out in the field may come to your
  side. Winning: glory for your clan, their fighters hurt. Without a set
  challenge, rivals can still turn up as an ordinary encounter.
- Numbers: `social.json` → `clans.battles`; text: `encounters.json` →
  `types.clan_battle`.

### Back burner: Team -> Clan -> Company (needs a bigger roster)
Decided to wait until the Guild has many more adventurers (the long-term goal
is hundreds of players and NPC adventurers, e.g. an MMO version). With a
roster of 14-20, one 15-member clan would be nearly everyone. The design:
- **Teams of 3**: the group that goes on Guild requests together (party
  size). Each has a captain. Clans fill open teams; three spare members form
  a new one. Your team is your party. Rename today's 3-person "companies"
  (DramaManager) to Teams, so "Company" is free for the alliance below.
- **Clans of up to 15** (5 teams). Leader and Sub Leader stay at clan level.
  Clan battles become team vs team (3 against 3).
- **Companies**: alliances of 3-4 clans whose leaders are friends or share a
  rival, with a head clan. Allied teams come to each other's aid in clan
  battles; an attack on one clan angers the company; rivalries can become
  company wars. You can propose or accept an alliance as a clan leader.
- Needed first: a roster of roughly 45-60+ (and checks that the daily sim,
  Ledger and Tavern stay fast and readable - e.g. a Tavern list grouped by
  clan and team).

### Favours: they ask you (built)
`Favours.gd` (`social.json` → `favours`). Once an adventurer's rapport with
you is 10+, they may come to you in the Tavern with a favour (an approach,
about one a week). Saying yes is a promise (+2 rapport; no costs 1, the proud
3); at most 3 open at once.
- **Loan**: lend them 15-30 copper x their level. They repay by the due day
  with 20% extra - or late (retried weekly, half the chance), or never after
  3 misses (the honourable and loyal pay more reliably, the greedy and lazy
  less). Repaid: +6 rapport.
- **Item**: they need something for their next job (from the gift pools by
  their level). Hand it over now if you have one, or later through Get
  involved... before the due day; they pay 1.5x its value, +6 rapport.
- **Word with a rival**: you talk to their rival in town. Chance 35% + the
  rival's rapport with you / 200. Success: +15 affinity between them, +6
  rapport; failure: the rival resents you (-4).
- **Search**: a friend of theirs is out on a job. An expedition to that
  location before the due day finds them: +10 rapport with the asker, +8
  with the friend (days spent on the expedition itself don't count against
  it).
- A broken promise (past due): -8 rapport and a line in the news. Promises
  and debts show on their Tavern page.
- **Late debts** (Get involved...): once a borrower has missed the day you
  can **press them** (every 3 days): 50% they pay in full (x temperament:
  the honourable, loyal and cowardly more, the greedy and cruel less; +10%
  if you outrank them), else 40% they pay half; otherwise -5 rapport (-10
  from the cruel, boastful and greedy, who grumble about you in the Tavern
  talk). Or **forgive the debt**: +8 rapport and they remember it.

### Reputation: your name in town (built)
`Reputation.gd` (`social.json` → `reputation`). Deeds move four axes:
**word** (promises kept +4 / broken -6, rescues +3), **mercy** (forgiving a
debt +6, pressing -2, pressing again -5), **valour** (rescues +4, clan
battle wins +4, withdrawing -3) and **generosity** (loans, forgiven debts,
gifts, rounds). Up to 3 others hear of a deed done to an adventurer -
their clan-mates first, then others in town (their friends already follow
through the rapport ripple) - and shift their rapport by the deed's spread
(e.g. +2 for a kept promise, -3 for a broken one). Some deeds make the
Tavern talk. Scores fade 10% a week.
- Guild → Rank shows "Your name in town": "People say you keep your word
  and are generous." (score 10+; "really" at 30+).
- Effects: newcomers start with up to ±10 rapport from your name; keeping
  your word brings more favours; known to hound debtors, borrowers repay
  more readily (+15% when pressed, x1.2 on the day); valour helps clans
  invite you.

### Clan jobs, clan rank and clan halls (built)
`ClanHall.gd` (`social.json` → `clans.hall`).
- **Clan jobs**: each week a clan whose acting head is in town may (60%)
  send a team of 2-3 idle members, the strongest as captain, on a job a
  floor harder than usual. Success: +4 glory (+8 for a boss) and 120 coin
  x floor x members for the treasury; if you're a member (not the leader)
  you get 25%. In your own clan you send teams (Clans tab → Send a team...,
  pick the place; one team at a time, 3 days apart); while you're away
  your Sub Leader sends them and the clan log says so.
- **Clan rank** from glory: Fledgling, Known (25), Respected (60), Renowned
  (120), Legendary (250). Perks: clan job success (+3% to +12%), stash room,
  cheaper clan-mate hires (+10% to +20%).
- **Clan hall** (5 gold; treasury first, then your purse; NPC clans build
  one when their treasury allows). Clans tab → Clan hall...: take the
  treasury (Leader), a shared stash for consumables and materials (4 + rank
  slots), and a notice board where members post what they need (10 days).
  Fill a post: you're paid its value, +2 glory, +4 rapport; members fill
  each other's too (+6 affinity, +1 glory).

### Mentoring: apprentices (built)
`Mentoring.gd` (`social.json` → `mentoring`). At rank C or better, Get
involved... → **Take as apprentice** on an adventurer at least one rank
below you with rapport 20+ (the boastful, cruel and aloof may refuse). One
at a time.
- **Lessons**: each week you're both in town, 60 XP x your level and +2
  rapport. Their own job XP x1.5; after an expedition in your party, 40 XP
  x your level.
- **Your way of fighting**: after 4 lessons, a same-class apprentice takes
  up the playstyle of your main talent branch; any other class gains a +5%
  edge on jobs.
- **Graduation** after 10 lessons, or once they reach your rank: +10
  rapport, a core "learned a great deal from you" memory, a reputation
  deed, and they lean your way (+30 toward Sub Leader of your clan, +20%
  clan invite chance). Ambitious or boastful graduates may swear to
  surpass you (60%): they come first when challengers for your title rise.
- Releasing an apprentice: -6 rapport.

### Town standing and the townsfolk (built)
`TownStanding.gd` (`social.json` → `town`). Standing (-100..100) = rank x 6
+ World Firsts you hold x 4 (+20 as Champion) + reputation (word x 0.3,
mercy, valour and generosity x 0.2) + help from town requests (fades 5% a
week) - disturbance x 3 - 15 while a fine is overdue.
- **Tiers**: Unwelcome (below -40: shop and inn prices +15%), Watched
  (-40: +7%), Known (-10),
  Respected (-5%), Admired (-10%), Hero of the town (-15%). The Wandering
  Bazaar keeps its own prices. From Respected up, the innkeeper tips you
  off to a rumour each week.
- **Keepers** greet you by your standing on entering their place: Marta
  Bell (shop), Old Bram (inn), Hilde (smith), Wren (alchemist), Sabine Vey
  (enchanter), Clerk Oswin (Guild). Guild → Rank shows your standing.
- **Town requests** (Tavern → Town...): townsfolk ask for 1-2 of an item
  (up to 3 open, 6-10 days). Filling one pays 1.5x its value and +5 help.
- **Town law**: hounding a debtor into a scene (+2), every clan battle
  your clan fights (+1) and every challenge you send (+1) disturb the
  peace (decays 30% a week). At 4, Clerk Oswin fines you 40 x your level,
  due in 14 days (pay in Tavern → Town...). Overdue: a Guild demerit and
  -15 standing until paid.

### Crime and the law, slice 1 (built)
`Outlaw.gd` (`social.json` → `outlaw`; encounter `bounty_hunter`).
**Notoriety** (0-100: Clean, Suspected 10, Wanted 30, Infamous 60) is how
much the law knows of your crimes - separate from town standing. It fades
15% a week. Nobody is ever murdered: crime is theft, threats and running.
- **Crimes**: success = base + (Dexterity - 10) x 1.5% + class (Shinobi
  +20%) - the victim's alertness (cautious +15%, cheerful -10%...).
  - *Pick their pocket* (Get involved...): 15-40 copper x their level,
    sometimes an item (hot). Caught: -12 rapport, +6 notoriety.
  - *Lean on them for money* (debtors, or anyone of lower rank): cowardly
    folk fold, the cruel and reckless don't. A debtor pays 1.3x the debt;
    others 30-60 x level. Always -20 rapport; failed: +10 notoriety and a
    scene (town disturbance).
  - *Pocket it* (shop and bazaar): one item or piece of gear (harder).
    A keeper who likes you watches you less. Caught: +8 notoriety and
    banned from that vendor for 7 days.
- **Witnesses**: up to 3 others in town (all of them if you're caught; 35%
  each otherwise). The honourable, kind, devout and loyal report you (+3);
  the cruel and greedy approve (+3 rapport); the victim's friends resent
  you (-4).
- **The watch**: caught red-handed, arrest chance by tier (20%..80%). Pay
  the fine (30 x level + 6 x notoriety; clears 40%), bribe the guard (half,
  60% - or a longer stay) or serve 2-4 days in the cells (clears 70%; the
  world moves on without you).
- **The fence** (Tavern → Town..., once you've stolen): buys your hot goods
  at 70% of value, and quiets the watch (-10 notoriety) for a price.
- **Bounty hunters**: while you're Wanted, honourable, ambitious or greedy
  adventurers near your level come for you on expeditions (1-2 of them).
  Fight (win: they're hurt, +4 notoriety) or surrender / lose (the fine
  from your purse, your banked loot confiscated, notoriety eased).
- Guild → Rank shows your notoriety.

### Crime and the law, slice 2: NPC outlaws and Guild warrants (built)
`Outlaw.gd` (`social.json` → `outlaw.npcs`; encounter `outlaw`).
- **Crooks**: of the greedy and cruel (never the honourable or devout),
  half are crooked (decided once). Each day in town a crook may (5%) rob
  another adventurer, lift your purse (up to 10% of it) or raid your clan
  stash. Half are noticed: +12 notoriety, the victim's grudge, Tavern talk.
  You notice a theft from you by your level against theirs (else "your
  purse is lighter").
- **Warrants**: at 20 notoriety the Guild posts one (60 x level + 10 x
  notoriety). Shown in Guild → Rank, and on their Tavern page ("WANTED").
  Lifted when their notoriety fades below 10 (8% a week).
- **Bringing them in**:
  - On an expedition they may turn up (encounter `outlaw`): *Bring them
    in* (fight after the wave; win: the reward, 15 Guild Points, town
    standing, a reputation deed), *Take the bribe* (70% of the reward,
    +5 notoriety on you) or *Let them go* (+12 rapport). A friend gets
    its own line.
  - In the Tavern, *Turn them in to the watch* (55% + 8% per rank above
    them): half the reward. A friend (rapport 40+) never forgives it.
  - Honourable or ambitious adventurers bring them in on their own (15%
    per warrant per week).
- **The cells**: brought in, they're jailed 5-9 days (status `jailed`, out
  of town, notoriety cleared), then released.
- 140-day sim: ~15 NPC crimes, 2 warrants.

### Crime and the law, slice 3: the underworld (built)
`Underworld.gd` (`social.json` → `underworld`).
- **Standing in the back rooms** (0-100: Nobody, Known 15, Trusted 40,
  Made 70), separate from notoriety. Up: a crime that works (+2), fencing
  (+1), a contract (+8), taking a bribe (+4), letting an outlaw go (+3).
  Down: bringing an outlaw in (-10), pointing one out to the watch (-15,
  and a "snitched" reputation deed), a lapsed contract (-4). Fades 3% a
  week. Raises the fence's rate; Made halves the cost of quieting the
  watch.
- **Contracts** (Tavern → Town..., from standing 10): three a week, two at
  a time, unfinished ones lapse at the week's end.
  - *Lift X's purse* / *Lean on X*: done by a pickpocket / shakedown that
    works on that adventurer.
  - *Walk something out of the shop*: any shoplift that works.
  - *Run a package to (place)*: +3 notoriety to carry; done when you clear
    a floor there; lost if bounty hunters take you.
- **The Guild**: reaching Infamous (60) gets you suspended for 14 days
  (no bounties, no promotion trial); it runs on while you stay Infamous.
  A second strike within 90 days is **expulsion** (active bounties
  forfeit), and it's for good, unless you clear your name (below).
- **Gangs**: a clan Leader who's Known can turn the clan to crime (Tavern
  → Clan hall). Honourable and devout members walk out; others stay half
  the time (crooked types always). Gang members commit crimes twice as
  often and never rob their own. Contracts pay 1.25x. A crooked NPC
  leader may turn their clan too (10% a week), and picks a lawful rival.
  You can take a crew straight again.
- **Hideouts**: a gang's hall. Your notoriety fades faster (30% a week),
  the fence pays 10% more, and you can lie low for 3 days (notoriety x0.6;
  bounty hunters can't find you meanwhile).
- Tuning deferred: NPC gangs are rare with today's roster of 14-20 (none
  formed in a 140-day sim). Set the gang rate (`gang.npc_turn_chance`,
  `npcs.crook_share`) when the roster grows (see the back burner above).

### Crime and the law, slice 4: shadow ranks and clearing your name (built)
`Underworld.gd` (`social.json` → `underworld.shadow`, `underworld.redemption`;
encounter `shadow_job`).
- **Marks**: every gain in back-room standing earns as many marks. Standing
  fades; marks never do.
- **Shadow ranks**: Cutpurse 15 marks, Footpad 40, Blade 80, Shade 140,
  Nightlord 220, Kingpin 320. Each one is a **shadow job** (Tavern → Town...
  → "move up"): a rival crew (crooks and gang members first, else anyone
  who isn't your friend) bars the way after a wave, on floor 3 / 6 / 10 /
  14 / 18 / 23 or deeper. Fight (win: the rank, +10 standing) or back off
  (the job stays open). Lose: -6 standing and a week before you can try
  again. You can spare or rob the beaten crew.
- **Forged papers** (the forger, once you have a shadow rank; 60 x level a
  week): only while the Guild won't deal with you (suspended or expelled).
  Your floor cap becomes your shadow rank's: 8 / 12 / 16 / 20 / none /
  none. Each floor you clear past the Guild's cap, the watch may check
  (8%): papers seized, +6 notoriety.
- **Clearing your name**: an expulsion is for good, unless you do the
  Guild's dangerous requests, one at a time, from level 15 (Guild → Rank →
  "Clear your name"): beat a boss on floor 14, then 18, then 22 or deeper.
  While one is open the Guild writes you a pass to its floor. Any new crime
  (any notoriety gained) voids the lot and you start again. Finish all
  three: reinstated, notoriety 0, demerits cleared. This replaces the old
  pay-to-petition.
- **A bought seat at the Ascension Trial** (`ascension.json` → `bribe`;
  Guild → Ledger → "Buy a seat"): the Kingpin can bribe their way in for
  4,000 x level, whatever their Guild rank, Ledger place or record. Same
  fights (the Vanguard, then the Guardian), but the crowd is against you:
  25% rest between fights instead of 50%.
  - Lose: the bribe is gone, +15 notoriety, a 35% chance the watch comes
    for you ("bribing a Guild official"), and 28 days before anyone takes
    your money again.
  - Win: Champion, but a crooked one. The Guild pays nothing, +20
    notoriety, a scandal in the news, and challengers come every 14 days
    instead of 28. Losing the title takes the scandal with it.
  - Trial sim (`tests/trial_sim.tscn`, all classes): 25% rest passes 50%
    of Trials against 54% at 50% rest, so the crowd barely matters; the
    real gate is the price and what a loss costs.
  - Decided: leave it as is. The price and what a loss costs are the gate,
    not a harder fight.

### Economy check: does crime pay? (`tests/paths_sim.tscn`)
Three play styles live the same 140 days at level 10, rank D, two
expedition days in three (expedition income from `tests/economy_sim`,
floors 8-14). Averages over 5 seeds, against the lawful Paladin's ~340k net:
- Full criminal, Shinobi (3 lifts, an extortion and a shoplift per town day,
  3 Steals per day out, takes purses): crime grosses ~46k (13% on top of
  expeditions), but nets **-14%** (-20k to -69k). About 29 days in the cells
  (lost expedition days are the real cost, more than fines), and expelled
  from the Guild in 4 of 5 runs.
- Full criminal, Paladin: **-30%** (46 days in the cells). Dexterity classes
  are the thieves, as intended.
- Light crime, Shinobi (one lift per town day, pays fines, helps the town):
  **+2%**, never jailed, still Admired. Petty crime pays a little if you're
  careful.

Not counted: stolen items' value, rapport lost, and the rank trials a
Guild expulsion blocks (a full criminal can't rank up; since this run,
the way on is shadow ranks, and the way back is clearing your name, below).

Decided: keep it a gamble. Crime is meant to rarely be worth the risk, as
in life; these numbers are the target, not a problem to tune away. Re-run
the sim after changing crime, jail or Guild numbers to keep it that way.

### Party balance check: do bonds stack too high? (`tests/party_sim.tscn`)

The same parties (you and 2 roster companions, all 12 classes as the hero,
25 runs each) clear the same floors on paired seeds through the real headless
battle, with every bond hook live: morale, cover, vengeance, friends and
rivals, class bonds, apprentice echo, clan banner and duo arts. Heroes are at
the balance tooling's reference career level (floor 4 level 12, floor 10
level 33, floor 16 level 57). Floor clear %:

| Set-up | Floor 4 | Floor 10 | Floor 16 | Damage per action |
| --- | --- | --- | --- | --- |
| Strangers (hired, no bonds) | 67% | 75% | 59% | x1.00 |
| Cold (rapport -50, a grudge) | 35% | 44% | 38% | x0.92-0.94 |
| Trusted (rapport 60) | 68% | 71% | 62% | x0.99-1.03 |
| Bonded (rapport 100, duo arts) | 72% | 71% | 62% | x1.02-1.08 |
| Everything (bonded + sworn + clan banner at top rank + apprentice) | 79% | 80% | 75% | x1.13-1.18 |

Decided from it:

- **Stacking is fine.** Everything at once adds 13-18% damage and 5-16
  points of clear rate, mostly through survival (2-4 covers a floor). The
  35-45% from adding every bonus up never shows: vengeance needs a fall,
  and morale and banner are +10% each at best.
- **Cold companions ran too often.** A Breaking companion under 40% HP
  rolled 40% every turn, so both ran almost every floor (1.7 a floor, clear
  rate 16-21%). Now one roll a battle, the first time they drop that low, at
  30%: 0.7-0.9 run a floor, and the clear rate is about half of strangers'.
- **Duo arts are flavour, not power.** Bonded clears 0-5 points over Trusted
  with 7-12 duo arts used a floor: they share the Link gauge with your own
  ultimate and hit about as hard. **Bumped:** duo arts now hit twice as hard
  (130-150 single, 90-100 all foes; class ultimates' median is 120 / 85).
  Bonded now clears 3-5 points over Trusted with +9% damage per action
  (floors 4 and 10), and everything stacked clears 74-86%.
- Found by the sim and fixed: a companion who ran came back into the turn
  order (TurnQueue.leave), and two Paladins vowed to each other passed a
  blow back and forth until the stack overflowed (SkillSpecials.redirect).

### The town market, slice 1: supply and scarcity (built)

Code: `scripts/resources/Market.gd`. Data: `data/market.json` (Content
Manager: Town Services -> Market). Sim: `tests/market_sim.tscn`.

- **Supply.** Every crafting material and monster part has a town supply
  level. It starts at the good's target (normal).
- **In.** You sell to the shop (materials) or the Guild (trophies). Adventurers
  back from a won job sell their haul: `haul_waves` waves of loot each from
  their location's drop tables (Goblin Forest brings goblin goods; boss hunts
  x2 and a Monster Core).
- **Out.** The town uses `use_rate` (10%) of its supply every day.
- **Prices.** x (target / supply) ^ 0.5, between x0.6 and x1.75. This sets
  what the shop and the Guild pay for materials and parts (each unit of a
  stack at the supply it meets, so dumping 60 of something drives it down),
  and the weekly price of brews: half their ingredients' average scarcity
  (Health Potion follows Glowcap and Bloodvine). Other consumables keep the
  old weekly drift.
- **News.** At the start of each week: the scarcest good, the most plentiful,
  and a brew whose ingredients are short.
- **Shop.** A Market Report button lists every good, scarcest first, with
  supply against normal.

Calibrated with the market sim (2 years, adventurers only): targets are each
good's mean supply, at least 6 (adamant, spellweave and drake hide come only
from floors adventurers don't reach, so a delver sells the first few at a
premium). In normal weeks goods swing about x0.65 to x1.75; potions at most
about +35%. A 60-unit dump crashes that good to x0.6 and it recovers to about
x0.8 in 3 to 4 weeks. The economy sim keeps materials for upgrades, so the
market changes what spare materials fetch, not the income balance.

### The town market, slice 2: the crafters stock the shop (built)

Same code and data (`data/market.json` -> `crafters`; Content Manager:
Market -> Crafters).

- **Alchemist.** Each brew's weekly stock is its usual stock (shop.json) x
  its ingredients' average supply against normal, ^ 0.75, kept between 30%
  and 150%. Brewing uses a little of each ingredient. A brew at half its
  usual stock or less makes the news ("The Alchemist could only brew 6
  Mana Potion this week: Glowcap Mushroom is short.").
- **Blacksmith.** The number of upgraded (+N) pieces follows ore, hide and
  cloth the same way (50% to 150%). A piece whose upgrade material is under
  half its normal supply can't be made. Each piece made uses some of its
  materials.
- **Commissions** ask for scarce goods far more often (weight = price
  multiplier ^ 3) and pay x the price multiplier. What you deliver goes
  into town supply, so answering a shortage eases it.

Calibration (market sim, 3 seeds): the crafters' draw lowered typical
supply, so targets were re-set to the new means. Brews now average 85-100%
of their usual stock and swing from about a third to one and a half;
upgraded gear runs 4-7 a week (usual 6); about one thin-brew news line
every 4 weeks.

### The town market, slice 3: the gods' week, festivals and world events (built)

Code: `scripts/resources/WorldEvents.gd`. Data: `data/world.json`
(`calendar`, `festivals`, `events`; Content Manager: World -> Calendar,
Festivals, Events).

**The gods' week.** A week now has 8 days, one for each god of the regions.
The Ancient Ones are older than counting, and in the Nexus every day is
Nyxara's, so neither has a day:

| Day | God |
| --- | --- |
| Solsday | Solara, the Radiant Dawn |
| Elandsday | Elandria |
| Fenrisday | Fenrisulfr |
| Arasday | Arathorn, the God of War |
| Nimsday | Nimue |
| Aethersday | Aetherion, the Omnielemental Spirit |
| Tsukiday | Tsukuyomi, the Veiled Shadow |
| Helsday | Hel, the Shadow Keeper |

The week runs from dawn to the Shadow Keeper. With 4 seasons of 4 weeks, a
year is 128 days. Every weekly rhythm (shop restock, Ledger movers,
adventurers' careers, clans and the rest) follows the 8-day week.

**Festivals.** Each god's festival begins on their own day, in a set week of a
set season, and lasts 3 days. The date line shows it ("... - Elandria's First
Breath (day 1 of 3)"), and the week's news announces it ahead of time.

| Festival | When | What it does |
| --- | --- | --- |
| Elandria's First Breath | Bloomtide wk 2 | herbs flood in, potions -15%, the town wants wood |
| Nimue's Wellspring | Bloomtide wk 4 | the inn is half price, the town wants Mindglass and Frostroot |
| Solara's Highsun | Suncrest wk 2 | brews -20%, bonfires burn through Embershard and wood |
| Arathorn's Muster | Suncrest wk 4 | upgrade fees -20%, the town buys up iron, mithril and hide |
| Fenrisulfr's Great Hunt | Emberfall wk 2 | hides flood in, monsters x1.1 and rewards x1.25 everywhere |
| Aetherion's Convergence | Emberfall wk 4 | the rites burn through elemental shards |
| Tsukuyomi's Long Night | Frostmere wk 2 | monsters x1.1 and rewards x1.2, the inn -20%, masks and veils (silk, linen) |
| Hel's Lantern Night | Frostmere wk 4 (the last day of the year) | a lantern for each adventurer who fell this year, named in the news |

"The town wants X" raises the town's daily use of X, so it gets scarcer and
dearer, and the crafters make less from it.

**World events** (random, like the Monster Surge; the Harvest Festival is
gone, replaced by the gods' festivals):

- **The Grey Cough (plague)**, about once every 3 years, 16 days.
  - Adventurers in town fall sick (10% a day each), and 8% of cases die.
  - Hauls drop to 35%, and the town wants healing herbs, so potions cost
    about +75% and stock thins.
  - The shops hold their requests past the due day and post no new ones.
- **Market Slump**, after the plague, 16 days. Every good fetches x0.75 and
  the town buys half as much, so goods pile up. In the sim, goods fell from
  about x1.6 in the plague to x0.8.
- **Tower Stampede**, about once a year, 4 days. Monsters from one location
  pour into the streets.
  - Adventurers in town fight each day: monster parts flood the market
    (x2 haul), some are hurt, and a few die.
  - The Guild posts an urgent bounty: kill 10 to 14 monsters in that
    location. It takes no slot and carries no penalty. Turn it in and you
    drive the stampede back: it ends at once, the town cheers, and your town
    standing rises.
  - The location's monsters are x1.15 while it lasts.

The market sim takes `--force=plague@70,stampede@170` and prints a TIMELINE
(event, festival, average price, potion price and stock, adventurers idle,
hurt and dead). Targets were rechecked with festivals and events running
(potions still average their usual stock).

Not yet: other plague effects (the Guild board, townsfolk), a stampede you
fight in the streets (it's fought in the location for now), festival
activities (contests, offerings to the god), and named uniques or World First
gear tied to festivals.

### Not done (ideas)
- Company wars between alliances of clans (see the back-burner plan above).
