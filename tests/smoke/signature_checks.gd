# res://tests/smoke/signature_checks.gd
# Class signature mechanics (ClassMechanic.gd, data/class_mechanics.json):
# Grace, Arsenal, Draw and Parry, Bloodlust, Stances and Chi, Hand Seals,
# Talismans and Kotodama, Attunement.
# Part of the smoke test (tests/battle_smoke_test.gd): each part extends the one
# before it, so every check can call the shared helpers directly.
extends "res://tests/smoke/combat_checks.gd"

func _signature_checks() -> void:
	_grace_checks()
	_arsenal_checks()
	_draw_checks()
	_bloodlust_checks()
	_stance_checks()

## A level-30 hero of `cls` with class skills, tough and deep-pocketed enough
## (MP, SP) for tests.
func _sig_hero(cls: String, label := "H") -> CharacterData:
	var h = CharacterFactory.create_character(label, "Hume", cls, true)
	h.level = 30
	h.learn_class_skills()
	h.vitality += 100
	h.mind += 150
	h.endurance += 150
	h.calculate_secondary_attributes()
	h.current_hp = h.max_hp
	h.current_mp = h.max_mp
	h.current_sp = h.max_sp
	return h

func _sig_foes(n := 2) -> Array[CharacterData]:
	var foes: Array[CharacterData] = []
	for i in n:
		var g = CharacterFactory.create_character("G%d" % i, "Goblin", "Minion", false)
		g.vitality += 80
		g.calculate_secondary_attributes()
		g.current_hp = g.max_hp
		foes.append(g)
	return foes

## A bound battle for `hero` (+allies) against `foes`. Returns [ctx, rules]:
## keep `rules` in a variable (the context only holds it weakly).
func _sig_battle(hero: CharacterData, foes: Array[CharacterData], allies: Array[CharacterData] = []) -> Array:
	var ctx = BattleContext.new()
	ctx.player = hero
	ctx.allies = allies
	ctx.enemies = foes
	var q = TurnQueue.new()
	q.initialize(hero, foes, allies)
	var rules = BattleRules.new(ctx, q)
	return [ctx, rules]

## Learn talent `node` in `branch` of the hero's class (points permitting).
func _sig_learn(h: CharacterData, branch: String, node: String, ranks := 1) -> void:
	for i in ranks:
		h.talents.ranks["%s/%s" % [branch, node]] = int(h.talents.ranks.get("%s/%s" % [branch, node], 0)) + 1
	h.talents._rebuild()
	h.talents._apply()

# ------------------------------------------------------------------ Cleric

