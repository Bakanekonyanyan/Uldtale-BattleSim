# res://tests/smoke/combat_checks.gd
# Combat: battle rules, talents, classes, combos, buffs, statuses, defeat, enemy archetypes, unit checks for past bugs.
# Part of the smoke test (tests/battle_smoke_test.gd): each part extends the one
# before it, so every check can call the shared helpers directly.
extends "res://tests/smoke/smoke_base.gd"

func _unit_checks() -> void:
	# Reflection applied exactly once
	var a = make_player(); var d = make_player()
	a.name = "Attacker"; d.name = "Defender"
	d.apply_status_effect(Skill.StatusEffect.REFLECT, 3)
	var refl = d.status_manager.get_total_reflection()
	var hp_before = a.current_hp
	var engine = CombatEngine.new()
	var info = engine._track_reflection_damage(a, d, 100.0)
	check(a.current_hp == hp_before, "reflection prediction does not apply damage")
	d.take_damage(100.0, a)
	check(hp_before - a.current_hp == int(100 * refl) and info.amount == int(100 * refl),
		"reflection applied exactly once (%d expected %d)" % [hp_before - a.current_hp, int(100 * refl)])
	# Status damage (no attacker) must not reflect to stale last_attacker
	hp_before = a.current_hp
	d.take_damage(50.0)
	check(a.current_hp == hp_before, "attacker-less damage does not reflect to last_attacker")

	# Skill costs stay 0 for unused resource
	var any_bad := false
	for skill_name in a.skills:
		var s: Skill = a.get_skill_instance(skill_name)
		if (s.base_mp_cost == 0 and s.mp_cost != 0) or (s.base_sp_cost == 0 and s.sp_cost != 0):
			any_bad = true
	check(not any_bad and a.skills.size() > 0, "skill costs not forced to 1 when base cost is 0")

	# TurnQueue does not leak metadata, rounds advance
	var p = make_player()
	var e1 = EnemyFactory.create_enemy(1, 1, 1)
	var e2 = EnemyFactory.create_enemy(1, 1, 1)
	var q = TurnQueue.new()
	var enemies: Array[CharacterData] = [e1, e2]
	q.initialize(p, enemies)
	for i in range(7):
		q.advance()
	check(not p.has_meta("_turn_this_round"), "TurnQueue keeps round state off CharacterData")
	check(q.round_number == 3, "TurnQueue rounds advance after everyone acts (round=%d)" % q.round_number)
	e1.current_hp = 0
	check(q.current_actor() != e1 and q.queue.size() == 2, "TurnQueue drops dead combatants")

	# Breather clears status for real
	p.apply_status_effect(Skill.StatusEffect.POISON, 3)
	p.status_manager.clear_all_effects()
	check(p.status_effects.is_empty(), "status_manager.clear_all_effects clears effects")

	# BossAI phase 3 keeps its buff
	var boss = EnemyFactory.create_boss(1, 1, 0)
	var ai = BossAI.new()
	ai.initialize(boss, p, 1)
	boss.apply_debuff(Skill.AttributeTarget.STRENGTH, 5, 3)
	boss.current_hp = int(boss.max_hp * 0.2)
	ai._check_phase_transition()
	check(boss.buff_manager.has_buffs() and not boss.buff_manager.has_debuffs(),
		"BossAI phase 3 clears debuffs and keeps its new buff")

	# Enemy AI uses the enemy's own skill instances
	var e3 = EnemyFactory.create_enemy(1, 1, 1)
	var ai2 = EnemyAI.new(); ai2.initialize(e3, p, 1)
	var uses_instances := true
	for s in ai2._get_damage_skills():
		if s != e3.get_skill_instance(s.name):
			uses_instances = false
	check(uses_instances, "EnemyAI picks the enemy's own skill instances")

	# Party prep: AI picks a target from a hero list (works with 1..N heroes)
	var h1 = make_player(); var h2 = make_player(); var h3 = make_player()
	h2.current_hp = 5
	var ai3 = EnemyAI.new(); ai3.initialize(e3, [h1, h2, h3], 1)
	ai3.intelligence = 1.0
	check(ai3.choose_target() == h2, "smart enemy focuses the most wounded hero")
	h2.current_hp = 0
	var picks := {}
	ai3.intelligence = 0.0
	for i in range(30): picks[ai3.choose_target()] = true
	check(not picks.has(h2) and picks.size() == 2, "AI never targets a dead hero and spreads attacks when not focusing")
	var ai_solo = EnemyAI.new(); ai_solo.initialize(e3, func(): return [p], 1)
	var solo_action = ai_solo.decide_action()
	check(solo_action != null and (solo_action.targets.is_empty() or p in solo_action.targets or e3 in solo_action.targets),
		"single-hero behaviour unchanged (targets the player)")
	
	# Defend wears off at the start of the defender's next turn
	var ctx = BattleContext.new(); ctx.player = p; ctx.enemies = enemies
	var tsp = TurnStartProcessor.new()
	p.defend()
	tsp.context = ctx
	tsp.combat_engine = CombatEngine.new()
	check(p.is_defending, "defend sets stance")
	p.reset_defense()
	check(not p.is_defending, "reset_defense clears stance (called by TurnStartProcessor.run)")

# ------------------------------------------------------------------ phase 0 (locations, drops, carry limit, saves)

## Defeat: fee, injury, Lost & Found buy-back, Infirmary (DefeatManager, data/defeat.json)
func _defeat_checks() -> void:
	var p = CharacterFactory.create_character("D", "Hume", "Paladin", true)
	p.level = 5
	p.currency.copper = 10000
	var sword = ItemManager.create_equipment_for_floor("short_sword", 3)
	p.inventory.add_item(sword, 1)
	p.equip_item(sword)
	var hp_full = p.max_hp
	var gear_in_pack = func(id): return p.inventory.items.values().filter(func(e): return e.item is Equipment and e.item.id == id).size()
	var s = DefeatManager.apply_defeat(p, false)
	check(s.gold_lost == 1500 and p.currency.copper == 8500, "defeat costs 15%% of carried money (%d)" % s.gold_lost)
	check(s.items.size() == 1 and p.equipment["main_hand"] == null and gear_in_pack.call("short_sword") == 0, "the equipped item goes to Lost & Found (not the pack)")
	check(not s.injury.is_empty() and DefeatManager.get_injuries(p).size() == 1, "defeat inflicts an injury (%s)" % s.injury.get("name", ""))
	check(p.current_hp > 0 and p.current_hp <= p.max_hp, "you wake in town with HP")
	var price = int(DefeatManager.get_lost_found(p)[0].price)
	check(price > 0 and price == DefeatManager.buyback_price(sword), "buy-back price scales with the item (%d)" % price)
	var r = DefeatManager.buy_back(p, 0)
	check(r.ok and gear_in_pack.call("short_sword") == 1 and DefeatManager.get_lost_found(p).is_empty(), "buy back returns the item to the pack")
	var cost = DefeatManager.treatment_cost(p)
	check(DefeatManager.treat(p).ok and DefeatManager.get_injuries(p).is_empty() and p.currency.copper == 8500 - price - cost, "the Infirmary treats injuries for gold")
	# injuries apply stats and heal over expeditions; unbought gear expires
	DefeatManager.get_injuries(p).append({"id": "cracked_ribs", "remaining": 2})
	p.calculate_secondary_attributes()
	check(p.max_hp < hp_full, "Cracked Ribs lowers max HP (%d -> %d)" % [hp_full, p.max_hp])
	DefeatManager.get_lost_found(p).append({"item": SaveManager.equipment_to_save(sword), "price": 10, "expires_in": 1})
	DefeatManager.tick(p)
	check(DefeatManager.get_injuries(p)[0].remaining == 1 and DefeatManager.get_lost_found(p).is_empty(), "expeditions heal injuries and expire Lost & Found items")
	DefeatManager.tick(p)
	check(DefeatManager.get_injuries(p).is_empty() and p.max_hp == hp_full, "healed: max HP back to normal")
	var boss = CharacterFactory.create_character("D2", "Hume", "Paladin", true)
	for id in ["short_sword", "buckler"]:
		var it = ItemManager.create_equipment_for_floor(id, 1); boss.inventory.add_item(it, 1); boss.equip_item(it)
	check(DefeatManager.apply_defeat(boss, true).items.size() == 2, "boss defeats cost two items")
	# the Guild screen's Infirmary tab: clicking an injury in the list must not
	# run the bounty code (it indexed a 3-entry array with the tab number)
	DefeatManager.get_injuries(p).append({"id": "cracked_ribs", "remaining": 2})
	var guild = load("res://scenes/town/GuildScene.tscn").instantiate()
	guild.set_player(p)
	add_child(guild)
	guild._set_tab(guild.Tab.BOARD)
	guild._set_tab(guild.Tab.INFIRMARY)
	guild.bounty_list.select(0)
	guild._on_bounty_selected(0)
	check(guild.tab == guild.Tab.INFIRMARY and guild.shown.is_empty() and String(guild.details.text).contains("Infirmary") and guild.primary_button.text == "Treat all",
		"selecting an injury in the Guild Infirmary keeps the Infirmary page")
	guild._on_primary_pressed()
	check(DefeatManager.get_injuries(p).is_empty(), "Treat all from the Guild screen cures it")
	guild.queue_free()
	DefeatManager.get_injuries(p).clear()
	p.calculate_secondary_attributes()

## Enemy and boss archetypes (data/enemy_archetypes.json, EnemyArchetypes.gd)
func _archetype_checks() -> void:
	EnemyFactory.set_location("troll_caves")
	var arch_ids = EnemyArchetypes.archetypes().keys()
	var all_ok := true
	var seen := {}
	for i in range(30):
		var e = EnemyFactory.create_enemy(1, 4, 1, 0)
		var a = String(e.get_meta("archetype", ""))
		seen[a] = true
		var pools: Dictionary = EnemyArchetypes.get_archetype(a).get("skill_pools", {})
		var allowed: Array = []
		for p in pools: allowed.append_array(pools[p])
		for p in EnemyArchetypes.data().races.Troll.skills: allowed.append_array(EnemyArchetypes.data().races.Troll.skills[p])
		var rolled = e.skills.filter(func(s): return not s in e.talents.talent_skills())
		if not (a in arch_ids and e.character_class == a and rolled.size() >= 2 and rolled.all(func(s): return s in allowed)):
			all_ok = false
			print("  bad archetype enemy: ", a, " ", e.skills)
	check(all_ok, "enemies roll an archetype and skills from its pools (%s)" % ", ".join(seen.keys()))
	check(seen.has("Brute") and not seen.has("Fairy"), "Troll Caves favour Brutes")
	var e2 = EnemyFactory.create_enemy(1, 4, 1, 0)
	check(e2.talents.spent_points() == EnemyArchetypes.enemy_points(4) and e2.talents.tree() != "", "floor-4 enemies spend %d talent points in their hero branch (%s)" % [EnemyArchetypes.enemy_points(4), e2.talents.tree()])
	var shamans = 0
	for i in range(40):
		var s = EnemyFactory.create_enemy(1, 1, 1, 0)
		if s.get_meta("archetype", "") == "Shaman":
			shamans += 1
			check(s.skills.any(func(n): return s.get_skill_instance(n) and s.get_skill_instance(n).type == Skill.SkillType.HEAL), "a Shaman always has a heal")
			break
	var b = EnemyFactory.create_boss(1, 6, 0)
	var sig = String(b.get_meta("boss_signature", ""))
	var ult = String(b.get_meta("boss_ultimate", ""))
	check(b.character_class.begins_with("King (") and sig == "Avalanche Slam" and b.skills.has(sig), "a Troll boss is a King archetype with the Troll signature (%s)" % b.name)
	check(ult != "" and b.skills.has(ult), "bosses learn their branch ultimate (%s)" % ult)
	# HP triggers: signature below 60%, ultimate below 35% (each once)
	var bai = BossAI.new()
	bai.initialize(b, make_player(), 6)
	b.current_hp = int(b.max_hp * 0.5)
	var t1 = bai._try_hp_trigger(0.5)
	check(t1 != null and t1.type == BattleAction.ActionType.CHARGE and String(t1.get_meta("charge_skill", "")) == sig, "below 60% HP the boss charges its signature (a telegraph)")
	check(bai._try_hp_trigger(0.5) == null, "each HP trigger fires once")
	# the charge shows as an intent, then the signature comes out next turn
	var bctx = BattleContext.new()
	var hero_t = make_player()
	bctx.player = hero_t
	bctx.enemies.append(b)
	bctx.is_boss_battle = true
	var beng = CombatEngine.new()
	beng.initialize_multi(hero_t, bctx.enemies)
	beng.execute_action(t1)
	var bplan = EnemyTurnPlanner.new()
	bplan.initialize(bctx)
	bplan.plan_intent(b)
	check(BattleRules.describe_intent(b, bctx.intents).contains("CHARGING"), "the charge is shown as the boss's intent")
	var unleash = bplan.take_intent(b)
	check(unleash != null and unleash.skill_data and unleash.skill_data.name == sig and not b.has_meta("charging"), "next turn the boss unleashes %s" % sig)
	# a Break cancels a charge
	var bq = TurnQueue.new()
	bq.initialize(hero_t, bctx.enemies)
	var brules = BattleRules.new(bctx, bq)
	b.set_meta("charging", sig)
	brules.break_enemy(b)
	check(not b.has_meta("charging") and b.is_stunned and b.get_meta("broken", false), "breaking a charging boss cancels the charge and costs it a turn")
	b.is_stunned = false
	b.set_meta("broken", false)
	b.current_hp = int(b.max_hp * 0.3)
	var t2 = bai._try_hp_trigger(0.3)
	check(t2 != null and String(t2.get_meta("charge_skill", "")) == ult, "below 35%% the boss charges its ultimate (%s)" % ult)
	# AI role: healers mend a hurt ally
	EnemyFactory.force_archetype = "Shaman"
	var healer = EnemyFactory.create_enemy(1, 1, 1, 0)
	EnemyFactory.force_archetype = ""
	healer.set_meta("ai_role", "healer")
	healer.add_skills(["Ancestral Mending"])
	var ally = EnemyFactory.create_enemy(1, 1, 1, 0)
	ally.current_hp = int(ally.max_hp * 0.2)
	var hero = make_player()
	var ai = EnemyAI.new()
	ai.initialize(healer, hero, 1)
	ai.set_allies_source(func(): return [healer, ally])
	ai.target = hero
	var act = ai._try_heal_ally()
	check(act != null and act.skill_data.type == Skill.SkillType.HEAL and (act.targets.is_empty() or act.targets[0] == ally or act.skill_data.target == Skill.TargetType.ALL_ALLIES), "a healer-role enemy heals its wounded ally")
	EnemyFactory.set_location(LocationManager.DEFAULT_LOCATION)

