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
	_seal_checks()
	_talisman_checks()
	_attunement_checks()
	_tie_checks()
	_story_checks()
	_starter_kit_checks()
	_npc_build_checks()
	_class_skill_load_checks()
	_armor_art_checks()
	_endgame_checks()
	_talent_fx_checks()
	_core_fx_checks()
	_longtail_fx_checks()
	_talents_v2_checks()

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
	check(is_equal_approx(float(m.flat(sam).get("dodge", 0.0)), 0.1) and ClassMechanic.free_actions(sam).is_empty(),
		"Sheathed: +10% dodge, nothing to sheathe")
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
	check(ClassMechanic.free_actions(sam).is_empty(), "no sheathing on the turn the blade was drawn")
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
	check(int(hit.damage) == 60 and foes[0].current_hp < foe_hp and String(hit.message).contains("parries"),
		"parry: the blow at an ally is cut to 60 and countered (%s)" % hit.message)
	hit = ClassMechanic.resolve_hit(foes[0], sam, 100)
	check(int(hit.damage) == 100, "one parry a round (%d)" % int(hit.damage))
	ClassMechanic.on_turn_start(sam)
	hit = ClassMechanic.resolve_hit(foes[0], sam, 100)
	check(int(hit.damage) == 60, "the parry comes back next round (%d)" % int(hit.damage))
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
	ClassMechanic.on_turn_start(sam)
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
	check(is_equal_approx(dm, 1.3), "full Bloodlust: +30%% physical damage (x%.2f)" % dm)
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
	check(is_equal_approx(ClassMechanic.damage_mult(mk, foes[0], true, null), 1.15), "Tiger: +15% physical damage")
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
	# Empty Hand: with no weapon, Attack strikes twice (double_strike)
	check(BattleFormulas.double_strike_mult(mk) == 0.0, "no double strike untrained")
	_sig_learn(mk, "tiger", "empty_hand", 1)
	mk.equip_item(ItemManager.create_equipment_for_floor("staff", 1))
	check(mk.equipment.get("main_hand") is Equipment and BattleFormulas.double_strike_mult(mk) == 0.0, "Empty Hand: not with a staff in hand")
	mk.unequip_item("main_hand")
	check(is_equal_approx(BattleFormulas.double_strike_mult(mk), 0.75) and BattleFormulas.get_weapon_damage(mk) > 0.0,
		"Empty Hand: bare-handed, a second hit at 75%%, and fists have weapon damage (%.1f)" % BattleFormulas.get_weapon_damage(mk))
	check(ClassMechanic.attacks_left(mk) == 1, "Rending Claws no longer gives a second attack action")
	var tgt: CharacterData = foes[0]
	tgt.vitality += 300; tgt.calculate_secondary_attributes(); tgt.current_hp = tgt.max_hp; tgt.dodge = 0.0
	mk.accuracy = 10.0
	var hit := CombatEngine.new()._execute_attack(BattleAction.attack(mk, tgt))
	check(String(hit.message).contains("second blow"), "Empty Hand: the attack lands twice (%s)" % String(hit.message).left(120))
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

# ------------------------------------------------------------------ Shinobi

func _seal_checks() -> void:
	var sh = _sig_hero("Shinobi", "Sh")
	sh.intelligence += 60
	sh.calculate_secondary_attributes()
	sh.current_mp = sh.max_mp
	var foes = _sig_foes()
	for f in foes:
		f.dodge = 0.0
	var b = _sig_battle(sh, foes)
	var ctx: BattleContext = b[0]
	sh.accuracy = 1.0
	var m = ClassMechanic.of(sh)
	check(m != null and m.kind == "seals" and m.row(sh).is_empty(), "Shinobi: starts with no seals (%s)" % ClassMechanic.describe(sh))
	check(m.known(sh).size() == 2, "a new Shinobi knows two orders (%s)" % str(m.known(sh)))
	var release = sh.get_skill_instance("Release")
	check(release != null and not ClassMechanic.can_use(release, sh), "Release needs seals first")
	# two seals a turn; the same seal twice is fine
	check(ClassMechanic.free_actions(sh).size() == 4, "four seals offered")
	ClassMechanic.do_free_action(sh, "seal_tiger")
	ClassMechanic.do_free_action(sh, "seal_tiger")
	check(m.row(sh) == ["tiger", "tiger"] and ClassMechanic.free_actions(sh).is_empty(), "Tiger, Tiger woven; no third seal this turn")
	# Release: Phoenix Flower hits every foe, the row clears, half MP paid
	var hp0: int = foes[0].current_hp
	var hp1: int = foes[1].current_hp
	var mp: int = sh.current_mp
	var r = release.use(sh, [foes[0]])
	check(foes[0].current_hp < hp0 and foes[1].current_hp < hp1 and m.row(sh).is_empty() and sh.current_mp < mp,
		"Tiger-Tiger releases Phoenix Flower on every foe (%s)" % String(r.get("message", "")))
	check(int(r.get("damage", 0)) > 0, "Release reports the jutsu's damage (%d)" % int(r.get("damage", 0)))
	# a 3-seal order across two turns
	ClassMechanic.on_turn_start(sh)
	ClassMechanic.do_free_action(sh, "seal_tiger")
	ClassMechanic.do_free_action(sh, "seal_dragon")
	ClassMechanic.on_turn_start(sh)
	ClassMechanic.do_free_action(sh, "seal_bird")
	var sp: Dictionary = m.spelled(sh)
	check(String(sp.get("key", "")) == "tiger-dragon-bird", "Tiger-Dragon-Bird spells Raijin's Descent (%s)" % str(sp.get("key", "")))
	# discovery: an untaught order is found by releasing it
	ClassMechanic.clear(sh)
	ClassMechanic.start(sh)
	sh.town_state.erase("seal_orders")
	ClassMechanic.do_free_action(sh, "seal_bird")
	ClassMechanic.do_free_action(sh, "seal_bird")
	r = release.use(sh, [foes[0]])
	check(String(r.get("message", "")).contains("discovered") and "bird-bird" in m.known(sh),
		"Bird-Bird is discovered and kept (%s)" % String(r.get("message", "")))
	# nonsense fizzles
	ClassMechanic.on_turn_start(sh)
	ClassMechanic.do_free_action(sh, "seal_rat")
	ClassMechanic.do_free_action(sh, "seal_tiger")
	r = release.use(sh, [foes[0]])
	check(String(r.get("message", "")).contains("fizzles") and m.row(sh).is_empty(), "an unknown order fizzles (%s)" % String(r.get("message", "")))
	# Twin Fangs: a blade in each hand, Attack strikes twice; Vanishing teaches Poison Blade
	_sig_learn(sh, "tools", "poisoned_tools", 1)
	check(ClassMechanic.attacks_left(sh) == 1, "Poisoned Tools no longer gives a second attack action")
	_sig_learn(sh, "kage", "twin_fangs", 1)
	for slot in ["main_hand", "off_hand"]:
		if sh.equipment.get(slot) is Equipment:
			sh.unequip_item(slot)
	sh.equip_item(ItemManager.create_equipment_for_floor("dagger", 1))
	check(BattleFormulas.double_strike_mult(sh) == 0.0, "Twin Fangs: not with one blade")
	sh.equip_item(ItemManager.create_equipment_for_floor("dagger", 1))
	check(BattleFormulas.is_dual_wielding(sh) and is_equal_approx(BattleFormulas.double_strike_mult(sh), 0.7), "Twin Fangs: two daggers, a second hit at 70%")
	var tgt2: CharacterData = foes[0]
	tgt2.current_hp = tgt2.max_hp; tgt2.dodge = 0.0
	sh.accuracy = 10.0
	var hit2 := CombatEngine.new()._execute_attack(BattleAction.attack(sh, tgt2))
	check(String(hit2.message).contains("second blade"), "Twin Fangs: the off-hand blade follows (%s)" % String(hit2.message).left(120))
	# Two Heavens: two katanas only
	var sa := _sig_hero("Samurai", "Sa")
	_sig_learn(sa, "kenjutsu", "two_heavens", 1)
	for slot in ["main_hand", "off_hand"]:
		if sa.equipment.get(slot) is Equipment:
			sa.unequip_item(slot)
	sa.equip_item(ItemManager.create_equipment_for_floor("katana", 1))
	sa.equip_item(ItemManager.create_equipment_for_floor("dagger", 1))
	check(BattleFormulas.double_strike_mult(sa) == WeaponStyle.second_mult(sa), "Two Heavens: not with a katana and a dagger (only the base off-hand hit)")
	sa.unequip_item("off_hand")
	sa.equip_item(ItemManager.create_equipment_for_floor("katana", 1))
	check(is_equal_approx(BattleFormulas.double_strike_mult(sa), 0.7), "Two Heavens: two katanas, a second hit at 70%")
	var tn: Dictionary = DataRegistry.get_data("talents").nodes.Samurai.kenjutsu
	check(String(tn.two_heavens.get("choice", "")) == String(tn.odachi_training.get("choice", "x")), "Two Heavens is a fork against Odachi Training")
	var nodes: Dictionary = DataRegistry.get_data("talents").nodes.Shinobi.tools
	check(String(nodes.vanishing.get("skill", "")) == "Poison Blade", "Poison Blade at Shinobi Tools tier 3")
	# AI: weaves toward a known order and releases
	ClassMechanic.clear(sh)
	ClassMechanic.start(sh)
	sh.current_mp = sh.max_mp
	var acts: Array = ClassMechanic.ai_free(sh, ctx)
	check(acts == ["seal_tiger", "seal_dragon"], "AI: weaves toward Tiger-Dragon-Bird (%s)" % str(acts))
	for a in acts:
		ClassMechanic.do_free_action(sh, a)
	check(ClassMechanic.ai_pick(sh, ctx) == "", "AI: acts normally while the order is unfinished")
	ClassMechanic.on_turn_start(sh)
	acts = ClassMechanic.ai_free(sh, ctx)
	for a in acts:
		ClassMechanic.do_free_action(sh, a)
	check(ClassMechanic.ai_pick(sh, ctx) == "Release", "AI: releases the finished order (%s)" % m.describe(sh))
	sh.town_state.erase("seal_orders")
	ClassMechanic.clear(sh)

# ------------------------------------------------------------------ Kannagi

func _talisman_checks() -> void:
	var kn = _sig_hero("Kannagi", "Kn")
	var ally = make_player()
	ally.vitality += 300
	ally.calculate_secondary_attributes()
	ally.current_hp = ally.max_hp
	var allies: Array[CharacterData] = [ally]
	var foes = _sig_foes()
	for f in foes:
		f.dodge = 0.0
	var b = _sig_battle(kn, foes, allies)
	var ctx: BattleContext = b[0]
	kn.accuracy = 1.0
	var m = ClassMechanic.of(kn)
	check(m != null and m.kind == "talismans" and m.ink(kn) == "struck", "Kannagi: Struck ink by default (%s)" % ClassMechanic.describe(kn))
	# a heal leaves a Struck talisman; the next hit fires it
	var mend = kn.get_skill_instance("Ancestral Mending")
	ally.current_hp = int(ally.max_hp * 0.8)
	var r = mend.use(kn, [ally])
	check(ally.has_meta("cm_talisman") and String(r.get("message", "")).contains("talisman"), "a heal leaves a talisman (%s)" % String(r.get("message", "")))
	ClassMechanic.take_notes()
	var hp: int = ally.current_hp
	ally.take_damage(20, foes[0])
	var notes := ClassMechanic.take_notes()
	check(not ally.has_meta("cm_talisman") and ally.current_hp > hp - 20 and notes.contains("Struck"), "Struck fires on the next hit (%s)" % notes)
	# ink is a free action, once a turn
	ClassMechanic.on_turn_start(kn)
	check(ClassMechanic.free_actions(kn).size() == 2, "two other inks offered")
	ClassMechanic.do_free_action(kn, "ink_faltering")
	check(m.ink(kn) == "faltering" and ClassMechanic.free_actions(kn).is_empty(), "Faltering inked; no second change")
	kn.current_mp = kn.max_mp
	mend.use(kn, [ally])
	ally.current_hp = ally.max_hp
	ally.take_damage(10, foes[0])
	check(ally.has_meta("cm_talisman"), "Faltering waits while the bearer is healthy")
	ally.current_hp = int(ally.max_hp * 0.45)
	hp = ally.current_hp
	ally.take_damage(int(ally.max_hp * 0.1), foes[0])
	check(not ally.has_meta("cm_talisman") and ally.current_hp > int(ally.max_hp * 0.35), "Faltering fires below 40%% (%d/%d)" % [ally.current_hp, ally.max_hp])
	# Fouled cleanses at the start of the Kannagi's turn
	ClassMechanic.on_turn_start(kn)
	ClassMechanic.do_free_action(kn, "ink_fouled")
	kn.current_mp = kn.max_mp
	kn.reduce_cooldowns()
	mend.use(kn, [ally])
	ally.apply_status_effect(Skill.StatusEffect.POISON, 3)
	var tick := ClassMechanic.on_turn_start(kn)
	check(not ally.status_manager.has_effect(Skill.StatusEffect.POISON) and tick.contains("Fouled"), "Fouled cleanses (%s)" % tick)
	# a word of power lands next turn, stronger
	var wrath = kn.get_skill_instance("Wrath of the Ancients")
	kn.current_mp = kn.max_mp
	kn.current_sp = kn.max_sp
	var f0: int = foes[0].current_hp
	r = wrath.use(kn, foes)
	check(foes[0].current_hp == f0 and String(r.get("message", "")).contains("next turn"), "Wrath is spoken: nothing lands yet (%s)" % String(r.get("message", "")))
	var landed := ClassMechanic.on_turn_start(kn)
	check(foes[0].current_hp < f0 and landed.contains("word lands"), "the word lands at the start of the next turn (%s)" % landed)
	# the landed word left Spite: the foe's next blow is blunted and burns it
	check(foes[0].has_meta("cm_spite"), "damage leaves Spite on the foe")
	var fhp: int = foes[0].current_hp
	var hit := ClassMechanic.resolve_hit(foes[0], ally, 100)
	check(int(hit.damage) == 70 and foes[0].current_hp < fhp and not foes[0].has_meta("cm_spite"), "Spite: the blow is cut to 70 and burns the foe (%s)" % hit.message)
	# AI picks Faltering ink while an ally is low
	ally.current_hp = int(ally.max_hp * 0.3)
	check(ClassMechanic.ai_free(kn, ctx) == ["ink_faltering"], "AI: Faltering ink while an ally is low")
	ally.current_hp = ally.max_hp
	for c in [ally, foes[0], foes[1]]:
		ClassMechanic.clear(c)
	ClassMechanic.clear(kn)