func _grace_checks() -> void:
	var cl = _sig_hero("Cleric", "Cl")
	var ally = make_player()
	ally.vitality += 300
	ally.calculate_secondary_attributes()
	var allies: Array[CharacterData] = [ally]
	var foes = _sig_foes()
	var b = _sig_battle(cl, foes, allies)
	var ctx: BattleContext = b[0]
	var gm = ClassMechanic.of(cl)
	check(gm != null and gm.kind == "grace" and gm.grace(cl) == 1, "Cleric: Grace starts at 1 (%s)" % ClassMechanic.describe(cl))
	# Smite stores Grace; basic attacks store Grace
	var smite = cl.get_skill_instance("Smite")
	cl.accuracy = 1.0
	foes[0].dodge = 0.0
	smite.use(cl, [foes[0]])
	var after_smite: int = gm.grace(cl)
	check(after_smite == 2, "Smite hits and stores a pip of Grace (%d)" % after_smite)
	ClassMechanic.on_attack_hit(cl, foes[0], 10)
	check(gm.grace(cl) == 3, "a basic attack stores a pip too (%d)" % gm.grace(cl))
	# a heal spends it all: bigger, and at 3+ it cleanses
	var light = cl.get_skill_instance("Healing Light")
	ally.current_hp = 10
	ally.apply_status_effect(Skill.StatusEffect.POISON, 3)
	var plain = BattleFormulas.heal_amount(cl, light.power)
	var hp0 = ally.current_hp
	var m = light.use(cl, [ally]).message
	check(ally.current_hp - hp0 > plain, "Healing Light spending 3 Grace heals more than a plain heal (%d > %d)" % [ally.current_hp - hp0, plain])
	check(not ally.has_status_effect(Skill.StatusEffect.POISON) and gm.grace(cl) == 0, "and at 3+ Grace it cleanses the poison; Grace is spent (%s)" % m)
	# at 5 the heal leaves a shield; topping someone up gives one back
	cl.set_meta("cm_grace", 5)
	ally.current_hp = ally.max_hp - 5
	ally.set_meta("barrier", 0)
	light.use(cl, [ally])
	check(int(ally.get_meta("barrier", 0)) > 0 and gm.grace(cl) == 1, "at 5 Grace the heal shields the target, and topping it to full gives 1 Grace back")
	# talents: Abundant Grace raises the cap; Mail of Faith turns blows aside
	_sig_learn(cl, "restoration", "grace", 2)
	check(gm.top(cl) == 7, "Abundant Grace: hold up to 7 Grace")
	_sig_learn(cl, "battle_priest", "mail_of_faith", 2)
	cl.set_meta("cm_grace", 5)
	check(ClassMechanic.damage_mult(foes[0], cl, true) < 0.85, "Mail of Faith: each pip of Grace cuts the damage the Cleric takes")
	# Solara's Hammer spends Grace as damage
	var sol = Skill.create_from_dict(DataRegistry.get_data("skills").skills["Solara's Hammer"])
	var st := {}
	var mult := ClassMechanic.before_skill(sol, cl, [foes[0]], st)
	check(mult > 1.5 and int(st.get("spent", 0)) == 5, "Solara's Hammer spends Grace for +15%% damage per pip (x%.2f)" % mult)
	# the auto-battler heals when someone is low, otherwise strikes
	cl.set_meta("cm_grace", 2)
	ally.current_hp = int(ally.max_hp * 0.3)
	var act = AutoBattler.hero_policy(cl, ctx)
	check(act != null and act.skill_data != null and act.skill_data.type == Skill.SkillType.HEAL, "the auto-battler heals an ally under 50%% HP (%s)" % ("none" if act == null else (act.skill_data.name if act.skill_data else "attack")))
	ally.current_hp = ally.max_hp
	check(ClassMechanic.describe(cl).begins_with("Grace"), "the HUD shows Grace pips (%s)" % ClassMechanic.describe(cl))
	ClassMechanic.clear(cl)
	check(not cl.has_meta("cm_grace"), "Grace is cleared between battles")

# ------------------------------------------------------------------ Myrmidon

