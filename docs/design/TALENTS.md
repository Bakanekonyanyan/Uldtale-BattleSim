# Talent trees

Generated from `data/talents.json` by `tools/talent_doc.py`. Edit the data (content manager **Talents** tab) and re-run.
Engine: `scripts/resources/TalentManager.gd`. Lore: `docs/lore/CLASS_PHILOSOPHIES.md`, `docs/lore/ABILITY_TYPES.md`.

## Rules
- **Points:** 1 talent point per level from level 2.
- **Branches:** each class has 3 branches of 5 tiers.
  - Points needed in a branch before each tier opens: [0, 2, 4, 6, 8].
  - Every branch follows the same pattern: tier 1 passive, tier 2 **skill**, tier 3 and 4 passives (one usually upgrades a skill or combo), tier 5 **ultimate**.
- **Passives** have up to 3 ranks; the numbers below are per rank.
- **Skill nodes** add the skill and put it in the loadout if there's room.
- **Loadout:** 6 equipped skills are usable in battle. Choose them on the Talents screen (Town → Talents).
- **Respec:** costs 100 copper × level and refunds everything.
- **Players = enemies:** the same engine runs for enemies, which have no talents yet.

## New set-up statuses and signature combos
- **Staggered** (−3 Agility, −10% dodge): shield bashes, kicks, charges, war cries.
- **Marked** (no penalty by itself): marks, pins, studying the foe.
- **Sealed** (−3 Intelligence and Mind): Kannagi seals.

| Class | Signature combo | Set-up | Payoff | x |
|---|---|---|---|---|
| Paladin | Sanctified Strike | Staggered | elements: HOLY | 1.35 |
| Samurai | Decisive Cut | Marked | damage types: SLASH | 1.4 |
| Berserker | Bloodbath | Bleed | skills: Rampage, Fenrisulfr's Maw | 1.5 |
| Monk | Pressure Break | Staggered | damage types: BLUNT | 1.35 |
| Shinobi | Assassinate | Marked | damage types: PIERCE | 1.45 |
| Myrmidon | Exploit Opening | Staggered | damage types: SLASH, PIERCE | 1.3 |
| Druid | Bramble Burst | Bleed | elements: EARTH | 1.3 |
| Cleric | Purge | Burn | elements: HOLY | 1.3 |
| Kannagi | Exorcism | Sealed | ability types: MAGICAL | 1.35 |
| Elementalist | Steam Burst | Soaked | elements: FIRE | 1.35 |
| Beastmaster | Manticore's Venom | Poison | damage types: SLASH | 1.35 |
| Necromancer | Dread | Blind | elements: DARK | 1.3 |

## Wardens

### Paladin

**Bulwark**: Sword and board: the shield of the party.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Shield Discipline | 3 | +3 toughness; -2% damage taken (with a shield). *Drilled behind the shield in the Grand Cathedral.* |
| 2 | Shield Bash | 1 | **Skill: Shield Bash** (Basic; debuff; enemy; power 25; 15 SP; cd 2; applies staggered; Blunt; x1.3 with shield). Slam your shield into the foe, knocking it off balance. |
| 3 | Bastion | 3 | -4% damage taken (with a shield); +1 fortitude. *Your guard becomes a wall.* |
| 3 | Concussive Rim | 1 | Shield Bash: knock back +1; Shield Bash: +1 duration. *Drive the rim into the jaw: the foe reels longer.* |
| 3 | Rebuke | 1 | Shield Bash: after use: self status REFLECT, after use: self turns 2. *The bash becomes a guard: blows rebound off your shield.* |
| 4 | Unbreakable | 2 | -10% damage taken (below 40% HP). *When the line is about to break, you hold.* |
| 4 | Retribution | 2 | +8% damage (below 70% HP). *Every blow you absorb sharpens your reply.* |
| 5 | Aegis of Dawn | 1 | **Skill: Aegis of Dawn** (Ultimate; buff; self; power 60; 40 MP; cd 8; applies reflect, regeneration). Solara's light hardens into a radiant aegis that heals and turns blows back. |
| 5 | Dawn Bulwark | 1 | Aegis of Dawn: all allies, 60% power. *The aegis spreads over everyone you protect.* |
| 5 | Unyielding Dawn | 1 | Aegis of Dawn: +2 duration; Aegis of Dawn: after use: heal pct 0.15. *Solara's light holds longer and closes your wounds as it rises.* |

**Crusader**: Holy offense; two-handers welcome.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Righteous Fury | 3 | +4% damage (Holy); +3% damage (while you shield an ally). *Your strikes carry the Radiant Dawn, hotter while you shield an ally.* |
| 2 | Radiant Cleave | 1 | **Skill: Radiant Cleave** (Advanced; damage; all enemies; power 30; 25 SP; cd 3; applies blind; Holy; x1.2 with two handed). A sweeping blow trailing holy light that dazzles every foe. |
| 3 | Zeal | 3 | +5% damage (with a two handed, physical attacks). *Fervor behind a great blade.* |
| 3 | Focused Radiance | 1 | Radiant Cleave: enemy, 160% power. *Gather the arc into a single burning line.* |
| 3 | Searing Arc | 1 | Radiant Cleave: adds burn, Holy. *The light trails holy fire.* |
| 4 | Sanctified Blows | 2 | Sanctified Strike +0.15x; Judgement +0.1x. *Strike the reeling and the blinded with judgement.* |
| 4 | Zealot's Charge | 2 | +6% damage (with a two handed). *A two-handed blade swung in Solara's name.* |
| 5 | Solara's Verdict | 1 | **Skill: Solara's Verdict** (Ultimate; damage; enemy; power 110; 45 MP; cd 8; applies blind; Holy). Call down the full judgement of the Radiant Dawn on one foe. |
| 5 | Verdict of Many | 1 | Solara's Verdict: all enemies, 60% power. *Judgement falls on every foe at once.* |
| 5 | Final Judgement | 1 | +40% damage (vs targets below 40% HP); Solara's Verdict: -1 cooldown. *The guilty and the broken are judged hardest.* |

**Sanctuary**: Wards, vows and holy ground: no ally falls while you stand.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Steadfast Faith | 3 | +2 toughness, +1 faith. *Faith that does not bend.* |
| 2 | Sacred Ward | 1 | **Skill: Sacred Ward** (Basic; buff; ally; power 25; 25 MP; cd 3; Holy). Raise a barrier of Solara's light around an ally that soaks up the next blows. |
| 3 | Warding Light | 3 | Sacred Ward: +5 power. *Your wards hold more.* |
| 3 | Shared Ward | 1 | Sacred Ward: all allies, 50% power. *The ward spreads over the whole line, thinner.* |
| 3 | Searing Ward | 1 | Sacred Ward: the breaker burns. *Whoever breaks the ward catches Solara's fire.* |
| 4 | Shield of the Faithful | 2 | Guardian's Vow: +1 duration. *Your vows hold longer.* |
| 4 | Martyr's Resolve | 2 | -8% damage taken (while you shield an ally). *While you shield another, the blows land softer on you.* |
| 5 | Sanctuary | 1 | **Skill: Sanctuary** (Ultimate; buff; all allies; 50 MP; cd 8; Holy). Consecrate the ground under the party: for two turns, no ally can fall. |
| 5 | Lasting Sanctuary | 1 | Sanctuary: renamed; Sanctuary: +1 duration. *The holy ground holds a turn longer.* |
| 5 | Judgement Ground | 1 | Sanctuary: attackers are staggered. *Foes that strike inside the holy ground reel.* |