# ------------------------------------------------------------------ Elementalist

func _attunement_checks() -> void:
	var el = _sig_hero("Elementalist", "El")
	var foes = _sig_foes()
	for f in foes:
		f.dodge = 0.0
	var b = _sig_battle(el, foes)
	var ctx: BattleContext = b[0]
	el.accuracy = 1.0
	var m = ClassMechanic.of(el)
	check(m != null and m.kind == "attunement" and m.slots(el).is_empty(), "Elementalist: nothing attuned (%s)" % ClassMechanic.describe(el))
	check("Firebolt" in el.skills and "Spark" in el.skills and "Frost Shard" in el.skills, "the three one-element spells are known")
	var spear = el.get_skill_instance("Blazing Ice Spear")
	check(not ClassMechanic.can_use(spear, el), "Blazing Ice Spear needs Fire and Ice attuned (%s)" % ClassMechanic.blocks_skill(spear, el))
	var fb = el.get_skill_instance("Firebolt")
	var fs = el.get_skill_instance("Frost Shard")
	fb.use(el, [foes[0]])
	fs.use(el, [foes[0]])
	check(m.slots(el) == ["FIRE", "ICE"] and ClassMechanic.can_use(spear, el), "Firebolt + Frost Shard attune Fire and Ice")
	var st := {}
	var mult := ClassMechanic.before_skill(spear, el, [foes[0]], st)
	check(is_equal_approx(mult, 1.2) and m.slots(el).is_empty(), "the fusion deals +20%% and clears the slots (x%.2f)" % mult)
	# a third element pushes the oldest out
	var sp = el.get_skill_instance("Spark")
	fb.use(el, [foes[0]])
	fs.use(el, [foes[0]])
	sp.use(el, [foes[0]])
	check(m.slots(el) == ["ICE", "LIGHTNING"], "a third element pushes the oldest out (%s)" % str(m.slots(el)))
	# Overcharge: the same element twice
	fb.use(el, [foes[0]])
	fb.use(el, [foes[0]])
	check(m.overcharged(el) == "FIRE", "Fire twice: Overcharge (%s)" % ClassMechanic.describe(el))
	st = {}
	mult = ClassMechanic.before_skill(fb, el, [foes[0]], st)
	ClassMechanic.after_skill(fb, el, [foes[0]], {}, st)
	check(is_equal_approx(mult, 1.3) and m.slots(el).is_empty(), "an Overcharged Firebolt deals +30%% and clears (x%.2f)" % mult)
	# AI: attunes toward the strongest fusion, then casts it
	el.current_mp = el.max_mp
	for n in el.skills:
		el.use_skill_cooldown(n, 0)
	var pick := ClassMechanic.ai_pick(el, ctx)
	check(pick in ["Firebolt", "Spark"], "AI: attunes toward Volcanic Thunder Storm (%s)" % pick)
	el.get_skill_instance(pick).use(el, [foes[0]])
	pick = ClassMechanic.ai_pick(el, ctx)
	el.get_skill_instance(pick).use(el, [foes[0]])
	pick = ClassMechanic.ai_pick(el, ctx)
	check(pick == "Volcanic Thunder Storm", "AI: casts the fusion once attuned (%s, %s)" % [pick, ClassMechanic.describe(el)])
	ClassMechanic.clear(el)

# ------------------------------------------------------------------ ties

## Class mechanics feed on Break and Perfect Guard and fill the Link gauge;
## companions' bonds matter in battle (BattleBonds).
func _tie_checks() -> void:
	var cl = _sig_hero("Cleric", "Cl")
	var mk = _sig_hero("Monk", "Mk")
	var bz = _sig_hero("Berserker", "Bz")
	var allies: Array[CharacterData] = [mk, bz]
	var foes = _sig_foes()
	var b = _sig_battle(cl, foes, allies)
	var ctx: BattleContext = b[0]
	var rules: BattleRules = b[1]
	var gm = ClassMechanic.of(cl)
	var mm = ClassMechanic.of(mk)
	var bm = ClassMechanic.of(bz)
	var g0: int = gm.grace(cl)
	var line := rules.break_unit(foes[0])
	check(gm.grace(cl) == g0 + 1 and mm.chi(mk) == 1 and bm.lust(bz) == 15 and line.contains("Surge"),
		"a Break makes every hero's mechanic surge (%s)" % line)
	var guard := rules._perfect_guard(mk, foes[1], false)
	check(mm.chi(mk) == 2, "a Perfect Guard makes the guard's mechanic surge (%s)" % " ".join(guard))
	# a peak fills the Link gauge
	ClassMechanic.take_notes()
	var link0: int = ctx.link_gauge
	bm.set_res(bz, "lust", 95)
	bm.gain(bz, 10)
	var notes := ClassMechanic.take_notes()
	check(ctx.link_gauge > link0 and notes.contains("Link"), "Frenzy fills the Link gauge (%d -> %d)" % [link0, ctx.link_gauge])
	# bonds: friends take less, rivals hit harder, a Trusted companion covers
	mk.set_meta("bb_friends", [weakref(bz)])
	bz.set_meta("bb_rivals", [weakref(mk)])
	check(is_equal_approx(BattleBonds.damage_mult(foes[1], mk), 0.94), "friends take 6% less while both stand")
	check(is_equal_approx(BattleBonds.damage_mult(bz, foes[1]), 1.06), "rivals hit 6% harder")
	var bonds: Dictionary = DataRegistry.get_data("bonds").battle.cover
	var old_chance = bonds.chance
	bonds.chance = 1.0
	mk.set_meta("bb_covers_player", true)
	ctx.player = cl
	cl.current_hp = int(cl.max_hp * 0.3)
	var mk_hp: int = mk.current_hp
	ctx.link_gauge = 0
	var cov := BattleBonds.cover(foes[1], cl, 50)
	check(int(cov.damage) == 0 and mk.current_hp < mk_hp and String(cov.message).contains("throws"), "a Trusted companion covers a blow that would leave you low (%s)" % cov.message)
	check(ctx.link_gauge > 0 and ClassMechanic.take_notes().contains("Link"), "a cover fills the Link gauge (%d)" % ctx.link_gauge)
	cov = BattleBonds.cover(foes[1], cl, 50)
	check(int(cov.damage) == 50, "cover happens once a battle")
	# a friend covers a friend
	bz.current_hp = int(bz.max_hp * 0.2)
	bz.set_meta("bb_friends", [weakref(cl)])
	cov = BattleBonds.cover(foes[1], cl, 50)
	check(int(cov.damage) == 0 and String(cov.message).contains(bz.name), "a friend covers a friend (%s)" % cov.message)
	bonds.chance = old_chance
	# Press On: with Momentum 2+, every hero's mechanic starts with a surge
	ClassMechanic.take_notes()
	var chi0: int = mm.chi(mk)
	ClassMechanic.on_momentum(ctx, 1)
	check(mm.chi(mk) == chi0, "Momentum 1: no surge")
	ClassMechanic.on_momentum(ctx, 2)
	var mnote := ClassMechanic.take_notes()
	check(mm.chi(mk) == chi0 + 1 and mnote.contains("Momentum"), "Momentum 2: mechanics start warm (%s)" % mnote)
	# nerve: a companion who doesn't trust you won't start deep
	var shy := {"id": 9001, "name": "Shy Tester", "rapport": 10, "traits": ["cowardly"]}
	var bold := {"id": 9002, "name": "Bold Tester", "rapport": 10, "traits": ["reckless"]}
	check(PartyManager.why_stay_home(cl, shy, 1) == "", "a timid companion still starts on floor 1")
	check(PartyManager.why_stay_home(cl, shy, 4) != "", "a timid companion balks at floor 4")
	check(PartyManager.why_stay_home(cl, bold, 4) == "" and PartyManager.why_stay_home(cl, bold, 6) != "", "a bold one balks only at floor 6 without trust")
	bold.rapport = 40
	shy.rapport = 70
	check(PartyManager.why_stay_home(cl, bold, 8) == "" and PartyManager.why_stay_home(cl, shy, 8) == "", "trust settles their nerves")
	# map tips: a trusted companion marks one thing on a new floor, once
	var tloc := "goblin_forest"
	var stranger := {"id": 9003, "name": "Stranger", "rapport": 0}
	var friend := {"id": 9004, "name": "Old Friend", "rapport": 60}
	check(MapManager.companion_tip(cl, tloc, 7, [stranger]) == "", "a stranger gives no map tip")
	var tips: Dictionary = BondManager.cfg().get("tips", {})
	var keep := float(tips.get("chance", 1.0))
	tips["chance"] = 1.0
	var tip := MapManager.companion_tip(cl, tloc, 7, [stranger, friend])
	var tm = MapManager.state(cl, tloc, 7)
	check(tip.contains("Old Friend") and not tm.icons.is_empty(), "a trusted companion marks the map (%s)" % tip)
	check(MapManager.companion_tip(cl, tloc, 7, [friend]) == "", "only one tip per floor")
	tips["chance"] = keep
	cl.town_state.erase("maps")
	# campfire meetings: an adventurer on a job here may be camped at a fire
	var keep_run: Dictionary = MapManager.run.duplicate(true)
	var roster: Array = AdventurerManager.active(cl)
	if roster.is_empty():
		check(false, "campfire meeting: no adventurers in the test roster")
	else:
		var camper: Dictionary = roster[0]
		var keep_status = camper.status
		var keep_job = camper.get("job", {})
		var keep_rapport := int(camper.rapport)
		camper.status = "job"
		camper["job"] = {"kind": "job", "location": tloc, "floor": 8, "ends": 99999}
		check(CampfireMeet.candidates(cl, tloc, 7).has(camper) and not CampfireMeet.candidates(cl, tloc, 3).has(camper), "campfire meeting: only adventurers working near this floor")
		var met := CampfireMeet.place(cl, tloc, 7, true)
		if met.is_empty():
			check(MapManager.run.get("meet", {}).is_empty(), "campfire meeting: no campfire on this floor, nobody placed")
		else:
			var here := CampfireMeet.at(cl, MapManager.parse_ck(String(MapManager.run.meet.pos)))
			check(not here.is_empty(), "campfire meeting: someone is camped at a fire (%s)" % String(met.name))
			cl.inventory.add_item(ItemManager.get_item("health_potion"), 1)
			check(CampfireMeet.options(cl, met).any(func(o): return o[0] == "share"), "campfire meeting: a potion can be shared")
			camper.rapport = 10
			var said := CampfireMeet.resolve(cl, met, "share", tloc, 7)
			check(int(camper.rapport) > 10 and said.contains(String(camper.name)) and MapManager.run.get("meet", {}).is_empty(), "sharing a potion: rapport up, they break camp (%s)" % said)
			camper.rapport = -20
			said = CampfireMeet.resolve(cl, met, "maps", tloc, 7)
			check(said.contains("keeps their map close"), "someone who dislikes you won't compare maps (%s)" % said)
			camper.rapport = 10
			said = CampfireMeet.resolve(cl, met, "maps", tloc, 7)
			check(said.contains("rapport") and int(camper.rapport) == 11, "comparing maps: a mark and a little rapport (%s)" % said)
		camper.status = keep_status
		camper["job"] = keep_job
		camper.rapport = keep_rapport
	MapManager.run = keep_run
	cl.town_state.erase("maps")
	for c in [cl, mk, bz]:
		BattleBonds.clear(c)
		ClassMechanic.clear(c)
		c.calculate_secondary_attributes()

