# res://tests/affix_check.gd
# Generates a fixed set of seeded gear and prints one line per item (name,
# rarity, stat bonuses, on-hit status and chance, bonus damage). Run it before
# and after changing data/affixes.json or the generators to see what moved.
#   godot --headless res://tests/affix_check.tscn
extends Node

func _ready() -> void:
	RandomManager.seed = 4242
	seed(4242)
	var ids := ["short_sword", "greatsword", "dagger", "staff", "cloth_cap","cloth_robe","cloth_gloves","cloth_pants"]
	var n := 0
	for tier in range(6):
		for floor in [1, 5, 10, 20, 25]:
			for id in ids:
				var e = ItemManager.create_equipment_for_floor(id, floor, tier)
				if e == null:
					continue
				var mods := {}
				for k in e.stat_modifiers:
					mods[Skill.AttributeTarget.keys()[k]] = e.stat_modifiers[k]
				print("AFFIX|%s|%s|%s|%s|%.4f|%d|%s" % [e.display_name, e.rarity, JSON.stringify(mods, "", true),
					Skill.StatusEffect.keys()[e.status_effect_type], e.status_effect_chance, e.bonus_damage, e.flavor_text])
				n += 1
	print("AFFIX ITEMS %d" % n)
	get_tree().quit()