## Combat rules: Break, Link, turn order, intents, elites (BattleRules.gd)
func _combat_rules_checks() -> void:
	MomentumSystem.reset_momentum()
	var hero = CharacterFactory.create_character("Rules", "Hume", "Monk", true)   # Monk hits Blunt
	EnemyFactory.set_location("fairy_circles")                                       # Fairies are weak to Blunt
	var f1 = EnemyFactory.create_enemy(1, 2, 1)
	var f2 = EnemyFactory.create_enemy(1, 2, 1)
	for f in [f1, f2]:
		f.hp_multiplier = 20.0
		f.calculate_secondary_attributes()
		f.current_hp = f.max_hp
	var ctx = BattleContext.new()
	ctx.player = hero
	ctx.enemies.append(f1); ctx.enemies.append(f2)
	var eng = CombatEngine.new()
	eng.initialize_multi(hero, ctx.enemies)
	var q = TurnQueue.new()
	q.initialize(hero, ctx.enemies)
	var rules = BattleRules.new(ctx, q)
	check(BattleRules.weaknesses(f1).has("Blunt"), "Fairies show Blunt as a weakness (%s)" % ", ".join(BattleRules.weaknesses(f1)))
	# Bestiary: weaknesses are hidden until found (only the current player's battles count)
	var prev_cur = CharacterManager.get_current_character()
	CharacterManager.current_character_resource.set_meta("current_character", hero)
	hero.town_state.erase("bestiary")
	check(Bestiary.shown_weaknesses(hero, f1).has("???") and not Bestiary.shown_weaknesses(hero, f1).has("Blunt"), "unknown weaknesses show as ??? (%s)" % str(Bestiary.shown_weaknesses(hero, f1)))
	var run = func(a: BattleAction) -> Array:
		var snap = rules.before_action(a)
		eng.execute_action(a)
		return rules.after_action(a, snap)
	var lines: Array = []
	var need = BattleRules.break_max(f1)
	var tries := 0
	while not f1.get_meta("broken", false) and tries < 12:   # attacks can miss
		tries += 1
		hero.current_sp = hero.max_sp
		lines.append_array(run.call(BattleAction.attack(hero, f1)))
	check(f1.get_meta("broken", false) and f1.is_stunned and lines.any(func(l): return l.contains("BREAK")), "%d weakness hits Break an enemy (it loses its next turn)" % need)
	check(int(BattleFormulas.rhythm().get("attack_weak_break", 1)) == 2, "a basic attack on a weakness counts double on the Break meter")
	check(lines.any(func(l): return l.contains("Weakness found")) and Bestiary.shown_weaknesses(hero, f1).has("Blunt"), "a weakness hit reveals it")
	check(Bestiary.entry(hero, "Fairy").get("studied", false) and not Bestiary.shown_weaknesses(hero, f1).has("???") and int(Bestiary.entry(hero, "Fairy").breaks) == 1,
		"a Break studies the race: all of its weaknesses are known")
	CharacterManager.current_character_resource.set_meta("current_character", prev_cur)
	check(ctx.link_gauge >= int(BattleRules.cfg().link.get("gain_per_hit", 4)) + int(BattleRules.cfg().get("break", {}).get("link_gain", 25)), "hits and Breaks fill the Link gauge (%d)" % ctx.link_gauge)
	var hp_before = f1.current_hp
	var dmg_broken = BattleFormulas.hit_damage(hero, f1, true)
	f1.set_meta("broken", false)
	var dmg_normal = BattleFormulas.hit_damage(hero, f1, true)
	check(dmg_broken > dmg_normal * 1.2, "Broken enemies take extra damage (%.0f vs %.0f)" % [dmg_broken, dmg_normal])
	f1.set_meta("broken", true)
	check(rules.on_turn_start(f1).contains("recovers") and not f1.get_meta("broken", false), "a Broken enemy recovers after its skipped turn")
	check(BattleRules.break_max(f1) == int(BattleRules.cfg().break.regular_hits) + 1, "each Break raises the threshold")
	# heroes have the same poise: enemies hitting their weakness Break them
	var old_race = hero.race
	hero.race = "Fairy"   # weak to Blunt
	var club = Skill.create_from_dict({"name": "Test Club", "description": "", "ability_type": "PHYSICAL", "type": "DAMAGE", "target": "ENEMY", "power": 5, "cooldown": 0, "duration": 0, "damage_type": "BLUNT"})
	var hlines: Array = []
	var htries := 0
	while not hero.get_meta("broken", false) and htries < 20:   # hits can miss
		htries += 1
		hero.current_hp = hero.max_hp
		f2.current_mp = f2.max_mp; f2.current_sp = f2.max_sp
		hlines.append_array(run.call(BattleAction.skill(f2, club, [hero])))
	check(hero.get_meta("broken", false) and hero.is_stunned and hlines.any(func(l): return l.contains("BREAK")),
		"%d weakness hits Break a hero too" % BattleRules.break_max(hero, true))
	var link_now = ctx.link_gauge
	check(rules.on_turn_start(hero).contains("recovers") and not hero.get_meta("broken", false), "a Broken hero recovers after the skipped turn")
	check(ctx.link_gauge == link_now, "enemies breaking a hero don't fill the party's Link")
	hero.is_stunned = false
	BattleRules.new(ctx, q)
	check(not hero.has_meta("times_broken") and not hero.has_meta("break_meter"), "hero poise resets at the next battle")
	ctx.rules = rules
	# Perfect Guard: Defend while an enemy's intent targets you
	hero.reset_defense()
	ctx.intents.clear()
	check(not rules.is_threatened(hero), "no intent on you = no Perfect Guard")
	ctx.intents[f2] = BattleAction.attack(f2, hero)
	check(rules.is_threatened(hero), "an enemy's shown attack on you readies Perfect Guard")
	var glines = run.call(BattleAction.defend(hero))
	check(hero.get_meta("perfect_guard", false) and glines.any(func(l): return l.contains("Perfect Guard")), "Defending then sets Perfect Guard")
	f2.set_meta("broken", false); f2.is_stunned = false; f2.set_meta("break_meter", 0)
	hero.set_meta("break_meter", 0)
	var guard_hits := 0
	var plines: Array = []
	while guard_hits < 12 and not plines.any(func(l): return l.contains("PERFECT GUARD")):
		guard_hits += 1
		hero.current_hp = hero.max_hp
		plines = run.call(BattleAction.skill(f2, club, [hero]))
	check(plines.any(func(l): return l.contains("PERFECT GUARD")) and int(hero.get_meta("break_meter", 0)) == 0 and int(f2.get_meta("break_meter", 0)) >= 1,
		"a guarded weakness hit gives the hero no pips and staggers the attacker")
	rules.on_turn_start(hero)
	check(not hero.has_meta("perfect_guard"), "Perfect Guard ends at the hero's next turn")
	# Wave challenges: BattleRules counts what happened
	var st = rules.battle_stats()
	check(st.breaks >= 1 and st.weak_hits >= 1 and st.guards >= 1 and st.setbacks >= 1, "battle stats count Breaks, weakness hits, guards and setbacks (%s)" % str(st))
	var breaker = {"name": "Breaker", "description": "Break 2 enemies.", "stat": "breaks", "at_least": 2}
	check(WaveChallenges.met(breaker, {"breaks": 2}) and not WaveChallenges.met(breaker, {"breaks": 1}), "at_least challenges need the count")
	check(WaveChallenges.met({"stat": "items", "at_most": 0}, {"items": 0}) and not WaveChallenges.met({"stat": "items", "at_most": 0}, {"items": 1}), "at_most challenges fail when exceeded")
	check(WaveChallenges.progress(breaker, {"breaks": 1}).ends_with("(1/2)"), "challenge progress text")
	var creward = WaveChallenges.roll_reward(3, false, ctx.enemies)
	check(int(creward.currency) == int(round(float(WaveChallenges.cfg().reward.gold_base) * RewardsManager.floor_scale(3))) and creward.size() > 2, "a met challenge rewards gold and materials (%s)" % str(creward.keys()))
	var picked := 0
	var bad := 0
	for i in range(50):
		var ch = WaveChallenges.pick(true, 1, 1)
		if not ch.is_empty():
			picked += 1
			if ch.get("id", "") in ["breaker", "together"]:
				bad += 1
	check(bad == 0, "challenges respect min_enemies / min_party")
	check(picked == 50, "boss waves always offer a challenge")
	hero.reset_defense()
	ctx.intents.clear()
	hero.race = old_race
	# ultimates wait for the Link gauge
	var ult = Skill.create_from_dict({"name": "Test Ult", "description": "", "ability_type": "PHYSICAL", "type": "DAMAGE", "target": "ENEMY", "category": "ULTIMATE", "power": 80, "cooldown": 0, "duration": 0})
	ctx.link_gauge = 10
	check(not rules.link_ok(hero, ult), "ultimates need %d Link" % rules.link_cost(ult))
	ctx.link_gauge = 60
	check(rules.link_ok(hero, ult), "with enough Link they are available")
	# Unison Strike
	ctx.link_gauge = 100
	check(rules.unison_ready(), "a full gauge readies Unison Strike")
	var hp_u = f2.current_hp
	run.call(BattleAction.unison(hero, f2))
	check(f2.current_hp < hp_u and ctx.link_gauge < 100, "Unison Strike hits and empties the gauge")
	# turn order: delay and haste
	var ox = Skill.create_from_dict({"name": "Shove", "description": "", "ability_type": "PHYSICAL", "type": "DAMAGE", "target": "ENEMY", "power": 10, "cooldown": 0, "duration": 0, "turn_delay": 2})
	var q2 = TurnQueue.new()
	var ally = CharacterFactory.create_character("Ally", "Hume", "Cleric", true)
	var mates: Array[CharacterData] = [ally]
	q2.initialize(hero, ctx.enemies, mates)
	q2.queue.clear()
	for c in [hero, f2, ally, f1]:
		q2.queue.append(c)
	q2.delay(f2, 2)
	check(q2.queue.find(f2) == 3, "a turn_delay skill knocks an enemy back in the order")
	q2.haste(f1)
	check(q2.queue[1] == f1, "haste pulls someone forward to act next")
	check(q2.upcoming(4).size() == 4, "the timeline previews the next turns")
	# elites
	EnemyFactory.set_location("the_dungeon")
	var ok_all := true
	for aff in EliteAffixes.data().affixes:
		var el = EnemyFactory.create_enemy(1, 3, 1)
		var hp0 = el.max_hp
		EliteAffixes.apply(el, aff)
		ok_all = ok_all and el.get_meta("elite_affix", "") == aff and el.max_hp > hp0 and el.name.begins_with(String(EliteAffixes.affix(aff).name))
	check(ok_all, "every elite affix applies (tougher, renamed)")
	var sh = EnemyFactory.create_enemy(1, 3, 1)
	EliteAffixes.apply(sh, "shielded")
	var b0 = int(sh.get_meta("barrier", 0))
	var hp_s = sh.current_hp
	sh.take_damage(5, hero)
	check(b0 > 0 and sh.current_hp == hp_s and int(sh.get_meta("barrier", 0)) == b0 - 5, "a Shielded elite's barrier soaks damage first")
	var sp = EnemyFactory.create_enemy(1, 3, 1)
	EliteAffixes.apply(sp, "splitting")
	ctx.enemies.append(sp)
	var hp_sp = sp.current_hp
	sp.current_hp = 0
	rules._affix_checks(sp, hp_sp)
	var spawned = rules.take_spawns()
	check(spawned.size() == 2 and spawned.all(func(c): return c.max_hp < sp.max_hp and c in ctx.enemies), "a Splitting elite splits into two smaller enemies")
	check(spawned.all(func(c): return c.race == sp.race and c.get_meta("archetype", "") == sp.get_meta("archetype", "")), "fragments share the parent's race and class (so they use its art)")
	var rg = EnemyFactory.create_enemy(1, 3, 1)
	EliteAffixes.apply(rg, "enraged")
	var dm = rg.damage_multiplier
	rg.current_hp = int(rg.max_hp * 0.4)
	rules._affix_checks(rg, rg.max_hp)
	check(rg.damage_multiplier > dm, "a Raging elite hits harder below half HP")
	# intents: a planned action is what the enemy does
	var ictx = BattleContext.new()
	ictx.player = hero
	var foe = EnemyFactory.create_enemy(1, 1, 1)
	ictx.enemies.append(foe)
	var plan = EnemyTurnPlanner.new()
	plan.initialize(ictx)
	plan.plan_intent(foe)
	var shown = ictx.intents.get(foe)
	check(shown is BattleAction and BattleRules.describe_intent(foe, ictx.intents) != "", "each enemy shows its next action (%s)" % BattleRules.describe_intent(foe, ictx.intents))
	check(plan.take_intent(foe) == shown, "on its turn the enemy does what its intent showed")
	EnemyFactory.set_location(LocationManager.DEFAULT_LOCATION)