### Samurai

**Iai**: The art of the draw: one perfect cut.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Swift Draw | 3 | Iai strikes +5% damage; +2 speed while Drawn. *The blade is out before the eye can follow.* |
| 2 | Flash Draw | 1 | **Skill: Flash Draw** (Link; damage; enemy; power 25; 15 SP; cd 1; applies bleed; Slash; x1.2 with katana, x1.2 with great katana). A lightning-quick draw cut that opens a bleeding wound. |
| 3 | Iai Mastery | 3 | Iaido: +10 power. *Years of drawing the same cut.* |
| 3 | Sheathed Thunder | 1 | Flash Draw: 140% power; Flash Draw: +1 cooldown. *Wait longer; cut once, perfectly.* |
| 3 | Crescent Draw | 1 | Flash Draw: all enemies, 60% power. *The draw becomes a sweeping crescent.* |
| 4 | Killing Intent | 2 | +8% damage (Slash hits, vs bleed). *A wounded foe is a finished foe.* |
| 4 | Zanshin | 2 | -5% damage taken; An Iai strike that kills leaves you Sheathed again. *Remaining aware after the cut: the blade goes home before the body falls.* |
| 5 | Thousand Cuts | 1 | **Skill: Thousand Cuts** (Ultimate; damage; all enemies; power 90; 50 SP; cd 8; applies bleed; Slash; x1.2 with katana, x1.2 with great katana). A storm of draws too fast to see, cutting every foe. |
| 5 | Single Petal | 1 | Thousand Cuts: enemy, 170% power. *A thousand cuts folded into one.* |
| 5 | Scattering Blossoms | 1 | Thousand Cuts: adds staggered, knock back +1. *Foes stagger back from the storm of steel.* |

**Bushido**: Discipline and inner spirit.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Discipline | 3 | +2 endurance, +2 mind. *Body and mind tempered alike.* |
| 2 | Kiai | 1 | **Skill: Kiai** (Basic; debuff; all enemies; power 20; 20 SP; cd 4; applies staggered). A spirit shout that shakes the enemy's footing. |
| 3 | Unshaken | 3 | +2 toughness, +2 spell ward. *Composure in any storm.* |
| 3 | Spirit Shout | 1 | Kiai: after use: sp pct 0.15. *The shout steadies your own breath.* |
| 3 | Piercing Kiai | 1 | Kiai: enemy, 150% power, knock back +1. *Focus the shout on one foe until it breaks.* |
| 4 | Code of Honor | 2 | Bushido: +10 power, +1 duration; While you're Sheathed, the party takes 4% less damage. *The creed burns longer, and the party stands behind your guard.* |
| 4 | Way of the Blade | 2 | While you're Drawn, the party deals +5% damage. *Your drawn blade sets the party's rhythm.* |
| 5 | Spirit of Amakiri | 1 | **Skill: Spirit of Amakiri** (Ultimate; buff; self; power 60; 50 SP; cd 8; applies enraged, evasive). Channel the founder's spirit: speed, strength and a blade no one can touch. |
| 5 | Founder's Lesson | 1 | Spirit of Amakiri: all allies, 60% power. *Amakiri's spirit lifts the whole party.* |
| 5 | Final Stance | 1 | Spirit of Amakiri: +2 duration; Spirit of Amakiri: after use: heal pct 0.2. *The founder's spirit lingers and steadies you.* |

**Kenjutsu**: Reading the opponent; the great katana.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Blade Form | 3 | +4% damage (Slash hits). *Clean, precise forms.* |
| 2 | Read the Opponent | 1 | **Skill: Read the Opponent** (Basic; debuff; enemy; power 20; 15 SP; cd 3; applies marked). Study the foe and find the opening for a decisive cut. |
| 3 | Parry | 3 | +3% dodge; Parries stop 5% more of the blow; at 3 ranks, parry twice a round. *Turn the blade aside.* |
| 3 | Mirror Stance | 1 | Read the Opponent: after use: self status EVASIVE, after use: self turns 2. *While you read them, they cannot read you.* |
| 3 | Exposed Opening | 1 | Read the Opponent: adds staggered; Read the Opponent: +1 duration. *The opening you find throws them off balance.* |
| 4 | Decisive Strike | 2 | Decisive Cut +0.15x. *When the opening comes, end it.* |
| 4 | Patient Blade | 2 | regen 3% SP per turn; Counters +10% per round spent Sheathed (3 max). *Breathe; the moment will come.* |
| 5 | Heaven Splitter | 1 | **Skill: Heaven Splitter** (Ultimate; damage; enemy; power 130; 55 SP; cd 8; Slash; x1.25 with great katana). One overhead cut said to split the sky. |
| 5 | Heaven and Earth | 1 | +50% damage (vs marked). *The studied foe is split clean.* |
| 5 | Sky-Rending Arc | 1 | Heaven Splitter: all enemies, 60% power. *The cut keeps going, through every foe.* |

### Berserker

**Carnage**: Massive weapons, wide arcs.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Heavy Hands | 3 | +5% damage (with a two handed); Bloodlust builds 10% faster. *The heavier the weapon, the better.* |
| 2 | Whirlwind | 1 | **Skill: Whirlwind** (Advanced; damage; all enemies; power 30; 25 SP; cd 3; applies staggered; x1.25 with two handed). Spin with your weapon, battering everything around you. |
| 3 | Sundering | 3 | +5% armor penetration. *Armor means little to you.* |
| 3 | Maelstrom | 1 | Whirlwind: 125% power. *Spin harder than your body can bear.* |
| 3 | Bloody Spin | 1 | Whirlwind: adds bleed; heal 15% of damage dealt. *The spin opens wounds and you drink from them.* |
| 4 | Cleave Mastery | 2 | Cleave: +10 power. *Wider, deeper cleaves.* |
| 4 | Splitter | 2 | +4% armor penetration. *Armour is just something to cut through.* |
| 5 | Berserker Rage | 1 | **Skill: Berserker Rage** (Ultimate; buff; self; power 70; 60 SP; cd 8; applies enraged). Enter a wild rage that massively boosts strength and endurance while becoming enraged. |
| 5 | Red Mist | 1 | Berserker Rage: after use: heal pct 0.25. *The rage burns away your wounds.* |
| 5 | Howling Rage | 1 | Berserker Rage: all allies, 50% power. *Your fury spreads to the war band.* |

**Bloodshed**: Fenrisulfr's hunger: lifesteal and frenzy.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Thirst | 3 | heal 3% of damage dealt; Basic attacks heal +1% max HP more at full Bloodlust. *Every wound you deal feeds you.* |
| 2 | Rampage | 1 | **Skill: Rampage** (Advanced; damage; enemy; power 45; 25 SP; cd 2; applies bleed; x1.2 with two handed). A savage flurry against one foe that spends all your Bloodlust; devastating on a bleeding target. |
| 3 | Frenzy | 3 | +4% damage (below 50% HP); +3% physical damage at full Bloodlust (scales with it). *Pain makes you stronger.* |
| 3 | Gorge | 1 | heal 25% of damage dealt. *Feed on every blow.* |
| 3 | Frenzied Flurry | 1 | Rampage: 85% power; Rampage: -1 cooldown. *Lighter, faster, again and again.* |
| 4 | Feast of Wolves | 2 | Blood Feast: +10 power. *Blood Feast tears deeper.* |
| 4 | Blood Scent | 2 | +10% damage (vs targets below 50% HP). *You smell weakness.* |
| 5 | Fenrisulfr's Maw | 1 | **Skill: Fenrisulfr's Maw** (Ultimate; drain; all enemies; power 70; 50 SP; cd 8; x1.2 with two handed). The Wild Father's jaws close on every foe and drink deep, fed by all your Bloodlust. |
| 5 | Wild Father's Hunger | 1 | Fenrisulfr's Maw: enemy, 180% power. *The jaws close on one foe and do not let go.* |
| 5 | Pack Feast | 1 | Fenrisulfr's Maw: adds bleed; Fenrisulfr's Maw: +3 duration. *The bites keep bleeding.* |