## Drive quests (DriveQuests), social actions (SocialActions) and chained
## stories (StoryManager), on a real roster.
func _story_checks() -> void:
	var pl = _sig_hero("Paladin", "Pl")
	var keep_town: Dictionary = pl.town_state.duplicate(true)
	var roster: Array = AdventurerManager.active(pl)
	if roster.size() < 6:
		check(false, "stories: the test roster needs 6 adventurers (%d)" % roster.size())
		return
	for n in roster:
		n.status = "idle"
		n.erase("quest")
		n.erase("vengeance")
	var day := WorldClock.day(pl)
	var loc := "goblin_forest"
	# --- a find quest: the lost mentor
	var a: Dictionary = roster[0]
	a.personality.drive = "lost_mentor"
	a.personality.drive_done = false
	a.personality.place = loc
	a.rapport = 10
	a.chats = 0
	check(DriveQuests.why_not(pl, a) != "", "drive quest: not offered before you know their drive or have their trust")
	a.chats = 5
	a.rapport = 60
	check(DriveQuests.can_offer(pl, a), "drive quest: offered once you know the drive and rapport >= 50 (%s)" % DriveQuests.why_not(pl, a))
	var q := DriveQuests.offer(pl, a)
	check(String(q.type) == "find" and DriveQuests.offer_text(pl, a).contains("mentor"), "lost mentor: a find quest (%s)" % DriveQuests.offer_text(pl, a))
	var r := DriveQuests.accept(pl, a)
	q = DriveQuests.quest(a)
	var spot := MapManager.parse_ck(String(q.get("pos", "-1,-1")))
	var m = MapManager.state(pl, String(q.location), int(q.floor))
	check(r.ok and DriveQuests.status(a) == "active" and m.icons.has(String(q.pos)), "accepting marks the spot on your map (%s)" % r.reason)
	check(DriveQuests.find_here(pl, String(q.location), int(q.floor), spot) == a, "standing on the spot: Search here")
	var rap0 := int(a.rapport)
	var found := DriveQuests.search(pl, a)
	check(DriveQuests.status(a) == "done" and bool(a.personality.drive_done) and int(a.rapport) > rap0 and not m.icons.has(String(q.pos)), "searching fulfils their drive (%s)" % found.replace("\n", " / "))
	# --- the story carries on: the mentor's journal
	var bs: Array = StoryManager.beats(pl).filter(func(b): return int(b.npc) == int(a.id))
	check(bs.size() == 1 and String(bs[0].step) == "journal", "a fulfilled drive starts its story (%s)" % str(bs.map(func(b): return b.step)))
	if bs.size() == 1:
		bs[0].due = day
		check(StoryManager.pending(pl).has(bs[0]) and StoryManager.choices(pl, bs[0]).size() == 2, "the journal waits at the Tavern with two choices")
		var said := StoryManager.choose(pl, bs[0], "hunt")
		var sq := DriveQuests.quest(a)
		check(DriveQuests.status(a) == "active" and String(sq.get("story", "")) == "quest_done:lost_mentor" and String(sq.type) == "boss", "hunting it down: a story quest (%s)" % said.replace("\n", " / "))
		PartyManager.party_ids(pl).append(int(a.id))
		var chron0 := ChronicleManager.entries(pl).size()
		GameEvents.floor_cleared.emit(pl, String(sq.location), int(sq.floor))
		check(DriveQuests.status(a) == "done" and "honorable" in a.traits and ChronicleManager.entries(pl).size() > chron0, "beating the guardian ends the story: honorable, and it's in your Chronicle")
		PartyManager.party_ids(pl).erase(int(a.id))
	# --- a delivery: the family debt, paid back later
	var b: Dictionary = roster[1]
	b.personality.drive = "family_debt"
	b.personality.drive_done = false
	b.chats = 5
	b.rapport = 60
	DriveQuests.accept(pl, b)
	var owe := int(DriveQuests.quest(b).get("gold", 0))
	pl.currency.copper = 0
	check(owe > 0 and not DriveQuests.can_deliver(pl, b), "family debt: needs %d copper you don't have" % owe)
	pl.currency.copper = owe
	r = DriveQuests.deliver(pl, b)
	check(r.ok and pl.currency.copper == 0 and DriveQuests.status(b) == "done", "handing over the gold fulfils it")
	var debt_beats: Array = StoryManager.beats(pl).filter(func(x): return int(x.npc) == int(b.id))
	check(debt_beats.size() == 1 and String(debt_beats[0].story).begins_with("quest_done:family_debt"), "family debt: one of its stories starts (%s)" % str(debt_beats.map(func(x): return x.story)))
	for bt in debt_beats:   # pin the original (a variant may have been picked)
		StoryManager.beats(pl).erase(bt)
	StoryManager.schedule(pl, "quest_done:family_debt", "repaid", b, {}, {"gold": owe})
	for bt in StoryManager.beats(pl).filter(func(x): return int(x.npc) == int(b.id)):
		bt.due = day
	StoryManager._on_day(pl, day)
	check(pl.currency.copper == owe * 2, "and they pay you back twice over (%d)" % pl.currency.copper)
	# --- protect: the weakest adventurer in town must come too
	var c: Dictionary = roster[2]
	c.personality.drive = "protect"
	c.personality.drive_done = false
	c.chats = 5
	c.rapport = 60
	check(DriveQuests.offer(pl, c).has("protege") and DriveQuests.offer_text(pl, c).contains("Take them"), "protect: names a protege (%s)" % DriveQuests.offer_text(pl, c))
	c.erase("quest")
	# --- social actions
	var d: Dictionary = roster[3]
	var e: Dictionary = roster[4]
	for n in [d, e]:
		n.erase("social_day")
	RelationsManager.change(pl, d, e, -RelationsManager.affinity(pl, d, e), day)
	var opts := SocialActions.options(pl, d)
	check(opts.has("introduce") and opts.introduce.all(func(x): return absi(RelationsManager.affinity(pl, d, x)) < 20), "introduce: offered for people who barely know each other")
	r = SocialActions.act(pl, d, "introduce", e)
	check(r.ok and RelationsManager.affinity(pl, d, e) != 0, "introducing them changes how they get on (%s)" % r.reason)
	check(not SocialActions.act(pl, d, "introduce", e).ok, "one action a day per adventurer")
	d.erase("social_day")
	RelationsManager.change(pl, d, e, -50 - RelationsManager.affinity(pl, d, e), day)
	opts = SocialActions.options(pl, d)
	check(opts.has("peace") and opts.has("side"), "rivals: make peace or take a side")
	r = SocialActions.act(pl, d, "side", e)
	check(r.ok and not MemoryManager.grudge(e).is_empty(), "taking a side: the rival holds a grudge (%s)" % r.reason)
	check(StoryManager.beats(pl).any(func(x): return String(x.story) == "social:side"), "and the grudge becomes a story")
	d.erase("social_day")
	MemoryManager.add(d, "bullied_me", MemoryManager.key_npc(e), day)
	opts = SocialActions.options(pl, d)
	check(opts.has("defend") and e in opts.defend, "someone bullied them: call the bully out")
	e.level = 1
	pl.level = 30
	r = SocialActions.act(pl, d, "defend", e)
	check(r.ok and e.has("bully_cowed") and SocialActions.bullies_of(pl, d).is_empty(), "a weaker bully backs down for good (%s)" % r.reason)
	# --- vengeance: someone who trusts you asks you along
	var f: Dictionary = roster[5]
	f.rapport = 40
	f.erase("asked_vengeance")
	f["vengeance"] = {"location": loc, "floor": 3, "for": -1, "until": day + 100}
	StoryManager._check_vengeance(pl)
	var vb: Array = StoryManager.pending(pl).filter(func(x): return int(x.npc) == int(f.id))
	check(vb.size() == 1 and StoryManager.text(pl, vb[0]).contains("floor 3"), "sworn vengeance: they ask you along")
	if vb.size() == 1:
		StoryManager.choose(pl, vb[0], "hunt")
		var vq := DriveQuests.quest(f)
		check(String(vq.type) == "boss" and String(vq.location) == loc and int(vq.floor) == 3, "going with them: the guardian of %s floor 3" % loc)
	_story_more_checks(pl, roster, day)
	pl.town_state = keep_town

## Drama triggers, variants, the new effects, and that every story links up.
func _story_more_checks(pl: CharacterData, roster: Array, day: int) -> void:
	# content: every step a story names exists, every trait is real
	var traits: Dictionary = DataRegistry.get_data("adventurers").get("traits", {})
	var bad: Array = []
	for key in StoryManager.cfg().get("stories", {}):
		var st: Dictionary = StoryManager.story(key)
		var steps: Dictionary = st.get("steps", {})
		if not steps.has(String(st.get("start", ""))):
			bad.append("%s: start" % key)
		for sid in steps:
			var outs: Array = [steps[sid]]
			for c in steps[sid].get("choices", []):
				outs.append(c)
			var fxs: Array = []
			for o in outs:
				for k in ["effects", "success", "fail"]:
					if o.has(k):
						fxs.append(o[k])
			for fx in fxs:
				for k in ["next", "next_if_won", "next_if_lost"]:
					if fx.has(k) and not steps.has(String(fx[k])):
						bad.append("%s/%s: %s" % [key, sid, fx[k]])
				if fx.has("quest") and fx.quest.has("then") and not steps.has(String(fx.quest.then)):
					bad.append("%s/%s: then %s" % [key, sid, fx.quest.then])
				if fx.has("trait_add") and not traits.has(String(fx.trait_add)):
					bad.append("%s/%s: trait %s" % [key, sid, fx.trait_add])
	check(bad.is_empty(), "stories: every step and trait they name exists %s" % str(bad))
	pl.town_state["stories"] = []
	var g: Dictionary = roster[0]
	var h: Dictionary = roster[1]
	for n in [g, h]:
		n.status = "idle"
		n.erase("partner")
		n.erase("vengeance")
		n.erase("asked_vengeance")
	# drama: only for people you know, once per person
	g.rapport = 5
	h.rapport = 5
	StoryManager.on_drama(pl, "romance", g, h)
	check(StoryManager.beats(pl).is_empty(), "drama: strangers' romances aren't your story")
	h.rapport = 40
	StoryManager.on_drama(pl, "romance", g, h)
	StoryManager.on_drama(pl, "romance", g, h)
	var rb: Array = StoryManager.beats(pl)
	check(rb.size() == 1 and int(rb[0].npc) == int(h.id), "drama: the one you know better tells you, once")
	# a step that needs them in town waits while they're away
	pl.town_state["stories"] = []
	g.rapport = 40
	var hb := StoryManager.start(pl, "drama:hardens", g, {}, {"trait": "cruel", "dead": "Someone"})
	check(not hb.is_empty() and StoryManager.text(pl, hb).contains("Someone"), "grief that hardens someone: a story about who they lost")
	while "cruel" in g.traits:   # they may have rolled it already
		g.traits.erase("cruel")
	g.traits.append("cruel")
	StoryManager.apply(pl, hb, {"trait_remove": "$trait"})
	check(not "cruel" in g.traits, "reaching them takes back the trait grief gave them")
	# variants: either story for the same trigger, never both
	pl.town_state["stories"] = []
	var seen := {}
	for i in range(16):
		pl.town_state["stories"] = []
		pl.town_state["story_last"] = {}
		var vb2 := StoryManager.start(pl, "quest_done:redemption", g)
		seen[String(vb2.get("story", ""))] = true
	check(seen.has("quest_done:redemption") and seen.has("quest_done:redemption#2"), "variants: both stories turn up (%s)" % str(seen.keys()))
	# vengeance on another adventurer: stand with them, a brawl, it's settled
	pl.town_state["stories"] = []
	g.rapport = 40
	g["vengeance"] = {"npc": int(h.id), "for": -1, "until": day + 100}
	StoryManager._check_vengeance(pl)
	var vn: Array = StoryManager.beats(pl).filter(func(x): return int(x.npc) == int(g.id))
	for x in vn:
		x.due = day
	check(vn.size() == 1 and String(vn[0].story) == "vengeance_npc" and int(vn[0].other) == int(h.id), "vengeance on an adventurer: they want you there")
	if vn.size() == 1:
		var said := StoryManager.choose(pl, vn[0], "stand")
		check(not g.has("vengeance") and said.contains("won the fight") and (g.status == "injured" or h.status == "injured"), "standing with them: a fight, and the oath is done (%s)" % said.replace("\n", " / "))
	# introductions that spark: a nudge can pair them up
	pl.town_state["stories"] = []
	for n in [g, h]:
		n.status = "idle"
		n.erase("partner")
	RelationsManager.change(pl, g, h, 50 - RelationsManager.affinity(pl, g, h), day)
	var ib := StoryManager.schedule(pl, "social:introduce", "sparks", g, h)
	ib.due = day
	StoryManager.apply(pl, ib, {"pair_up": true})
	check(int(g.get("partner", -1)) == int(h.id), "a nudge: they're together")
	check(StoryManager.beats(pl).any(func(x): return String(x.story) == "drama:romance"), "and their romance becomes your story too")
	var old: Dictionary = StoryManager.beats(pl).filter(func(x): return String(x.story) == "drama:romance")[0] if StoryManager.beats(pl).any(func(x): return String(x.story) == "drama:romance") else {}
	if not old.is_empty():
		old.due = day - 31
		StoryManager._on_day(pl, day)
		check(not StoryManager.beats(pl).has(old), "a story left waiting a month is dropped")
	_story_death_checks(pl, roster, day)