func _arsenal_checks() -> void:
	var my = _sig_hero("Myrmidon", "My")
	check("Gauntlet Strike" in my.skills and "Backstab" in my.skills and not "Poison Blade" in my.skills, "Myrmidon starts with Gauntlet Strike, Backstab and Evasion (Poison Blade is gone)")
	var sword = ItemManager.create_equipment_for_floor("short_sword", 3)
	my.inventory.add_item(sword, 1)
	my.equip_item(sword)
	var axe = ItemManager.create_equipment_for_floor("axe", 3)
	var mace = ItemManager.create_equipment_for_floor("mace", 3)
	my.inventory.add_item(axe, 1)
	my.inventory.add_item(mace, 1)
	var foes = _sig_foes()
	var b = _sig_battle(my, foes)
	var ctx: BattleContext = b[0]
	var am = ClassMechanic.of(my)
	check(am != null and am.arsenal(my).size() == 2 and am.stowed(my).size() == 1, "the arsenal is the sword in hand plus the best carried weapon of another family (%s)" % ClassMechanic.describe(my))
	# two attacks a turn; the second at 80%
	ClassMechanic.on_turn_start(my)
	check(ClassMechanic.attacks_left(my) == 2, "the Myrmidon has two attack actions a turn")
	var first = ClassMechanic.damage_mult(my, foes[0], true)
	check(ClassMechanic.note_attack(my), "after the first attack the turn goes on")
	var second = ClassMechanic.damage_mult(my, foes[0], true)
	check(is_equal_approx(second / first, 0.8), "the second attack deals 80%% (x%.2f)" % (second / first))
	check(not ClassMechanic.note_attack(my), "and after the second the turn ends")
	# the swap: free, once a turn, Swap Strike
	ClassMechanic.on_turn_start(my)
	var acts = ClassMechanic.free_actions(my)
	check(acts.size() == 1 and String(acts[0].id) == "swap_0", "one free swap is offered (%s)" % (acts[0].label if not acts.is_empty() else "none"))
	var m = ClassMechanic.do_free_action(my, "swap_0")
	var held = my.equipment.get("main_hand")
	check(held != sword and held is Equipment and my.inventory.items.has(String(sword.inventory_key)), "swapping puts the other weapon in hand and the sword in the bag (%s)" % m)
	check(ClassMechanic.free_actions(my).is_empty(), "only one swap a turn")
	var strike = ClassMechanic.damage_mult(my, foes[0], true)
	check(strike > first * 1.15, "the next attack is a Swap Strike (+20%%: x%.2f)" % (strike / first))
	foes[0].dodge = 0.0
	var line = ClassMechanic.on_attack_hit(my, foes[0], 10)
	check("Swap Strike" in line, "the Swap Strike's edge fires (%s)" % line)
	check(ClassMechanic.damage_mult(my, foes[0], true) < strike, "only the first attack after a swap is a Swap Strike")
	# Light Feet: the second attack at full damage
	_sig_learn(my, "skirmisher", "light_feet")
	ClassMechanic.on_turn_start(my)
	var f1 = ClassMechanic.damage_mult(my, foes[1], true)
	ClassMechanic.note_attack(my)
	check(is_equal_approx(ClassMechanic.damage_mult(my, foes[1], true), f1), "Light Feet: the second attack deals full damage")
	# the auto-battler attacks twice and swaps between
	ClassMechanic.start(my)
	ClassMechanic.on_turn_start(my)
	var act = AutoBattler.hero_policy(my, ctx)
	check(act != null and act.type == BattleAction.ActionType.ATTACK, "the auto-battler attacks")
	var follow = AutoBattler.follow_up_attack(my, ctx)
	check(follow != null and follow.type == BattleAction.ActionType.ATTACK and int(my.get_meta("cm_swaps", 0)) == 1, "then swaps weapons and attacks again")
	ClassMechanic.clear(my)

# ------------------------------------------------------------------ Samurai