## Talent trees (data/talents.json, TalentManager.gd)
func _talent_checks() -> void:
	# skills charge every cost they list
	var sam0 = CharacterFactory.create_character("C", "Hume", "Samurai", true)
	var iaido0 = sam0.get_skill_instance("Iaido")
	var dummy0 = make_player(); dummy0.vitality += 200; dummy0.calculate_secondary_attributes(); dummy0.current_hp = dummy0.max_hp
	var mp0 = sam0.current_mp; var sp0 = sam0.current_sp
	CombatEngine.new().execute_action(BattleAction.skill(sam0, iaido0, [dummy0]))
	check(sam0.current_mp == mp0 - iaido0.mp_cost_for(sam0) and sam0.current_sp == sp0 - iaido0.sp_cost_for(sam0) and iaido0.mp_cost > 0 and iaido0.sp_cost > 0,
		"Iaido charges both MP (%d) and SP (%d)" % [iaido0.mp_cost_for(sam0), iaido0.sp_cost_for(sam0)])
	check(iaido0.mp_cost_for(sam0) > iaido0.mp_cost, "heroes pay the combat rhythm's price for skills (%d vs listed %d)" % [iaido0.mp_cost_for(sam0), iaido0.mp_cost])
	sam0.current_mp = 0
	check(not iaido0.can_afford(sam0), "a skill can't be used without its secondary resource")

	var p = CharacterFactory.create_character("T", "Hume", "Paladin", true)
	p.currency.copper = 100000
	var t: TalentManager = p.talents
	check(t.total_points() == 0 and not t.can_learn("bulwark/shield_discipline"), "level 1: no talent points")
	var v2_rookie := TalentManager.is_v2_class("Paladin")   # v2 trees: every tree's starting skill at level 1
	check(p.skills.size() == (3 if v2_rookie else 1), "a rookie knows %s (%s)" % ["a skill per tree" if v2_rookie else "one class skill", ", ".join(p.skills)])
	p.level_up(); p.level_up()
	check(p.skills.size() == (3 if v2_rookie else 2), "the second class skill comes at level 3 (or already known on v2 trees)")
	p.level = 6
	p.learn_class_skills()
	check(p.skills.size() == 3, "the third at level 6")
	check(t.total_points() == 5, "1 point per level from level 2 (L6 = 5)")
	check(not t.can_learn("bulwark/shield_bash"), "tier 2 locked until 2 points are in the branch")
	var tough_before = p.toughness
	check(t.learn("bulwark/shield_discipline") and t.learn("bulwark/shield_discipline"), "learn a passive twice")
	check(is_equal_approx(p.toughness, tough_before + 6.0), "Shield Discipline: +3 toughness per rank (%.1f -> %.1f)" % [tough_before, p.toughness])
	check(t.learn("bulwark/shield_bash") and "Shield Bash" in p.skills and "Shield Bash" in p.get_battle_skills(), "tier-2 node unlocks Shield Bash and equips it")
	check("Holy Strike" in p.get_battle_skills() and p.get_battle_skills().size() == 4, "starting skills stay equipped alongside it")
	check(not t.can_learn("bulwark/aegis_of_dawn"), "ultimate needs 8 points in the branch")
	
	# defense with a shield
	var dummy = make_player()
	var plain = BattleFormulas.hit_damage(dummy, p, true)
	p.equipment["off_hand"] = Equipment.new(ItemManager.get_equipment_template("buckler").duplicate(true))
	check(BattleFormulas.hit_damage(dummy, p, true) < plain, "Shield Discipline reduces damage taken with a shield")
	
	# skill upgrade: Samurai Iai Mastery adds Iaido power
	var sam = CharacterFactory.create_character("S", "Hume", "Samurai", true)
	sam.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	sam.level = 10
	var iaido_before = sam.get_skill_instance("Iaido").power
	for k in ["iai/swift_draw", "iai/swift_draw", "iai/swift_draw", "iai/flash_draw", "iai/iai_mastery"]:
		sam.talents.learn(k)
	check(sam.get_skill_instance("Iaido").power == iaido_before + 10, "Iai Mastery: Iaido +10 power (%d -> %d)" % [iaido_before, sam.get_skill_instance("Iaido").power])
	
	# loadout cap and respec
	sam.set_equipped_skills(sam.skills + ["Nonexistent"])
	check(sam.get_loadout_skills().size() <= TalentManager.loadout_size(), "loadout capped at %d skills" % TalentManager.loadout_size())
	var gold = sam.currency.copper
	sam.currency.copper = 5000
	check(sam.talents.respec() and sam.talents.spent_points() == 0 and not "Flash Draw" in sam.skills and sam.get_skill_instance("Iaido").power == iaido_before,
		"respec refunds points, removes talent skills and upgrades")
	check(sam.currency.copper == 5000 - sam.talents.respec_cost(), "respec costs %d copper at level 10" % sam.talents.respec_cost())
	
	# lifesteal + combo bonus + hp cost
	var zerk = CharacterFactory.create_character("B", "Hume", "Berserker", true)
	zerk.level = 5
	for i in 3: zerk.talents.learn("bloodlust/thirst")
	zerk.current_hp = int(zerk.max_hp * 0.5)
	var hp0 = zerk.current_hp
	var foe = make_player(); foe.vitality += 200; foe.calculate_secondary_attributes(); foe.current_hp = foe.max_hp
	zerk.accuracy = 10.0; zerk.critical_hit_rate = 0.0; foe.dodge = 0.0
	CombatEngine.new()._execute_attack(BattleAction.attack(zerk, foe))
	check(zerk.current_hp > hp0, "Thirst: basic attacks heal the Berserker (%d -> %d)" % [hp0, zerk.current_hp])
	var nec = CharacterFactory.create_character("N", "Hume", "Necromancer", true)
	nec.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	nec.level = 8
	for k in ["curses/malediction", "curses/malediction", "curses/crippling_hex", "curses/malediction", "curses/lingering_curse", "curses/lingering_curse", "curses/blight_mastery"]:
		nec.talents.learn(k)
	foe.apply_status_effect(Skill.StatusEffect.POISON, 3)
	var c = Combos.preview(nec, nec.get_skill_instance("Dark Bolt"), foe)
	check(c.get("name", "") == "Blight" and c.multiplier > 1.5, "Blight Mastery raises Blight above x1.5 (%.2f)" % c.get("multiplier", 0))
	for k in ["binder/dark_pact", "binder/dark_pact"]:
		nec.talents.learn(k)
	check("Crippling Hex" in nec.skills, "reused skill unlocked by a talent (Crippling Hex)")
	
	# every class: 3 branches x 5 tiers, every skill node's skill exists
	var ok := true
	for cls in TalentManager.data().get("nodes", {}):
		var branches = TalentManager.branches_for(cls)
		if branches.size() != 3:
			ok = false
		for b in branches:
			for n in TalentManager.nodes_for(cls, b.id):
				if n.has("skill") and SkillManager.get_skill(n.skill) == null:
					ok = false
					print("  missing skill ", n.skill)
	check(ok, "12 classes x 3 branches, every talent skill exists")

## Class depth: forks (choose one of two), skill/ultimate mutations, attribute thresholds.
func _class_depth_checks() -> void:
	# every branch: a tier-3 skill mutation pair, a tier-4 passive pair, an ultimate mutation pair
	var shape_ok := true
	for cls in TalentManager.data().get("nodes", {}):
		for b in TalentManager.branches_for(cls):
			var nodes = TalentManager.nodes_for(cls, b.id)
			for ch in (["mut2", "t4", "mut4", "cap7", "mutS", "mut8"] if TalentManager.is_v2_class(cls) else ["mut2", "t4", "mut5"]):
				if nodes.filter(func(n): return n.get("choice", "") == ch).size() != 2:
					shape_ok = false
					print("  bad fork ", cls, "/", b.id, " ", ch)
	check(shape_ok, "every branch has three forks of two options (skill mutation, passive, ultimate mutation)")
	# a fork locks the other option; respec frees it
	var sam = CharacterFactory.create_character("S", "Hume", "Samurai", true)
	sam.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	sam.level = 20
	sam.currency.copper = 100000
	for k in ["iai/swift_draw", "iai/swift_draw", "iai/swift_draw", "iai/flash_draw"]:
		sam.talents.learn(k)
	var fd0: Skill = sam.get_skill_instance("Flash Draw")
	var p0 = fd0.power
	check(fd0.target == Skill.TargetType.ENEMY, "Flash Draw starts single-target")
	check(sam.talents.learn("iai/crescent_draw"), "learn the Crescent Draw mutation")
	var fd: Skill = sam.get_skill_instance("Flash Draw")
	check(fd.target == Skill.TargetType.ALL_ENEMIES and fd.power < p0 and "Crescent Draw" in fd.mutation_names(),
		"Crescent Draw: Flash Draw hits every foe at reduced power (%d -> %d)" % [p0, fd.power])
	check(sam.talents.why_not("iai/sheathed_thunder").begins_with("Locked"), "the other mutation is locked: %s" % sam.talents.why_not("iai/sheathed_thunder"))
	sam.talents.respec()
	check(sam.talents.locked_by("iai/sheathed_thunder") == "" and not "Flash Draw" in sam.skills, "respec frees the fork")
	for k in ["iai/swift_draw", "iai/swift_draw", "iai/swift_draw", "iai/flash_draw", "iai/sheathed_thunder"]:
		sam.talents.learn(k)
	fd = sam.get_skill_instance("Flash Draw")
	check(fd.target == Skill.TargetType.ENEMY and fd.power > p0, "Sheathed Thunder: one heavier cut instead (%d -> %d)" % [p0, fd.power])
	# after-use: Rebuke gives the Paladin Reflect after a Shield Bash
	var pal = CharacterFactory.create_character("P", "Hume", "Paladin", true)
	pal.level = 20
	for k in ["bulwark/shield_discipline", "bulwark/shield_discipline", "bulwark/shield_discipline", "bulwark/shield_bash", "bulwark/iron_stance", "bulwark/rebuke"]:
		pal.talents.learn(k)
	var foe = make_player()
	foe.is_player = false
	pal.get_skill_instance("Shield Bash").use(pal, [foe])
	check(pal.status_manager.has_effect(Skill.StatusEffect.REFLECT), "Rebuke: Shield Bash leaves the Paladin reflecting blows")
	# requires: a mutation needs its skill
	var pal2 = CharacterFactory.create_character("P", "Hume", "Paladin", true)
	pal2.level = 20
	check(pal2.talents.why_not("bulwark/rebuke") != "", "mutations need their skill and the branch's points")
	# heals now apply their listed statuses (Dawn's Embrace: Regeneration)
	var ally = make_player()
	ally.current_hp = 1
	SkillManager.get_skill("Dawn's Embrace").duplicate().use(pal, [ally])
	check(ally.status_manager.has_effect(Skill.StatusEffect.REGENERATION), "healing skills apply their statuses (Dawn's Embrace regenerates)")
	# NPC builds follow temperament
	var nodes = TalentManager.nodes_for("Paladin", "bulwark")
	var ult_fork := "mut8" if TalentManager.is_v2_class("Paladin") else "mut5"
	var bold = AutoBattler.fork_pick(nodes, ult_fork, {"id": 1, "traits": ["reckless", "ambitious"]})
	var careful = AutoBattler.fork_pick(nodes, ult_fork, {"id": 1, "traits": ["kind", "loyal"]})
	check(bold.ends_with("unyielding_dawn") and careful.ends_with("dawn_bulwark"), "the bold keep the Aegis; the careful spread it to the party (%s / %s)" % [bold, careful])
	var hero = AutoBattler.build_hero({"name": "N", "race": "Hume", "cls": "Paladin", "level": 40, "branch": 0, "gear_floor": 5, "traits": ["kind"]})
	var forks_taken = hero.talents.ranks.keys().filter(func(k): return hero.talents.node(k).has("choice"))
	check(forks_taken.size() >= 3 and forks_taken.all(func(k): return hero.talents.locked_by(k) == ""), "NPC builds take one option per fork (%d forks)" % forks_taken.size())
	# attribute thresholds
	var agi = CharacterFactory.create_character("A", "Hume", "Shinobi", true)
	var d0 = agi.dodge
	agi.agility = 40
	agi.calculate_secondary_attributes()
	check("fleetfoot" in agi.talents.thresholds_on and agi.dodge > d0, "Agility 40: Fleetfoot switches on (dodge %.3f -> %.3f)" % [d0, agi.dodge])
	agi.agility = 10
	agi.calculate_secondary_attributes()
	check(not "fleetfoot" in agi.talents.thresholds_on, "and off again below the threshold")
	var enemy = CharacterFactory.create_character("E", "Hume", "Shinobi", true)
	enemy.is_player = false
	enemy.agility = 200
	enemy.calculate_secondary_attributes()
	check(enemy.talents == null or enemy.talents.thresholds_on.is_empty(), "enemies don't get attribute passives")

