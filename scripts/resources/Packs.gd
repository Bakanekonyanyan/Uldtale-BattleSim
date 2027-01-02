# res://scripts/resources/Packs.gd
# How much you can carry (data/packs.json). Base slots plus the backpack you
# bought at the shop. Loot over the limit isn't lost: you carry it, but you're
# Overburdened - slower, frailer, less steady - until you stash or sell it.
class_name Packs
extends RefCounted

static var _cfg: Dictionary = {}

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var f := FileAccess.open("res://data/packs.json", FileAccess.READ)
		if f:
			var d = JSON.parse_string(f.get_as_text())
			_cfg = d if d is Dictionary else {}
	return _cfg

static func tiers() -> Array:
	return cfg().get("tiers", [])

## How many backpack tiers you own (0 = none).
static func tier(player: CharacterData) -> int:
	return int(player.town_state.get("pack_tier", 0)) if player else 0

static func current(player: CharacterData) -> Dictionary:
	var t := tier(player)
	return tiers()[t - 1] if t > 0 and t <= tiers().size() else {}

## The next backpack for sale, or {} if you have the best.
static func next(player: CharacterData) -> Dictionary:
	var t := tier(player)
	return tiers()[t] if t < tiers().size() else {}

static func capacity(player: CharacterData) -> int:
	return int(cfg().get("base_capacity", 50)) + int(current(player).get("slots", 0))

## Set the pack's limit from the backpack owned (on load and purchase).
static func sync(player: CharacterData) -> void:
	if player and player.inventory:
		player.inventory.capacity = capacity(player)

## Slots over the limit.
static func over(player: CharacterData) -> int:
	if player == null or player.inventory == null:
		return 0
	return maxi(0, player.inventory.items.size() - player.inventory.capacity)

## Overburdened stat penalties (CharacterData.get_all_flat_bonuses).
static func flat(player: CharacterData) -> Dictionary:
	var n := mini(over(player), int(cfg().get("overburdened", {}).get("max_slots", 15)))
	if n <= 0:
		return {}
	var out := {}
	var per: Dictionary = cfg().get("overburdened", {}).get("per_slot", {})
	for k in per:
		out[k] = float(per[k]) * n
	return out

## "Overburdened (5 over): Agility -5, Vitality -5, Fortitude -5", or "".
static func describe(player: CharacterData) -> String:
	var f := flat(player)
	if f.is_empty():
		return ""
	var bits: Array = []
	for k in f:
		bits.append("%s %d" % [String(k).capitalize(), int(f[k])])
	return "Overburdened (%d over): %s" % [over(player), ", ".join(bits)]

## "" if you can buy the next backpack, else why not.
static func why_not_buy(player: CharacterData) -> String:
	var n := next(player)
	if n.is_empty():
		return "You already carry the best pack there is."
	if player.currency.copper < int(n.get("price", 0)):
		return "You can't afford it."
	return ""

static func buy(player: CharacterData) -> Dictionary:
	var w := why_not_buy(player)
	if w != "":
		return {"ok": false, "reason": w}
	var n := next(player)
	if not player.currency.subtract(int(n.get("price", 0))):
		return {"ok": false, "reason": "You can't afford it."}
	player.town_state["pack_tier"] = tier(player) + 1
	sync(player)
	player.calculate_secondary_attributes()
	return {"ok": true, "reason": "You buy the %s. Your pack holds %d now." % [String(n.get("name", "pack")), player.inventory.capacity]}