## Deaths, grief and jealousy as stories.
func _story_death_checks(pl: CharacterData, roster: Array, day: int) -> void:
	pl.town_state["stories"] = []
	pl.town_state["story_last"] = {}
	var g: Dictionary = roster[2]
	var h: Dictionary = roster[3]
	var k: Dictionary = roster[4]
	for n in [g, h, k]:
		n.status = "idle"
		for f in ["partner", "grief", "leaving", "broken", "rival", "widowed"]:
			n.erase(f)
	# a close friend dies: the one who knew them (and trusts you) wants a wake
	g.rapport = 40
	RelationsManager.change(pl, g, h, 60 - RelationsManager.affinity(pl, g, h), day)
	h.status = "dead"
	DramaManager.on_death(pl, h, day)
	var mb: Array = StoryManager.beats(pl).filter(func(x): return int(x.npc) == int(g.id))
	check(mb.size() == 1 and String(mb[0].story).begins_with("drama:mourning") and StoryManager.text(pl, mb[0]).contains(String(h.name)), "a friend dies: mourning them is a story (%s)" % str(mb.map(func(x): return x.story)))
	# grief makes them leave: they say goodbye first, and you can ask them to stay
	pl.town_state["stories"] = []
	g.erase("grief")
	DramaManager._apply_grief(pl, g, "withdraws", h, day)
	var wb: Array = StoryManager.pending(pl).filter(func(x): return String(x.story) == "drama:withdraws")
	check(AdventurerManager.is_active(g) and g.has("leaving") and wb.size() == 1, "grief: they come to say goodbye before leaving")
	if wb.size() == 1:
		StoryManager.apply(pl, wb[0], {"stay": true})
		StoryManager.beats(pl).erase(wb[0])
		check(not g.has("leaving") and AdventurerManager.is_active(g), "asked to stay, they stay")
	g.erase("leaving")
	pl.town_state["story_last"] = {}
	DramaManager._apply_grief(pl, g, "withdraws", h, day)
	for x in StoryManager.beats(pl):
		x.due = day - 8
	StoryManager._on_day(pl, day)
	check(String(g.status) == "retired", "never answered: they leave without saying goodbye")
	# jealousy: the jealous one confronts you about the one you favour
	pl.town_state["stories"] = []
	pl.town_state["story_last"] = {}
	k.rapport = 60
	var t: Dictionary = roster[5]
	t.status = "idle"
	t.rapport = 70
	DramaManager.jealousy_step(pl, k, day)
	var jb: Array = StoryManager.beats(pl).filter(func(x): return String(x.story) == "drama:jealous" and int(x.npc) == int(k.id))
	check(jb.size() == 1 and int(jb[0].other) == int(t.id), "jealousy: they confront you about %s" % t.name)
	pl.town_state["stories"] = []
	DramaManager.jealousy_step(pl, k, day)
	check(not StoryManager.beats(pl).any(func(x): return String(x.story) == "drama:jealous"), "and not again next week (cooldown)")
	# someone who snapped can be brought back
	k["broken"] = true
	k["rival"] = true
	var sb := StoryManager.start(pl, "drama:snapped", k)
	StoryManager.apply(pl, sb, {"unbreak": true})
	check(not k.has("broken") and not k.has("rival"), "reaching someone who snapped brings them back")
	# an ambush with no culprit: finding out gives the victim a memory of who
	var ab := StoryManager.schedule(pl, "drama:ambushed", "who", t, k)
	StoryManager.apply(pl, ab, {"other_memory": "ambushed_me", "affinity": -30})
	check(MemoryManager.list(t).any(func(m): return String(m.kind) == "ambushed_me" and String(m.about) == MemoryManager.key_npc(k)), "finding out who did it: they remember")

## Every class sets out with its kit: equipped, common, plus potions.
func _starter_kit_checks() -> void:
	var bad: Array = []
	for cls in StarterKits.cfg().get("classes", {}):
		var h = CharacterFactory.create_character("Kit", "Hume", cls, true)
		StarterKits.apply(h)
		var kit := StarterKits.kit(cls)
		var worn: Array = h.equipment.values().filter(func(e): return e != null)
		if worn.size() != kit.get("equip", []).size():
			bad.append("%s wears %d of %d" % [cls, worn.size(), kit.get("equip", []).size()])
		if h.equipment["main_hand"] == null:
			bad.append("%s has no weapon" % cls)
		if worn.any(func(e): return String(e.rarity) != "common"):
			bad.append("%s: not all common" % cls)
		if h.inventory.get_quantity("health_potion") < 3 or h.inventory.get_quantity("mana_potion") < 2:
			bad.append("%s: potions" % cls)
		if worn.any(func(e): return not ArmorTraining.is_trained(h, e)):
			bad.append("%s: untrained armour" % cls)
		if h.current_hp != h.max_hp:
			bad.append("%s: not at full HP" % cls)
	check(bad.is_empty(), "starter kits: every class equipped, common, with potions %s" % str(bad))
	# an existing character: empty slots only, nothing they wear replaced, once
	var old = CharacterFactory.create_character("Old", "Hume", "Necromancer", true)
	var gs = ItemManager.create_equipment_for_floor("staff", 3)
	old.inventory.add_item(gs, 1)
	old.equip_item(gs)
	old.current_hp = 10
	var got := StarterKits.grant_existing(old)
	check(old.equipment["main_hand"] == gs and old.equipment["off_hand"] == null and old.equipment["chest"] != null and old.equipment["legs"] != null,
		"existing heroes: kit fills empty slots, keeps their staff, no dagger or tome (%s)" % str(got))
	check(old.inventory.get_quantity("health_potion") == 3 and old.current_hp == 10, "and they get the potions, HP untouched")
	check(StarterKits.grant_existing(old).is_empty(), "only once")


func _npc_build_checks() -> void:
	# playstyles: traits pick one, it's kept, and points follow it
	var kind := {"id": 901, "name": "Mira", "race": "Hume", "cls": "Cleric", "level": 8, "traits": ["kind", "devout"], "gear_floor": 2, "rank": "E"}
	var brute := {"id": 902, "name": "Dask", "race": "Hume", "cls": "Cleric", "level": 8, "traits": ["reckless", "boastful"], "gear_floor": 2}
	var healers := 0
	var priests := 0
	for i in range(40):
		healers += 1 if NpcBuilds.pick({"id": i, "name": "K%d" % i, "cls": "Cleric", "traits": ["kind", "devout"]}) == "restoration" else 0
		priests += 1 if NpcBuilds.pick({"id": i, "name": "B%d" % i, "cls": "Cleric", "traits": ["reckless", "boastful"]}) == "battle_priest" else 0
	check(healers >= 20 and priests >= 15, "npc builds: kind clerics lean Healer (%d/40), reckless ones Battle Priest (%d/40)" % [healers, priests])
	kind["style"] = "restoration"
	brute["style"] = "battle_priest"
	var h = AutoBattler.build_hero(kind)
	var b = AutoBattler.build_hero(brute)
	var base = CharacterFactory.create_character("B", "Hume", "Cleric", true)
	base.level_up_many(7)
	check(h.faith - base.faith > h.strength - base.strength and b.strength - base.strength > b.faith - base.faith and h.attribute_points == 0,
		"npc builds: a Healer puts points in faith, a Battle Priest in strength (healer +%d fai +%d str, priest +%d str +%d fai)" % [h.faith - base.faith, h.strength - base.strength, b.strength - base.strength, b.faith - base.faith])
	check(h.talents.spent_in_branch("restoration") > 0 and b.talents.spent_in_branch("battle_priest") > 0, "npc builds: talents start in their playstyle's branch")
	check(AdventurerManager.title_line(kind).contains("(Healer)"), "npc builds: the playstyle shows in their title")
	var gen = AdventurerManager.generate(CharacterFactory.create_character("G", "Hume", "Paladin", true))
	check(NpcBuilds.styles(String(gen.cls)).has(String(gen.get("style", ""))), "npc builds: new adventurers get a playstyle")

	# hired hands level up in your fights and spend their own points
	var you = CharacterFactory.create_character("ZZ_Hirer", "Hume", "Berserker", true)
	var npc := {"id": 903, "name": "Ilsa", "race": "Hume", "cls": "Elementalist", "level": 1, "xp": 0, "traits": ["scholarly"], "gear_floor": 1, "rank": "F", "rapport": 0, "history": []}
	you.town_state["adventurers"] = {"list": [npc], "next_id": 904}
	var saved_player = DungeonStateManager.active_player
	DungeonStateManager.active_player = you
	var ally = AutoBattler.build_hero(npc)
	ally.set_meta("npc_id", 903)
	var saved_allies = PartyManager.allies.duplicate()
	PartyManager.allies.clear()
	PartyManager.allies.append(ally)
	var lines: Array = PartyManager.grant_xp(LevelSystem.calculate_xp_for_level(1) + LevelSystem.calculate_xp_for_level(2) + 5)
	check(int(npc.level) == 3 and ally.level == 3 and ally.skills.size() >= 2 and ally.attribute_points == 0,
		"hired hands: XP from your fights levels them, new skills and points spent (%s)" % str(lines))
	check(lines.size() == 1 and String(lines[0]).contains("level 3"), "hired hands: the level-up is reported")
	PartyManager.allies.clear()
	PartyManager.allies.append_array(saved_allies)
	DungeonStateManager.active_player = saved_player

	# hiring costs by rank, affordable for a new hero
	check(PartyManager.hire_fee(you, {"rank": "F", "level": 3}) <= 50 and PartyManager.hire_fee(you, {"rank": "E", "level": 6}) <= 100
		and PartyManager.hire_fee(you, {"rank": "C", "level": 11}) > PartyManager.hire_fee(you, {"rank": "E", "level": 6}),
		"hire fees: by rank, F and E within a new hero's 100 copper")


func _class_skill_load_checks() -> void:
	# loading a save gives class skills by level only (it used to give the whole list)
	# (v2: every tree's starting skill at level 1; core extras such as the
	# Elementalist's bolts keep the 1/3/6 schedule among themselves)
	var c = CharacterFactory.create_character("ZZ_SmokeTest_Skills", "Hume", "Elementalist", true)
	SaveManager.save_game(c)
	var l = SaveManager.load_game("ZZ_SmokeTest_Skills")
	var rookie := ["Firebolt", "Blazing Ice Spear", "Volcanic Thunder Storm", "Arcane Clarity"]
	check(rookie.all(func(x): return l.skills.has(x)) and l.skills.size() == 4, "save load: a new level-1 Elementalist has the 3 start skills and one bolt (%s)" % str(l.skills))
	l.add_skills(["Frost Shard", "Spark"])   # a save from the old bug
	SaveManager.save_game(l)
	l = SaveManager.load_game("ZZ_SmokeTest_Skills")
	check(l.skills.size() == 4 and not l.skills.has("Spark"), "save load: skills above their level are taken back (%s)" % str(l.skills))
	l.level_up_many(2)
	SaveManager.save_game(l)
	l = SaveManager.load_game("ZZ_SmokeTest_Skills")
	check(l.skills.has("Frost Shard") and not l.skills.has("Spark"), "save load: level 3 has the second bolt, not the third (%s)" % str(l.skills))
	SaveManager.delete_character("ZZ_SmokeTest_Skills")


func _armor_art_checks() -> void:
	var c = CharacterFactory.create_character("ZZ_Arts", "Hume", "Paladin", true)
	for id in ["mail_hauberk", "mail_chausses"]:
		var it = ItemManager.create_starter_equipment(id)
		c.inventory.add_item(it, 1)
		c.equip_item(it)
	check(ArmorArts.worn_weight(c) == "mail" and ArmorArts.active(c).is_empty(), "armour arts: mail worn, nothing before proficiency 2")
	var line := ""
	for i in range(10):
		var m = c.proficiency_manager.use_armor("mail")
		if m != "":
			line = m
	var a = ArmorArts.active(c)
	check(not a.is_empty() and a.name == "Second Wind" and a.sp_regen > 0.0 and line.contains("Second Wind"), "armour arts: mail proficiency 2 unlocks Second Wind, announced (%s)" % line)
	c.current_sp = 0
	check(ArmorArts.on_turn_start(c).contains("SP") and c.current_sp > 0, "armour arts: Second Wind restores SP at turn start")
	# plate: less damage taken; leather: dodge
	var pl = CharacterFactory.create_character("ZZ_Plate", "Hume", "Paladin", true)
	for id in ["plate_armor", "plate_greaves"]:
		var it = ItemManager.create_starter_equipment(id)
		pl.inventory.add_item(it, 1)
		pl.equip_item(it)
	pl.proficiency_manager.armor_proficiencies["plate"] = {"level": 4, "uses": 250}
	check(ArmorArts.worn_weight(pl) == "plate" and is_equal_approx(ArmorArts.taken_mult(pl), 0.93), "armour arts: Iron Skin Adept takes 7%% off damage (%s)" % ArmorArts.worn_weight(pl))
	var npc = AutoBattler.build_hero({"name": "N", "race": "Hume", "cls": "Monk", "level": 16, "gear_floor": 5})
	var w := ArmorArts.worn_weight(npc)
	check(w == "" or ArmorArts.active(npc).get("tier", -1) == 1, "armour arts: NPC heroes get tiers by level (level 16 -> Adept, %s)" % w)
	pl.is_player = false   # an enemy in the same plate
	check(ArmorArts.active(pl).is_empty(), "armour arts: enemies have none")