## Weapon arts (family proficiency) and armour training (penalties, rank-up points).
## Class reworks (docs: Class rework plan): each class does its category's job.
func _class_rework_checks() -> void:
	# --- Paladin: a Warden that protects, never heals
	var pal = CharacterFactory.create_character("P", "Hume", "Paladin", true)
	pal.level = 10
	pal.learn_class_skills()
	check("Guardian's Vow" in pal.skills and not "Aura of Vitality" in pal.skills, "the Paladin starts with Guardian's Vow, not a regeneration aura")
	var heals := 0
	for b in TalentManager.branches_for("Paladin"):
		for n in TalentManager.nodes_for("Paladin", String(b.id)):
			for e in n.get("effects", []):
				if String(e.get("type", "")) in ["heal_bonus", "regen", "lifesteal"]:
					heals += 1
			var sn = String(n.get("skill", ""))
			if sn != "" and SkillManager.get_skill(sn) and SkillManager.get_skill(sn).type in [Skill.SkillType.HEAL, Skill.SkillType.REVIVE]:
				heals += 1
	check(heals == 0, "no Paladin talent heals (%d found)" % heals)
	# Guardian's Vow: the Paladin takes half the blow
	var ally = make_player()
	ally.max_hp = 1000
	ally.current_hp = 1000
	pal.max_hp = 1000
	pal.current_hp = 1000
	var foe = make_player()
	foe.is_player = false
	pal.get_skill_instance("Guardian's Vow").use(pal, [ally])
	ally.take_damage(100, foe)
	check(ally.current_hp == 950 and pal.current_hp == 950, "Guardian's Vow: half the blow falls on the Paladin (ally %d, Paladin %d)" % [ally.current_hp, pal.current_hp])
	for i in 3:
		SkillSpecials.on_turn_start(pal)
	ally.take_damage(100, foe)
	check(ally.current_hp == 850, "the vow ends after its turns")
	# Sacred Ward soaks; Searing Ward burns the breaker
	pal.level = 30
	for k in ["sanctuary/steadfast_faith", "sanctuary/steadfast_faith", "sanctuary/steadfast_faith", "sanctuary/sacred_ward", "sanctuary/devoted", "sanctuary/searing_ward"]:
		pal.talents.learn(k)
	var ward = pal.get_skill_instance("Sacred Ward")
	check(ward != null and ward.special.get("burn", false), "Searing Ward mutates Sacred Ward")
	var hp0 = ally.current_hp
	ward.use(pal, [ally])
	var barrier = int(ally.get_meta("barrier", 0))
	check(barrier == int(round(pal.max_hp * ward.power / 100.0)) and barrier > 0, "Sacred Ward: a barrier of %d" % barrier)
	ally.take_damage(barrier + 10, foe)
	check(ally.current_hp == hp0 - 10 and foe.status_manager.has_effect(Skill.StatusEffect.BURN), "the ward soaks the blow, and whoever breaks it burns")
	# Sanctuary: no one falls
	var sanc = SkillManager.get_skill("Sanctuary").duplicate()
	sanc.use(pal, [ally])
	ally.take_damage(99999, foe)
	check(ally.current_hp == 1, "Sanctuary: an ally can't drop below 1 HP")
	SkillSpecials.on_turn_start(ally)
	SkillSpecials.on_turn_start(ally)
	ally.take_damage(99999, foe)
	check(not ally.is_alive(), "and the holy ground fades after its turns")
	SkillSpecials.clear(ally)
	# Martyr's Resolve softens what the Paladin takes while guarding
	var pal2 = CharacterFactory.create_character("P2", "Hume", "Paladin", true)
	pal2.level = 30
	for k in ["sanctuary/steadfast_faith", "sanctuary/steadfast_faith", "sanctuary/steadfast_faith", "sanctuary/sacred_ward", "sanctuary/devoted", "sanctuary/devoted", "sanctuary/warding_light", "sanctuary/warding_light", "sanctuary/martyrs_resolve", "sanctuary/martyrs_resolve"]:
		pal2.talents.learn(k)
	check(pal2.talents.rank("sanctuary/martyrs_resolve") == 2, "Martyr's Resolve learned")
	var ally2 = make_player()
	ally2.max_hp = 1000
	ally2.current_hp = 1000
	pal2.max_hp = 1000
	pal2.current_hp = 1000
	pal2.get_skill_instance("Guardian's Vow").use(pal2, [ally2])
	ally2.take_damage(100, foe)
	check(pal2.current_hp > 950 and ally2.current_hp == 950, "Martyr's Resolve: the Paladin takes less of the shared blow (%d)" % pal2.current_hp)
	# old saves: retired skills go, new starting skills arrive
	var old = CharacterFactory.create_character("Old", "Hume", "Paladin", true)
	old.level = 10
	old.add_skills(["Aura of Vitality", "Lay on Hands"])
	old.talents.load_save_data({"devotion/faithful": 2})
	check(not "Aura of Vitality" in old.skills and not "Lay on Hands" in old.skills and "Guardian's Vow" in old.skills and old.talents.spent_points() == 0,
		"old Paladin saves lose the healing skills, get Guardian's Vow, and their Devotion points come back")

func _arts_and_armor_checks() -> void:
	# a Samurai who keeps using a katana earns the signature art, then the generic ones
	var sam = CharacterFactory.create_character("S", "Hume", "Samurai", true)
	var kat = ItemManager.create_equipment_for_floor("katana", 1)
	sam.inventory.add_item(kat, 1)
	sam.equip_item(kat)
	check(WeaponArts.family_of("great_katana") == "katana" and WeaponArts.held_families(sam) == ["katana"], "katanas form one weapon family")
	var learned: Array = []
	for i in range(60):
		var m = sam.proficiency_manager.use_weapon("katana")
		if m.contains("art"):
			learned.append(m)
	check(sam.skills.has("Moonlit Draw") and sam.skills.has("Iai Slash") and not sam.skills.has("Swallow Cut"), "katana use earns Moonlit Draw (signature) and Iai Slash; Swallow Cut needs more (%d messages)" % learned.size())
	var md: Skill = sam.get_skill_instance("Moonlit Draw")
	sam.current_sp = sam.max_sp
	check(md.can_afford(sam), "an art is usable with its weapon in hand")
	sam.unequip_item("main_hand")
	check(not md.can_afford(sam), "and not without it")
	# signatures: one per class, several for the Myrmidon
	check(WeaponArts.signature_families("Samurai").size() == 1 and WeaponArts.signature_families("Myrmidon").size() >= 4, "one signature art per class; the Myrmidon masters several (%d)" % WeaponArts.signature_families("Myrmidon").size())
	# any class can train any weapon (generic arts), but only its own signature
	var mage = CharacterFactory.create_character("E", "Hume", "Elementalist", true)
	for i in range(60):
		mage.proficiency_manager.use_weapon("katana")
	check(mage.skills.has("Iai Slash") and not mage.skills.has("Moonlit Draw"), "an Elementalist can learn katana arts, not the Samurai's signature")
	# armour training: anyone can wear plate, untrained pieces cost accuracy, dodge, SP
	var el = CharacterFactory.create_character("E2", "Hume", "Elementalist", true)
	el.calculate_secondary_attributes()
	var acc0 = el.accuracy
	var dodge0 = el.dodge
	var plate = ItemManager.create_equipment_for_floor("plate_armor", 1)
	check(plate.can_equip(el), "an Elementalist can put on plate")
	el.inventory.add_item(plate, 1)
	el.equip_item(plate)
	check(el.accuracy < acc0 and el.armor_sp_mult > 1.0 and ArmorTraining.penalties(el).pieces == 1, "untrained plate: accuracy %.3f -> %.3f, SP costs x%.2f" % [acc0, el.accuracy, el.armor_sp_mult])
	var pal = CharacterFactory.create_character("P", "Hume", "Paladin", true)
	var pp = ItemManager.create_equipment_for_floor("plate_armor", 1)
	pal.inventory.add_item(pp, 1)
	pal.equip_item(pp)
	check(ArmorTraining.penalties(pal).pieces == 0 and ArmorTraining.shield_trained(pal), "a Paladin is trained in plate and shields")
	# promotions grant training points
	el.currency.copper = 0
	ArmorTraining.grant_point(el)
	check(ArmorTraining.options(el).size() == 2 and ArmorTraining.train(el, "heavier") != "" and ArmorTraining.trained_weight(el) == "leather", "a promotion's point trains the next weight (cloth -> leather)")
	check(ArmorTraining.train(el, "shield") == "", "no points left, no more training")
	var sp_skill: Skill = null
	for sn in el.skills:
		var s: Skill = el.get_skill_instance(sn)
		if s and s.sp_cost > 0:
			sp_skill = s
	if sp_skill:
		check(sp_skill.sp_cost_for(el) > sp_skill.sp_cost, "untrained armour makes SP skills cost more")
	# enemies don't care
	var foe = make_player()
	foe.is_player = false
	check(ArmorTraining.penalties(foe).pieces == 0, "enemies have no armour penalties")
	# NPC adventurers get arts for what they hold
	var npc = AutoBattler.build_hero({"name": "N", "race": "Hume", "cls": "Samurai", "level": 20, "gear_floor": 5})
	check(npc.skills.has("Moonlit Draw") or not "katana" in WeaponArts.held_families(npc), "NPC Samurai with a katana have their signature art")

## Classes follow their philosophies (docs/lore/CLASS_PHILOSOPHIES.md)
func _philosophy_checks() -> void:
	var monk = CharacterFactory.create_character("M", "Hume", "Monk", true)
	monk.level = 6
	monk.learn_class_skills()
	check("Tiger Claw" in monk.skills and "Crane Stance" in monk.skills and "Mantis Strike" in monk.skills, "Monk has animal-style skills")
	
	# weapon_bonus: Berserker Cleave x1.25 with a two-hander
	var zerk = CharacterFactory.create_character("B", "Hume", "Berserker", true)
	var cleave = zerk.get_skill_instance("Cleave")
	check(is_equal_approx(cleave.weapon_multiplier(zerk), 1.0), "Cleave: no bonus unarmed")
	var axe = Equipment.new(ItemManager.get_equipment_template("great_axe").duplicate(true))
	zerk.equipment["main_hand"] = axe
	check(is_equal_approx(cleave.weapon_multiplier(zerk), 1.25), "Cleave: x1.25 with a great axe (two-handed)")
	var pal = CharacterFactory.create_character("P", "Hume", "Paladin", true)
	pal.equipment["off_hand"] = Equipment.new(ItemManager.get_equipment_template("buckler").duplicate(true))
	check(is_equal_approx(pal.get_skill_instance("Holy Strike").weapon_multiplier(pal), 1.2), "Holy Strike: x1.2 with a shield")
	
	# off-hand sources' spell_power is applied
	var necro = CharacterFactory.create_character("N", "Hume", "Necromancer", true)
	var sp_before = necro.spell_power
	var tome = Equipment.new(ItemManager.get_equipment_template("tome").duplicate(true))
	necro.equipment["off_hand"] = tome
	necro.calculate_secondary_attributes()
	check(necro.spell_power >= sp_before + tome.spell_power_bonus - 0.01 and tome.spell_power_bonus > 0, "tome spell power applies (%.0f -> %.0f)" % [sp_before, necro.spell_power])
	
	# Cleric wears mail, not plate
	var cleric = CharacterFactory.create_character("C", "Hume", "Cleric", true)
	var mail_ok := false
	var plate_ok := false
	for id in ItemManager.armors:
		var t = ItemManager.get_equipment_template(id)
		if t.type == "mail" and cleric.character_class in t.class_restriction: mail_ok = true
		if t.type == "plate" and cleric.character_class in t.class_restriction: plate_ok = true
	check(mail_ok and not plate_ok, "Cleric: mail yes, plate no")
	
	# every class can use at least two main-hand weapon types
	var classes = JSON.parse_string(FileAccess.open("res://data/classes.json", FileAccess.READ).get_as_text())["playable"]
	var all_ok := true
	for cls in classes:
		var count := 0
		for id in ItemManager.weapons:
			var t = ItemManager.get_equipment_template(id)
			if t.slot == "main_hand" and cls in t.class_restriction: count += 1
		if count < 2:
			all_ok = false
			print("  %s can only use %d weapon types" % [cls, count])
	check(all_ok, "every class can use 2+ weapon types")
	
	# preferred weapons bias drops: Paladin mostly sword and board
	var sword_board := 0
	for i in 200:
		var id = ClassEquipmentBias.get_biased_equipment_id("Paladin", "weapons")
		if id in ["short_sword", "mace", "buckler", "great_shield"]: sword_board += 1
	check(sword_board > 90, "Paladin weapon drops lean sword and board (%d/200)" % sword_board)