func _draw_checks() -> void:
	var sam = _sig_hero("Samurai", "Sa")
	var ally = make_player()
	ally.vitality += 300
	ally.calculate_secondary_attributes()
	ally.current_hp = ally.max_hp
	var allies: Array[CharacterData] = [ally]
	var foes = _sig_foes()
	var b = _sig_battle(sam, foes, allies)
	var ctx: BattleContext = b[0]
	var m = ClassMechanic.of(sam)
	check(m != null and m.kind == "draw" and not m.drawn(sam), "Samurai: starts Sheathed (%s)" % ClassMechanic.describe(sam))
	check(is_equal_approx(float(m.flat(sam).get("dodge", 0.0)), 0.15) and ClassMechanic.free_actions(sam).is_empty(),
		"Sheathed: +15% dodge, nothing to sheathe")
	# an Iai strike: the first damage skill from Sheathed
	var iaido = sam.get_skill_instance("Iaido")
	var st := {}
	var mult := ClassMechanic.before_skill(iaido, sam, [foes[0]], st)
	check(is_equal_approx(mult, 1.35) and float(m.flat(sam).get("critical_hit_rate", 0.0)) > 0.0,
		"Iai strike: +35%% damage and crit (x%.2f)" % mult)
	ClassMechanic.after_skill(iaido, sam, [foes[0]], {}, st)
	check(m.drawn(sam) and not m.flat(sam).has("critical_hit_rate") and float(m.flat(sam).get("agility", 0)) == 10.0,
		"after the Iai strike: Drawn, +10 speed, crit back to normal")
	check(is_equal_approx(ClassMechanic.before_skill(iaido, sam, [foes[0]], {}), 1.0), "no Iai from Drawn")
	# no parry while Drawn
	var hit := ClassMechanic.resolve_hit(foes[0], ally, 100)
	check(int(hit.damage) == 100, "Drawn: no parry (%d)" % int(hit.damage))
	# Sheathe is a free action, once a turn
	ClassMechanic.on_turn_start(sam)
	var acts = ClassMechanic.free_actions(sam)
	check(acts.size() == 1 and acts[0].id == "sheathe", "Drawn: Sheathe offered as a free action")
	ClassMechanic.do_free_action(sam, "sheathe")
	check(not m.drawn(sam) and ClassMechanic.free_actions(sam).is_empty(), "Sheathe: Sheathed again")
	# a parry: a blow aimed at an ally is cut and countered, once a round
	var foe_hp: int = foes[0].current_hp
	hit = ClassMechanic.resolve_hit(foes[0], ally, 100)
	check(int(hit.damage) == 40 and foes[0].current_hp < foe_hp and String(hit.message).contains("parries"),
		"parry: the blow at an ally is cut to 40 and countered (%s)" % hit.message)
	hit = ClassMechanic.resolve_hit(foes[0], sam, 100)
	check(int(hit.damage) == 100, "one parry a round (%d)" % int(hit.damage))
	ClassMechanic.on_turn_start(sam)
	hit = ClassMechanic.resolve_hit(foes[0], sam, 100)
	check(int(hit.damage) == 40, "the parry comes back next round (%d)" % int(hit.damage))
	# a dodge answers with a counter (Sheathed only)
	foe_hp = foes[1].current_hp
	var answer := ClassMechanic.on_dodged(sam, foes[1])
	check(answer != "" and foes[1].current_hp < foe_hp, "Sheathed dodge counters (%s)" % answer)
	# Bushido auras
	_sig_learn(sam, "bushido", "code_of_honor", 2)
	var taken := ClassMechanic.damage_mult(foes[0], ally, true)
	check(is_equal_approx(taken, 0.92), "Code of Honor: the party takes 8%% less while Sheathed (x%.2f)" % taken)
	_sig_learn(sam, "bushido", "way_of_the_blade", 2)
	ClassMechanic.before_skill(iaido, sam, [foes[0]], st)
	ClassMechanic.after_skill(iaido, sam, [foes[0]], {}, st)
	var dealt := ClassMechanic.damage_mult(ally, foes[0], true)
	check(is_equal_approx(dealt, 1.1), "Way of the Blade: the party deals +10%% while Drawn (x%.2f)" % dealt)
	# Zanshin: an Iai kill sheathes again
	_sig_learn(sam, "iai", "zanshin", 1)
	ClassMechanic.do_free_action(sam, "sheathe")
	st = {}
	ClassMechanic.before_skill(iaido, sam, [foes[1]], st)
	foes[1].current_hp = 0
	var z := ClassMechanic.after_skill(iaido, sam, [foes[1]], {}, st)
	check(not m.drawn(sam) and z.contains("Zanshin"), "Zanshin: an Iai kill leaves the Samurai Sheathed (%s)" % z)
	# AI: sheathe when Drawn, open with an Iai strike when Sheathed
	sam.current_sp = sam.max_sp
	sam.current_mp = sam.max_mp
	var pick := ClassMechanic.ai_pick(sam, ctx)
	check(pick != "" and pick != "@attack", "AI: opens with an Iai strike (%s)" % pick)
	ally.current_hp = int(ally.max_hp * 0.2)
	check(ClassMechanic.ai_pick(sam, ctx) == "@attack", "AI: holds the guard while an ally is in danger")
	ally.current_hp = ally.max_hp
	ClassMechanic.clear(sam)
	sam.calculate_secondary_attributes()

# ------------------------------------------------------------------ Berserker

