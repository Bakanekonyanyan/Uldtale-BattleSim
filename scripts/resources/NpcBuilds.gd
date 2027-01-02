# res://scripts/resources/NpcBuilds.gd
# How NPC adventurers build their characters (data/npc_builds.json): a
# playstyle per talent branch, picked by their traits and kept; attribute
# points by the playstyle's stat weights shifted by traits; talents start in
# the playstyle's branch (forks by temperament: AutoBattler.fork_pick).
class_name NpcBuilds
extends RefCounted

const STATS := ["vitality", "strength", "dexterity", "intelligence", "faith", "mind", "endurance", "arcane", "agility", "fortitude"]

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("npc_builds")
	return d if d is Dictionary else {}

static func styles(cls: String) -> Dictionary:
	return cfg().get("classes", {}).get(cls, {})

## The adventurer's playstyle id: stored, else picked by traits and stored.
## Without traits (sims, tests) it follows "branch" (an index) and isn't stored.
static func style_id(npc: Dictionary) -> String:
	var all := styles(String(npc.get("cls", "")))
	if all.is_empty():
		return ""
	if all.has(String(npc.get("style", ""))):
		return String(npc.style)
	var keys: Array = all.keys()
	if npc.get("traits", []).is_empty():
		return String(keys[clamp(int(npc.get("branch", 0)), 0, keys.size() - 1)])
	npc["style"] = pick(npc)
	return String(npc.style)

## Weighted by the playstyles' trait bias; a stable coin per adventurer.
static func pick(npc: Dictionary) -> String:
	var all := styles(String(npc.get("cls", "")))
	var total := 0.0
	var w := {}
	for k in all:
		var m := 1.0
		for t in npc.get("traits", []):
			m *= float(all[k].get("traits", {}).get(t, 1.0))
		w[k] = m
		total += m
	var roll := float(abs(hash("%s|%s|style" % [npc.get("id", 0), npc.get("name", "")])) % 10000) / 10000.0 * total
	for k in w:
		roll -= float(w[k])
		if roll <= 0.0:
			return String(k)
	return String(all.keys()[0]) if not all.is_empty() else ""

static func style(npc: Dictionary) -> Dictionary:
	return styles(String(npc.get("cls", ""))).get(style_id(npc), {})

static func style_name(npc: Dictionary) -> String:
	return String(style(npc).get("name", ""))

## Stat weights: base_stats + the playstyle's, times each trait's shifts.
static func weights(npc: Dictionary) -> Dictionary:
	var w := {}
	for s in cfg().get("settings", {}).get("base_stats", {}):
		w[s] = float(cfg().settings.base_stats[s])
	var st: Dictionary = style(npc).get("stats", {})
	for s in st:
		w[s] = float(w.get(s, 0.0)) + float(st[s])
	for t in npc.get("traits", []):
		var sh: Dictionary = cfg().get("trait_stats", {}).get(t, {})
		for s in sh:
			if w.has(s):
				w[s] = float(w[s]) * float(sh[s])
	return w

## Spend p's unspent attribute points by the weights: each point goes to the
## stat furthest below its share (so the build keeps its shape level by level).
static func spend_points(p: CharacterData, npc: Dictionary) -> bool:
	var w := weights(npc)
	if w.is_empty() or p.attribute_points <= 0:
		return false
	var spent: Dictionary = p.get_meta("npc_spent", {}) if p.has_meta("npc_spent") else {}
	while p.attribute_points > 0:
		var best := ""
		var best_need := -INF
		var total := 1.0
		for s in spent:
			total += float(spent[s])
		var wsum := 0.0
		for s in w:
			wsum += float(w[s])
		for s in w:
			var need = float(w[s]) / wsum * total - float(spent.get(s, 0))
			if need > best_need:
				best_need = need
				best = s
		p.set(best, int(p.get(best)) + 1)
		spent[best] = int(spent.get(best, 0)) + 1
		p.attribute_points -= 1
	p.set_meta("npc_spent", spent)
	p.calculate_secondary_attributes()
	return true

## The playstyle's branch as an index into the class's talent branches.
static func branch_index(p: CharacterData, npc: Dictionary) -> int:
	var b := String(style(npc).get("branch", ""))
	var branches = TalentManager.branches_for(p.character_class)
	for i in range(branches.size()):
		if String(branches[i].id) == b:
			return i
	return int(npc.get("branch", 0))