## Water element, status elements, Soaked combos, the four new classes
func _element_and_class_checks() -> void:
	check(ElementalDamage.Element.has("WATER") and Skill.ElementType.has("WATER"), "Water element exists")
	var jutsu = SkillManager.get_skill("Water Dragon Jutsu")
	check(jutsu != null and Skill.ElementType.WATER in jutsu.elements, "Water Dragon Jutsu is a Water skill")
	var bushido = SkillManager.get_skill("Bushido")
	check(bushido != null and bushido.elements.is_empty(), "Bushido has no element")
	
	# Conduction: Soaked + Lightning; Water Dragon Jutsu (debuff) always soaks
	var ninja = CharacterFactory.create_character("N", "Hume", "Shinobi", true)
	var dummy = make_player(); dummy.name = "Dummy"
	dummy.vitality += 300; dummy.calculate_secondary_attributes(); dummy.current_hp = dummy.max_hp
	ninja.get_skill_instance("Water Dragon Jutsu").use(ninja, [dummy])
	check(dummy.status_manager.has_effect(Skill.StatusEffect.SOAKED), "Water Dragon Jutsu soaks the target")
	var kunai = ninja.get_skill_instance("Lightning Kunai")
	check(Combos.preview(ninja, kunai, dummy).get("name", "") == "Conduction", "Lightning Kunai on a soaked target = Conduction")
	
	# Status ticks use the status's element: Poison is Earth
	var earthy = make_player(); earthy.name = "Earthy"
	var plain = make_player(); plain.name = "Plain"
	earthy.add_temp_elemental_resistance(ElementalDamage.Element.EARTH, 0.5)
	for c in [earthy, plain]:
		c.vitality += 200; c.calculate_secondary_attributes(); c.current_hp = c.max_hp
		c.apply_status_effect(Skill.StatusEffect.POISON, 3)
	var hp_e = earthy.current_hp; var hp_p = plain.current_hp
	earthy.status_manager.update_effects(); plain.status_manager.update_effects()
	var lost_e = hp_e - earthy.current_hp; var lost_p = hp_p - plain.current_hp
	check(lost_p > 0 and abs(float(lost_e) / lost_p - 0.5) < 0.05, "Poison ticks are Earth: 50%% Earth resist halves them (%d vs %d)" % [lost_e, lost_p])
	
	# the four new classes
	for cls in ["Berserker", "Shinobi", "Kannagi", "Beastmaster"]:
		var c = CharacterFactory.create_character("T", "Hume", cls, true)
		c.level = 6
		c.learn_class_skills()
		var ok = c != null and c.skills.size() >= 3   # Kannagi also starts with Spirit Recall
		for sn in (c.skills if c else []):
			ok = ok and c.get_skill_instance(sn) != null
		check(ok and c.attack_power > 0 and c.spell_power > 0, "%s: created with working starting skills" % cls)
		check(not c.proficiency_manager.get_available_weapon_types().is_empty(), "%s: can use some weapons" % cls)

## Set-up / payoff combos (data/combos.json, scripts/resources/Combos.gd)
func _combo_checks() -> void:
	check(Combos.all().size() >= 7, "combos load (%d)" % Combos.all().size())
	var spear_data = {"name": "T", "description": "", "ability_type": "MAGICAL", "type": "DAMAGE", "target": "ENEMY",
		"element": ["FIRE", "ICE"], "power": 10, "cooldown": 0, "duration": 0}
	var spear = Skill.create_from_dict(spear_data)
	check(spear.elements.size() == 2, "a skill's element list is read (was ignored)")
	
	# deterministic attacker/target: always hit, never crit, never dodge
	var make_pair = func():
		var a = make_player(); var d = make_player()
		a.name = "Striker"; d.name = "Target"
		for c in [a, d]:
			c.equipment["main_hand"] = null
			c.calculate_secondary_attributes()
		a.accuracy = 10.0; a.critical_hit_rate = 0.0; d.dodge = 0.0
		d.vitality += 300; d.calculate_secondary_attributes(); d.current_hp = d.max_hp; d.dodge = 0.0
		return [a, d]
	var smash = Skill.create_from_dict({"name": "Smash Test", "description": "", "ability_type": "PHYSICAL", "type": "DAMAGE",
		"target": "ENEMY", "damage_type": "BLUNT", "power": 30, "cooldown": 0, "duration": 0})
	var pair = make_pair.call()
	var plain = smash.use(pair[0], [pair[1]]).damage
	pair = make_pair.call()
	pair[1].apply_status_effect(Skill.StatusEffect.FREEZE, 3)
	pair[0].accuracy = 10.0; pair[0].critical_hit_rate = 0.0; pair[1].dodge = 0.0
	var res = smash.use(pair[0], [pair[1]])
	check(abs(float(res.damage) - plain * 1.5) <= 1.0, "Shatter: Blunt hit on a frozen target x1.5 (%d vs %d)" % [res.damage, plain])
	check("Shatter" in res.message, "combo shows in the combat log")
	check(not pair[1].status_manager.has_effect(Skill.StatusEffect.FREEZE), "the combo consumes Freeze")
	
	pair = make_pair.call()
	pair[1].apply_status_effect(Skill.StatusEffect.BLEED, 3)
	var fireball = Skill.create_from_dict({"name": "Fire Test", "description": "", "ability_type": "MAGICAL", "type": "DAMAGE",
		"target": "ENEMY", "elements": ["FIRE"], "power": 30, "cooldown": 0, "duration": 0})
	check(Combos.preview(pair[0], fireball, pair[1]).is_empty(), "no combo when the payoff doesn't match (Fire on Bleed)")
	check(Combos.preview(pair[0], smash, pair[1]).is_empty(), "Blunt is not an Open Wound payoff")
	var dagger = Equipment.new(ItemManager.get_equipment_template("dagger").duplicate(true))
	pair[0].equipment["main_hand"] = dagger
	check(Combos.find(pair[1], Combos.hit_from_attack(pair[0])).get("name", "") == "Open Wound", "basic attack with a dagger pays off Bleed")
	
	# basic attack through the combat engine: Sucker Punch on a confused target
	pair = make_pair.call()
	pair[1].apply_status_effect(Skill.StatusEffect.CONFUSED, 3)
	pair[0].accuracy = 10.0; pair[0].critical_hit_rate = 0.0; pair[1].dodge = 0.0
	var engine = CombatEngine.new()
	var r = engine._execute_attack(BattleAction.attack(pair[0], pair[1]))
	check("Sucker Punch" in r.message and not pair[1].status_manager.has_effect(Skill.StatusEffect.CONFUSED), "basic attack triggers and consumes Sucker Punch")
	
	# enemy AI spots the combo (players = enemies)
	var shaman = CharacterData.new()
	shaman.name = "Shaman"
	shaman.add_skills(["Lightning Bolt"])
	shaman.current_mp = 999; shaman.current_sp = 999
	var hero = make_player()
	hero.apply_status_effect(Skill.StatusEffect.SHOCK, 3)
	var ai = EnemyAI.new()
	ai.initialize(shaman, [hero], 1)
	ai.target = hero
	var act = ai._try_combo()
	check(act != null and act.skill_data != null and act.skill_data.name == "Lightning Bolt", "enemy AI uses Lightning Bolt on a shocked hero (Overload)")

func _buff_checks() -> void:
	var p = make_player()
	var clarity: Skill = SkillManager.get_skill("Arcane Clarity").duplicate()
	clarity.use(p, [p])
	var int_buff = p.buff_manager.buffs.get(Skill.AttributeTarget.INTELLIGENCE, {})
	var expected = max(1, int(round(p.intelligence * clarity.power * BattleFormulas.BUFF_PERCENT_PER_POWER)))
	check(int_buff.get("value", 0) == expected, "buff size = power x %.1f%% of base stat (+%d INT)" % [BattleFormulas.BUFF_PERCENT_PER_POWER * 100, expected])
	check(int_buff.get("duration", 0) == clarity.duration + BattleFormulas.BUFF_DURATION_BONUS, "buff duration covers the full listed turns")
	# Each owner turn ticks durations first, then acts: a duration-N buff must
	# still be active when acting on each of the next N turns, then expire.
	var active_turns := 0
	for turn in range(clarity.duration):
		p.buff_manager.update_buffs_and_debuffs()
		if p.buff_manager.buffs.has(Skill.AttributeTarget.INTELLIGENCE): active_turns += 1
	p.buff_manager.update_buffs_and_debuffs()
	check(active_turns == clarity.duration and not p.buff_manager.buffs.has(Skill.AttributeTarget.INTELLIGENCE),
		"a %d-turn buff boosts exactly %d of the owner's turns" % [clarity.duration, active_turns])
	
	var foe = EnemyFactory.create_enemy(1, 1, 1)
	var curse: Skill = SkillManager.get_skill("Curse of Weakness").duplicate()
	var hp_before = foe.current_hp
	var r = curse.use(p, [foe])
	check(foe.current_hp < hp_before and r.damage > 0 and foe.buff_manager.has_debuffs(), "debuff skills also land a hit (%d dmg) and debuff" % r.damage)

# ------------------------------------------------------------------ alchemist

## Class categories (data/combat.json class_profiles, ClassProfile.gd)
func _class_profile_checks() -> void:
	var mk = func(cls: String, lvl: int) -> CharacterData:
		return AutoBattler.build_hero({"name": cls, "race": "Hume", "cls": cls, "level": lvl, "gear_floor": 20})
	var war = mk.call("Paladin", 75)
	var mar = mk.call("Shinobi", 75)
	var sor = mk.call("Elementalist", 75)
	var sam = mk.call("Samurai", 75)
	check(war.dodge < sor.dodge and sor.dodge < mar.dodge, "dodge: Warden < caster < martialist at level 75 (%.2f / %.2f / %.2f)" % [war.dodge, sor.dodge, mar.dodge])
	check(sam.dodge > sor.dodge, "the Samurai dodges like a martialist (%.2f)" % sam.dodge)
	check(war.max_hp > mar.max_hp and war.max_hp > sor.max_hp, "Wardens have the most HP")
	check(war.physical_defense_mult > 1.0 and sam.physical_defense_mult == 1.0, "Wardens shrug hits off (the Samurai doesn't)")
	check(BattleFormulas.mitigation(BattleFormulas.physical_defense(war)) < BattleFormulas.mitigation(BattleFormulas.physical_defense(mar)), "a Warden lets less of a hit through than a martialist")
	check(sor.spell_power > sor.attack_power * 1.5, "casters hit much harder with spells (%d vs %d)" % [sor.spell_power, sor.attack_power])
	var dru = mk.call("Druid", 33)
	var ber = mk.call("Berserker", 33)
	check(dru.max_mp > ber.max_mp * 1.5, "faith/arcane casters draw MP from their spell stat (%d vs %d)" % [dru.max_mp, ber.max_mp])
	# the hard cap holds after gear and statuses (it used to be applied before gear dodge)
	mar.agility += 400
	mar.calculate_secondary_attributes()
	var mcap := float(ClassProfile.of("Shinobi").get("dodge_cap", CharacterData.MAX_DODGE))
	check(mar.dodge <= CharacterData.MAX_DODGE and mar.dodge < mcap, "dodge never passes the class ceiling or the 75%% cap (%.2f)" % mar.dodge)
	# main-tree overrides (class_profiles.trees "Class:branch") follow the main tree
	var trees: Dictionary = DataRegistry.section("combat", "class_profiles").get("trees", {})
	if not trees.is_empty():
		var key: String = String(trees.keys()[0])
		var cls := key.split(":")[0]
		var h = mk.call(cls, 33)
		var br := String(h.talents.main_branch)
		var want: Dictionary = trees.get("%s:%s" % [cls, br], {})
		var prof := ClassProfile.of_character(h)
		check(want.is_empty() or is_equal_approx(float(prof.get("max_hp_mult", 1.0)), float(want.get("max_hp_mult", 1.0))),
			"the main tree's profile applies (%s:%s)" % [cls, br])
	check(ClassProfile.of("Brute").is_empty() and ClassProfile.curve_dodge(0.9, 0.0) == 0.9, "monsters have no class profile")