func _bloodlust_checks() -> void:
	var bz = _sig_hero("Berserker", "Bz")
	var ally = make_player()
	ally.vitality += 300
	ally.calculate_secondary_attributes()
	ally.current_hp = ally.max_hp
	var allies: Array[CharacterData] = [ally]
	var foes = _sig_foes()
	var b = _sig_battle(bz, foes, allies)
	var ctx: BattleContext = b[0]
	var m = ClassMechanic.of(bz)
	check(m != null and m.kind == "bloodlust" and m.lust(bz) == 0, "Berserker: Bloodlust starts at 0 (%s)" % ClassMechanic.describe(bz))
	# HP lost builds it: 10% of max HP -> +10
	bz.take_damage(int(bz.max_hp * 0.1), foes[0])
	var after_hit: int = m.lust(bz)
	check(after_hit >= 8 and after_hit <= 12, "losing 10%% HP builds ~10 Bloodlust (%d)" % after_hit)
	# an ally being hit builds it too
	ally.take_damage(10, foes[0])
	check(m.lust(bz) == after_hit + 3, "an ally hit builds 3 (%d)" % m.lust(bz))
	# untouched for a round: it drains
	ClassMechanic.on_turn_start(bz)   # touched this round: kept
	var kept: int = m.lust(bz)
	ClassMechanic.on_turn_start(bz)   # nobody touched it since: drains
	check(kept == after_hit + 3 and m.lust(bz) == kept - 10, "untouched for a round drains 10 (%d -> %d)" % [kept, m.lust(bz)])
	# damage and attack heals scale with it
	m.set_res(bz, "lust", 100)
	var dm := ClassMechanic.damage_mult(bz, foes[0], true)
	check(is_equal_approx(dm, 1.2), "full Bloodlust: +20%% physical damage (x%.2f)" % dm)
	bz.current_hp = int(bz.max_hp * 0.5)
	var hp_before: int = bz.current_hp
	var note := ClassMechanic.on_attack_hit(bz, foes[0], 10)
	check(bz.current_hp > hp_before and note.contains("heals"), "a basic attack heals with Bloodlust (%s)" % note)
	# dominance draws fire
	var pull := ClassMechanic.draw_fire(ctx.get_living_heroes())
	check(pull.who == bz and float(pull.pull) > 0.5, "Dominant: draws foes' attacks (%.2f)" % float(pull.pull))
	m.set_res(bz, "lust", 20)
	pull = ClassMechanic.draw_fire(ctx.get_living_heroes())
	check(pull.who == null, "below 50: no pull")
	# War Howl-style provoke, Wolf's Frenzy builds
	var frenzy = bz.get_skill_instance("Wolf's Frenzy")
	var fmsg := ClassMechanic.after_skill(frenzy, bz, [bz], {}, {})
	check(m.lust(bz) == 50, "Wolf's Frenzy builds 30 Bloodlust (%d)" % m.lust(bz))
	# a spender takes it all for power
	m.set_res(bz, "lust", 100)
	var feast = bz.get_skill_instance("Blood Feast")
	var st := {}
	var mult := ClassMechanic.before_skill(feast, bz, [foes[0]], st)
	check(is_equal_approx(mult, 1.4) and m.lust(bz) == 0, "Blood Feast spends 100 Bloodlust for +40%% (x%.2f)" % mult)
	# Frenzy at 100
	m.set_res(bz, "lust", 95)
	var fz: String = m.gain(bz, 10)
	check(fz.contains("Frenzy") and bz.status_manager.has_effect(Skill.StatusEffect.ENRAGED), "Frenzy at 100 (%s)" % fz)
	# the enemy AI is drawn to a Dominant Berserker
	var drawn := 0
	for i in 40:
		var ai = EnemyAI.new()
		ai.enemy = foes[0]
		ai._heroes_source = [bz, ally]
		ai.intelligence = 0.0
		if ai.choose_target() == bz:
			drawn += 1
	check(drawn >= 28, "foes go for the Dominant Berserker (%d/40)" % drawn)
	# AI: spends a full Bloodlust
	bz.current_hp = bz.max_hp
	bz.current_sp = bz.max_sp
	bz.current_mp = bz.max_mp
	m.set_res(bz, "lust", 90)
	var pick := ClassMechanic.ai_pick(bz, ctx)
	check(pick == "Blood Feast", "AI: spends full Bloodlust (%s)" % pick)
	ClassMechanic.clear(bz)

# ------------------------------------------------------------------ Monk

