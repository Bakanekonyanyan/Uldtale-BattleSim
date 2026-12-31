# res://scenes/battle/core/BattleRules.gd
# Combat rules on top of the engine (data/combat.json, data/elites.json),
# shared by the battle scene (BattleOrchestrator) and headless battles
# (AutoBattler: NPC fights, the balance sim):
#   - Break: weakness hits fill a break meter (enemies AND heroes); full = Broken
#   - Link: the party gauge (ultimates spend it, Unison Strike empties it)
#   - Turn order: skills with turn_delay push enemies back / pull allies forward
#   - Elite affixes: enrage, splitting
# Usage per action:  var snap = rules.before_action(action)
#                    engine.execute_action(action)
#                    var lines = rules.after_action(action, snap)
# and at each actor's turn start: rules.on_turn_start(actor) (before the stun check).
class_name BattleRules
extends RefCounted

var ctx: BattleContext
var queue: TurnQueue
## Enemies spawned by rules (Splitting elites) waiting to join: the battle
## loop adds them (turn order, AI, UI) and clears this list.
var pending_spawns: Array[CharacterData] = []
## What happened this battle (wave challenges): breaks, combos, weak_hits,
## guards, items, unison, setbacks (heroes Broken or knocked out).
var stats: Dictionary = {"breaks": 0, "combos": 0, "weak_hits": 0, "guards": 0, "items": 0, "unison": 0, "setbacks": 0}
## This wave's challenge (WaveChallenges.pick) or {}.
var challenge: Dictionary = {}

func _init(p_ctx: BattleContext, p_queue: TurnQueue) -> void:
	ctx = p_ctx
	queue = p_queue
	ctx.rules = self
	Summons.bind(ctx)
	for h in ctx.get_heroes():   # hero poise starts fresh every battle
		clear_break(h)
		SkillSpecials.clear(h)     # wards, vows and holy ground from the last battle
		SpiritHost.clear(h)        # spirits leave between battles
	for c in ctx.get_heroes() + ctx.enemies:
		ClassMechanic.start(c)     # Grace, Bloodlust, stances start over
		if c.talents and int(c.talents.fx("next_crit")) > 0:
			c.set_meta("next_crit", true)   # Ichi-no-Tachi: the first hit of a battle crits
	BattleBonds.setup(ctx)         # cover, friends and rivals in the party
	ClassMechanic.on_momentum(ctx, MomentumSystem.get_momentum())   # Press On: mechanics start warm
	ctx.link_gauge = min(link_max(), MomentumSystem.get_momentum() * int(_link().get("start_per_momentum", 10)) + int(RunState.add("start_link")))

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("combat")
	return d if d is Dictionary else {}

func _brk() -> Dictionary:
	return cfg().get("break", {})

func _guard() -> Dictionary:
	return cfg().get("guard", {})

func _link() -> Dictionary:
	return cfg().get("link", {})

func link_max() -> int:
	return int(_link().get("max", 100))

# ------------------------------------------------------------------ link

func add_link(amount: float) -> void:
	if amount > 0:
		amount *= RunState.mult("link_gain_mult")   # Omen: Discord
	ctx.link_gauge = clamp(ctx.link_gauge + int(round(amount)), 0, link_max())

## Gauge a hero skill costs (ultimates), 0 for anything else.
func link_cost(skill: Skill) -> int:
	if skill and skill.category == "ULTIMATE":
		return int(_link().get("ultimate_cost", 50))
	return 0

## Heroes can only use what the gauge allows (ultimates).
func link_ok(actor: CharacterData, skill: Skill) -> bool:
	return not ctx.is_hero(actor) or ctx.link_gauge >= link_cost(skill)

func unison_ready() -> bool:
	return ctx.link_gauge >= int(_link().get("unison_cost", 100))

# ------------------------------------------------------------------ action hooks

func before_action(action: BattleAction) -> Dictionary:
	var hp := {}
	for c in ctx.get_heroes() + ctx.enemies:
		hp[c] = c.current_hp
	Combos.recent.clear()
	return {"hp": hp}