## Sealed (data/combat.json "seal"): no skills; bosses shake it off fast
func _sealed_status_checks() -> void:
	var hero = make_player()
	var foe = EnemyFactory.create_enemy(1, 3, 1, 0)
	foe.current_hp = foe.max_hp
	var dmg = Skill.create_from_dict({"name": "Seal Test Strike", "description": "", "ability_type": "MAGICAL", "type": "DAMAGE",
		"target": "ENEMY", "power": 30, "cooldown": 0, "duration": 0})
	foe.apply_status_effect(Skill.StatusEffect.SEALED, 3)
	check(foe.is_sealed(), "Sealed takes hold on a regular foe")
	var ai = EnemyAI.new()
	ai.initialize(foe, [hero], 3)
	var act = ai.decide_action()
	check(act != null and act.type == BattleAction.ActionType.ATTACK, "a sealed foe's AI picks a basic attack")
	if true:
		var eng = CombatEngine.new()
		eng.initialize_multi(hero, [foe])
		var a2 = BattleAction.skill(foe, dmg, [hero])
		var res = eng.execute_action(a2)
		check(a2.type == BattleAction.ActionType.ATTACK and res != null and "sealed" in String(res.message), "a sealed skill becomes a basic attack (%s)" % dmg.name)
	# bosses: one turn at most, then immune for a while
	var b = EnemyFactory.create_boss(1, 6, 0)
	b.apply_status_effect(Skill.StatusEffect.SEALED, 3)
	var cfg: Dictionary = DataRegistry.section("combat", "seal")
	check(b.is_sealed() and int(b.get_meta("seal_immune", 0)) == int(cfg.get("boss_max_turns", 1)) + int(cfg.get("boss_immune_turns", 3)), "a boss is sealed for at most %d turn" % int(cfg.get("boss_max_turns", 1)))
	b.update_status_effects()
	var again = b.apply_status_effect(Skill.StatusEffect.SEALED, 3)
	check("breaks free" in again, "a boss can't be sealed again right away")
	for i in range(8):
		b.update_status_effects()
	check(not b.has_meta("seal_immune") and not b.is_sealed(), "the boss's seal immunity wears off")
	# the player's side gets the same limit
	var ph = make_player()
	ph.is_player = true
	ph.apply_status_effect(Skill.StatusEffect.SEALED, 3)
	check(ph.is_sealed() and int(ph.get_meta("seal_immune", 0)) == int(cfg.get("boss_max_turns", 1)) + int(cfg.get("boss_immune_turns", 3)), "a hero is sealed for at most %d turn, like a boss" % int(cfg.get("boss_max_turns", 1)))
	check("breaks free" in ph.apply_status_effect(Skill.StatusEffect.SEALED, 3), "and can't be re-sealed right away")
	check(int(foe.get_meta("seal_immune", 0)) == 0, "regular foes get the full seal")

func _status_modifier_checks() -> void:
	var p = make_player()
	var acc0 = p.accuracy
	var dodge0 = p.dodge
	p.apply_status_effect(Skill.StatusEffect.BLIND, 3)
	# Blind also has -3 DEX, so accuracy ends up a little under half
	check(p.accuracy <= acc0 * 0.5 + 0.001 and p.accuracy > acc0 * 0.45 and p.dodge < dodge0,
		"Blind halves accuracy and lowers dodge (%.2f -> %.2f; was never applied)" % [acc0, p.accuracy])
	p.remove_status_effect(Skill.StatusEffect.BLIND)
	check(is_equal_approx(p.accuracy, acc0), "accuracy restored when Blind ends")
	p.apply_status_effect(Skill.StatusEffect.EVASIVE, 3)
	# +25% raw dodge, bent by the class's dodge ceiling (ClassProfile), never past the hard cap
	var cap := float(ClassProfile.of(p.character_class).get("dodge_cap", 0.0))
	check(p.dodge > dodge0 + 0.05 and p.dodge <= dodge0 + 0.25 + 0.0001 and p.dodge <= CharacterData.MAX_DODGE and (cap <= 0.0 or p.dodge < cap),
		"Evasive adds up to +25%% dodge, within the class ceiling (%.2f -> %.2f)" % [dodge0, p.dodge])
	p.remove_status_effect(Skill.StatusEffect.EVASIVE)
	check(is_equal_approx(p.dodge, dodge0), "dodge restored when Evasive ends")
	var evasion: Skill = SkillManager.get_skill("Evasion").duplicate()
	evasion.use(p, [p])
	check(p.has_status_effect(Skill.StatusEffect.EVASIVE), "Myrmidon's Evasion grants Evasive")

# ------------------------------------------------------------------ blacksmith

## Summons (Summons.gd, data/summons.json): they fight on the heroes' side,
## follow their caster's stats, run out, and never decide the battle.
func _summon_checks() -> void:
	var nec = CharacterFactory.create_character("N", "Hume", "Necromancer", true)
	nec.level = 10
	nec.calculate_secondary_attributes()
	nec.current_hp = nec.max_hp
	var g1 = CharacterFactory.create_character("G1", "Goblin", "Minion", false)
	var g2 = CharacterFactory.create_character("G2", "Goblin", "Minion", false)
	g2.current_hp = max(1, g2.max_hp / 2)
	var foes: Array[CharacterData] = [g1, g2]
	var ctx = BattleContext.new()
	ctx.player = nec
	ctx.enemies = foes
	var q = TurnQueue.new()
	q.initialize(nec, foes, [])
	var rules = BattleRules.new(ctx, q)
	check(Summons.ctx() == ctx, "a battle binds the summon system")
	# a summon skill calls a skeleton onto the heroes' side
	var calling = Skill.new()
	calling.name = "Test Call"
	calling.type = Skill.SkillType.BUFF
	calling.target = Skill.TargetType.SELF
	calling.special = {"kind": "summon", "id": "skeleton_warrior"}
	var msg = calling.use(nec, [nec]).message
	check(ctx.summons.size() == 1 and msg.contains("Skeleton Warrior"), "a summon skill calls a Skeleton Warrior (%s)" % msg)
	var sk: CharacterData = ctx.summons[0] if not ctx.summons.is_empty() else null
	if sk == null:
		return
	check(ctx.is_hero_side(sk) and not ctx.is_hero(sk) and BattleFormulas.is_hero_side(sk), "a summon is on the heroes' side but not in the party")
	check(sk in q.all_combatants and sk.max_hp > 0 and sk.current_hp == sk.max_hp, "it joins the turn order at full HP (%d)" % sk.max_hp)
	check(Summons.summoner(sk) == nec and sk in ctx.get_living_side(), "it knows its caster and enemies can target it")
	# stats follow the caster
	var strong = CharacterFactory.create_character("N2", "Hume", "Necromancer", true)
	strong.intelligence += 40
	strong.calculate_secondary_attributes()
	var big = Summons.create(strong, "skeleton_warrior")
	check(big.max_hp > sk.max_hp, "a stronger caster calls a stronger summon (%d > %d HP)" % [big.max_hp, sk.max_hp])
	# it strikes the weakest foe, or the party's focus
	var act = Summons.choose_action(sk, ctx)
	check(act != null and act.targets.size() == 1 and act.targets[0] == g2, "an attacking summon goes for the weakest foe")
	ctx.set_meta("focus_target", g1)
	act = Summons.choose_action(sk, ctx)
	check(act != null and act.targets[0] == g1, "and follows the party's focus")
	ctx.remove_meta("focus_target")
	# ALL_ALLIES skills cast by a summon land on the heroes' side
	var engine = CombatEngine.new()
	engine.initialize_multi(nec, foes, [])
	var side = engine.get_allies_for_character(sk)
	check(nec in side and sk in side and not g1 in side, "a summon's allies are the heroes")
	# limit: 2 per caster; the oldest makes way
	Summons.summon(nec, "skeleton_warrior")
	Summons.summon(nec, "treant")
	check(Summons.living(nec).size() == 2 and not sk.is_alive() and not sk in ctx.summons, "only 2 summons at once: the oldest makes way")
	# time runs out
	var tr: CharacterData = Summons.living(nec)[1]
	check(tr.get_meta("taunt", false), "a Treant taunts")
	for i in 3:
		rules.on_turn_start(tr)
	check(tr.is_alive(), "a 3-turn summon acts 3 times")
	var gone = rules.on_turn_start(tr)
	check(not tr.is_alive() and gone.contains("fades"), "and then fades away (%s)" % gone)
	# enemies are drawn to a taunting summon
	var tr2 = Summons.create(nec, "treant")
	ctx.summons.append(tr2)
	var ai = EnemyAI.new()
	ai.initialize(g1, ctx.get_living_side, 1)
	var drawn := 0
	for i in 40:
		if ai.choose_target() == tr2:
			drawn += 1
	check(drawn >= 20, "enemies mostly attack a taunting summon (%d/40)" % drawn)
	# summons never win the fight
	nec.current_hp = 0
	check(ctx.is_battle_decided() and not ctx.did_player_win(), "the battle is lost when the heroes fall, summons or not")
	nec.current_hp = nec.max_hp
	Summons.dismiss_all(ctx)
	check(ctx.summons.is_empty(), "dismiss_all sends every summon home")
	# cleanse removes harmful statuses
	nec.status_manager.apply_effect(Skill.StatusEffect.POISON, 3)
	var rinse = Skill.new()
	rinse.name = "Test Rinse"
	rinse.type = Skill.SkillType.BUFF
	rinse.target = Skill.TargetType.ALLY
	rinse.special = {"kind": "cleanse"}
	rinse.use(nec, [nec])
	check(not nec.status_manager.has_effect(Skill.StatusEffect.POISON), "a cleanse skill removes poison")
	# the turn queue doesn't skip the next actor when the current one leaves mid-turn
	var a = make_player(); a.name = "A"
	var b = make_player(); b.name = "B"
	var c = make_player(); c.name = "C"
	var tq = TurnQueue.new()
	var bc: Array[CharacterData] = [b, c]
	tq.initialize(a, bc, [])
	var first = tq.current_actor()
	var second = tq.queue[1]
	tq.remove(first)
	tq.advance()
	check(tq.current_actor() == second, "removing the actor mid-turn doesn't skip the next one")
	# a summon acts right after its caster, also after the order is re-rolled
	var nec3 = CharacterFactory.create_character("N3", "Hume", "Necromancer", true)
	var g3 = CharacterFactory.create_character("G3", "Goblin", "Minion", false)
	var g4 = CharacterFactory.create_character("G4", "Goblin", "Minion", false)
	var foes3: Array[CharacterData] = [g3, g4]
	var ctx3 = BattleContext.new()
	ctx3.player = nec3
	ctx3.enemies = foes3
	var q3 = TurnQueue.new()
	q3.initialize(nec3, foes3, [])
	var rules3 = BattleRules.new(ctx3, q3)   # held: the context keeps it only weakly
	Summons.summon(nec3, "skeleton_warrior")
	var bones: CharacterData = ctx3.summons[0]
	check(q3.queue.find(bones) == q3.queue.find(nec3) + 1, "a new summon acts right after its caster")
	for i in 3:
		q3.current_actor()
		q3.advance()
	q3._roll_turn_order()
	check(q3.queue.find(bones) == q3.queue.find(nec3) + 1, "and keeps that place when the order is re-rolled")
	check(Summons.preview(bones, ctx3) in [g3.name, g4.name], "a summon's next move shows like an intent (%s)" % Summons.preview(bones, ctx3))
	# corpses: a fallen foe can be used once
	g3.current_hp = 0
	check(Summons.corpses(ctx3).size() == 1 and Summons.take_corpse(ctx3) == g3 and Summons.corpses(ctx3).is_empty(), "a fallen foe leaves one corpse")
	Summons.dismiss_all(ctx3)