func _endgame_checks() -> void:
	var lp := "user://test_hall.json"
	if FileAccess.file_exists(lp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(lp))
	LegendManager.use_path(lp)
	var p = CharacterFactory.create_character("ZZ_Endgame", "Hume", "Paladin", true)
	AdventurerManager.state(p)
	var npcs: Array = []
	for n in AdventurerManager.active(p):
		npcs.append(n)
	while npcs.size() < 4:
		npcs.append(AdventurerManager._add(p, AdventurerManager.generate(p)))
	# World Firsts: key floors only, once, for whoever is first
	var before: int = int(LedgerManager.profile_player(p).renown)
	var gold0: int = p.currency.copper
	GameEvents.floor_cleared.emit(p, "goblin_forest", 4)
	check(AscensionManager.claimed(p, "goblin_forest", 4).is_empty(), "world firsts: floor 4 isn't a key floor")
	GameEvents.floor_cleared.emit(p, "goblin_forest", 5)
	check(String(AscensionManager.claimed(p, "goblin_forest", 5).get("key", "")) == "you" and LedgerManager.profile_player(p).renown > before and p.currency.copper > gold0,
		"world firsts: your first clear of a key floor claims it (renown, purse)")
	var firsts_now := int(LedgerManager._state(p).firsts)
	GameEvents.floor_cleared.emit(p, "goblin_forest", 5)
	check(int(LedgerManager._state(p).firsts) == firsts_now, "world firsts: only once")
	AscensionManager.npc_cleared(p, [npcs[0], npcs[1]], "troll_caves", 10)
	GameEvents.floor_cleared.emit(p, "troll_caves", 10)
	check(String(AscensionManager.claimed(p, "troll_caves", 10).get("key", "")) == "npc_%d" % int(npcs[0].id) and int(LedgerManager._deeds(npcs[1]).firsts) == 1,
		"world firsts: an adventurer party can claim one first, and you can't take it after")
	check(AscensionManager.firsts_list(p).size() == LocationManager.get_ids().size() * 5, "world firsts: the list covers every key floor")
	# the Ascension Trial: gated by rank and Ledger place
	check(AscensionManager.why_not_trial(p).contains("S-Rank"), "ascension: an F-rank can't take the Trial (%s)" % AscensionManager.why_not_trial(p))
	check(AscensionManager.vanguard(p).size() == 3, "ascension: the Vanguard is the top 3 adventurers")
	var duel = AscensionManager.build_duelist(p, npcs[0], AscensionManager.cfg().trial)
	check(not duel.is_player and duel.get_meta("duelist", false) and duel.level >= p.level and duel.equipment["main_hand"] != null, "ascension: duelists fight with their own build and gear")
	p.level = 100
	p.unlock_floor("the_dungeon", 12)
	var d100 = AscensionManager.build_duelist(p, npcs[0], AscensionManager.cfg().trial)
	var wpn: Equipment = d100.equipment["main_hand"]
	check(wpn != null and wpn.base_item_level <= 12, "ascension: duelists' gear comes from your deepest floor, not their level (floor %d)" % (wpn.base_item_level if wpn else -1))
	var nec = CharacterFactory.create_character("ZZ_Nec", "Hume", "Necromancer", true)
	check(AscensionManager.solo_handicap(nec) < 1.0 and AscensionManager.build_duelist(nec, npcs[0], {"duel_hp_mult": 1.0}).hp_multiplier < 1.0, "ascension: the solo handicap softens a party class's opponents")
	AscensionManager.crown_by_trial(p)
	check(AscensionManager.is_champion(p) and String(LedgerManager.champion(p).get("how", "")) == "trial", "ascension: passing the Trial crowns you Champion")
	check(AscensionManager.why_not_trial(p) != "", "ascension: a Champion defends instead of retaking the Trial")
	# title defence: a challenge, a win, then a forfeit
	for n in npcs:
		n.rank = "A"
	AscensionManager.issue_challenge(p, AscensionManager.challenger(p))
	check(AscensionManager.why_not_answer(p) == "", "title defence: a challenger rises and can be answered")
	AscensionManager._resolve_defense(p, {"npc_id": int(AscensionManager.challenge(p).npc_id)}, true)
	check(AscensionManager.is_champion(p) and int(AscensionManager._state(p).defenses) == 1 and AscensionManager.challenge(p).is_empty(), "title defence: winning keeps the title and counts a defence")
	AscensionManager.issue_challenge(p, npcs[2])
	var deadline := int(AscensionManager.challenge(p).deadline)
	AscensionManager._on_day(p, deadline + 1)
	check(not AscensionManager.is_champion(p) and String(LedgerManager.champion(p).get("key", "")) == "npc_%d" % int(npcs[2].id), "title defence: an unanswered challenge forfeits the title")
	# the yearly crowning never simply takes a Champion's title
	AscensionManager.crown_by_trial(p)
	AscensionManager._state(p).challenge = {}
	var top: Dictionary = LedgerManager.profile_npc(npcs[3])
	top["renown"] = 999999
	AscensionManager.on_crowning_while_champion(p, top)
	check(AscensionManager.is_champion(p) and int(AscensionManager.challenge(p).get("npc_id", -1)) == int(npcs[3].id), "title defence: at a crowning, a new #1 must challenge you")
	# the Hall of Fame: records across worlds, Champions in Legends
	check(int(LegendManager.record("first:goblin_forest:5").get("day", -1)) == WorldClock.day(p) and not LegendManager.record("ascension").is_empty(), "hall of fame: your World Firsts and Ascension set records")
	var r0: Dictionary = LegendManager.record("ascension").duplicate()
	LegendManager.records()["ascension"]["day"] = 999
	AscensionManager.crown_by_trial(p)
	check(int(LegendManager.record("ascension").day) == WorldClock.day(p) and int(r0.day) <= 999, "hall of fame: an earlier day beats a standing record")
	var leg := LegendManager.retire(p)
	check(bool(leg.champion) and int(leg.trial_year) > 0 and int(leg.defenses) == 1 and leg.firsts.size() == 1 and " ".join(leg.story).contains("Ascension Trial"),
		"hall of fame: a Champion's Legend tells the Trial, defences and firsts")
	LegendManager.use_path(lp)   # a new world
	var hall := LegendManager.hall_text()
	check(hall.contains("ZZ_Endgame") and hall.contains("Champion") and hall.contains("Fastest Ascension") and hall.contains("Goblin Forest floor 5"), "hall of fame: past Champions and records show in a new world")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(lp))
	LegendManager.use_path("user://legends.json")


## Talents v2 building blocks (TALENTS_V2_PALADIN.md): taunt, shelter, holy
## ground, multi-target vows, intercept, saves, on-kill/block/defend, ally-low,
## immunity, stat-scaled power, Branded, cost_pct, conditions, descriptions.
func _fx_unit(n: String, hp := 1000) -> CharacterData:
	var c = CharacterFactory.create_character(n, "Hume", "Paladin", true)
	c.max_hp = hp
	c.current_hp = hp
	c.current_mp = c.max_mp
	c.current_sp = c.max_sp
	return c

func _fx_skill(base: String, special: Dictionary, duration := 2, power := 0) -> Skill:
	var sk: Skill = SkillManager.get_skill(base).duplicate()
	sk.special = special
	sk.duration = duration
	sk.power = power
	return sk

func _talent_fx_checks() -> void:
	var pal = _fx_unit("FxPal")
	var ally = _fx_unit("FxAlly")
	var ally2 = _fx_unit("FxAlly2")
	var foe = _fx_unit("FxFoe")
	foe.is_player = false
	var foe2 = _fx_unit("FxFoe2")
	foe2.is_player = false
	var ctx = BattleContext.new()
	ctx.player = pal
	ctx.allies = [ally, ally2] as Array[CharacterData]
	ctx.enemies = [foe, foe2] as Array[CharacterData]
	var q = TurnQueue.new()
	q.initialize(pal, ctx.enemies, ctx.allies)
	var rules = BattleRules.new(ctx, q)
	var outer = Summons.ctx()
	Summons.bind(ctx)
	# shelter + taunt (Shield Wall), then thorns (Wall of Thorns)
	var wall = _fx_skill("Sacred Ward", {"kind": "shelter", "reduce": 0.2, "taunt": true}, 2)
	wall.use(pal, [pal, ally])
	ally.take_damage(100, foe)
	check(ally.current_hp == 920 and pal.get_meta("taunt", false), "shield wall: allies take 20%% less (%d) and the caster taunts" % ally.current_hp)
	SkillSpecials.on_turn_start(pal)
	SkillSpecials.on_turn_start(pal)
	check(not pal.has_meta("taunt") and not pal.has_meta("shelter_turns"), "shield wall: taunt and shelter run out")
	var thorns = _fx_skill("Sacred Ward", {"kind": "shelter", "reduce": 0.0, "thorns": 0.5}, 2)
	thorns.use(pal, [ally])
	var f0: int = foe.current_hp
	ally.take_damage(100, foe)
	check(foe.current_hp == f0 - 50, "wall of thorns: attackers take a share back (%d)" % (f0 - foe.current_hp))
	SkillSpecials.clear(ally)
	foe.current_hp = foe.max_hp
	# holy ground (Consecration / Hallowed Ground)
	var ground = _fx_skill("Sacred Ward", {"kind": "ground", "reduce": 0.1, "heal": 0.05}, 3, 30)
	ground.elements = [Skill.ElementType.HOLY]
	ground.use(pal, [ally])
	var fg: int = foe.current_hp
	SkillSpecials.on_turn_start(foe)
	ally.current_hp = 500
	SkillSpecials.on_turn_start(ally)
	check(foe.current_hp < fg and ally.current_hp == 550 and is_equal_approx(SkillSpecials.taken_mult(ally), 0.9),
		"holy ground: foes are seared at their turn, allies mend and take less")
	for c in [pal, ally, ally2, foe, foe2]:
		SkillSpecials.clear(c)
		c.current_hp = c.max_hp
	# vows: two targets (the most hurt), and every ally
	ally2.current_hp = 400
	var oath = _fx_skill("Guardian's Vow", {"kind": "vow", "share": 0.5, "targets": 2}, 3)
	oath.use(pal, [ally])
	ally2.take_damage(100, foe)
	check(SkillSpecials.vow_targets(pal).size() == 2 and ally2.current_hp == 350, "oath of two: a second (most hurt) ally is shielded too")
	SkillSpecials.end_vow(pal)
	var inter = _fx_skill("Guardian's Vow", {"kind": "vow", "share": 0.3, "all": true, "self_reduce": 0.2}, 1)
	inter.use(pal, [ally])
	check(SkillSpecials.vow_targets(pal).size() == 2 and is_equal_approx(SkillSpecials.taken_mult(pal), 0.8), "intercession: every ally is vowed and the Paladin braces")
	for c in [pal, ally, ally2]:
		SkillSpecials.clear(c)
		c.current_hp = c.max_hp
	# vow talents: Devoted, Radiant Bond, Aegis Bond
	pal.talents._add_effect({"type": "vow", "taken": -0.5, "mp_on_taken": 0.05, "ally_damage": 0.1}, 1)
	pal.current_mp = 0
	_fx_skill("Guardian's Vow", {"kind": "vow", "share": 0.5}, 3).use(pal, [ally])
	ally.take_damage(100, foe)
	check(pal.current_hp == pal.max_hp - 25 and pal.current_mp > 0 and is_equal_approx(BattleFormulas.protected_mult(ally), 1.1),
		"vow talents: the guardian takes less, regains MP, and the shielded ally hits harder")
	for c in [pal, ally]:
		SkillSpecials.clear(c)
		c.current_hp = c.max_hp
	# intercept (Last Wall) and a once-per-battle save (Unfailing)
	pal.talents._add_effect({"type": "intercept", "below": 0.25, "share": 0.1}, 2)
	ally.take_damage(900, foe)
	check(ally.current_hp == 280 and pal.current_hp < pal.max_hp, "last wall: the Paladin takes part of a blow that would drop an ally low (%d)" % ally.current_hp)
	pal.current_hp = pal.max_hp
	ally.current_hp = ally.max_hp
	ally2.talents._add_effect({"type": "save", "count": 1}, 1)
	pal.take_damage(pal.current_hp + 50, foe)
	var first_save: int = pal.current_hp
	pal.take_damage(pal.current_hp + 50, foe)
	check(first_save == 1 and not pal.is_alive() and SkillSpecials.take_notes().size() > 0, "unfailing: once per battle an ally who would fall holds at 1 HP")
	ally.current_hp = ally.max_hp
	pal.current_hp = pal.max_hp
	SkillSpecials.clear(pal)
	# battle-rule triggers: on_kill, ally_low, on_block, on_defend
	pal.talents._add_effect({"type": "on_kill", "mp": 0.1}, 1)
	pal.talents._add_effect({"type": "ally_low", "below": 0.3, "mult": 0.15, "turns": 3}, 1)
	pal.talents._add_effect({"type": "on_block", "next_damage": 0.2}, 1)
	pal.talents._add_effect({"type": "on_defend", "sp": 0.1}, 1)
	pal.current_mp = 0
	var a1 = BattleAction.attack(pal, foe)
	var snap = rules.before_action(a1)
	foe.current_hp = 0
	var l1: Array = rules.after_action(a1, snap)
	check(pal.current_mp > 0 and l1.any(func(l): return l.contains("victory")), "momentum of faith: a kill restores MP")
	foe.current_hp = foe.max_hp
	var dm0: float = pal.talents.damage_mult({})
	var a2 = BattleAction.attack(foe, ally)
	var snap2 = rules.before_action(a2)
	ally.current_hp = 200
	rules.after_action(a2, snap2)
	check(int(pal.get_meta("ally_low_turns", 0)) == 3 and pal.talents.damage_mult({}) > dm0, "avenging light: an ally dropping low fires you up")
	pal.talents.on_turn_start()
	check(int(pal.get_meta("ally_low_turns", 0)) == 2, "avenging light counts down")
	pal.set_meta("ally_low_turns", 0)
	pal.is_defending = true
	var a3 = BattleAction.attack(foe, pal)
	var snap3 = rules.before_action(a3)
	pal.current_hp -= 50
	rules.after_action(a3, snap3)
	check(is_equal_approx(float(pal.get_meta("block_bonus", 0.0)), 0.2), "reprisal: a blow taken while Defending readies the next")
	pal.is_defending = false
	var a4 = BattleAction.attack(pal, foe)
	var snap4 = rules.before_action(a4)
	foe.current_hp -= 30
	rules.after_action(a4, snap4)
	check(not pal.has_meta("block_bonus"), "reprisal is spent on the next blow")
	pal.current_sp = 0
	var a5 = BattleAction.defend(pal)
	rules.after_action(a5, rules.before_action(a5))
	check(pal.current_sp > 0, "iron stance: Defending restores SP")
	# immunity, defending condition, stat-scaled power, cost_pct, conditional stats
	pal.talents._add_effect({"type": "immune", "statuses": ["STAGGERED"]}, 1)
	pal.apply_status_effect(Skill.StatusEffect.STAGGERED, 2)
	check(not pal.has_status_effect(Skill.StatusEffect.STAGGERED), "immovable: immune to Stagger")
	pal.talents._add_effect({"type": "defense", "reduce": 0.2, "defending": true}, 1)
	var dfm: float = pal.talents.defense_mult({"attacker": foe, "physical": true, "elements": []})
	pal.is_defending = true
	check(pal.talents.defense_mult({"attacker": foe, "physical": true, "elements": []}) < dfm, "a 'defending' condition only counts while Defending")
	pal.is_defending = false
	var bash: Skill = SkillManager.get_skill("Shield Bash").duplicate()
	var plain: float = BattleFormulas.hit_damage(pal, foe, true, bash.power, -1, bash)
	bash.special = {"stat_power": {"stat": "toughness", "per": 2.0}}
	check(BattleFormulas.hit_damage(pal, foe, true, bash.power, -1, bash) > plain, "dawnbreaker charge: power grows with Toughness")
	pal.add_skills(["Shield Bash"])
	var cost0: int = pal.get_skill_instance("Shield Bash").sp_cost
	pal.talents._add_effect({"type": "skill", "skill": "Shield Bash", "cost_pct": -0.5}, 1)
	pal.refresh_talent_skill_mods()
	check(pal.get_skill_instance("Shield Bash").sp_cost < cost0, "unrelenting: a skill can cost a share less (%d -> %d)" % [cost0, pal.get_skill_instance("Shield Bash").sp_cost])
	pal.talents._add_effect({"type": "stats", "stats": {"critical_hit_rate": 0.5}, "with": "two_handed"}, 1)
	check(float(pal.talents.stat_bonuses().get("critical_hit_rate", 0.0)) < 0.5, "holy fervor: a 'with' stat bonus needs the weapon")
	# Branded: holy hits land harder; Brand of Truth; Brand of Ash
	var holy: Skill = SkillManager.get_skill("Solara's Verdict").duplicate()
	var h0: float = BattleFormulas.hit_damage(pal, foe, false, holy.power, -1, holy)
	foe.apply_status_effect(Skill.StatusEffect.BRANDED, 3)
	check(BattleFormulas.hit_damage(pal, foe, false, holy.power, -1, holy) > h0 * 1.1, "branded: holy damage taken goes up")
	foe.apply_status_effect(Skill.StatusEffect.REGENERATION, 3)
	var brand = _fx_skill("Shield Bash", {"brand_truth": true, "brand_jump": true}, 3, 10)
	SkillSpecials._modifiers(brand, pal, [foe])
	check(foe.get_meta("no_dodge", false) and not foe.has_status_effect(Skill.StatusEffect.REGENERATION), "brand of truth: no dodging, and a buff burns away")
	var a6 = BattleAction.attack(pal, foe)
	var snap6 = rules.before_action(a6)
	foe.current_hp = 0
	var l6: Array = rules.after_action(a6, snap6)
	check(foe2.has_status_effect(Skill.StatusEffect.BRANDED) and l6.any(func(l): return l.contains("leaps")), "brand of ash: the brand passes on")
	# every new type has words for the talent screen
	var node := {"effects": [{"type": "on_kill", "mp": 0.04}, {"type": "on_defend", "sp": 0.03}, {"type": "on_block", "next_damage": 0.2},
		{"type": "ally_low", "mult": 0.15}, {"type": "intercept", "share": 0.1}, {"type": "save", "count": 1}, {"type": "vow", "taken": -0.06, "ally_damage": 0.04},
		{"type": "immune", "statuses": ["STAGGERED"]}, {"type": "skill", "skill": "Dawnfall", "cost_pct": -0.2},
		{"type": "mutate", "skill": "Shield Wall", "special": {"taunt": false, "thorns": 0.15}}]}
	var words: Array = TalentManager.describe_effects(node, 1)
	check(words.size() >= node.effects.size() and words.all(func(w): return String(w).length() > 8), "talent screen: every new effect type is described (%d lines)" % words.size())
	for c in [pal, ally, ally2, foe, foe2]:
		SkillSpecials.clear(c)
	Summons.bind(outer)