**War Wolf**: The tank that will not fall.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Thick Hide | 3 | +4% max HP, +2 toughness. *Scarred and hardened.* |
| 2 | War Howl | 1 | **Skill: War Howl** (Basic; debuff; all enemies; power 25; 20 SP; cd 4; applies staggered). Howl like the war wolf: foes lose their nerve and footing, and turn on you for two rounds. |
| 3 | Iron Will | 3 | -4% damage taken; While Dominant, take 2% less damage. *Shrug off blows.* |
| 3 | Terrifying Howl | 1 | War Howl: knock back +1. *Foes flinch and fall back.* |
| 3 | Pack Howl | 1 | War Howl: after use: self status ENRAGED, after use: self turns 2. *The howl wakes the wolf in you.* |
| 4 | Last Stand | 2 | -12% damage taken (below 30% HP). *Hardest to kill when nearly dead.* |
| 4 | Wolf's Blood | 2 | regen 2% HP per turn. *Your wounds close as you fight.* |
| 5 | Second Wind | 1 | **Skill: Second Wind** (Ultimate; heal; self; power 100; 40 SP; cd 8; applies regeneration). Rise again from the brink with a roar. |
| 5 | Unkillable | 1 | Second Wind: adds reflect; Second Wind: +1 duration. *Rise, and make them regret every blow.* |
| 5 | Rally the Pack | 1 | Second Wind: all allies, 50% power. *Your roar lifts the whole war band.* |

## Martialists

### Monk

**Tiger**: Power: the tiger's ferocity.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Tiger's Strength | 3 | +2 strength; +3% damage (physical attacks). *Muscle like coiled springs.* |
| 2 | Ox Kick | 1 | **Skill: Ox Kick** (Basic; debuff; enemy; power 25; 15 SP; cd 2; applies staggered; Blunt). A low, heavy kick that takes the legs out from under the foe. |
| 3 | Ferocity | 3 | +3% critical hit rate. *Strike where it hurts.* |
| 3 | Ox Stomp | 1 | Ox Kick: all enemies, 70% power, knock back -1. *Stamp the ground; every foe stumbles.* |
| 3 | Bone Breaker | 1 | Ox Kick: 150% power, adds bleed. *Kick through the bone.* |
| 4 | Rending Claws | 2 | Tiger Claw: +10 power; A second attack action each turn (80% damage). *Tiger Claw tears deeper, and the claws strike twice.* |
| 4 | Tiger Stance | 2 | +4% critical hit rate; Tiger stance +3% damage. *Low and coiled, ready to pounce.* |
| 5 | Five Animal Fury | 1 | **Skill: Five Animal Fury** (Ultimate; damage; enemy; power 120; 50 SP; cd 8; applies bleed; Blunt). Tiger, crane, mantis, ox and serpent in one devastating sequence that releases all your Chi. |
| 5 | Sixth Animal | 1 | +50% damage (vs staggered). *The dragon: the staggered do not get up.* |
| 5 | Stampede | 1 | Five Animal Fury: all enemies, 60% power. *Five animals, every foe.* |

**Crane**: Grace: balance, evasion and counters.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Crane's Grace | 3 | +2 agility, +2% dodge. *Light as a feather.* |
| 2 | Crane Wing Sweep | 1 | **Skill: Crane Wing Sweep** (Advanced; damage; all enemies; power 25; 20 SP; cd 3; applies confused; Wind; Blunt). Sweeping wing strikes that spin every foe around. |
| 3 | Flowing Water | 3 | +2% dodge, +2% accuracy. *Move like water around the blow.* |
| 3 | Riverbend | 1 | Crane Wing Sweep: after use: self status EVASIVE, after use: self turns 2. *After the sweep, you are already elsewhere.* |
| 3 | Crane Beak | 1 | Crane Wing Sweep: enemy, 160% power, knock back +1. *Fold the wings into a single striking beak.* |
| 4 | Counterflow | 2 | +10% damage (vs confused). *Punish the off-balance.* |
| 4 | Still Water | 2 | -5% damage taken; Crane stance counters +10%. *Blows slide off a calm surface.* |
| 5 | Heavenly Crane | 1 | **Skill: Heavenly Crane** (Ultimate; buff; self; power 60; 40 SP; cd 8; applies evasive, regeneration). Become untouchable: soaring agility and a body that mends itself. |
| 5 | Flock | 1 | Heavenly Crane: all allies, 60% power. *Lift your companions with you.* |
| 5 | Endless Sky | 1 | Heavenly Crane: -1 cooldown, +2 duration. *Stay aloft longer, return sooner.* |

**Verdant Heart**: Harmony with Elandria, Nimue and Fenrisulfr.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Inner Harmony | 3 | regen 1% HP, 2% SP per turn; Verdant stance mends +0.5% max HP a turn. *Breath and body in balance.* |
| 2 | Earth Mother's Palm | 1 | **Skill: Earth Mother's Palm** (Basic; damage; enemy; power 35; 20 SP; cd 2; applies poison; Earth; Blunt). A palm strike carrying Elandria's weight; it can shatter what is frozen. |
| 3 | Spirit Weave | 3 | +2 mind, +2 spell ward. *Nimue's flow guards the mind.* |
| 3 | Root and Branch | 1 | Earth Mother's Palm: after use: heal pct 0.1. *Draw strength from the earth as you strike.* |
| 3 | Rippling Palm | 1 | Earth Mother's Palm: adds soaked, Water. *Nimue's water runs through the strike.* |
| 4 | Balance | 2 | Mantis Strike: +10 power; At 2 ranks, hold one more Chi. *Mantis Strike lands truer.* |
| 4 | Fenrisulfr's Breath | 2 | regen 3% SP per turn. *The Wild Father's breath fills your lungs.* |
| 5 | Nimue's Tide | 1 | **Skill: Nimue's Tide** (Ultimate; heal; self; power 100; 30 MP; cd 8; applies regeneration; Water). Let the Spirit Weaver's tide wash through you, healing deep wounds. |
| 5 | Spring Tide | 1 | Nimue's Tide: all allies, 60% power. *The tide washes over every ally.* |
| 5 | Deep Current | 1 | Nimue's Tide: after use: mp pct 0.25, after use: sp pct 0.25. *The tide refills spirit and stamina too.* |

### Shinobi