## Necromancer rework: Raise Dead, the Gravecaller and Binder branches,
## cursed foes rising, and old saves.
func _necromancer_checks() -> void:
	var nec = CharacterFactory.create_character("N", "Hume", "Necromancer", true)
	nec.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	nec.level = 30
	nec.learn_class_skills()
	nec.vitality += 100   # sturdy enough for the blows below
	nec.calculate_secondary_attributes()
	nec.current_hp = nec.max_hp
	nec.current_mp = nec.max_mp
	check("Raise Dead" in nec.skills and not "Life Tap" in nec.skills, "the Necromancer starts with Raise Dead, not Life Tap")
	var foes: Array[CharacterData] = []
	for i in 4:
		var g = CharacterFactory.create_character("G%d" % i, "Goblin", "Minion", false)
		g.vitality += 60
		g.calculate_secondary_attributes()
		g.current_hp = g.max_hp
		foes.append(g)
	var ctx = BattleContext.new()
	ctx.player = nec
	ctx.enemies = foes
	var q = TurnQueue.new()
	q.initialize(nec, foes, [])
	var rules = BattleRules.new(ctx, q)
	# Raise Dead: blood, or a corpse
	var raise = nec.get_skill_instance("Raise Dead")
	var hp0 = nec.current_hp
	raise.pay_costs(nec)
	raise.use(nec, [nec])
	check(Summons.living(nec).size() == 1 and nec.current_hp == hp0 - int(round(nec.max_hp * 0.1)), "Raise Dead raises a skeleton for 10% HP")
	foes[3].current_hp = 0
	hp0 = nec.current_hp
	raise.pay_costs(nec)
	var m = raise.use(nec, [nec]).message
	check(nec.current_hp == hp0 and m.contains("corpse") and Summons.living(nec).size() == 2, "with a corpse on the field it costs no blood (%s)" % m)
	Summons.dismiss_all(ctx)
	# Binder: Bind Soul
	for k in ["binder/dark_pact", "binder/dark_pact", "binder/dark_pact", "binder/bind_soul", "binder/sanguine_bond", "binder/sanguine_bond", "binder/masters_due"]:
		nec.talents.learn(k)
	check(nec.talents.rank("binder/masters_due") == 1, "Binder talents learned up to Master's Due")
	var bind = nec.get_skill_instance("Bind Soul")
	m = bind.use(nec, [foes[0]]).message
	check(foes[0].is_alive() and m.contains("resists"), "Bind Soul fails on a healthy foe")
	foes[0].current_hp = int(foes[0].max_hp * 0.2)
	m = bind.use(nec, [foes[0]]).message
	var bound: CharacterData = Summons.living(nec)[0] if not Summons.living(nec).is_empty() else null
	check(not foes[0].is_alive() and bound != null and bound.name == "Bound G0" and int(bound.get_meta("summon_turns")) == -1, "a weakened foe is bound and fights for you all battle (%s)" % m)
	if bound:
		# Master's Due: the bound foe takes 20% of the blow
		var bhp = bound.current_hp
		hp0 = nec.current_hp
		nec.take_damage(100, foes[1])
		check(bound.current_hp < bhp and hp0 - nec.current_hp < 100, "Master's Due: summons take part of the damage meant for you")
		# Sanguine Bond: lifesteal heals summons too
		bound.current_hp = 1
		BattleFormulas.apply_lifesteal(nec, foes[1], 200, false)
		check(bound.current_hp > 1, "Sanguine Bond: your lifesteal heals your summons")
	Summons.dismiss_all(ctx)
	# Hel's Decree: a cursed foe that dies rises for you
	var decree = SkillManager.get_skill("Hel's Decree").duplicate()
	decree.use(nec, [foes[1]])
	foes[1].current_hp = 0
	var after = Summons.after_deaths(ctx)
	var risen = Summons.living(nec)
	check(risen.size() == 1 and risen[0].name == "Risen G1" and int(risen[0].get_meta("summon_turns")) == 2, "a foe that dies under Hel's Decree rises for 2 turns (%s)" % ", ".join(after.lines))
	Summons.dismiss_all(ctx)
	# Gravecaller
	var gc = CharacterFactory.create_character("GC", "Hume", "Necromancer", true)
	gc.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	gc.level = 30
	var plain = Summons.create(gc, "skeleton_warrior")
	for k in ["gravecaller/deaths_embrace", "gravecaller/deaths_embrace", "gravecaller/deaths_embrace", "gravecaller/bone_spear", "gravecaller/grave_chill", "gravecaller/grave_chill", "gravecaller/marrow_lance", "gravecaller/legion", "gravecaller/danse_macabre", "gravecaller/grand_danse"]:
		gc.talents.learn(k)
	check(gc.talents.rank("gravecaller/grand_danse") == 1, "Gravecaller talents learned up to Grand Danse")
	var strong = Summons.create(gc, "skeleton_warrior")
	check(strong.max_hp > plain.max_hp and "Chilling Claw" in strong.skills, "Death's Embrace and Grave Chill: stronger summons that chill")
	check(Summons.limit_for(gc) == 3, "Legion: 3 summons at once")
	ctx.player = gc
	for f in foes:
		f.current_hp = f.max_hp
		if f.has_meta("corpse_used"):
			f.remove_meta("corpse_used")
	Summons.summon(gc, "skeleton_warrior")
	Summons.summon(gc, "skeleton_warrior")
	# Bone Spear (Marrow Lance): a summon is given up, the rest strike the target
	var spear = gc.get_skill_instance("Bone Spear")
	m = spear.use(gc, [foes[2]]).message
	var left = Summons.living(gc)
	check(left.size() == 1 and m.contains("gives up"), "Marrow Lance gives up a summon (%s)" % m)
	if not left.is_empty():
		var act = Summons.choose_action(left[0], ctx)
		check(act != null and act.targets[0] == foes[2], "Bone Spear: the summons strike the spear's target")
	Summons.dismiss_all(ctx)
	# Danse Macabre (Grand Danse): corpses rise, and burst when they fall
	foes[0].current_hp = 0
	foes[1].current_hp = 0
	var danse = gc.get_skill_instance("Danse Macabre")
	danse.use(gc, [gc])
	var dancers = Summons.living(gc)
	check(dancers.size() == 2 and float(dancers[0].get_meta("explode", 0.0)) > 0.0, "Danse Macabre raises the corpses, and they will burst (%d)" % dancers.size())
	if not dancers.is_empty():
		var fhp = foes[2].current_hp
		dancers[0].current_hp = 0
		Summons.after_deaths(ctx)
		check(foes[2].current_hp < fhp, "Grand Danse: a falling dancer hurts every foe")
	Summons.dismiss_all(ctx)
	# Death's Partner: one Death Knight for the battle, guarding you
	var dp = CharacterFactory.create_character("DP", "Hume", "Necromancer", true)
	dp.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	dp.level = 30
	for k in ["gravecaller/deaths_embrace", "gravecaller/deaths_embrace", "gravecaller/deaths_embrace", "gravecaller/bone_spear", "gravecaller/grave_chill", "gravecaller/grave_chill", "gravecaller/bone_volley", "gravecaller/legion", "gravecaller/danse_macabre", "gravecaller/deaths_partner"]:
		dp.talents.learn(k)
	ctx.player = dp
	dp.get_skill_instance("Danse Macabre").use(dp, [dp])
	var dk = Summons.living(dp)
	check(dk.size() == 1 and dk[0].name == "Death Knight" and int(dk[0].get_meta("summon_turns")) == -1 and dk[0].get_meta("taunt", false), "Death's Partner raises one Death Knight for the battle")
	if not dk.is_empty():
		dp.current_hp = dp.max_hp
		var khp = dk[0].current_hp
		dp.take_damage(100, foes[2])
		check(dk[0].current_hp < khp and dp.max_hp - dp.current_hp < 100, "the Death Knight takes part of the blows meant for its master")
	Summons.dismiss_all(ctx)
	SkillSpecials.clear(dp)
	# Hel's Chosen: the hound's bites heal its master
	var hc = Summons.create(dp, "hel_chosen")
	ctx.summons.append(hc)
	dp.current_hp = 1
	BattleFormulas.apply_lifesteal(hc, foes[2], 100, true)
	check(dp.current_hp > 1, "Hel's Chosen: the hound's bites heal its master")
	Summons.dismiss_all(ctx)
	# old saves: Life Drinker points come back, Life Tap goes, Raise Dead arrives
	var old = CharacterFactory.create_character("Old", "Hume", "Necromancer", true)
	old.level = 10
	old.add_skills(["Life Tap", "Blood Rite"])
	old.talents.load_save_data({"life_drinker/dark_pact": 2, "life_drinker/blood_rite": 1})
	check(not "Life Tap" in old.skills and not "Blood Rite" in old.skills and "Raise Dead" in old.skills and old.talents.spent_points() == 0,
		"old Necromancer saves lose Life Tap and Blood Rite, get Raise Dead, and their Life Drinker points come back")
	rules = null

## Druid rework: a Mender that heals, cleanses and calls the grove.
func _druid_checks() -> void:
	var dru = CharacterFactory.create_character("D", "Hume", "Druid", true)
	dru.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	dru.level = 30
	dru.learn_class_skills()
	dru.vitality += 100
	dru.calculate_secondary_attributes()
	dru.current_hp = dru.max_hp
	dru.current_mp = dru.max_mp
	check("Thorn Lash" in dru.skills and "Cleansing Rain" in dru.skills and not "Plague Strike" in dru.skills and not "Arctic Blast" in dru.skills,
		"the Druid starts with Thorn Lash and Cleansing Rain")
	var shapes := 0
	for b in TalentManager.branches_for("Druid"):
		for n in TalentManager.nodes_for("Druid", String(b.id)):
			if String(n.get("skill", "")) in ["Bear Form", "Elder Bear", "Wrath of the Wild"]:
				shapes += 1
	check(shapes == 0, "no Bear Form or storms left in the Druid's tree")
	var foes: Array[CharacterData] = []
	for i in 3:
		var g = CharacterFactory.create_character("G%d" % i, "Goblin", "Minion", false)
		g.vitality += 60
		g.calculate_secondary_attributes()
		g.current_hp = g.max_hp
		foes.append(g)
	var ally = make_player()
	var allies: Array[CharacterData] = [ally]
	var ctx = BattleContext.new()
	ctx.player = dru
	ctx.allies = allies
	ctx.enemies = foes
	var q = TurnQueue.new()
	q.initialize(dru, foes, allies)
	var rules = BattleRules.new(ctx, q)
	# Cleansing Rain washes the party and heals a little
	ally.status_manager.apply_effect(Skill.StatusEffect.POISON, 3)
	dru.status_manager.apply_effect(Skill.StatusEffect.BURN, 3)
	ally.current_hp = ally.max_hp / 2
	var hp0 = ally.current_hp
	dru.get_skill_instance("Cleansing Rain").use(dru, [dru, ally])
	check(not ally.status_manager.has_effect(Skill.StatusEffect.POISON) and not dru.status_manager.has_effect(Skill.StatusEffect.BURN) and ally.current_hp > hp0,
		"Cleansing Rain cleanses the party and heals")
	# Thorn Lash slows: it pushes the foe back in the order
	check(dru.get_skill_instance("Thorn Lash").turn_delay > 0, "Thorn Lash slows the foe")
	# Grove: the treant guards and taunts; Thornbark hurts attackers
	for k in ["grove/grove_kinship", "grove/grove_kinship", "grove/grove_kinship", "grove/call_the_grove", "grove/deep_roots", "grove/deep_roots", "grove/deep_roots", "grove/thornbark", "grove/wild_pact", "grove/heart_of_the_forest"]:
		dru.talents.learn(k)
	check(dru.talents.rank("grove/heart_of_the_forest") == 1, "Grove talents learned up to Heart of the Forest")
	dru.get_skill_instance("Call the Grove").use(dru, [dru])
	var tr: CharacterData = Summons.living(dru)[0] if not Summons.living(dru).is_empty() else null
	check(tr != null and tr.name == "Thornbark Treant" and tr.get_meta("taunt", false) and int(tr.get_meta("summon_turns")) == 6, "Call the Grove (Thornbark) wakes a taunting treant that stays 3 + 3 turns")
	if tr:
		var fhp = foes[0].current_hp
		tr.take_damage(50, foes[0])
		check(foes[0].current_hp < fhp, "Thornbark: striking the treant hurts")
		check(Summons.choose_action(tr, ctx).type == BattleAction.ActionType.DEFEND, "a treant guards on its turn")
		# Wild Pact: when it falls, the party is cleansed
		ally.status_manager.apply_effect(Skill.StatusEffect.BLEED, 3)
		tr.current_hp = 0
		Summons.after_deaths(ctx)
		check(not ally.status_manager.has_effect(Skill.StatusEffect.BLEED), "Wild Pact: a falling summon cleanses the party")
	Summons.dismiss_all(ctx)
	# Heart of the Forest: the Elder Treant cleanses an ill each turn
	dru.get_skill_instance("Heart of the Forest").use(dru, [dru])
	var elder: CharacterData = Summons.living(dru)[0] if not Summons.living(dru).is_empty() else null
	check(elder != null and elder.name == "Elder Treant" and int(elder.get_meta("summon_turns")) == -1, "Heart of the Forest calls the Elder Treant for the battle")
	if elder:
		ally.status_manager.apply_effect(Skill.StatusEffect.POISON, 3)
		var act = Summons.choose_action(elder, ctx)
		check(act != null and act.type == BattleAction.ActionType.SKILL and act.targets[0] == ally, "the Elder Treant cleanses a poisoned ally")
		ally.status_manager.remove_effect(Skill.StatusEffect.POISON)
		act = Summons.choose_action(elder, ctx)
		check(act != null and act.type == BattleAction.ActionType.DEFEND, "and guards when no one is ill")
	Summons.dismiss_all(ctx)
	# Bloom: Alraune Sprout heals the most hurt; Verdant Bond heals summons
	var bl = CharacterFactory.create_character("B", "Hume", "Druid", true)
	bl.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	bl.level = 30
	for k in ["grove/grove_kinship", "grove/grove_kinship", "grove/grove_kinship", "grove/call_the_grove", "grove/deep_roots", "grove/alraune_sprout", "grove/verdant_bond"]:
		bl.talents.learn(k)
	ctx.player = bl
	bl.get_skill_instance("Call the Grove").use(bl, [bl])
	var sprout: CharacterData = Summons.living(bl)[0] if not Summons.living(bl).is_empty() else null
	check(sprout != null and sprout.name == "Alraune Sprout", "Alraune Sprout replaces the treant")
	if sprout:
		ally.current_hp = ally.max_hp / 3
		var act = Summons.choose_action(sprout, ctx)
		check(act != null and act.type == BattleAction.ActionType.SKILL and act.targets[0] == ally, "the sprout heals the most hurt ally")
		sprout.current_hp = 1
		bl.learn_class_skills()
		var kiss = SkillManager.get_skill("Healing Light").duplicate() if SkillManager.get_skill("Healing Light") else null
		if kiss:
			kiss.heal(bl, [ally])
			check(sprout.current_hp > 1, "Verdant Bond: your heals also heal your summons")
	Summons.dismiss_all(ctx)
	# old saves: Bear Form points come back, retired skills go
	var old = CharacterFactory.create_character("Old", "Hume", "Druid", true)
	old.level = 10
	old.add_skills(["Plague Strike", "Arctic Blast", "Bear Form"])
	old.talents.load_save_data({"bear/ursine_hide": 2, "bear/bear_form": 1})
	check(not "Plague Strike" in old.skills and not "Bear Form" in old.skills and "Cleansing Rain" in old.skills and old.talents.spent_points() == 0,
		"old Druid saves lose Plague Strike and Bear Form, get Cleansing Rain, and their Bear Form points come back")
	rules = null