## Talents v2 core effects (docs/design/talents_v2/README.md): hits, extra
## targets, bounce, counters, dodge triggers, self-saves, crits, status source,
## spreading, kill extras, extra turns, act first, the new conditions.
## Smite without its random status riders (they'd recalculate HP mid-check).
func _plain_smite(special: Dictionary, duration := 2, power := 40) -> Skill:
	var k := _fx_skill("Smite", special, duration, power)
	k.status_effects = []
	return k

func _core_fx_checks() -> void:
	var me = _fx_unit("CoreMe")
	var mate = _fx_unit("CoreMate")
	var f1 = _fx_unit("CoreF1")
	var f2 = _fx_unit("CoreF2")
	var f3 = _fx_unit("CoreF3")
	for f in [f1, f2, f3]:
		f.is_player = false
	var ctx = BattleContext.new()
	ctx.player = me
	ctx.allies = [mate] as Array[CharacterData]
	ctx.enemies = [f1, f2, f3] as Array[CharacterData]
	var q = TurnQueue.new()
	q.initialize(me, ctx.enemies, ctx.allies)
	var rules = BattleRules.new(ctx, q)
	var outer = Summons.ctx()
	Summons.bind(ctx)
	var steady := func():   # no misses, dodges or crits in the skill checks
		me.accuracy = 9.0
		me.critical_hit_rate = 0.0
		for f in [f1, f2, f3]:
			f.dodge = 0.0
	var reset := func():
		for c in [me, mate, f1, f2, f3]:
			SkillSpecials.clear(c)
			if c.status_manager:
				c.status_manager.clear_all_effects()
			c.max_hp = 1000
			c.current_hp = 1000
	reset.call()
	# multi-hit
	steady.call()
	var r: Dictionary = _plain_smite({"hits": 3, "hit_mult": 0.4}, 2, 40).use(me, [f1])
	check(String(r.message).count("dealt") == 3 and f2.current_hp == f2.max_hp, "hits: a skill strikes 3 times on its target")
	reset.call()
	# extra targets (the most hurt foe next) and bounce
	steady.call()
	f3.current_hp = 300
	_plain_smite({"extra_targets": 1, "extra_mult": 0.7}, 2, 40).use(me, [f1])
	check(f1.current_hp < f1.max_hp and f3.current_hp < 300 and f2.current_hp == f2.max_hp, "extra targets: the most hurt foe is hit too")
	reset.call()
	steady.call()
	var rb: Dictionary = _plain_smite({"bounce": 2, "falloff": 0.2}, 2, 40).use(me, [f1])
	check(String(rb.message).contains("leaps to CoreF2") and String(rb.message).contains("leaps to CoreF3"), "bounce: the skill leaps to two more foes")
	reset.call()
	mate.current_hp = 400
	_fx_skill("Healing Light", {"extra_targets": 1}, 2, 40).use(me, [me])
	check(mate.current_hp > 400, "extra targets on a heal: the most hurt ally is healed too")
	reset.call()
	# counters: a talent chance, and a counter stance
	f2.talents._add_effect({"type": "counter", "chance": 1.0, "power": 0.5}, 1)
	f2.take_damage(100, me)
	check(me.current_hp < me.max_hp, "counter: a foe with a counter talent strikes back")
	reset.call()
	_fx_skill("Sacred Ward", {"counter_turns": 1, "counter_power": 0.6}, 2).use(me, [me])
	me.take_damage(50, f1)
	check(f1.current_hp < f1.max_hp, "counter stance: every blow is answered")
	SkillSpecials.on_turn_start(me)
	check(not me.has_meta("counter_turns"), "counter stance runs out")
	reset.call()
	# on dodge: restore and counter
	me.talents._add_effect({"type": "on_dodge", "sp": 0.1, "counter": 1.0}, 1)
	me.current_sp = 0
	var dl := SkillSpecials.on_dodged(me, f1)
	check(me.current_sp > 0 and f1.current_hp < f1.max_hp and dl != "", "on dodge: footwork restores SP and counters")
	reset.call()
	# self save (Death Before Dishonour)
	me.talents._add_effect({"type": "save", "self": true, "count": 1}, 1)
	me.take_damage(5000, f1)
	var held: bool = me.current_hp >= 1
	me.current_hp = me.max_hp
	me.take_damage(5000, f1)
	check(held and me.current_hp == 0, "self save: once per battle you refuse to fall")
	reset.call()
	# next crit + on crit (restore and the party's SP)
	me.talents._add_effect({"type": "on_crit", "sp": 0.1, "party_sp": 0.05}, 1)
	me.critical_hit_rate = 0.0
	me.set_meta("next_crit", true)
	var cm: float = BattleFormulas.roll_crit(me)
	me.current_sp = 0
	mate.current_sp = 0
	var ac = BattleAction.attack(me, f1)
	var snap = rules.before_action(ac)
	f1.current_hp -= 10
	rules.after_action(ac, snap)
	check(cm > 1.0 and me.current_sp > 0 and mate.current_sp > 0 and not me.has_meta("crits_pending"), "next crit / on crit: a forced critical restores SP to you and the party")
	check(int(me.get_meta("actions_taken", 0)) == 1 and me.get_instance_id() in f1.get_meta("hit_by", []) and int(me.get_meta("focus_count", 0)) == 1,
		"tracking: actions taken, who hit whom, hits in a row")
	reset.call()
	# status source: your Poison ticks harder, lasts longer and heals you
	me.talents._add_effect({"type": "status_power", "status": "POISON", "mult": 1.0, "leech": 0.5}, 1)
	me.talents._add_effect({"type": "status_duration", "statuses": ["POISON"], "turns": 2}, 1)
	StatusEffectManager.set_source(me)
	f1.apply_status_effect(Skill.StatusEffect.POISON, 2)
	StatusEffectManager.set_source(null)
	f2.apply_status_effect(Skill.StatusEffect.POISON, 2)
	check(f1.status_manager.source_of(Skill.StatusEffect.POISON) == me and int(f1.status_manager.active_effects[Skill.StatusEffect.POISON]) == 4
		and int(f2.status_manager.active_effects[Skill.StatusEffect.POISON]) == 2, "status source: your Poison is yours and lasts 2 turns longer")
	var half: int = me.max_hp / 2
	me.current_hp = half
	f1.update_status_effects()
	f2.update_status_effects()
	var l1: int = f1.max_hp - f1.current_hp
	var l2: int = f2.max_hp - f2.current_hp
	check(l2 > 0 and abs(l1 - 2 * l2) <= 1 and me.current_hp > half, "status power: your Poison ticks twice as hard (%d vs %d) and heals you" % [l1, l2])
	# spreading on death, and kill extras
	me.talents._add_effect({"type": "dot_spread", "statuses": ["POISON"]}, 1)
	me.talents._add_effect({"type": "on_kill", "extra_action": true, "cooldown": {"skill": "Smite", "cut": 99}}, 1)
	f2.status_manager.clear_all_effects()
	me.add_skills(["Smite"])
	me.use_skill_cooldown("Smite", 3)
	var smite: Skill = me.get_skill_instance("Smite")
	var ak = BattleAction.skill(me, smite, [f1])
	var snapk = rules.before_action(ak)
	f1.current_hp = 0
	var lk: Array = rules.after_action(ak, snapk)
	check(f2.has_status_effect(Skill.StatusEffect.POISON) or f3.has_status_effect(Skill.StatusEffect.POISON), "dot spread: your Poison passes on when its bearer dies")
	check(me.get_meta("extra_turn", false) and me.get_skill_cooldown("Smite") == 0 and lk.any(func(l): return l.contains("acts again")),
		"kill extras: an extra action and a cooldown reset")
	q.queue.erase(me)
	q.queue.push_front(me)
	var first = q.current_actor()
	q.advance()
	check(first == me and q.current_actor() == me and not me.has_meta("extra_turn"), "extra turn: the queue keeps you up for one more action")
	q.advance()
	reset.call()
	# act first next round
	_fx_skill("Sacred Ward", {"act_first": true}, 1).use(me, [me])
	q._roll_turn_order()
	check(q.queue[0] == me and not me.has_meta("act_first"), "act first: you lead the next round")
	# no dodge for a duration (Feint, Entangling Roots)
	_plain_smite({"no_dodge": true}, 2, 1).use(me, [f2])
	SkillSpecials.on_turn_start(f2)
	var still: bool = f2.get_meta("no_dodge", false)
	SkillSpecials.on_turn_start(f2)
	check(still and not f2.has_meta("no_dodge"), "no dodge lasts its duration")
	reset.call()
	# conditions and scaling
	var hx: Dictionary = TalentManager.hit_context(me, f1, true, SkillManager.get_skill("Holy Strike"))
	check(TalentManager._matches({"area": true}, hx, me, f1) and TalentManager._matches({"user_hp_above": 0.5}, {}, me, f1)
		and TalentManager._matches({"first_action": true}, {}, me, f1) and TalentManager._matches({"first_hit": true}, {}, me, f1),
		"conditions: area, above X%% HP, first action, first hit")
	me.set_meta("actions_taken", 1)
	f1.set_meta("hit_by", [me.get_instance_id()])
	check(not TalentManager._matches({"first_action": true}, {}, me, f1) and not TalentManager._matches({"first_hit": true}, {}, me, f1), "first action / first hit pass once used")
	q.round_number = 3
	var base: float = me.talents.damage_mult({"target": f1})
	me.talents._add_effect({"type": "damage", "mult": 0.02, "per_round": true, "max": 5}, 1)
	me.talents._add_effect({"type": "damage", "mult": 0.03, "focus": true, "max": 3}, 1)
	me.set_meta("focus_id", f1.get_instance_id())
	me.set_meta("focus_count", 2)
	check(is_equal_approx(me.talents.damage_mult({"target": f1}) - base, 0.12), "scaling: +2%% a round (x3) and +3%% per hit in a row (x2)")
	q.round_number = 1
	me.talents._add_effect({"type": "heal_bonus", "mult": 0.2, "target_hp_below": 0.3}, 1)
	mate.current_hp = int(mate.max_hp * 0.1)
	check(is_equal_approx(me.talents.heal_cond_bonus(mate), 0.2) and is_equal_approx(me.talents.heal_cond_bonus(me), 0.0), "heal condition: more healing on the badly hurt")
	var dn := {"effects": [{"type": "counter", "chance": 0.15, "power": 0.7}, {"type": "on_crit", "sp": 0.05}, {"type": "status_power", "status": "BURN", "mult": 0.1},
		{"type": "on_kill", "extra_action": true}, {"type": "damage", "mult": 0.03, "focus": true, "max": 3}, {"type": "extra_hit", "chance": 0.15, "mult": 0.6}]}
	check(TalentManager.describe_effects(dn, 1).size() >= 6, "descriptions: the new effect types have talent-screen lines")
	reset.call()
	for c in [me, mate, f1, f2, f3]:
		c.remove_meta("actions_taken") if c.has_meta("actions_taken") else null
	Summons.bind(outer)