**Kage**: Shadow arts and assassination.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Silent Steps | 3 | +2% dodge, +2% critical hit rate. *Unheard, unseen.* |
| 2 | Shadow Mark | 1 | **Skill: Shadow Mark** (Basic; debuff; enemy; power 20; 15 SP; cd 3; applies marked; Dark). Brand the target with Tsukuyomi's shadow; it cannot hide from you. |
| 3 | Lethality | 3 | +5% damage (Pierce hits). *Every thrust finds a vital point.* |
| 3 | Veil | 1 | Shadow Mark: after use: self status EVASIVE, after use: self turns 2. *Mark them and vanish.* |
| 3 | Death Mark | 1 | Shadow Mark: adds blind. *Tsukuyomi's shadow blinds the marked.* |
| 4 | Assassin | 2 | Assassinate +0.15x. *The marked die quickly.* |
| 4 | Ghost Step | 2 | +3% dodge. *Your feet make no sound and leave no trace.* |
| 5 | Moonless Night | 1 | **Skill: Moonless Night** (Ultimate; damage; enemy; power 130; 50 SP; cd 8; Dark; Pierce). Vanish into darkness and strike once, perfectly. |
| 5 | New Moon | 1 | +60% damage (vs marked). *The marked never see the blade.* |
| 5 | Night of Knives | 1 | Moonless Night: all enemies, 55% power. *In the dark, every throat is in reach.* |

**Ninjutsu**: Fire, water and lightning techniques.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Chakra Flow | 3 | +2 intelligence, +2 spell power; Released jutsu +4% power. *Energy guided through the seals.* |
| 2 | Phoenix Flower | 1 | **Skill: Phoenix Flower** (Advanced; damage; all enemies; power 30; 25 MP; cd 3; applies burn; Fire). Fire release: a spray of burning flowers. |
| 3 | Elemental Affinity | 3 | +5% damage (Fire/Water/Lightning). *Your elements answer faster.* |
| 3 | Phoenix Bloom | 1 | Phoenix Flower: enemy, 160% power. *One great flower instead of many.* |
| 3 | Water Release | 1 | Phoenix Flower: inflicts soaked, Water. *Change the seal: a drenching spray instead of fire.* |
| 4 | Conductor | 2 | Conduction +0.15x. *Water and lightning, perfected.* |
| 4 | Chakra Control | 2 | regen 3% MP per turn; One more seal a turn. *Not a drop wasted.* |
| 5 | Raijin's Descent | 1 | **Skill: Raijin's Descent** (Ultimate; damage; all enemies; power 85; 50 MP; cd 8; applies shock; Lightning). Lightning release: the storm god's strike falls on every foe. |
| 5 | Raijin's Spear | 1 | Raijin's Descent: enemy, 170% power. *The storm god's strike falls on one foe.* |
| 5 | Thunder Cloud | 1 | Raijin's Descent: knock back +1. *The thunder leaves them stunned and slow.* |

**Shinobi Tools**: Kunai, shuriken and smoke.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Quick Hands | 3 | Lightning Kunai: +5 power, -2 sp cost. *Throw faster, tire less.* |
| 2 | Shuriken Storm | 1 | **Skill: Shuriken Storm** (Basic; damage; all enemies; power 20; 15 SP; cd 2; applies bleed; Pierce). A fan of shuriken across every foe. |
| 3 | Vanishing | 3 | **Skill: Poison Blade** (Skill; debuff; enemy; power 25; 30 SP; cd 4; applies poison, bleed; Earth). Coat your weapon in venom, dealing damage over time. |
| 3 | Caltrops | 1 | Shuriken Storm: knock back +1. *Scatter spikes as you throw.* |
| 3 | Blinding Powder | 1 | Shuriken Storm: adds blind. *Each star carries a puff of powder.* |
| 4 | Poisoned Tools | 2 | +10% status chance; A second attack action each turn (80% damage). *Everything you throw carries something nasty, and there is always another blade.* |
| 4 | Smoke and Mirrors | 2 | -4% damage taken. *Always a little harder to hit than they think.* |
| 5 | Shadow Clone | 1 | **Skill: Shadow Clone** (Ultimate; buff; self; power 60; 40 SP; cd 8; applies evasive, reflect). Split into shadow clones; foes strike the wrong you. |
| 5 | Clone Assault | 1 | Shadow Clone: adds enraged. *The clones strike too.* |
| 5 | Body Replacement | 1 | Shadow Clone: +2 duration; Shadow Clone: after use: heal pct 0.15. *A log takes the blow; you were never there.* |

### Myrmidon

**Arms Master**: Every weapon, used well.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Weapon Training | 3 | +3% damage (physical attacks); carry a third weapon into battle. *Iron Gauntlet drills: a third weapon in the arsenal, and every blow lands harder.* |
| 2 | Disarming Strike | 1 | **Skill: Disarming Strike** (Basic; debuff; enemy; power 25; 15 SP; cd 2; applies staggered). Knock the foe's weapon aside and leave it reeling. |
| 3 | Exploit Weakness | 3 | +6% damage (on weak spots). *Switch to whatever hurts most.* |
| 3 | Disarm and Seize | 1 | Disarming Strike: after use: sp pct 0.15. *Take their weapon - and their momentum.* |
| 3 | Break Guard | 1 | Disarming Strike: adds marked. *Knock the guard aside and mark the gap; an axe or mace in hand sunders it too.* |
| 4 | Opportunist | 2 | Exploit Opening +0.15x. *Never waste an opening.* |
| 4 | Drillmaster | 2 | Swap Strike +5% per weapon family used this battle (per rank). *Ten thousand drills with every weapon: each different weapon used this battle makes the Swap Strike hit harder.* |
| 5 | Blade Storm | 1 | **Skill: Blade Storm** (Ultimate; damage; all enemies; power 80; 50 SP; cd 8; applies bleed). A whirlwind of steel that cuts through every foe. |
| 5 | Iron Tempest | 1 | Blade Storm: 125% power, adds staggered. *A heavier storm that knocks them off their feet.* |
| 5 | Duelist's Storm | 1 | Blade Storm: enemy, 170% power. *Every blade in the storm finds the same foe.* |

**Skirmisher**: Two blades and quick feet.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Light Feet | 3 | +1 agility, +2% dodge; the second attack deals full damage. *Never where they swing, and the second strike comes as hard as the first.* |
| 2 | Twin Fangs | 1 | **Skill: Twin Fangs** (Link; damage; enemy; power 30; 20 SP; cd 1; applies bleed; Pierce). Two quick thrusts that link into your next move. |
| 3 | Ambidextrous | 3 | +4% damage (with a one handed). *Light weapons, fast hands.* |
| 3 | Fang Volley | 1 | Twin Fangs: all enemies, 60% power. *Spread the thrusts across the line.* |
| 3 | Serrated Fangs | 1 | Twin Fangs: 115% power, adds bleed. *Notched blades that tear going in and coming out.* |
| 4 | Backstab Mastery | 2 | Backstab: +12 power. *From the shadows, deeper.* |
| 4 | Light Step | 2 | +8% dodge on a turn you swap weapons (per rank); one more free swap a turn (at 2 ranks). *A swap is a step: dodge more on any turn you change weapons, and swap twice.* |
| 5 | Hundred Blades | 1 | **Skill: Hundred Blades** (Ultimate; damage; enemy; power 120; 55 SP; cd 8; applies bleed; Pierce). An unbroken torrent of strikes on one foe. |
| 5 | Thousand Paths | 1 | Hundred Blades: all enemies, 60% power. *The torrent flows through every foe.* |
| 5 | Final Blade | 1 | +60% damage (vs targets below 40% HP). *The last of the hundred ends it.* |

