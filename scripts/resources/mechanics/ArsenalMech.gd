# res://scripts/resources/mechanics/ArsenalMech.gd
# Myrmidon: Arsenal. The weapon master attacks twice a turn (the second at
# 80%) and carries more than one weapon: when a battle starts, the weapon in
# hand and the best carried weapon of each other family (up to `sets` in all)
# make its arsenal. Swapping is a free action once per turn; the first attack
# after a swap is a Swap Strike (+20%, and the new family's edge always fires).
#
# Family edges while held (conf "families"): sword counters, axe sunders
# armour (stacks; the whole party hits a sundered foe harder), spear is quick
# (agility), dagger crits, mace staggers.
#
# Talents ("mechanic"): extra_sets, swaps (more free swaps a turn),
# second_full (the second attack at full damage), swap_strike (more Swap
# Strike damage), drill (Swap Strike +x per family used this battle),
# swap_dodge (dodge on a turn you swapped), steady (Mercenary: +x damage per
# turn without a swap, up to 5), steady_keep (a swap keeps the stack once).
extends ClassMech

func families() -> Dictionary:
	return conf.get("families", {})

## A weapon's family ("sword", "axe"...), or "".
static func fam(w) -> String:
	if not w is Equipment:
		return ""
	var k := String(w.key) if String(w.key) != "" else EquipmentKeyHelper.get_equipment_key(w)
	return WeaponArts.family_of(k)

func held_family(c: CharacterData) -> String:
	return fam(c.equipment.get("main_hand"))

func edge(c: CharacterData, key: String) -> float:
	return float(families().get(held_family(c), {}).get(key, 0.0))

func arsenal(c: CharacterData) -> Array:
	return get_res(c, "arsenal", [])

## The stowed weapons that can be swapped in (still carried, not in hand).
func stowed(c: CharacterData) -> Array:
	var out: Array = []
	for w in arsenal(c):
		if w is Equipment and w != c.equipment.get("main_hand") and c.inventory.items.has(String(w.inventory_key)):
			out.append(w)
	return out

func start(c: CharacterData) -> void:
	var sets: int = int(cfg.get("sets", 2)) + mini(1, int(fx(c, "extra_sets")))
	var list: Array = []
	var have: Array = []
	var hand = c.equipment.get("main_hand")
	if hand is Equipment:
		list.append(hand)
		have.append(fam(hand))
	# the best carried weapon of each other family
	var best: Dictionary = {}
	for k in c.inventory.items:
		var it = c.inventory.items[k].item
		if not it is Equipment or not String(it.type) in ["one_handed", "two_handed"] or not it.can_equip(c):
			continue
		var f := fam(it)
		if f == "" or f in have:
			continue
		if not best.has(f) or float(it.damage) > float(best[f].damage):
			best[f] = it
	var fams: Array = best.keys()
	fams.sort_custom(func(a, b): return float(best[a].damage) > float(best[b].damage))
	for f in fams:
		if list.size() >= sets:
			break
		list.append(best[f])
	set_res(c, "arsenal", list)
	set_res(c, "used_families", have.duplicate())

func on_turn_start(c: CharacterData) -> String:
	var swapped := int(get_res(c, "swaps", 0)) > 0
	set_res(c, "swaps", 0)
	set_res(c, "swapped_turn", false)
	if fx(c, "steady") > 0.0:
		if swapped and not bool(get_res(c, "steady_kept", false)) and fx(c, "steady_keep") > 0.0:
			set_res(c, "steady_kept", true)        # Iron Gauntlet: one swap is forgiven
		elif swapped:
			set_res(c, "steady", 0)
		else:
			add_res(c, "steady", 1, 5)
	return ""

func extra_attacks(c: CharacterData) -> int:
	return int(cfg.get("extra_attacks", 1)) + int(fx(c, "extra_attacks"))

func free_actions(c: CharacterData) -> Array:
	var allowed: int = int(cfg.get("swaps", 1)) + int(fx(c, "swaps"))
	if int(get_res(c, "swaps", 0)) >= allowed:
		return []
	var out: Array = []
	var i := 0
	for w in stowed(c):
		var f := fam(w)
		out.append({"id": "swap_%d" % i, "label": "⇄ %s" % String(w.display_name),
			"tip": "Swap to your %s: %s. The next attack is a Swap Strike." % [f, _edge_text(f)]})
		i += 1
	return out

func do_free_action(c: CharacterData, id: String) -> String:
	if not id.begins_with("swap_"):
		return ""
	var list := stowed(c)
	var i := int(id.trim_prefix("swap_"))
	if i < 0 or i >= list.size():
		return ""
	var w: Equipment = list[i]
	if c.equipment.get("main_hand"):
		c.unequip_item("main_hand")   # into the bag, so the new one takes the main hand
	c.equip_item(w)
	set_res(c, "swaps", int(get_res(c, "swaps", 0)) + 1)
	set_res(c, "swapped_turn", true)
	set_res(c, "swap_strike", true)
	var f := fam(w)
	var used: Array = get_res(c, "used_families", []).duplicate()
	if not f in used:
		used.append(f)
	set_res(c, "used_families", used)
	return "%s swaps to %s." % [c.name, w.display_name]

func _edge_text(fam: String) -> String:
	return String(families().get(fam, {}).get("text", ""))

func damage_mult(c: CharacterData, _target: CharacterData, physical: bool, skill) -> float:
	var m := 1.0
	if skill == null and int(c.get_meta("cm_attacks_made", 0)) >= 1 and fx(c, "second_full") <= 0.0:
		m *= float(cfg.get("second_attack", 0.8))
	if skill == null and bool(get_res(c, "swap_strike", false)):
		var used: int = get_res(c, "used_families", []).size()
		m *= 1.0 + float(cfg.get("swap_strike", 0.2)) + fx(c, "swap_strike") + fx(c, "drill") * used
	if physical and fx(c, "steady") > 0.0:
		m *= 1.0 + fx(c, "steady") * int(get_res(c, "steady", 0))
	return m

