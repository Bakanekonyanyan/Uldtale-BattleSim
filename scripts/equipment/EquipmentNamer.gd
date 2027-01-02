# EquipmentNamer.gd
# Generates procedural names and flavor text
# Responsibility: Build names from stat mods, status effects, and pantheon

class_name EquipmentNamer
extends RefCounted


# Name words, statuses and gods come from data/affixes.json (Content Manager: Affixes).

func _cfg() -> Dictionary:
	var d = DataRegistry.get_data("affixes")
	return d if d is Dictionary else {}

func _words(kind: String, key: int, enum_keys: Array, field: String) -> Array:
	if key < 0 or key >= enum_keys.size():
		return []
	return _cfg().get(kind, {}).get(String(enum_keys[key]), {}).get(field, [])

func _gods() -> Dictionary:
	return _cfg().get("gods", {})

# === NAME GENERATION ===

func generate_name(data: Dictionary) -> Dictionary:
	"""Generate full name and flavor text"""
	var base_name = data.base_name
	var rarity = data.rarity
	var stat_mods = data.stat_modifiers
	var status = data.status_effect
	var type = data.type
	
	if rarity == "common":
		return {"full_name": base_name, "flavor_text": ""}
	
	var rules: Dictionary = _cfg().get("rarities", {}).get(rarity, {})
	# Choose pantheon
	var pantheon = _choose_pantheon(status)
	var pantheon_data: Dictionary = _gods().get(pantheon, {"domain": "", "adjectives": [], "verbs": []})
	
	# Build prefixes
	var prefixes = []
	
	# Status prefix
	var descriptors = _words("statuses", status, Skill.StatusEffect.keys(), "words") if status != Skill.StatusEffect.NONE else []
	if not descriptors.is_empty():
		prefixes.append(descriptors[RandomManager.randi() % descriptors.size()])
	
	# Secondary affix word (crit chance, dodge...)
	var extra_affixes: Dictionary = data.get("secondary_modifiers", {})
	for stat in extra_affixes:
		var sw: Array = _cfg().get("secondary", {}).get(String(stat), {}).get("words", [])
		if not sw.is_empty():
			prefixes.append(sw[RandomManager.randi() % sw.size()])
		break
	
	# Primary stat prefix
	if not stat_mods.is_empty():
		var sorted = _sort_stats(stat_mods)
		var primary = sorted[0]["stat"]
		var options = _words("stats", primary, Skill.AttributeTarget.keys(), "prefixes")
		if not options.is_empty():
			prefixes.append(options[RandomManager.randi() % options.size()])
	
	# Secondary stat prefix (epic/legendary only)
	if rules.get("second_prefix", false) and stat_mods.size() > 1:
		var sorted = _sort_stats(stat_mods)
		var secondary = sorted[1]["stat"]
		var options = _words("stats", secondary, Skill.AttributeTarget.keys(), "second_prefixes")
		if not options.is_empty():
			prefixes.append(options[RandomManager.randi() % options.size()])
	
	# Build suffix
	var suffix = ""
	if rules.get("suffix", false):
		var verbs: Array = pantheon_data.get("verbs", [])
		if not verbs.is_empty():
			suffix = "of " + verbs[RandomManager.randi() % verbs.size()]
	
	# Combine
	var full_name = " ".join(prefixes)
	if full_name:
		full_name += " " + base_name
	else:
		full_name = base_name
	
	if suffix:
		full_name += " " + suffix
	
	# Flavor text
	var flavor = "Blessed by %s, the god of %s." % [pantheon, pantheon_data["domain"]]
	if rarity in ["epic", "legendary"]:
		flavor += " This %s radiates otherworldly power." % type
	else:
		flavor += " A fine %s touched by divine essence." % type
	
	return {"full_name": full_name, "flavor_text": flavor}

# === HELPERS ===

func _choose_pantheon(status: Skill.StatusEffect) -> String:
	"""Choose pantheon based on status or random"""
	var god = String(_cfg().get("statuses", {}).get(String(Skill.StatusEffect.keys()[status]), {}).get("god", "")) if status != Skill.StatusEffect.NONE else ""
	if god != "" and _gods().has(god):
		return god
	var keys = _gods().keys().filter(func(k): return not String(k).begins_with("_"))
	if keys.is_empty():
		return ""
	return keys[RandomManager.randi() % keys.size()]

func _sort_stats(stat_mods: Dictionary) -> Array:
	"""Sort stat modifiers by value"""
	var sorted = []
	for stat in stat_mods:
		sorted.append({"stat": stat, "value": stat_mods[stat]})
	sorted.sort_custom(func(a, b): return a["value"] > b["value"])
	return sorted

func get_status_color(status: Skill.StatusEffect) -> String:
	"""Get color for status effect display"""
	match status:
		Skill.StatusEffect.BURN:
			return "orange"
		Skill.StatusEffect.FREEZE:
			return "cyan"
		Skill.StatusEffect.POISON:
			return "green"
		Skill.StatusEffect.SHOCK:
			return "yellow"
		Skill.StatusEffect.SOAKED:
			return "dodgerblue"
		_:
			return "purple"