## Talents v2 long-tail effects (docs/design/talents_v2/README.md).
func _longtail_fx_checks() -> void:
	var me = _fx_unit("LtMe")
	var mate = _fx_unit("LtMate")
	var f1 = _fx_unit("LtF1")
	var f2 = _fx_unit("LtF2")
	for f in [f1, f2]:
		f.is_player = false
	var ctx = BattleContext.new()
	ctx.player = me
	ctx.allies = [mate] as Array[CharacterData]
	ctx.enemies = [f1, f2] as Array[CharacterData]
	var q = TurnQueue.new()
	q.initialize(me, ctx.enemies, ctx.allies)
	var rules = BattleRules.new(ctx, q)
	var outer = Summons.ctx()
	Summons.bind(ctx)
	var reset := func():
		for c in [me, mate, f1, f2]:
			SkillSpecials.clear(c)
			if c.status_manager:
				c.status_manager.clear_all_effects()
			c.max_hp = 1000
			c.current_hp = 1000
			c.current_mp = c.max_mp
			c.talents._rebuild()   # drop the talents earlier checks added
		SkillSpecials.take_notes()
	var buff := func(_s): return _fx_skill("Sacred Ward", _s, 2)
	reset.call()
	# block the next blow, redirect, puppet
	buff.call({"block_next": 1}).use(me, [mate])
	mate.take_damage(200, f1)
	var blocked: bool = mate.current_hp == 1000
	mate.take_damage(200, f1)
	check(blocked and mate.current_hp == 800, "block next: one blow is fully stopped")
	reset.call()
	buff.call({"redirect": true}).use(me, [me])
	me.take_damage(200, f1)
	check(me.current_hp == 1000 and f2.current_hp == 800, "redirect: the blow lands on another foe")
	reset.call()
	_plain_smite({"puppet": true}, 2, 1).use(me, [f1])
	f1.current_hp = 1000
	me.take_damage(150, f1)
	check(me.current_hp == 1000 and f2.current_hp == 850, "puppet: the foe's attack hits its own ally")
	reset.call()
	# mana shield
	buff.call({"mana_shield": 0.5, "mana_cost": 1.0}).use(me, [me])
	me.current_mp = 1000
	me.take_damage(100, f1)
	check(me.current_hp == 950 and me.current_mp < 1000, "mana shield: half the blow comes out of MP")
	reset.call()
	# thorns, execute, dispel talent, overkill splash
	me.talents._add_effect({"type": "thorns", "share": 0.1}, 1)
	me.take_damage(100, f1)
	check(f1.current_hp == 990, "thorns: attackers take a share back")
	reset.call()
	me.talents._add_effect({"type": "execute", "below": 0.12}, 1)
	f1.take_damage(900, me)
	check(f1.current_hp == 0, "execute: a foe left below the line is finished")
	reset.call()
	me.talents._add_effect({"type": "dispel", "chance": 1.0}, 1)
	f1.apply_status_effect(Skill.StatusEffect.REGENERATION, 3)
	f1.max_hp = 1000
	f1.current_hp = 1000
	f1.take_damage(10, me)
	check(not f1.has_status_effect(Skill.StatusEffect.REGENERATION), "dispel talent: a hit strips a buff")
	reset.call()
	me.talents._add_effect({"type": "overkill", "share": 1.0}, 1)
	var ak = BattleAction.attack(me, f1)
	var sn = rules.before_action(ak)
	f1.take_damage(1300, me)
	rules.after_action(ak, sn)
	check(f2.current_hp == 700, "overkill: the excess carries into the other foe (%d)" % f2.current_hp)
	reset.call()
	# dispel + steal special, detonate, consume, growing
	f1.apply_status_effect(Skill.StatusEffect.ENRAGED, 3)
	_plain_smite({"dispel": 1, "steal": true}, 2, 10).use(me, [f1])
	check(not f1.has_status_effect(Skill.StatusEffect.ENRAGED) and me.has_status_effect(Skill.StatusEffect.ENRAGED), "purge + absorb: the buff moves to you")
	reset.call()
	f1.apply_status_effect(Skill.StatusEffect.BURN, 3)
	f1.max_hp = 1000
	f1.current_hp = 1000
	buff.call({"detonate": "BURN", "bonus": 0.2}).use(me, [me])
	check(not f1.has_status_effect(Skill.StatusEffect.BURN) and f1.current_hp < 1000, "detonate: the Burn flares at once")
	reset.call()
	f1.apply_status_effect(Skill.StatusEffect.BURN, 3)
	_plain_smite({"consume": "BURN", "consume_mult": 0.6}, 2, 30).use(me, [f1])
	check(not f1.has_status_effect(Skill.StatusEffect.BURN), "consume: the Burn is used up for the hit")
	reset.call()
	var agony := _plain_smite({"growing": 0.5}, 4, 1)
	agony.status_effects = [Skill.StatusEffect.POISON]
	StatusEffectManager.set_source(me)
	f1.apply_status_effect(Skill.StatusEffect.POISON, 4)
	StatusEffectManager.set_source(null)
	SkillSpecials._modifiers(agony, me, [f1])
	check(f1.status_manager.growth.has(Skill.StatusEffect.POISON), "growing: the curse is set to worsen")
	f1.max_hp = 1000
	f1.current_hp = 1000
	f1.update_status_effects()
	var t1: int = 1000 - f1.current_hp
	f1.current_hp = 1000
	f1.update_status_effects()
	var t2: int = 1000 - f1.current_hp
	check(t2 > t1, "growing: the second tick is worse (%d > %d)" % [t2, t1])
	reset.call()
	# act punish, delayed (tag), seed, last stand, lich runs out
	_plain_smite({"act_punish": 1.0}, 2, 20).use(me, [f1])
	f1.current_hp = 1000
	var aa = BattleAction.attack(f1, me)
	var sa = rules.before_action(aa)
	rules.after_action(aa, sa)
	check(f1.current_hp < 1000, "act punish: acting hurts the caged foe")
	reset.call()
	var tag := _plain_smite({"delayed": {"turns": 1, "splash": 0.5}}, 2, 30)
	var rt: Dictionary = tag.use(me, [f1])
	var held: bool = f1.current_hp == 1000 and int(rt.damage) == 0
	SkillSpecials.on_turn_start(f1)
	check(held and f1.current_hp < 1000 and f2.current_hp < 1000, "delayed: the tag goes off at the foe's turn, splashing the other")
	reset.call()
	buff.call({"pre_revive": {"turns": 4, "hp": 0.3}}).use(me, [mate])
	mate.take_damage(5000, f1)
	check(mate.current_hp == 300, "seed of life: a fallen ally rises at 30%%")
	reset.call()
	me.talents._add_effect({"type": "last_stand", "turns": 2, "hp": 0.5, "damage": 0.3}, 1)
	var dm0: float = me.talents.damage_mult({})
	me.take_damage(5000, f1)
	check(me.current_hp == 500 and me.talents.damage_mult({}) > dm0, "lich form: you rise with more damage")
	SkillSpecials.on_turn_start(me)
	SkillSpecials.on_turn_start(me)
	check(me.current_hp == 0, "lich form: the borrowed life runs out")
	reset.call()
	# barriers: break status, reform, regen
	me.talents._add_effect({"type": "barrier", "regen": 0.05, "reform": 0.5, "break_status": "SEALED"}, 1)
	var ward := _fx_skill("Sacred Ward", {"kind": "ward"}, 2, 10)
	ward.use(me, [mate])
	var bmax: int = int(mate.get_meta("barrier", 0))
	mate.take_damage(bmax + 10, f1)
	check(f1.has_status_effect(Skill.StatusEffect.SEALED) and int(mate.get_meta("barrier", 0)) == int(round(bmax * 0.5)), "barrier talents: the breaker is Sealed and the barrier reforms")
	mate.max_hp = 1000
	mate.current_hp = 500
	SkillSpecials.on_turn_start(mate)
	check(mate.current_hp == 550, "barrier regen: an ally with a barrier mends")
	reset.call()
	# immunity grants, resist, status_resist talent
	buff.call({"grant_immune": ["STAGGERED"]}).use(me, [mate])
	var m1: String = mate.apply_status_effect(Skill.StatusEffect.STAGGERED, 1)
	check(m1.contains("shrugs off") and not mate.has_status_effect(Skill.StatusEffect.STAGGERED), "grant immune: Unbroken Line keeps Stagger off")
	reset.call()
	buff.call({"resist": 1.0}).use(me, [mate])
	check(mate.apply_status_effect(Skill.StatusEffect.POISON, 2).contains("resists"), "resist: Kekkai turns statuses aside")
	reset.call()
	me.talents._add_effect({"type": "status_resist", "chance": 1.0, "party": 1}, 1)
	check(mate.apply_status_effect(Skill.StatusEffect.POISON, 2).contains("resists"), "status resist (party): an ally resists too")
	me.talents._fx.simple.erase("status_resist")
	reset.call()
	# random hits, to barrier, corpse, echo, echo last, best element
	me.accuracy = 9.0
	me.critical_hit_rate = 0.0
	for f in [f1, f2]:
		f.dodge = 0.0
	var rr: Dictionary = _plain_smite({"random_hits": 3, "hit_mult": 0.5}, 2, 30).use(me, [f1])
	check(String(rr.message).count("dealt") == 3, "random hits: three swings at random foes")
	reset.call()
	me.accuracy = 9.0
	for f in [f1, f2]:
		f.dodge = 0.0
	_plain_smite({"to_barrier": 0.5}, 2, 30).use(me, [f1])
	check(int(me.get_meta("barrier", 0)) > 0, "righteous charge: damage becomes your barrier")
	reset.call()
	var corpse: Dictionary = _plain_smite({"needs_corpse": true}, 2, 30).use(me, [f1])
	check(String(corpse.message).contains("no corpse"), "corpse explosion needs a corpse")
	me.talents._add_effect({"type": "echo", "chance": 1.0}, 1)
	me.accuracy = 9.0
	for f in [f1, f2]:
		f.dodge = 0.0
	var re: Dictionary = _plain_smite({}, 2, 30).use(me, [f1])
	check(String(re.message).contains("echoes"), "spell echo: the spell casts twice")
	me.talents._fx.simple.erase("echo")
	me.add_skills(["Smite"])
	me.set_meta("last_skill", "Smite")
	var el: Dictionary = _fx_skill("Bramble Lash", {"echo_last": 0.7}, 2, 30).use(me, [f1])
	check(String(el.message).contains("Smite echoes"), "echo of creation: the last skill speaks again")
	reset.call()
	buff.call({"best_element": true}).use(me, [me])
	check(me.get_meta("best_element", false), "elemental overload readies the next spell")
	me.accuracy = 9.0
	for f in [f1, f2]:
		f.dodge = 0.0
	_plain_smite({}, 2, 30).use(me, [f1])
	check(not me.has_meta("best_element"), "elemental overload is spent on the next damage skill")
	reset.call()
	# shared burden, soul chain, mud wall, ally dodge, aura, kill stacks / vanish
	me.current_hp = 200
	buff.call({"hp_balance": true}).use(me, [me])
	check(me.current_hp == mate.current_hp and me.current_hp == 600, "shared burden: the party's HP evens out")
	reset.call()
	buff.call({"link": 0.5}).use(me, [f1])
	check(me.get_meta("linked_foe") == f1, "soul chain: linked to the foe")
	me.take_damage(100, f2)
	check(f1.current_hp == 950, "soul chain: the foe takes half of what you take")
	reset.call()
	_fx_skill("Sacred Ward", {"kind": "shelter", "reduce": 0.0, "thorns_status": "STAGGERED"}, 2).use(me, [mate])
	mate.take_damage(50, f1)
	check(f1.has_status_effect(Skill.StatusEffect.STAGGERED), "mud wall: attackers get the wall's status")
	reset.call()
	mate.talents._add_effect({"type": "ally_dodge", "chance": 0.1}, 1)
	mate.talents._add_effect({"type": "aura", "damage": 0.05, "user_hp_above": 0.5}, 1)
	var dm1: float = me.talents.damage_mult({})
	check(is_equal_approx(SkillSpecials.ally_dodge(me), 0.1) and is_equal_approx(SkillSpecials.ally_dodge(mate), 0.0), "guardian crane: blows at allies may miss")
	mate.current_hp = 100
	check(is_equal_approx(dm1 - me.talents.damage_mult({}), 0.05), "aura: the party's bonus holds while its bearer is above half HP")
	mate.talents._fx.aura.clear()
	reset.call()
	me.talents._add_effect({"type": "on_kill", "stack": 0.06, "max": 3, "vanish": true}, 1)
	var base2: float = me.talents.damage_mult({})
	var ak2 = BattleAction.attack(me, f1)
	var sn2 = rules.before_action(ak2)
	f1.current_hp = 0
	rules.after_action(ak2, sn2)
	check(is_equal_approx(me.talents.damage_mult({}) - base2, 0.06) and int(me.get_meta("untargetable_turns", 0)) == 1, "butcher + night walker: a kill stacks damage and hides you")
	reset.call()
	# on heal, overheal, party leech, on cleanse
	me.talents._add_effect({"type": "on_heal", "mp": 0.05, "damage": 0.05, "turns": 2}, 1)
	me.talents._add_effect({"type": "overheal", "barrier": 0.5, "max": 0.2, "damage": 0.5}, 1)
	me.current_mp = 0
	mate.current_hp = 990
	_fx_skill("Healing Light", {}, 2, 60).use(me, [mate])
	check(me.current_mp > 0 and int(mate.get_meta("heal_buff_turns", 0)) == 2 and int(mate.get_meta("barrier", 0)) > 0 and (f1.current_hp < 1000 or f2.current_hp < 1000),
		"on heal + overheal: MP back, the healed hit harder, a barrier, and the light burns a foe")
	reset.call()
	me.talents._add_effect({"type": "party_leech", "share": 0.5}, 1)
	me.talents._add_effect({"type": "lifesteal", "fraction": 0.5}, 1)
	mate.current_hp = 500
	me.current_hp = 500
	BattleFormulas.apply_lifesteal(me, f1, 100, true)
	check(me.current_hp == 550 and mate.current_hp == 525, "party leech: your lifesteal heals allies too")
	reset.call()
	me.talents._add_effect({"type": "on_cleanse", "hp": 0.05, "immune": 2}, 1)
	mate.apply_status_effect(Skill.StatusEffect.POISON, 3)
	mate.max_hp = 1000
	mate.current_hp = 500
	_fx_skill("Cleansing Rain", {"kind": "cleanse"}, 1, 0).use(me, [mate])
	check(mate.apply_status_effect(Skill.StatusEffect.POISON, 2).contains("shrugs off"), "elandria's ward: a cleansed status can't come straight back")
	mate.max_hp = 1000
	mate.current_hp = 500
	SkillSpecials.after_cleanse(me, mate, [Skill.StatusEffect.POISON, Skill.StatusEffect.BURN])
	check(mate.current_hp == 600, "clear water: each status cleansed heals its bearer (%d)" % mate.current_hp)
	reset.call()
	# spreading on a tick; my_status condition; per_summon; battle reward
	me.talents._add_effect({"type": "dot_spread", "statuses": ["POISON"], "tick_chance": 1.0}, 1)
	StatusEffectManager.set_source(me)
	f1.apply_status_effect(Skill.StatusEffect.POISON, 3)
	StatusEffectManager.set_source(null)
	check(TalentManager._matches({"my_status": true}, {}, me, f1) and not TalentManager._matches({"my_status": true}, {}, me, f2), "my status: only foes carrying your statuses")
	f1.update_status_effects()
	check(f2.has_status_effect(Skill.StatusEffect.POISON) and f2.status_manager.source_of(Skill.StatusEffect.POISON) == me, "wildfire: your Poison spreads on a tick")
	check(is_equal_approx(TalentManager._scale({"per_summon": true}, me, null, false), 0.0), "per summon: no summons, no bonus")
	me.talents._add_effect({"type": "battle_reward", "gold": 0.05}, 2)
	check(is_equal_approx(me.talents.sval("battle_reward", "gold"), 0.1), "bounty: +5%% gold per rank")
	var dn := {"effects": [{"type": "on_heal", "mp": 0.01}, {"type": "thorns", "share": 0.04}, {"type": "execute", "below": 0.12}, {"type": "barrier", "regen": 0.01},
		{"type": "aura", "damage": 0.02}, {"type": "last_stand", "turns": 2, "damage": 0.3}, {"type": "overheal", "barrier": 0.25}, {"type": "battle_reward", "gold": 0.05}]}
	check(TalentManager.describe_effects(dn, 1).size() >= 8, "descriptions: the long-tail effects have talent-screen lines")
	reset.call()
	Summons.bind(outer)