**Mercenary**: Professional grit and dirty tricks.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Battle Hardened | 3 | +2 vitality, +2 endurance; +1.5% physical damage per turn without swapping, up to 5 turns (per rank). *Countless contracts survived: hold one weapon and every turn it settles deeper into your hand.* |
| 2 | Pinning Thrust | 1 | **Skill: Pinning Thrust** (Basic; debuff; enemy; power 20; 15 SP; cd 3; applies marked; Pierce). Pin the target in place and mark it for the kill. |
| 3 | Weapon Expertise | 3 | +5% damage (vs marked); +3% damage (physical attacks). *A professional knows exactly where their weapon bites.* |
| 3 | Nail Down | 1 | Pinning Thrust: knock back +1; Pinning Thrust: +1 duration. *Pin them deeper, for longer.* |
| 3 | Barbed Tip | 1 | Pinning Thrust: adds bleed. *A professional's little extra: the barb stays in the wound.* |
| 4 | Contract Killer | 2 | +10% damage (vs marked). *The mark never escapes.* |
| 4 | Blood Money | 2 | heal 3% of damage dealt. *Every wound you deal pays you back.* |
| 5 | Iron Gauntlet | 1 | **Skill: Iron Gauntlet** (Ultimate; buff; self; power 60; 40 SP; cd 8; applies enraged). The guild's creed made flesh: strength, precision and resolve. |
| 5 | Iron Company | 1 | Iron Gauntlet: all allies, 60% power. *The guild's creed carries the whole company.* |
| 5 | Veteran's Resolve | 1 | Iron Gauntlet: after use: heal pct 0.2. *Old wounds close when the creed is spoken.* |

## Menders

### Druid

**Grove**: Call the spirits of the grove to guard and mend.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Grove Kinship | 3 | summons stay 1 turn longer. *The grove lingers: your summons stay 1 turn longer per rank.* |
| 2 | Call the Grove | 1 | **Skill: Call the Grove** (Advanced; buff; self; 25 MP; cd 3; Earth). Wake a treant for 3 turns: it guards and draws the enemy's blows. |
| 3 | Deep Roots | 3 | summons +6% stronger. *Your summons draw strength from deep roots.* |
| 3 | Alraune Sprout | 1 | Call the Grove: renamed. *Call the Grove wakes an Alraune that heals instead of guarding.* |
| 3 | Thornbark | 1 | Call the Grove: renamed. *The treant hurts whoever strikes it.* |
| 4 | Verdant Bond | 2 | your heals also heal your summons (40%). *Your heals also heal your summons.* |
| 4 | Wild Pact | 1 | a summon that falls cleanses the party. *A summon of yours that falls cleanses the party.* |
| 5 | Heart of the Forest | 1 | **Skill: Heart of the Forest** (Ultimate; buff; self; 50 MP; cd 8; Earth). Call the Elder Treant for the rest of the battle: it guards the party and cleanses one ill each turn. |
| 5 | Wolves of Elandria | 1 | Heart of the Forest: renamed. *Two grove wolves answer instead, and hunt for the rest of the battle.* |
| 5 | Blooming Heart | 1 | Heart of the Forest: renamed. *The Elder Treant heals the whole party each turn instead of cleansing.* |

**Bloom**: Healing that grows: the flower spirit Alraune.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Verdant Bloom | 3 | +6% healing. *Growth answers your call.* |
| 2 | Alraune's Kiss | 1 | **Skill: Alraune's Kiss** (Basic; heal; ally; power 40; 25 MP; cd 3; applies regeneration). A blossom's kiss that heals and keeps healing. |
| 3 | Lifesap | 3 | Alraune's Kiss: +8 power. *Alraune's Kiss heals more.* |
| 3 | Pollen Cloud | 1 | Alraune's Kiss: all allies, 55% power. *A cloud of healing pollen.* |
| 3 | Thorned Kiss | 1 | Alraune's Kiss: adds reflect. *The blossom grows thorns around its friend.* |
| 4 | Perennial | 2 | Alraune's Kiss: +1 duration. *Alraune's Kiss keeps mending a turn longer per rank.* |
| 4 | Bloom | 2 | +7% healing. *Everything you tend grows stronger.* |
| 5 | Garden of Elandria | 1 | **Skill: Garden of Elandria** (Ultimate; heal; ally; power 110; 50 MP; cd 8; applies regeneration, reflect). Raise a living garden that heals and shields. |
| 5 | Eternal Garden | 1 | Garden of Elandria: all allies, 60% power. *The garden grows around everyone.* |
| 5 | Living Garden | 1 | Garden of Elandria: +1 duration; Garden of Elandria: after use: mp pct 0.2. *The garden lasts and feeds you in return.* |

**Purifier**: Cleanse allies, purge blight, slow foes with thorns.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Spring Water | 3 | +1 faith, +1 mind. *Clear springs in your veins.* |
| 2 | Bramble Lash | 1 | **Skill: Bramble Lash** (Basic; damage; enemy; power 35; 20 MP; cd 2; applies bleed; Earth). Whip the foe with thorned brambles that leave it bleeding. |
| 3 | Nature's Grasp | 3 | +5% status chance. *Your statuses take hold more often.* |
| 3 | Bramble Field | 1 | Bramble Lash: all enemies, 60% power. *Brambles across the whole field, weaker.* |
| 3 | Strangling Briar | 1 | Bramble Lash: adds poison, knock back +1. *The briar poisons and holds the foe back.* |
| 4 | Purity | 2 | Cleansing Rain: +10 power. *Cleansing Rain heals more.* |
| 4 | Wellspring | 1 | Cleansing Rain: -1 cooldown. *Cleansing Rain comes back a turn sooner.* |
| 5 | Elandria's Renewal | 1 | **Skill: Elandria's Renewal** (Ultimate; heal; all allies; power 60; 50 MP; cd 8; applies regeneration; Water). Elandria's spring runs through the party: a strong heal that also washes away every harmful status, and keeps mending. |
| 5 | Lasting Renewal | 1 | Elandria's Renewal: +1 duration; Elandria's Renewal: renamed. *The renewal keeps mending a turn longer.* |
| 5 | Flowing Renewal | 1 | Elandria's Renewal: after use: mp pct 0.2. *The renewal gives you back 20% of your MP.* |

### Cleric

**Battle Priest**: Mace, mail and divine wrath.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Holy Might | 3 | +2 strength; +3% damage (physical attacks). *Faith in your arm.* |
| 2 | Hammer of Dawn | 1 | **Skill: Hammer of Dawn** (Basic; damage; enemy; power 35; 20 SP; cd 2; applies staggered; Holy; Blunt; x1.2 with mace). A blessed blow that rocks the foe on its feet. |
| 3 | Crushing Faith | 3 | +5% damage (Blunt hits). *The mace is a prayer.* |
| 3 | Ringing Blow | 1 | Hammer of Dawn: knock back +1. *The hammer rings; the foe staggers back.* |
| 3 | Blessed Hammer | 1 | Hammer of Dawn: after use: heal pct 0.08; hammer skills store +1 Grace. *Each blessed blow mends the one who strikes it, and hammer skills store +1 Grace.* |
| 4 | Smite Mastery | 2 | Smite: +10 power. *Smite strikes harder.* |
| 4 | Mail of Faith | 2 | -2% damage taken per Grace pip (per rank). *Faith and chainmail, both well kept: each pip of Grace turns blows aside.* |
| 5 | Solara's Hammer | 1 | **Skill: Solara's Hammer** (Ultimate; damage; enemy; power 120; 40 SP; cd 8; applies staggered; Holy; Blunt). Bring down the Radiant Dawn's hammer on one foe. Spends all Grace: +15% damage per pip. |
| 5 | Hammerfall | 1 | Solara's Hammer: all enemies, 60% power. *The hammer comes down on every foe.* |
| 5 | Anvil of Dawn | 1 | +50% damage (vs staggered). *The staggered are struck as on an anvil.* |