## Beastmaster rework: Spirit Hosting (SpiritHost.gd, data/spirits.json).
func _beastmaster_checks() -> void:
	var bm = CharacterFactory.create_character("B", "Hume", "Beastmaster", true)
	bm.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	bm.level = 30
	bm.learn_class_skills()
	bm.vitality += 60
	bm.calculate_secondary_attributes()
	bm.current_hp = bm.max_hp
	bm.current_mp = bm.max_mp
	check("Host: Fenrisulfr" in bm.skills and "Host: Behemoth" in bm.skills and not "Fenris Rend" in bm.skills, "the Beastmaster starts with Host: Fenrisulfr and Host: Behemoth")
	var foes: Array[CharacterData] = []
	for i in 2:
		var g = CharacterFactory.create_character("G%d" % i, "Goblin", "Minion", false)
		g.vitality += 60
		g.calculate_secondary_attributes()
		g.current_hp = g.max_hp
		foes.append(g)
	var ally = make_player()
	var allies: Array[CharacterData] = [ally]
	var ctx = BattleContext.new()
	ctx.player = bm
	ctx.allies = allies
	ctx.enemies = foes
	var q = TurnQueue.new()
	q.initialize(bm, foes, allies)
	var rules = BattleRules.new(ctx, q)
	# hosting Fenrisulfr: crit up, no Defend or items
	var crit0 = bm.critical_hit_rate
	var dmg0 = SpiritHost.damage_mult(bm, true)
	var m = bm.get_skill_instance("Host: Fenrisulfr").use(bm, [bm]).message
	check(SpiritHost.hosted(bm) == "fenrisulfr" and bm.critical_hit_rate > crit0 and SpiritHost.damage_mult(bm, true) > dmg0, "Host: Fenrisulfr: the wolf raises crit and physical damage (%s)" % m)
	check(SpiritHost.forbids(bm, BattleAction.ActionType.DEFEND) and SpiritHost.forbids(bm, BattleAction.ActionType.ITEM), "while Fenrisulfr is hosted the Beastmaster can't Defend or use items")
	var auto = AutoBattler.hero_policy(bm, ctx)
	check(auto == null or auto.type != BattleAction.ActionType.DEFEND, "and the auto-battler never guards with it")
	# Kinship grows each turn, the spirit eats MP, gifts strengthen
	var mp0 = bm.current_mp
	var weak = SpiritHost.damage_mult(bm, true)
	for i in 3:
		SpiritHost.on_turn_start(bm)
	check(SpiritHost.kinship(bm) == 3 and bm.current_mp == mp0 - 12 and SpiritHost.damage_mult(bm, true) > weak, "Kinship +1 a turn (3), 4 MP upkeep a turn, and the spirit grows stronger")
	var sting = bm.get_skill_instance("Manticore Sting")
	check(SpiritHost.skill_mult(sting, bm) > 1.1, "Manticore Sting hits harder with Kinship (x%.2f)" % SpiritHost.skill_mult(sting, bm))
	# switching spirits: Behemoth acts last and takes less damage
	bm.get_skill_instance("Host: Behemoth").use(bm, [bm])
	check(SpiritHost.hosted(bm) == "behemoth" and SpiritHost.kinship(bm) == 0 and SpiritHost.acts_last(bm) and SpiritHost.taken_mult(bm, true) < 1.0, "Host: Behemoth replaces the wolf: tough hide, acts last, the bond starts over")
	q._roll_turn_order()
	check(q.queue[-1] == bm, "the Behemoth's host is last in the turn order")
	# releasing refunds MP
	for i in 3:
		SpiritHost.on_turn_start(bm)
	mp0 = bm.current_mp
	m = bm.get_skill_instance("Host: Behemoth").use(bm, [bm]).message
	check(SpiritHost.hosted(bm) == "" and bm.current_mp > mp0, "casting it again releases the spirit for MP (%s)" % m)
	# no MP, no spirit
	bm.get_skill_instance("Host: Fenrisulfr").use(bm, [bm])
	bm.current_mp = 0
	SpiritHost.on_turn_start(bm)
	check(SpiritHost.hosted(bm) == "", "a spirit you can't feed leaves")
	# basic attacks carry the spirit's wound
	bm.current_mp = bm.max_mp
	bm.get_skill_instance("Host: Fenrisulfr").use(bm, [bm])
	bm.set_meta("kinship", 5)
	var bled := 0
	for i in 20:
		foes[0].status_manager.clear_all_effects()
		if SpiritHost.on_attack_hit(bm, foes[0]) != "":
			bled += 1
	check(bled >= 6, "Fenrisulfr's strikes make foes bleed (%d/20 at 5 Kinship)" % bled)
	SpiritHost.clear(bm)
	# Spirit Rites
	var sh = CharacterFactory.create_character("S", "Hume", "Beastmaster", true)
	sh.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	sh.level = 30
	for k in ["rites/war_paint", "rites/war_paint", "rites/war_paint", "rites/spirit_drum", "rites/offering", "rites/calming_drum", "rites/offering", "rites/spirits_due", "rites/offering", "rites/great_hunt", "rites/pack_spirit"]:
		sh.talents.learn(k)
	check(sh.talents.rank("rites/pack_spirit") == 1, "Spirit Rites learned up to Pack Spirit")
	sh.current_mp = sh.max_mp
	ctx.player = sh
	sh.learn_class_skills()
	sh.get_skill_instance("Host: Fenrisulfr").use(sh, [sh])
	check(SpiritHost.kinship(sh) == 3, "War Paint: a new spirit starts with 3 Kinship")
	var mp1 = sh.current_mp
	SpiritHost.on_turn_start(sh)
	check(sh.current_mp == mp1 - 1, "Offering: upkeep 4 - 3 = 1 MP")
	sh.get_skill_instance("Spirit Drum").use(sh, [sh])
	check(SpiritHost.kinship(sh) == 5 and not SpiritHost.forbids(sh, BattleAction.ActionType.DEFEND), "the drum adds Kinship; at 5 Spirit's Due (and the calming drum) lift the drawback")
	check(SpiritHost.damage_mult(ally, true) > 1.0, "the drum's echo lends allies some of the spirit's power")
	sh.get_skill_instance("Great Hunt").use(sh, [sh])
	check(SpiritHost.spirits(sh).size() == 2 and ally.has_meta("spirit_echo"), "Great Hunt hosts a second spirit; Pack Spirit shares it with the party")
	SpiritHost.clear(sh)
	SpiritHost.clear(ally)
	# Behemoth branch: the Great Bear mends itself
	var gb = CharacterFactory.create_character("GB", "Hume", "Beastmaster", true)
	gb.talents.sandbox = true   # v1-era path tests: no v2 tree locks or tier gates
	gb.level = 30
	for k in ["behemoth/behemoth_blood", "behemoth/behemoth_blood", "behemoth/host_roc", "behemoth/behemoth_blood", "behemoth/great_bear"]:
		gb.talents.learn(k)
	gb.learn_class_skills()
	gb.current_mp = gb.max_mp
	gb.get_skill_instance("Host: Behemoth").use(gb, [gb])
	gb.current_hp = gb.max_hp / 2
	var ghp = gb.current_hp
	SpiritHost.on_turn_start(gb)
	check(SpiritHost.hosted(gb) == "great_bear" and gb.current_hp > ghp, "Great Bear: Host: Behemoth calls the bear, whose wounds close")
	SpiritHost.clear(gb)
	# old saves
	var old = CharacterFactory.create_character("Old", "Hume", "Beastmaster", true)
	old.level = 10
	old.add_skills(["Fenris Rend", "Behemoth Hide", "Roc Dive"])
	old.talents.load_save_data({"roc/rocs_wings": 2, "roc/roc_dive": 1})
	check(not "Fenris Rend" in old.skills and not "Roc Dive" in old.skills and "Host: Fenrisulfr" in old.skills and old.talents.spent_points() == 0,
		"old Beastmaster saves lose Fenris Rend and Roc Dive, get Host: Fenrisulfr, and their Roc points come back")
	rules = null


## Fixes from playtest notes: hit-all skills, weapon styles, field statuses,
## multi-hit strike log.
func _playtest_fix_checks() -> void:
	var hero = CharacterFactory.create_character("Notes", "Hume", "Myrmidon", true)
	var mate = CharacterFactory.create_character("Mate", "Hume", "Cleric", true)
	EnemyFactory.set_location("goblin_forest")
	var foe = EnemyFactory.create_enemy(1, 2, 1)
	var ctx = BattleContext.new()
	ctx.player = hero
	ctx.allies.append(mate)
	ctx.enemies.append(foe)
	Summons.bind(ctx)
	# a charged Stomp aimed at one hero reaches every hero, each rolling their own dodge
	var stomp: Skill = SkillManager.get_skill("Stomp") if SkillManager.has_method("get_skill") else null
	if stomp == null:
		stomp = Skill.create_from_dict({"name": "Stomp", "description": "", "ability_type": "PHYSICAL", "type": "DAMAGE", "target": "ALL_ENEMIES", "power": 40, "cooldown": 0, "duration": 0})
	var a := BattleAction.skill(foe, stomp, [hero])
	CombatEngine.spread_targets(a)
	check(a.targets.size() == 2 and hero in a.targets and mate in a.targets, "a hit-all skill aimed at one hero reaches every hero")
	# weapon styles
	var w1 = ItemManager.create_equipment_for_floor("short_sword", 2)
	var w2 = ItemManager.create_equipment_for_floor("dagger", 2)
	hero.equipment["main_hand"] = w1
	hero.equipment["off_hand"] = w2
	check(WeaponStyle.of(hero) == "dual_wield" and BattleFormulas.double_strike_mult(hero) > 0.0 and WeaponStyle.attack_mult(hero) < 1.0,
		"dual wielding strikes twice, each hit a little weaker")
	Skill.strike_log.clear()
	Skill.strike_log_on = true
	var eng = CombatEngine.new()
	eng.initialize_multi(hero, ctx.enemies)
	foe.hp_multiplier = 50.0; foe.calculate_secondary_attributes(); foe.current_hp = foe.max_hp
	foe.set_meta("no_dodge", true)
	var acc0 = hero.accuracy
	hero.accuracy = 5.0
	eng.execute_action(BattleAction.attack(hero, foe))
	check(Skill.strike_log.size() == 2, "a dual-wield Attack logs two strikes (%d)" % Skill.strike_log.size())
	var gs = ItemManager.create_equipment_for_floor("greatsword", 2)
	hero.equipment["off_hand"] = null
	hero.equipment["main_hand"] = gs
	check(WeaponStyle.of(hero) == "two_handed" and WeaponStyle.attack_mult(hero) > 1.0 and BattleFormulas.double_strike_mult(hero) == 0.0,
		"a two-handed weapon hits harder and strikes once")
	var sc: Dictionary = WeaponStyle.cfg().two_handed
	var ch0 = sc.stagger_chance
	sc["stagger_chance"] = 1.0
	WeaponStyle.on_attack_hit(hero, foe)
	sc["stagger_chance"] = ch0
	check(foe.has_status_effect(Skill.StatusEffect.STAGGERED), "a two-handed blow can Stagger")
	var caster = CharacterFactory.create_character("Focus", "Hume", "Cleric", true)
	var tome = ItemManager.create_equipment_for_floor("tome", 2)
	caster.equipment["off_hand"] = tome
	caster.current_mp = 0
	var fm := WeaponStyle.on_turn_start(caster)
	check(WeaponStyle.of(caster) == "focus" and caster.current_mp > 0 and fm != "", "a focus restores MP each turn (%s)" % fm.strip_edges())
	# multi-hit skills log every strike
	hero.equipment["main_hand"] = w1
	var barrage = Skill.create_from_dict({"name": "Test Barrage", "description": "", "ability_type": "PHYSICAL", "type": "DAMAGE", "target": "ENEMY", "power": 50, "cooldown": 0, "duration": 0, "special": {"hits": 3, "hit_mult": 0.5}})
	Skill.strike_log.clear()
	barrage.use(hero, [foe])
	check(Skill.strike_log.size() == 3 and Skill.strike_log.all(func(st): return st.target == foe), "a 3-hit skill logs three strikes (%d)" % Skill.strike_log.size())
	hero.accuracy = acc0
	foe.remove_meta("no_dodge")
	Skill.strike_log_on = false
	Skill.strike_log.clear()
	# statuses while exploring: each step ticks and counts down, and never knocks out
	var walker = CharacterFactory.create_character("Walker", "Hume", "Paladin", true)
	walker.apply_status_effect(Skill.StatusEffect.POISON, 3)
	var hp0 = walker.current_hp
	var lines := FieldStatus.step([walker])
	check(walker.current_hp < hp0 and int(walker.status_manager.active_effects.get(Skill.StatusEffect.POISON, 0)) == 2 and not lines.is_empty(),
		"poison ticks and counts down with a step")
	walker.current_hp = 1
	FieldStatus.step([walker])
	check(walker.current_hp == 1 and walker.is_alive(), "a field tick never knocks anyone out")
	FieldStatus.step([walker])
	check(not walker.has_status_effect(Skill.StatusEffect.POISON), "the poison wears off after its turns are walked")
	check(FieldStatus.describe(walker).is_empty() and FieldStatus.short(walker) == "", "no statuses: nothing to show")
	Summons.bind(null)