func flat(c: CharacterData) -> Dictionary:
	var out := {}
	if edge(c, "crit") > 0.0:
		out["critical_hit_rate"] = edge(c, "crit")
	if edge(c, "agility") > 0.0:
		out["agility"] = edge(c, "agility")
	if bool(get_res(c, "swapped_turn", false)) and fx(c, "swap_dodge") > 0.0:
		out["dodge"] = fx(c, "swap_dodge")
	return out

func on_attack_hit(c: CharacterData, target: CharacterData, _damage: int) -> String:
	var sure := bool(get_res(c, "swap_strike", false))
	set_res(c, "swap_strike", false)
	if sure and not target.is_alive():
		ClassMechanic.peak(c, "a Swap Strike kill")
	return _edge(c, target, sure, "Swap Strike" if sure else "")

## Gauntlet Strike: the held weapon's edge always fires.
func after_skill(skill, c: CharacterData, targets: Array, r: Dictionary, _state: Dictionary) -> String:
	if not bool(mech(skill, "edge", false)) or int(r.get("damage", 0)) <= 0 or targets.is_empty():
		return ""
	return _edge(c, targets[0], true, "")

## The held family's edge on `target` (`sure`: it always fires).
func _edge(c: CharacterData, target: CharacterData, sure: bool, label: String) -> String:
	if target == null or not target.is_alive():
		return (" (%s)" % label) if label != "" else ""
	var bits: Array = []
	if label != "":
		bits.append(label)
	var sunder := edge(c, "sunder")
	if sunder > 0.0:
		var top := int(families().get("axe", {}).get("stacks", 3))
		var n: int = mini(top, int(target.get_meta("cm_sundered", 0)) + (2 if sure else 1))
		target.set_meta("cm_sundered", n)
		target.set_meta("cm_sunder_each", sunder)
		bits.append("armour sundered x%d" % n)
	var stagger := edge(c, "stagger")
	if stagger > 0.0 and (sure or RandomManager.randf() < stagger):
		target.apply_status_effect(Skill.StatusEffect.STAGGERED, 1)
		bits.append("staggered")
	var bleed := edge(c, "bleed")
	if bleed > 0.0 and (sure or RandomManager.randf() < bleed):
		target.apply_status_effect(Skill.StatusEffect.BLEED, 3)
		bits.append("bleeding")
	if sure and edge(c, "counter") > 0.0:
		set_res(c, "riposte_ready", true)
		bits.append("on guard")
	return (" (%s)" % ", ".join(bits)) if not bits.is_empty() else ""

## Sword edge: a chance to strike back when hit (sure after a Swap Strike).
func on_damaged(c: CharacterData, _amount: int, attacker: CharacterData) -> void:
	if attacker == null or attacker == c or not c.is_alive() or not attacker.is_alive() or c.has_meta("cm_countering"):
		return
	var chance := edge(c, "counter")
	if chance <= 0.0:
		return
	if not bool(get_res(c, "riposte_ready", false)) and RandomManager.randf() >= chance:
		return
	set_res(c, "riposte_ready", false)
	c.set_meta("cm_countering", true)
	var dmg := BattleFormulas.finalize(BattleFormulas.hit_damage(c, attacker, true) * float(families().get("sword", {}).get("counter_power", 0.6)))
	attacker.take_damage(dmg, null)
	c.remove_meta("cm_countering")

func describe(c: CharacterData) -> String:
	var names: Array = []
	for w in stowed(c):
		names.append(fam(w).capitalize())
	var held := held_family(c).capitalize() if held_family(c) != "" else "Fists"
	var s := "Arsenal: %s" % held
	if not names.is_empty():
		s += " ⇄ " + ", ".join(names)
	if fx(c, "steady") > 0.0:
		s += " · Steady " + pips(int(get_res(c, "steady", 0)), 5)
	return s

## Between the two attacks, swap for a Swap Strike (not the Mercenary, who
## holds one weapon for the steady bonus).
func ai_free(c: CharacterData, _ctx) -> Array:
	if fx(c, "steady") > 0.0 or int(c.get_meta("cm_attacks_made", 0)) < 1:
		return []
	var acts := free_actions(c)
	return [String(acts[0].id)] if not acts.is_empty() else []

## Backstab a foe that's low; the ultimate when it's ready; otherwise the
## double attack (it out-damages most single skills).
func ai_pick(c: CharacterData, ctx) -> String:
	var foes: Array = ctx.get_living_enemies() if ctx.is_hero_side(c) else ctx.get_living_side()
	var low := false
	for f in foes:
		if float(f.current_hp) / maxf(1.0, float(f.max_hp)) < 0.4:
			low = true
	for sn in c.get_battle_skills() if c.has_method("get_battle_skills") else c.skills:
		var s: Skill = c.get_skill_instance(sn)
		if s == null or c.get_skill_cooldown(sn) > 0 or not s.can_afford(c):
			continue
		if s.category == "ULTIMATE" and s.type == Skill.SkillType.DAMAGE:
			return sn
		if sn == "Backstab" and low:
			return sn
	return "@attack"

## Break or Perfect Guard: one more free swap this turn (or the next).
func surge(c: CharacterData, _why: String) -> String:
	set_res(c, "swaps", maxi(-1, int(get_res(c, "swaps", 0)) - 1))
	var used: Array = c.get_meta("cm_free_used", []).filter(func(x): return not String(x).begins_with("swap_"))
	c.set_meta("cm_free_used", used)
	return "%s: a free swap" % c.name