**Restoration**: Healing that can mend the gravest wound.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Healing Hands | 3 | +6% healing. *Your prayers mend more.* |
| 2 | Divine Blessing | 1 | **Skill: Divine Blessing** (Skill; buff; ally; power 60; 45 MP; cd 6; applies regeneration; Holy). Grant divine protection, greatly boosting fortitude and endurance while regenerating health. |
| 3 | Devout | 3 | +2 faith, +2 mind. *Deep, constant prayer.* |
| 3 | Choir | 1 | Divine Blessing: all allies, 60% power. *The blessing is sung over everyone.* |
| 3 | Sanctified | 1 | Divine Blessing: adds reflect; Divine Blessing: +1 duration. *The blessed turn blows back.* |
| 4 | Blessed Light | 2 | Healing Light: +10 power. *Healing Light shines brighter.* |
| 4 | Abundant Grace | 2 | +1 max Grace (per rank); regen 2% MP per turn. *The Dawn's gift overflows: hold more Grace, and the prayers refill you.* |
| 5 | Miracle | 1 | **Skill: Miracle** (Ultimate; heal; ally; power 150; 50 MP; cd 8). A true miracle of the Dawn: an enormous heal. With 5+ Grace it reaches the whole party. |
| 5 | Mass Miracle | 1 | Miracle: all allies, 60% power. *A miracle for every soul in the party.* |
| 5 | Lasting Miracle | 1 | Miracle: adds regeneration; Miracle: +3 duration. *The miracle keeps working long after.* |

**Inquisitor**: Purging fire and judgement.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Zeal of the Dawn | 3 | +4% damage (Holy). *Holy wrath burns hotter.* |
| 2 | Purifying Flame | 1 | **Skill: Purifying Flame** (Advanced; damage; enemy; power 35; 25 MP; cd 3; applies burn; Holy/Fire). Holy fire that sears the unclean. |
| 3 | Judgement Mastery | 3 | Judgement +0.1x; Purge +0.1x. *The blinded and burning are judged harder.* |
| 3 | Pyre | 1 | Purifying Flame: all enemies, 60% power. *Purge them all.* |
| 3 | Branding | 1 | Purifying Flame: adds marked; hitting a Marked foe stores +1 Grace. *The flame brands the heretic: striking a Marked foe stores +1 Grace.* |
| 4 | Heretic Bane | 2 | +10% damage (vs burn). *The burning heretic falls.* |
| 4 | Zealotry | 2 | +6% damage (magical attacks); a heal spending 3+ Grace burns the weakest foe. *Your prayers burn: a heal that spends 3+ Grace sets the weakest foe alight.* |
| 5 | Dawnfire | 1 | **Skill: Dawnfire** (Ultimate; damage; all enemies; power 85; 50 MP; cd 8; applies blind; Holy/Fire). The sky ignites with the first light: holy fire on every foe. +8% damage per Grace held (not spent). |
| 5 | Burning Dawn | 1 | Dawnfire: adds burn. *The first light sets them alight.* |
| 5 | Sun's Eye | 1 | Dawnfire: enemy, 170% power. *The whole dawn focused on one heretic.* |

### Kannagi

**Barrier Arts**: Seals and wards of the Ancient Ones.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Warding | 3 | +3 spell ward, +2 toughness; Talismans +5% stronger. *Symbols of protection.* |
| 2 | Sacred Seal | 1 | **Skill: Sacred Seal** (Basic; debuff; enemy; power 20; 20 MP; cd 3; applies sealed). Press an ofuda seal onto the foe, binding its spirit. |
| 3 | Barrier Mastery | 3 | Spirit Barrier: +10 power. *Spirit Barrier grows stronger.* |
| 3 | Binding Circle | 1 | Sacred Seal: all enemies, 70% power. *Lay a circle of ofuda around every foe.* |
| 3 | Ward Exchange | 1 | Sacred Seal: after use: self status REFLECT, after use: self turns 2. *What the seal binds, it turns back on them.* |
| 4 | Inner Shrine | 2 | -5% damage taken; Faltering talismans fire 5% higher. *A shrine within you: calm ground beneath, and Faltering talismans fire sooner.* |
| 4 | Spirit Ward | 2 | regen 2% HP per turn; Spite talismans blunt 5% more. *The Ancient Ones mend you quietly.* |
| 5 | Torii of the Ancients | 1 | **Skill: Torii of the Ancients** (Ultimate; buff; ally; power 70; 45 MP; cd 8; applies reflect, regeneration). Raise a gate of the Ancient Ones over an ally: warded, healing, reflecting. |
| 5 | Thousand Torii | 1 | Torii of the Ancients: all allies, 60% power. *A gate over every ally.* |
| 5 | Eternal Gate | 1 | Torii of the Ancients: +2 duration. *The gate stands for a long time.* |

**Ancestral Spirits**: Healing, mana and stamina.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Spirit Well | 3 | regen 3% MP, 2% SP per turn. *The spirits refill you.* |
| 2 | Stamina Conversion | 1 | **Skill: Stamina Conversion** (Link; drain; enemy; power 35; 15 SP; cd 4). Draw stamina from your foe and convert it to magical energy. |
| 3 | Ancestral Blessing | 3 | +6% healing. *The ancestors mend through you.* |
| 3 | Spirit Siphon | 1 | Stamina Conversion: 140% power. *Draw deeper.* |
| 3 | Shared Breath | 1 | Stamina Conversion: after use: heal pct 0.1. *What you draw from them, the ancestors give to you.* |
| 4 | Mending Mastery | 2 | Ancestral Mending: +10 power. *Ancestral Mending heals more.* |
| 4 | Ancestors' Watch | 2 | +7% healing. *The ancestors guide your healing hands.* |
| 5 | Communion | 1 | **Skill: Communion** (Ultimate; heal; ally; power 120; 50 MP; cd 8; applies regeneration). Commune with the Ancient Ones; their power floods an ally with life. |
| 5 | Great Communion | 1 | Communion: all allies, 60% power. *The Ancient Ones flood everyone with life.* |
| 5 | Ancestral Shelter | 1 | Communion: adds reflect. *They also stand guard over the one you heal.* |