## Talents v2 engine (Paladin): main / secondary trees, tiers, overload, gear
## ranks, swapping the main tree, old-save migration, auto-builds.
func _talents_v2_checks() -> void:
	var p = CharacterFactory.create_character("V2Pal", "Hume", "Paladin", true)
	var t: TalentManager = p.talents
	check(t.is_v2() and TalentManager.max_tier_for("Paladin") == 8, "v2: the Paladin is on the 8-tier trees")
	for sk in ["Holy Strike", "Divine Shield", "Guardian's Vow"]:
		check(p.skills.has(sk), "v2: a new Paladin starts with %s (one skill per tree)" % sk)
	check(TalentManager.start_skills("Paladin").size() == 3, "v2: every Paladin tree names its starting skill")
	var ids: Dictionary = {}
	for b in TalentManager.branches_for("Paladin"):
		ids[b.id] = TalentManager.nodes_for("Paladin", b.id).size()
	check(ids.values().all(func(n): return n == 21), "v2: 21 nodes per Paladin tree (%s)" % str(ids))
	# level 2: the first point picks the main tree
	p.level = 2
	check(t.learn("bulwark/shield_discipline") and t.main_branch == "bulwark", "v2: the first point makes Bulwark the main tree")
	p.level = 19
	t.begin_batch()
	for k in ["bulwark/shield_discipline", "bulwark/shield_discipline", "bulwark/shield_bash", "bulwark/iron_stance", "bulwark/iron_stance"]:
		t.learn(k)
	t.end_batch()
	check(t.why_not("bulwark/bastion") == "", "v2: tier 3 opens at 5 points in the tree")
	check(t.why_not("crusader/righteous_fury").contains("level 20"), "v2: the secondary tree waits for level 20")
	p.level = 20
	check(t.learn("crusader/righteous_fury") and t.secondary_branch == "crusader", "v2: at level 20 a second tree becomes the secondary")
	check(t.why_not("sanctuary/steadfast_faith").contains("Locked"), "v2: the third tree stays locked")
	check(t.tier_requirement(8) == 20 and t.tier_requirement(6) == 14, "v2: tier gates 0/2/5/8/11/14/17/20")
	# fill the main tree and part of the secondary at level 60
	p.level = 60
	t.respec(true)
	check(t.main_branch == "bulwark" and t.secondary_branch == "" and t.spent_points() == 0, "v2: a respec keeps the main tree, frees the secondary")
	t.begin_batch()
	for b in ["bulwark", "crusader"]:
		for n in TalentManager.nodes_for("Paladin", b):
			if n.has("choice") and t.locked_by(n.key) != "":
				continue
			while t.rank(n.key) < int(n.max_rank) and t.can_learn(n.key):
				t.learn(n.key)
	t.end_batch()
	check(t.main_full(), "v2: the main tree fills with 25 points (%d spent in Bulwark)" % t.spent_in_branch("bulwark"))
	check(t.spent_in_branch("bulwark") == 25, "v2: a full main tree is 25 points")
	check(t.spent_in_branch("crusader") == 16, "v2: the secondary stops at tier 5 (16 points, has %d)" % t.spent_in_branch("crusader"))
	check(t.why_not("crusader/dawnfall").contains("tier 5"), "v2: the secondary can't reach tier 6")
	check(t.rank("crusader/dawnfall") == 0 and not p.skills.has("Dawnfall"), "v2: no tier-6 secondary skill")
	# overload: main tree only, not forks, 85% decay
	var r0: float = t.defense_mult({"with": "shield"}) if t.has_method("defense_mult") else 0.0
	check(t.why_not("bulwark/concussive_rim") != "" or t.why_not("bulwark/rebuke") != "", "v2: forks can't be overloaded")
	check(t.why_not("crusader/zeal").contains("main tree"), "v2: the secondary can't be overloaded")
	var before: int = t.available_points()
	check(t.learn("bulwark/bastion") and t.overload_rank("bulwark/bastion") == 1 and t.available_points() == before - 1, "v2: an overload point deepens Bastion past 3/3")
	check(is_equal_approx(TalentManager.decay_sum(5), (1.0 - pow(0.85, 5)) / 0.15) and TalentManager.decay_sum(200) < 6.67, "v2: overload decays 85%% per rank, never past 6.7x")
	t.learn("bulwark/wall_of_dawn")
	check(float(t.skill_mods("Wall of Dawn").get("power_pct", 0.0)) > 0.04, "v2: overloading a skill node adds power")
	var p40 = CharacterFactory.create_character("V2Low", "Hume", "Paladin", true)
	p40.level = 39
	p40.talents.begin_batch()
	for n in TalentManager.nodes_for("Paladin", "bulwark"):
		if n.has("choice") and p40.talents.locked_by(n.key) != "":
			continue
		while p40.talents.rank(n.key) < int(n.max_rank) and p40.talents.can_learn(n.key):
			p40.talents.learn(n.key)
	p40.talents.end_batch()
	check(p40.talents.main_full() and p40.talents.why_not("bulwark/bastion").contains("level 40"), "v2: overload opens at level 40")
	# gear ranks: on learned nodes, past the max, full value, not overload
	var gear_item: Equipment = null
	for it in ItemManager.get_all_equipment() if ItemManager.has_method("get_all_equipment") else []:
		if it is Equipment and it.slot in ["head", "chest", "body", "legs", "feet", "hands"]:
			gear_item = it
			break
	if gear_item == null:
		gear_item = Equipment.new({"id": "v2_test_helm", "name": "Test Helm", "type": "armor", "slot": "head", "armor_value": 1, "rarity_applied": true, "rarity": "epic"})
	gear_item.talent_affixes = [{"class": "Paladin", "node": "bulwark/tower", "ranks": 2}, {"class": "Paladin", "node": "sanctuary/devoted", "ranks": 1}]
	var vit0: float = float(t.stat_bonuses().get("vitality", 0.0))
	p.equipment["head"] = gear_item
	p.calculate_secondary_attributes()
	check(t.gear_rank("bulwark/tower") == 2 and float(t.stat_bonuses().get("vitality", 0.0)) > vit0, "v2: gear +2 Tower lifts a learned node past its max")
	check(t.gear_rank("sanctuary/devoted") == 0, "v2: gear ranks need the node learned")
	check(t.overload_rank("bulwark/tower") == 0, "v2: gear ranks aren't overload")
	p.equipment.erase("head")
	p.calculate_secondary_attributes()
	check(t.gear_rank("bulwark/tower") == 0, "v2: taking the gear off removes its ranks")
	# rolling talent affixes
	var rolled := 0
	var deep_on_rare := false
	for i in 300:
		var a: Array = TalentManager.roll_gear_talents("rare", "Paladin")
		rolled += a.size()
		for x in a:
			if int(t.node(String(x.node)).get("tier", 1)) > 5:
				deep_on_rare = true
	check(rolled > 60 and rolled < 190 and not deep_on_rare, "v2: rare gear rolls a talent ~40%% of the time, never past tier 5 (%d/300)" % rolled)
	check(TalentManager.roll_gear_talents("legendary", "Paladin").size() == 2 and TalentManager.roll_gear_talents("common", "Paladin").is_empty(), "v2: legendary rolls two talents, common none")
	var leg: Array = TalentManager.roll_gear_talents("legendary", "Paladin")
	var fork_free := true
	for i in 100:
		for x in TalentManager.roll_gear_talents("legendary", "Paladin"):
			var parts := String(x.node).split("/")
			var nd: Dictionary = TalentManager.data().nodes[String(x["class"])][parts[0]][parts[1]]
			if not TalentManager.overloadable(nd):
				fork_free = false
	check(fork_free and leg.all(func(x): return String(x["class"]) in TalentManager.v2cfg().classes), "v2: forks never roll on gear")
	gear_item.talent_affixes = leg
	var back = Equipment.new(gear_item.get_save_data())
	check(back.talent_affixes.size() == 2, "v2: talent affixes survive a save")
	check(gear_item.get_full_description().contains("(%s)" % String(leg[0]["class"])), "v2: the tooltip lists talent affixes")
	# swapping the main tree
	p.currency.add(t.swap_main_cost() + 10)
	var cost: int = t.swap_main_cost()
	check(cost == t.respec_cost() * 5, "v2: changing the main tree costs 5x a respec")
	check(t.swap_main("crusader") and t.main_branch == "crusader" and t.spent_points() == 0 and t.overload.is_empty(), "v2: swap main refunds everything")
	# saving and loading; old saves are refunded
	t.learn("crusader/righteous_fury")
	var sd: Dictionary = t.get_save_data()
	var q = CharacterFactory.create_character("V2Load", "Hume", "Paladin", true)
	q.level = 30
	q.talents.load_save_data(sd)
	check(q.talents.main_branch == "crusader" and q.talents.rank("crusader/righteous_fury") == 1, "v2: the main tree and ranks load back")
	var old = CharacterFactory.create_character("V2Old", "Hume", "Paladin", true)
	old.level = 12
	old.talents.load_save_data({"bulwark/shield_discipline": 3, "bulwark/shield_bash": 1})
	check(old.talents.spent_points() == 0 and old.talents.migrated_v2 and old.talents.main_branch == "" and not old.skills.has("Shield Bash"), "v2: an old save's points are refunded and it picks a main tree")
	check(old.skills.has("Divine Shield") and old.skills.has("Holy Strike"), "v2: a migrated Paladin keeps every starting skill")
	# auto-builds (NPCs): main, then secondary, then overload spread out
	var npc = CharacterFactory.create_character("V2Npc", "Hume", "Paladin", true)
	npc.level = 70
	AutoBattler._spend_talents(npc, 2)
	var nt: TalentManager = npc.talents
	check(nt.main_branch == "sanctuary" and nt.main_full() and nt.secondary_branch == "bulwark", "v2 auto-build: Sanctuary main, Bulwark secondary")
	check(nt.overload_points() > 0 and nt.available_points() == 0, "v2 auto-build: the rest goes to overload (%d)" % nt.overload_points())
	var spread: Array = nt.overload.values()
	check(spread.max() - spread.min() <= 1, "v2 auto-build: overload is spread evenly")
	check(npc.skills.has("Intercession") and npc.skills.has("Sanctuary"), "v2 auto-build: the main tree's skills are learned")
	# the new skills exist and work
	for sk in ["Wall of Dawn", "Dawnbreaker Charge", "Crusader's Brand", "Dawnfall", "Consecration", "Intercession"]:
		check(SkillManager.get_skill(sk) != null, "v2: skill %s exists" % sk)
	var describe: Array = TalentManager.describe_effects(t.node("bulwark/last_wall"), 1)
	check(not describe.is_empty(), "v2: new nodes describe themselves")