func _stance_checks() -> void:
	var mk = _sig_hero("Monk", "Mk")
	var foes = _sig_foes()
	var b = _sig_battle(mk, foes)
	var ctx: BattleContext = b[0]
	var m = ClassMechanic.of(mk)
	check(m != null and m.kind == "stances" and m.stance(mk) == "tiger" and m.chi(mk) == 0,
		"Monk: starts in Tiger with no Chi (%s)" % ClassMechanic.describe(mk))
	check(is_equal_approx(ClassMechanic.damage_mult(mk, foes[0], true, null), 1.1), "Tiger: +10% physical damage")
	# Chi: only strikes that differ from the last build it
	ClassMechanic.on_attack_hit(mk, foes[0], 10)
	ClassMechanic.on_attack_hit(mk, foes[0], 10)
	check(m.chi(mk) == 1, "the same strike twice builds Chi once (%d)" % m.chi(mk))
	var mantis = mk.get_skill_instance("Mantis Strike")
	ClassMechanic.after_skill(mantis, mk, [foes[0]], {}, {})
	ClassMechanic.on_attack_hit(mk, foes[0], 10)
	check(m.chi(mk) == 3, "attack, Mantis, attack: 3 Chi (%d)" % m.chi(mk))
	# a finisher releases it
	var claw = mk.get_skill_instance("Tiger Claw")
	var st := {}
	var mult := ClassMechanic.before_skill(claw, mk, [foes[0]], st)
	check(is_equal_approx(mult, 1.36) and m.chi(mk) == 0, "Tiger Claw releases 3 Chi for +36%% (x%.2f)" % mult)
	# stances are a free action, one change a turn
	ClassMechanic.on_turn_start(mk)
	var acts = ClassMechanic.free_actions(mk)
	check(acts.size() == 2, "two other stances offered (%d)" % acts.size())
	ClassMechanic.do_free_action(mk, "stance_crane")
	check(m.stance(mk) == "crane" and ClassMechanic.free_actions(mk).is_empty(), "Crane taken; no second change this turn")
	check(is_equal_approx(float(m.flat(mk).get("dodge", 0.0)), 0.1), "Crane: +10% dodge")
	var hp: int = foes[0].current_hp
	var ans := ClassMechanic.on_dodged(mk, foes[0])
	check(ans != "" and foes[0].current_hp < hp, "Crane: a dodge counters (%s)" % ans)
	# Crane finisher at 3+ Chi: Evasive
	m.set_res(mk, "chi", 3)
	st = {}
	ClassMechanic.before_skill(claw, mk, [foes[0]], st)
	var note := ClassMechanic.after_skill(claw, mk, [foes[0]], {}, st)
	check(mk.status_manager.has_effect(Skill.StatusEffect.EVASIVE), "Crane finisher at 3 Chi: Evasive (%s)" % note)
	# Verdant mends each turn and takes less
	ClassMechanic.on_turn_start(mk)
	ClassMechanic.do_free_action(mk, "stance_verdant")
	mk.current_hp = int(mk.max_hp * 0.5)
	var before: int = mk.current_hp
	ClassMechanic.on_turn_start(mk)
	check(mk.current_hp > before and ClassMechanic.damage_mult(foes[0], mk, true) < 1.0, "Verdant: mends each turn, takes less")
	# Rending Claws: a second attack action at 80%
	check(ClassMechanic.attacks_left(mk) == 1, "no second attack untrained")
	_sig_learn(mk, "tiger", "rending_claws", 1)
	ClassMechanic.on_turn_start(mk)
	check(ClassMechanic.note_attack(mk), "Rending Claws: a second attack follows")
	var second := ClassMechanic.damage_mult(mk, foes[0], false, null)
	check(is_equal_approx(second, 0.8), "the second attack deals 80%% (x%.2f)" % second)
	# AI: Verdant when hurt; a finisher at 4+ Chi
	mk.current_hp = int(mk.max_hp * 0.3)
	check(ClassMechanic.ai_free(mk, ctx).is_empty(), "AI: hurt Monk stays Verdant")
	mk.current_hp = mk.max_hp
	check(ClassMechanic.ai_free(mk, ctx) == ["stance_tiger"], "AI: healthy Monk goes Tiger")
	m.set_res(mk, "chi", 4)
	mk.current_sp = mk.max_sp
	mk.current_mp = mk.max_mp
	var pick := ClassMechanic.ai_pick(mk, ctx)
	check(pick == "Tiger Claw", "AI: releases 4 Chi with Tiger Claw (%s)" % pick)
	ClassMechanic.clear(mk)
	mk.calculate_secondary_attributes()