**Kotodama**: Words of power older than the gods.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Primal Voice | 3 | +2 arcane; +3% damage (magical attacks). *Your words carry weight.* |
| 2 | Spirit Lance | 1 | **Skill: Spirit Lance** (Basic; damage; enemy; power 40; 20 MP; cd 2). A spear of pure spirit, unbound by element. A word of power: it lands at the start of your next turn. |
| 3 | Exorcist | 3 | Exorcism +0.1x. *Sealed spirits break apart.* |
| 3 | Spirit Volley | 1 | Spirit Lance: all enemies, 60% power. *Speak the word many times.* |
| 3 | Binding Word | 1 | Spirit Lance: adds sealed; Spirit Lance: +3 duration. *The lance carries a word that binds.* |
| 4 | Wrath Mastery | 2 | Wrath of the Ancients: +10 power. *Wrath of the Ancients grows.* |
| 4 | Word of Power | 2 | +6% damage (magical attacks); Words of power land 10% harder. *Every word you speak carries weight.* |
| 5 | Voice of Nyxara | 1 | **Skill: Voice of Nyxara** (Ultimate; damage; all enemies; power 95; 50 MP; cd 8; applies confused). Speak a word from before creation; every foe reels. A word of power: it lands at the start of your next turn. |
| 5 | Unspoken Word | 1 | Voice of Nyxara: knock back +1. *The silence after the word pushes them back.* |
| 5 | Name of Nyxara | 1 | Voice of Nyxara: enemy, 170% power. *Speak her true name - to one foe.* |

## Sorcerers

### Elementalist

**Conflux**: Fire and ice, the classic contradiction.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Searing Mind | 3 | +4% damage (Fire/Ice). *Heat and cold both answer.* |
| 2 | Glacial Prison | 1 | **Skill: Glacial Prison** (Basic; debuff; enemy; power 20; 20 MP; cd 3; applies freeze; Ice). Encase the foe in ice. |
| 3 | Thermodynamics | 3 | Thermal Shock +0.1x; Steam Burst +0.1x; Fusion spells +5% power. *Exploit every temperature shock.* |
| 3 | Permafrost | 1 | Glacial Prison: knock back +1; Glacial Prison: +1 duration. *The ice does not melt.* |
| 3 | Frostburn | 1 | Glacial Prison: adds burn, Fire. *Fire under the ice: thermal shock.* |
| 4 | Spear Mastery | 2 | Blazing Ice Spear: +10 power. *Blazing Ice Spear grows.* |
| 4 | Searing Focus | 2 | +8% damage (Fire/Ice). *Fire and ice, studied to their roots.* |
| 5 | Meteor | 1 | **Skill: Meteor** (Ultimate; damage; all enemies; power 95; 55 MP; cd 8; applies burn; Fire/Earth). Pull a burning star down on every foe. |
| 5 | Comet | 1 | Meteor: enemy, 170% power. *Pull the star down on one foe.* |
| 5 | Ice Meteor | 1 | Meteor: adds freeze, Ice. *A frozen star: it burns and freezes.* |

**Stormcalling**: Water, wind and lightning.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Static Mind | 3 | +4% damage (Lightning/Water/Wind). *The storm hums in you.* |
| 2 | Tidal Wave | 1 | **Skill: Tidal Wave** (Advanced; debuff; all enemies; power 20; 25 MP; cd 4; applies soaked; Water). A wave crashes over every foe and leaves them drenched. |
| 3 | Conduction Mastery | 3 | Conduction +0.1x; Overload +0.1x. *Lightning through water.* |
| 3 | Riptide | 1 | Tidal Wave: knock back +1. *The wave drags them back.* |
| 3 | Charged Rain | 1 | Tidal Wave: adds shock, Lightning. *Lightning rides the water.* |
| 4 | Storm Mastery | 2 | Volcanic Thunder Storm: +10 power. *Volcanic Thunder Storm grows.* |
| 4 | Storm Caller | 2 | +8% damage (Water/Lightning/Wind). *Water and lightning heed you.* |
| 5 | Tempest | 1 | **Skill: Tempest** (Ultimate; damage; all enemies; power 95; 55 MP; cd 8; applies shock; Lightning/Wind). A living storm of wind and lightning. |
| 5 | Eye of the Tempest | 1 | Tempest: enemy, 170% power. *The storm narrows to one foe.* |
| 5 | Monsoon | 1 | Tempest: adds soaked; Tempest: +1 duration. *The tempest drenches as it strikes.* |

**The Fifth Element**: Conversion of the four, toward Aether.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Arcane Study | 3 | +2 intelligence, +2 arcane. *Endless study in the tower.* |
| 2 | Elemental Convergence | 1 | **Skill: Elemental Convergence** (Advanced; damage; enemy; power 35; 30 MP; cd 3; Fire/Ice/Lightning/Earth). Fire, ice, lightning and earth fused in one bolt; it answers any combo. Fusion: any two different elements attuned. |
| 3 | Overflowing Mana | 3 | regen 3% MP per turn; Overcharge +10%. *Mana wells up unbidden.* |
| 3 | Prismatic Split | 1 | Elemental Convergence: all enemies, 75% power. *Split the bolt into its colours.* |
| 3 | Unstable Core | 1 | Elemental Convergence: 135% power; Elemental Convergence: +10 mp cost. *Pack more in. Much more.* |
| 4 | Eccentric Genius | 2 | +5% critical hit rate. *Brilliant, chaotic, effective.* |
| 4 | Aether Tap | 2 | regen 3% MP per turn; Fusion spells refund 15% of their MP. *A thread to the fifth element.* |
| 5 | Aether Nova | 1 | **Skill: Aether Nova** (Ultimate; damage; all enemies; power 110; 60 MP; cd 8). A glimpse of the fifth element: pure Aether, beyond any resistance. |
| 5 | Singularity | 1 | Aether Nova: enemy, 170% power. *Collapse the nova onto one point.* |
| 5 | Afterglow | 1 | Aether Nova: after use: mp pct 0.25. *The Aether flows back into you.* |

### Beastmaster

**Predator**: Host the hunters: Fenrisulfr and the Manticore.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Feral Strength | 3 | +4% damage (physical attacks); +1 arcane. *Borrowed claws, borrowed fury.* |
| 2 | Host: Manticore | 1 | **Skill: Host: Manticore** (Basic; buff; self; 15 MP; cd 1). Let the Manticore in: venomous, armour-piercing strikes. While it stays magic hurts you more. Cast again to release it. |
| 3 | Old Bond | 1 | Host: Manticore: renamed. *The Manticore knows you: it starts at 2 Kinship.* |
| 3 | Barbed Spirit | 1 | Host: Manticore: renamed. *The Manticore's gifts are half again as strong.* |
| 3 | Venom Glands | 3 | +5% damage (vs poison). *Poisoned prey weakens fast.* |
| 4 | Manticore Fury | 2 | Manticore Sting: +10 power; Manticore's Venom +0.1x. *Manticore Sting, deeper.* |
| 4 | Alpha | 2 | +6% damage (physical attacks). *Lead the hunt from the front.* |
| 5 | Call of Fenrisulfr | 1 | **Skill: Call of Fenrisulfr** (Ultimate; damage; all enemies; power 90; 50 SP; cd 8; applies bleed; Slash). The Wild Father answers: spectral wolves tear through every foe. Stronger with Fenrisulfr's Kinship. |
| 5 | Fenrisulfr's Chosen | 1 | Call of Fenrisulfr: enemy, 170% power. *The whole pack on one prey.* |
| 5 | Endless Pack | 1 | Call of Fenrisulfr: adds staggered, knock back +1. *Wolves keep coming; foes keep falling back.* |