## Apply break, link, turn-order and affix rules. Returns combat-log lines.
func after_action(action: BattleAction, snap: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	if action == null or action.actor == null:
		return lines
	var actor = action.actor
	var hero = ctx.is_hero_side(actor)
	var was_charged = actor.get_meta("charged_strike", false)
	if actor.has_meta("charged_strike"):
		actor.remove_meta("charged_strike")
	var hp: Dictionary = snap.get("hp", {})
	var combo_targets := {}
	for r in Combos.recent:
		combo_targets[r.target] = true
	Combos.recent.clear()
	# --- damage: break points (weakness hits, combos) on the other side, both ways
	var hit_any := false
	var tracking = Bestiary.tracks(ctx)
	for t in ctx.get_heroes() + ctx.enemies:
		if t == null or ctx.is_hero_side(t) == hero:
			continue
		var before = int(hp.get(t, t.current_hp))
		var dealt = before - max(0, t.current_hp)
		if dealt <= 0:
			continue
		hit_any = true
		if not hero and not t.is_alive() and int(hp.get(t, 0)) > 0:
			stats.setbacks += 1
		if hero and _weak_hit(action, t):
			stats.weak_hits += 1
		if not hero and t.is_defending and t.get_meta("perfect_guard", false):
			lines.append_array(_perfect_guard(t, actor, was_charged))
			continue
		if hero and tracking:
			var fresh = Bestiary.reveal(ctx.player, t, _weak_names(action, t))
			if not fresh.is_empty():
				lines.append("[color=#c77dff]Weakness found: %s is weak to %s![/color]" % [t.name, ", ".join(fresh)])
			if not t.is_alive():
				Bestiary.add_kill(ctx.player, t)
		if t.is_alive() and not t.get_meta("broken", false):
			var pts := 0
			if _weak_hit(action, t):
				pts += int(BattleFormulas.rhythm().get("attack_weak_break", 1)) if action.type == BattleAction.ActionType.ATTACK else 1
				if action.get_meta("double_struck", false):   # the second hit of a double strike: half again
					pts += int(round(float(BattleFormulas.rhythm().get("attack_weak_break", 1)) * float(cfg().get("double_strike", {}).get("second_break", 0.5))))
				if combo_targets.has(t):
					pts += int(_brk().get("combo_bonus", 1))
			if pts > 0:
				var meter = int(t.get_meta("break_meter", 0)) + pts
				t.set_meta("break_meter", meter)
				if meter >= break_max(t, not hero):
					lines.append(break_unit(t))
	if hero:
		if hit_any:   # split across the party so the gauge fills at a similar pace
			add_link(float(_link().get("gain_per_hit", 4)) / max(1, ctx.get_heroes().size()))
		add_link(float(_link().get("gain_combo", 15)) * combo_targets.size())
		stats.combos += combo_targets.size()
		if action.type == BattleAction.ActionType.ITEM:
			stats.items += 1
	# --- Defend against an attack you can see coming: Perfect Guard
	if hero and action.type == BattleAction.ActionType.DEFEND and _guard().get("enabled", true):
		if is_threatened(actor):
			actor.set_meta("perfect_guard", true)
			lines.append("[color=#90e0ef]%s reads the attack and braces - Perfect Guard![/color]" % actor.name)
			if float(BattleFormulas.rhythm().get("riposte_bonus", 0.0)) > 0.0:
				actor.set_meta("riposte", true)
				lines.append("[color=#90e0ef]%s's next move will strike back harder.[/color]" % actor.name)
	elif actor.has_meta("riposte") and action.type != BattleAction.ActionType.DEFEND:
		actor.remove_meta("riposte")   # spent on this action
	# --- skills: link costs, LINK skills, turn order
	if action.type == BattleAction.ActionType.SKILL and action.skill_data:
		var s = action.skill_data
		if hero and link_cost(s) > 0:
			add_link(-link_cost(s))
		if s.has_meta("duo_self_status"):   # your class's twist on a duo art: a buff on you
			var ss: Dictionary = s.get_meta("duo_self_status")
			if Skill.StatusEffect.has(String(ss.status)):
				var msg := actor.apply_status_effect(Skill.StatusEffect[String(ss.status)], int(ss.turns))
				if msg != "":
					lines.append(msg)
		if s.has_meta("duo_partner_id"):   # duo tech: the partner acts next
			for h in ctx.get_living_heroes():
				if int(h.get_meta("npc_id", -2)) == int(s.get_meta("duo_partner_id")):
					queue.haste(h)
					lines.append("%s follows up at once!" % h.name)
		if hero and s.category == "LINK":
			add_link(_link().get("gain_link_skill", 15))
			var nxt = _next_hero_after(actor)
			if nxt:
				queue.haste(nxt)
				lines.append("%s's opening lets %s act next!" % [actor.name, nxt.name])
		if s.turn_delay != 0:
			for t in action.targets:
				if t == null or not t.is_alive():
					continue
				if s.turn_delay > 0 and not ctx.is_hero(t):
					queue.delay(t, s.turn_delay)
					lines.append("%s is knocked back in the turn order." % t.name)
				elif s.turn_delay < 0 and ctx.is_hero(t) and t != actor:
					queue.haste(t)
					lines.append("%s is spurred forward!" % t.name)
	elif action.type == BattleAction.ActionType.UNISON:
		add_link(-int(_link().get("unison_cost", 100)))
		stats.unison += 1
	# --- elite affixes
	for e in ctx.enemies.duplicate():
		lines.append_array(_affix_checks(e, int(hp.get(e, e.current_hp))))
	lines.append_array(_talent_triggers(action, hp))
	lines.append_array(SkillSpecials.take_notes())   # saves, intercepts, thorns
	return lines.filter(func(l): return l != "")

## Talent triggers after an action (TalentManager fx): on_kill, ally_low,
## on_block (Reprisal), on_defend, and a brand that passes on when its bearer dies.
func _talent_triggers(action: BattleAction, hp: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var actor: CharacterData = action.actor
	var side: bool = ctx.is_hero_side(actor)
	var dealt_any := false
	for t in ctx.get_heroes() + ctx.enemies:
		if t == null or not hp.has(t):
			continue
		var before := int(hp[t])
		if ctx.is_hero_side(t) != side and before > max(0, t.current_hp):
			dealt_any = true
			# Reprisal: a blow taken while Defending sharpens the next one
			if t.is_alive() and t.is_defending and t.talents and float(t.talents.fx("on_block")) > 0.0:
				t.set_meta("block_bonus", float(t.talents.fx("on_block")))
		if before > 0 and not t.is_alive():
			if ctx.is_hero_side(t) != side and actor.talents and actor.is_alive():
				var got: String = actor.talents.restore(actor.talents.fx("on_kill"))
				if got != "":
					out.append("%s's victory restores %s." % [actor.name, got])
			out.append_array(_kill_extras(action, t))
			if t.get_meta("brand_jump", false):   # Brand of Ash
				var next: Array = (ctx.enemies if not ctx.is_hero_side(t) else ctx.get_heroes()).filter(
					func(x): return x != null and x.is_alive() and not x.has_status_effect(Skill.StatusEffect.BRANDED))
				if not next.is_empty():
					next[0].apply_status_effect(Skill.StatusEffect.BRANDED, 3)
					next[0].set_meta("brand_jump", true)
					out.append("The brand leaps from %s to %s!" % [t.name, next[0].name])
		# Avenging Light: an ally drops below the line
		if t.is_alive() and t.max_hp > 0:
			for h in (ctx.get_heroes() if ctx.is_hero_side(t) else ctx.enemies):
				if h == null or h == t or not h.is_alive() or h.talents == null:
					continue
				var al: Dictionary = h.talents.fx("ally_low")
				var line := float(al.get("below", 0.0)) * t.max_hp
				if float(al.get("mult", 0.0)) > 0.0 and before >= line and t.current_hp < line:
					h.set_meta("ally_low_turns", int(al.get("turns", 3)))
					out.append("[color=#ffd166]%s sees %s falter and burns with avenging light![/color]" % [h.name, t.name])
	# Briar Cage, Penance: acting hurts
	if int(actor.get_meta("act_punish_dmg", 0)) > 0 and actor.is_alive() and action.type in [BattleAction.ActionType.ATTACK, BattleAction.ActionType.SKILL, BattleAction.ActionType.ITEM, BattleAction.ActionType.DEFEND]:
		actor.take_damage(int(actor.get_meta("act_punish_dmg")), null)
		out.append("The briars bite %s as it moves (%d)." % [actor.name, int(actor.get_meta("act_punish_dmg"))])
	# who has hit whom (first_hit, focus talents) and how often the actor acted
	var struck: Array = []
	for t in ctx.get_heroes() + ctx.enemies:
		if t != null and hp.has(t) and ctx.is_hero_side(t) != side and int(hp[t]) > max(0, t.current_hp):
			struck.append(t)
	var aid := actor.get_instance_id()
	for t in struck:
		var by: Array = t.get_meta("hit_by", [])
		if not aid in by:
			by.append(aid)
			t.set_meta("hit_by", by)
	if struck.size() == 1:
		var tid: int = struck[0].get_instance_id()
		actor.set_meta("focus_count", int(actor.get_meta("focus_count", 0)) + 1 if int(actor.get_meta("focus_id", 0)) == tid else 1)
		actor.set_meta("focus_id", tid)
	if action.type in [BattleAction.ActionType.ATTACK, BattleAction.ActionType.SKILL]:
		actor.set_meta("actions_taken", int(actor.get_meta("actions_taken", 0)) + 1)
	# critical hits this action (BattleFormulas.roll_crit counts them)
	for c in ctx.get_heroes() + ctx.enemies:
		if c == null or not c.has_meta("crits_pending"):
			continue
		c.remove_meta("crits_pending")
		if c.talents and c.is_alive():
			var oc: Dictionary = c.talents.fx("on_crit")
			var got3: String = c.talents.restore(oc)
			if got3 != "":
				out.append("%s's critical strike restores %s." % [c.name, got3])
			var psp := float(oc.get("party_sp", 0.0))
			if psp > 0.0:
				for a in (ctx.get_heroes() if ctx.is_hero_side(c) else ctx.enemies):
					if a != null and a.is_alive():
						a.restore_sp(int(round(a.max_sp * psp)))
				out.append("%s's example lifts the party (+%d%% SP)." % [c.name, int(round(psp * 100))])
	if dealt_any and actor.has_meta("block_bonus") and action.type in [BattleAction.ActionType.ATTACK, BattleAction.ActionType.SKILL]:
		actor.remove_meta("block_bonus")   # spent on this blow
	if action.type == BattleAction.ActionType.DEFEND and actor.talents:
		var got2: String = actor.talents.restore(actor.talents.fx("on_defend"))
		if got2 != "":
			out.append("%s steadies behind the guard (%s)." % [actor.name, got2])
	return out

## A foe `dead` fell to `action`: extra actions, cooldown cuts, spreading statuses.
func _kill_extras(action: BattleAction, dead: CharacterData) -> Array[String]:
	var out: Array[String] = []
	var actor: CharacterData = action.actor
	if actor.talents and actor.is_alive() and ctx.is_hero_side(dead) != ctx.is_hero_side(actor):
		var rnd := queue.round_number if queue else 1
		if int(actor.talents.fx("kill_extra")) > 0 and int(actor.get_meta("extra_turn_round", -1)) != rnd:
			actor.set_meta("extra_turn", true)   # TurnQueue.advance keeps them up
			actor.set_meta("extra_turn_round", rnd)
			out.append("[color=#ffd166]%s surges on and acts again![/color]" % actor.name)
		var ks: Dictionary = actor.talents.fx("kill_stack")   # Butcher
		if float(ks.get("mult", 0.0)) > 0.0:
			actor.set_meta("kill_stacks", mini(int(actor.get_meta("kill_stacks", 0)) + 1, int(ks.get("max", 3))))
		if actor.talents.fx("kill_vanish"):   # Night Walker
			actor.set_meta("untargetable_turns", 1)
			out.append("%s melts into the shadows." % actor.name)
		var ok_share := actor.talents.sval("overkill", "share")   # Head Hunter
		var over := int(dead.get_meta("overkill", 0))
		if ok_share > 0.0 and over > 0:
			var rest: Array = (ctx.enemies if not ctx.is_hero_side(dead) else ctx.get_heroes()).filter(func(x): return x != null and x != dead and x.is_alive())
			if not rest.is_empty():
				var each := int(round(over * ok_share / rest.size()))
				for x in rest:
					x.take_damage(each, null)
				out.append("The blow carries through %s into the others (%d each)!" % [dead.name, each])
		var used := action.skill_data.name if action.skill_data else ""
		for cd in actor.talents.fx("kill_cd"):
			if cd.has("by") and String(cd.by) != used:
				continue
			var sname := String(cd.get("skill", ""))
			var left := actor.get_skill_cooldown(sname)
			if left > 0:
				var now := 0 if int(cd.get("cut", 99)) >= 99 else maxi(0, left - int(cd.cut))
				if now > 0:
					actor.use_skill_cooldown(sname, now)
				else:
					actor.skill_cooldowns.erase(sname)   # set_cooldown ignores 0
				out.append("%s's %s is ready sooner." % [actor.name, sname])
	# Wildfire, Contagion: a status passes on when its bearer dies
	if dead.status_manager:
		for e in dead.status_manager.active_effects.keys():
			var src: CharacterData = dead.status_manager.source_of(e)
			var nm: String = Skill.StatusEffect.keys()[e]
			if src == null or src.talents == null or not src.talents.spreads(nm):
				continue
			var next: Array = (ctx.enemies if not ctx.is_hero_side(dead) else ctx.get_heroes()).filter(
				func(x): return x != null and x != dead and x.is_alive() and not x.has_status_effect(e))
			if next.is_empty():
				continue
			next[0].apply_status_effect(e, maxi(2, int(dead.status_manager.active_effects[e])))
			next[0].status_manager.sources[e] = weakref(src)
			out.append("%s spreads from %s to %s!" % [nm.capitalize(), dead.name, next[0].name])
	return out

## Does an enemy's shown intent (or a charge-up) threaten `hero` this round?
func is_threatened(hero_c: CharacterData) -> bool:
	for e in ctx.get_living_enemies():
		if e.has_meta("charging"):
			return true
		var a = ctx.intents.get(e, null)
		if not (a is BattleAction):
			continue
		if a.type == BattleAction.ActionType.ATTACK and a.targets.has(hero_c):
			return true
		if a.type == BattleAction.ActionType.SKILL and a.skill_data \
				and a.skill_data.type in [Skill.SkillType.DAMAGE, Skill.SkillType.DRAIN, Skill.SkillType.DEBUFF] \
				and (a.targets.has(hero_c) or a.skill_data.target == Skill.TargetType.ALL_ENEMIES):
			return true
	return false

## A Perfect Guard absorbed `attacker`'s hit on `guard`: no Break pips for the
## hero, the attacker is staggered, and a charged strike is countered.
func _perfect_guard(guard: CharacterData, attacker: CharacterData, charged: bool) -> Array[String]:
	var out: Array[String] = []
	var g = _guard()
	out.append("[color=#90e0ef][b]PERFECT GUARD![/b] %s turns the blow aside.[/color]" % guard.name)
	stats.guards += 1
	var surge := ClassMechanic.on_perfect_guard(guard)
	if surge != "":
		out.append("[color=#ffd166]%s[/color]" % surge)
	if attacker.is_alive() and not attacker.get_meta("broken", false):
		var meter = int(attacker.get_meta("break_meter", 0)) + int(g.get("attacker_pips", 1)) + int(RunState.add("guard_pips"))
		attacker.set_meta("break_meter", meter)
		if meter >= break_max(attacker, false):
			out.append(break_unit(attacker))
	if charged and attacker.is_alive() and guard.is_alive():
		var dmg = int(round(BattleFormulas.hit_damage(guard, attacker, true) * float(g.get("counter_mult", 0.75))))
		if dmg > 0:
			attacker.take_damage(dmg, guard)
			out.append("[color=#90e0ef]%s counters the charged strike for %d![/color]" % [guard.name, dmg])
	return out

## Weakness hits needed to Break `e` (grows each time it is broken).
## Heroes and companions use hero_hits: the same rule as enemies, own threshold.
static func break_max(e: CharacterData, hero := false) -> int:
	var b: Dictionary = cfg().get("break", {})
	var base = int(b.get("regular_hits", 2))
	if hero:
		base = int(b.get("hero_hits", 3))
	elif e.character_class.begins_with("King") or e.has_meta("boss_signature"):
		base = int(b.get("boss_hits", 4))
	elif e.has_meta("elite_affix") or e.has_meta("encounter"):
		base = int(b.get("elite_hits", 3))
	base += int(RunState.add("break_hits_delta"))   # Omen: Brittle
	base += int(RunState.add("hero_break_delta" if hero else "enemy_break_delta"))   # boons: Steadfast, Ruthless
	return max(1, base + int(e.get_meta("times_broken", 0)) * int(b.get("growth_per_break", 1)))

func _is_boss(e: CharacterData) -> bool:
	return e.character_class.begins_with("King") or e.has_meta("boss_signature")

## Did this action hit a weakness of `e` (damage type or element)?
func _weak_hit(action: BattleAction, e: CharacterData) -> bool:
	return not _weak_names(action, e).is_empty()

## Which of `e`'s weaknesses this action hits: ["Blunt", "Fire"].
func _weak_names(action: BattleAction, e: CharacterData) -> Array:
	var out: Array = []
	var physical := true
	var dt := -1
	var elements: Array = []
	if action.type == BattleAction.ActionType.SKILL and action.skill_data:
		physical = action.skill_data.ability_type == Skill.AbilityType.PHYSICAL
		dt = action.skill_data.damage_type
		for el in action.skill_data.elements:
			elements.append(Skill.ElementType.keys()[el])
	if physical:
		var t = DamageTypes.attack_type(action.actor, dt)
		if DamageTypes.multiplier(e, t) > 1.05:
			out.append(DamageTypes.Type.keys()[t].capitalize())
	if e.elemental_resistances:
		for n in elements:
			if ElementalDamage.Element.has(n) and e.elemental_resistances.get_total_weakness(ElementalDamage.Element[n]) > 0.0:
				out.append(String(n).capitalize())
	return out

## Break `e` (enemy or hero): it loses its next turn and takes extra damage
## until then. Breaking an enemy also fills the party's Link gauge.
func break_unit(e: CharacterData) -> String:
	var is_hero = ctx.is_hero(e)
	e.set_meta("broken", true)
	e.set_meta("break_meter", 0)
	e.set_meta("times_broken", int(e.get_meta("times_broken", 0)) + 1)
	e.is_stunned = true            # loses its next turn
	var extra = ""
	if e.has_meta("charging"):
		e.remove_meta("charging")
		extra = " Its charge is broken!"
	if int(e.get_meta("barrier", 0)) > 0:
		e.set_meta("barrier", 0)
		extra += " The barrier shatters!"
	ctx.intents.erase(e)
	if is_hero:
		stats.setbacks += 1
	else:
		stats.breaks += 1
		var heal = RunState.add("break_heal")   # boon: Vigor
		if heal > 0.0:
			for h in ctx.get_living_heroes():
				h.heal(int(round(h.max_hp * heal)))
			extra += " [color=#7bd389]Vigor: your party recovers %d%% HP.[/color]" % int(round(heal * 100))
	if not is_hero and Bestiary.tracks(ctx):
		Bestiary.add_break(ctx.player, e)
		var learned = Bestiary.study(ctx.player, e)
		if not learned.is_empty():
			extra += " [color=#c77dff]Studied: weak to %s.[/color]" % ", ".join(learned)
	if is_hero:
		return "[color=#ff6b6b][b]BREAK![/b] %s is staggered and loses the next turn.%s[/color]" % [e.name, extra.replace("Its", "The")]
	add_link(_brk().get("link_gain", 25))
	var surge := ClassMechanic.on_foe_broken(e)   # Grace, Bloodlust, Chi... feed on it
	if surge != "":
		extra += " [color=#ffd166]%s[/color]" % surge
	return "[b]BREAK![/b] %s is staggered and loses its next turn.%s" % [e.name, extra]

## Kept for older callers: Break an enemy.
func break_enemy(e: CharacterData) -> String:
	return break_unit(e)

static func clear_break(c: CharacterData) -> void:
	if c == null:
		return
	for m in ["broken", "break_meter", "times_broken", "perfect_guard"]:
		if c.has_meta(m):
			c.remove_meta(m)

func _next_hero_after(actor: CharacterData) -> CharacterData:
	for c in queue.queue:
		if c != actor and ctx.is_hero(c) and c.is_alive():
			return c
	return null

## Stats including rounds (from the turn queue), for challenge checks.
func battle_stats() -> Dictionary:
	var out = stats.duplicate()
	out["rounds"] = queue.round_number if queue else 1
	return out

# ------------------------------------------------------------------ turn start

## Call at the start of `actor`'s turn, before the stun check. Returns a log line.
func on_turn_start(actor: CharacterData) -> String:
	if Summons.is_summon(actor):
		var gone := Summons.on_turn_start(actor)   # its time is up
		if gone != "":
			return gone
	if actor.has_meta("perfect_guard"):
		actor.remove_meta("perfect_guard")
	if actor.get_meta("broken", false):
		actor.set_meta("broken", false)   # this skipped turn is the recovery
		return "%s recovers from the break." % actor.name
	return ""

# ------------------------------------------------------------------ elites

func _affix_checks(e: CharacterData, hp_before: int) -> Array[String]:
	var out: Array[String] = []
	var aff = String(e.get_meta("elite_affix", ""))
	if aff == "":
		return out
	var a: Dictionary = EliteAffixes.affix(aff)
	match aff:
		"enraged":
			if e.is_alive() and not e.get_meta("enraged_done", false) and float(e.current_hp) / max(1, e.max_hp) < float(a.get("threshold", 0.5)):
				e.set_meta("enraged_done", true)
				e.damage_multiplier *= float(a.get("damage_mult", 1.35))
				e.apply_status_effect(Skill.StatusEffect.ENRAGED, 99)
				out.append("[color=orange]%s flies into a rage![/color]" % e.name)
		"splitting":
			if not e.is_alive() and hp_before > 0 and not e.get_meta("split_done", false):
				e.set_meta("split_done", true)
				for i in range(int(a.get("count", 2))):
					var child = EliteAffixes.make_fragment(e, float(a.get("hp_frac", 0.35)), i + 1, ctx.current_floor)
					if child:
						pending_spawns.append(child)
				out.append("[color=orange]%s splits apart![/color]" % e.name)
	return out

## Hand spawned enemies to the battle: adds them to the context and the turn
## order, and returns them so the caller can wire AI and UI.
func take_spawns() -> Array[CharacterData]:
	var out: Array[CharacterData] = pending_spawns.duplicate()
	pending_spawns.clear()
	for c in out:
		ctx.enemies.append(c)
		queue.join(c, false)
	return out

## Damage types and elements `e` is weak to: ["Blunt", "Fire"].
static func weaknesses(e: CharacterData) -> Array:
	var out: Array = []
	for t in DamageTypes.Type.values():
		if DamageTypes.multiplier(e, t) > 1.05:
			out.append(DamageTypes.Type.keys()[t].capitalize())
	if e.elemental_resistances:
		for n in ElementalDamage.Element.keys():
			if n in ["NONE", "PHYSICAL"]:
				continue
			if e.elemental_resistances.get_total_weakness(ElementalDamage.Element[n]) > 0.0:
				out.append(n.capitalize())
	return out

# ------------------------------------------------------------------ descriptions

## "Fireball → Mira", "⚠ CHARGING Avalanche Slam (everyone)", "" when unknown.
static func describe_intent(e: CharacterData, intents: Dictionary = {}) -> String:
	if not e.is_alive():
		return ""
	if e.get_meta("broken", false):
		return "[color=#ffd166]BROKEN - loses its turn[/color]"
	if e.has_meta("charging"):
		return "[color=#ff6b6b]⚠ CHARGING %s[/color]" % e.get_meta("charging")
	var a = intents.get(e, null)
	if not (a is BattleAction):
		return ""
	var who = ""
	if not a.targets.is_empty() and a.targets[0] != null:
		who = a.targets[0].name.get_slice(" ", 0)
	match a.type:
		BattleAction.ActionType.ATTACK:
			return "Attack → %s" % who
		BattleAction.ActionType.DEFEND:
			return "Defend"
		BattleAction.ActionType.CHARGE:
			return "[color=#ff6b6b]⚠ Gathering power[/color]"
		BattleAction.ActionType.ITEM:
			return "Item: %s" % a.item_data.display_name
		BattleAction.ActionType.SKILL:
			var s: Skill = a.skill_data
			var tgt = who
			if s.target == Skill.TargetType.ALL_ENEMIES:
				tgt = "everyone"
			elif s.target in [Skill.TargetType.SELF, Skill.TargetType.ALL_ALLIES, Skill.TargetType.ALLY]:
				tgt = "allies" if s.target == Skill.TargetType.ALL_ALLIES else (who if who != "" else "self")
			var col = "#ff9f6b" if s.type in [Skill.SkillType.DAMAGE, Skill.SkillType.DRAIN] else "#b8c0ff"
			return "[color=%s]%s → %s[/color]" % [col, s.name, tgt]
	return ""