**Behemoth**: Host the great beasts: the Behemoth, the Roc and the old Bear.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Behemoth Blood | 3 | +2 vitality, +2 fortitude, +2% max HP. *Its blood in your veins.* |
| 2 | Host: Roc | 1 | **Skill: Host: Roc** (Basic; buff; self; 15 MP; cd 1). Let the Roc in: speed, dodge and marking strikes from above. While it stays blows hurt you more. Cast again to release it. |
| 3 | Great Bear | 1 | Host: Behemoth: renamed. *Host: Behemoth calls the Great Bear instead: a little weaker, but its wounds close by themselves.* |
| 3 | Stone Hide | 1 | Host: Behemoth: renamed. *The Behemoth's gifts are half again as strong.* |
| 3 | Stone Skin | 3 | -4% damage taken. *Hide like rock.* |
| 4 | Roc's Wings | 2 | +2 agility, +2% dodge. *Lighter on your feet.* |
| 4 | Behemoth's Patience | 2 | -5% damage taken. *Unmoved, unhurried, unhurt.* |
| 5 | Earthshaker | 1 | **Skill: Earthshaker** (Ultimate; damage; all enemies; power 85; 50 SP; cd 8; applies staggered; Earth; Blunt). The Behemoth stamps; the ground breaks under every foe. |
| 5 | Fault Line | 1 | Earthshaker: knock back +1. *The ground splits beneath them.* |
| 5 | Elder Bear | 1 | Earthshaker: 120% power, adds bleed. *Earthshaker becomes the Elder Bear's charge: harder, and it leaves foes bleeding.* |

**Spirit Rites**: Shaman rites: war paint, the spirit drum, offerings.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | War Paint | 3 | a hosted spirit starts with 1 Kinship. *Kinship builds a turn sooner per rank: a new spirit starts with 1 Kinship per rank.* |
| 2 | Spirit Drum | 1 | **Skill: Spirit Drum** (Advanced; buff; self; 15 MP; cd 4). Beat the spirit drum: +2 Kinship now, and your allies share a little of your spirit's power for 2 turns. |
| 3 | Offering | 3 | hosting costs 1 MP less per turn. *Hosting costs 1 MP less per turn per rank.* |
| 3 | Thunder Drum | 1 | Spirit Drum: attackers are staggered. *The drum also staggers every foe.* |
| 3 | Calming Drum | 1 | Spirit Drum: renamed. *The drum eases the spirit's drawback for 3 turns.* |
| 4 | Two Hearts | 2 | hosting costs 1 MP less per turn, switching spirits keeps 50% of your Kinship. *Switching spirits keeps half your Kinship; each rank also eases hosting by 1 MP.* |
| 4 | Spirit's Due | 1 | no drawback at 5 Kinship. *At 5 Kinship, the spirit's drawback is gone.* |
| 5 | Great Hunt | 1 | **Skill: Great Hunt** (Ultimate; buff; self; 40 MP; cd 8). Host a second spirit beside the first for 3 turns. |
| 5 | Avatar | 1 | Great Hunt: renamed. *One spirit only, but at full Kinship and twice as strong.* |
| 5 | Pack Spirit | 1 | Great Hunt: renamed. *The party shares your spirit's power for the hunt.* |

### Necromancer

**Curses**: Hel's maledictions. A cursed foe that dies may rise for you.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Malediction | 3 | +4% damage (Dark). *Darkness answers you.* |
| 2 | Crippling Hex | 1 | **Skill: Crippling Hex** (Advanced; debuff; enemy; power 40; 50 MP; cd 6; applies blind; Dark). A devastating curse that weakens strength, agility, and fortitude while blinding the target. |
| 3 | Lingering Curse | 3 | Curse of Weakness: +8 power. *Curse of Weakness bites deeper.* |
| 3 | Plague Hex | 1 | Crippling Hex: all enemies, 60% power. *The curse spreads. A foe that dies under it rises for you for 2 turns.* |
| 3 | Rotting Hex | 1 | Crippling Hex: adds poison; Crippling Hex: +1 duration. *The curse rots as it weakens.* |
| 4 | Blight Mastery | 2 | Blight +0.15x; Dread +0.1x. *Poison and shadow, perfected.* |
| 4 | Hexweaver | 2 | +12% status chance. *Your curses find a way in.* |
| 5 | Hel's Decree | 1 | **Skill: Hel's Decree** (Ultimate; debuff; all enemies; power 60; 50 MP; cd 8; applies poison; Dark). The Shadow Keeper's decree: every foe weakens and rots, and a foe that dies under it rises to fight for you for 2 turns. |
| 5 | Hel's Shroud | 1 | Hel's Decree: adds blind. *The decree also takes their sight.* |
| 5 | Final Decree | 1 | Hel's Decree: enemy, 160% power. *The whole of Hel's will on one soul.* |

**Binder**: Bind creatures as partners; your drain feeds the bond.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Dark Pact | 3 | heal 3% of damage dealt. *Your blows drink a little life.* |
| 2 | Bind Soul | 1 | **Skill: Bind Soul** (Advanced; buff; enemy; 30 MP; cd 4; Dark). Bind a foe at or below 30% HP: it leaves the enemy side and fights for you until the battle ends. |
| 3 | Sanguine Bond | 2 | your lifesteal heals your summons (50%). *What you drain also heals your summons.* |
| 3 | Shackle | 1 | Bind Soul: renamed. *Bind Soul works below 50% HP, but the bound foe is weaker.* |
| 3 | Soul Harvest | 1 | Bind Soul: renamed. *A bound foe that falls gives you back 25% of your MP.* |
| 4 | Undying | 2 | -14% damage taken (below 30% HP). *Death keeps letting you go.* |
| 4 | Master's Due | 1 | summons take 20% of the damage you take. *Your summons take 20% of the damage meant for you.* |
| 5 | Call of Hel | 1 | **Skill: Call of Hel** (Ultimate; buff; self; 50 MP; cd 8; Dark). Hel lends you one of her hounds: a Hel-hound fights beside you for the rest of the battle. |
| 5 | Hounds of Hel | 1 | Call of Hel: renamed. *Two smaller hounds answer instead.* |
| 5 | Hel's Chosen | 1 | Call of Hel: renamed. *The hound drinks for you: part of the damage it deals heals you.* |

**Gravecaller**: Raise and command the dead.

| Tier | Node | Ranks | Effect |
|---|---|---|---|
| 1 | Death's Embrace | 3 | summons +8% stronger. *Your dead come back stronger.* |
| 2 | Bone Spear | 1 | **Skill: Bone Spear** (Basic; damage; enemy; power 40; 20 MP; cd 2; applies bleed; Dark). A lance of bone that tears and bleeds. Your summons strike the same foe next. |
| 3 | Grave Chill | 2 | summons +4% stronger, summons learn Chilling Claw. *Your summons strike with the cold of the grave (they learn Chilling Claw) and grow a little stronger.* |
| 3 | Bone Volley | 1 | Bone Spear: all enemies, 60% power. *A hail of bone.* |
| 3 | Marrow Lance | 1 | Bone Spear: renamed. *Bone Spear gives up one of your summons for triple power.* |
| 4 | Legion | 1 | +1 summon at once. *One more of the dead answers you.* |
| 4 | Bone Armor | 2 | -4% damage taken per summon. *Each summon you keep wraps you in bone: less damage taken per summon.* |
| 5 | Danse Macabre | 1 | **Skill: Danse Macabre** (Ultimate; buff; self; 55 MP; cd 8; Dark). Every corpse on the field rises and dances for 3 turns (at least two rise from the ground, at most four). |
| 5 | Grand Danse | 1 | Danse Macabre: renamed. *The dancers burst when they fall, hurting every foe.* |
| 5 | Death's Partner | 1 | Danse Macabre: renamed. *Only one rises: a Death Knight that guards you for the whole battle.* |
