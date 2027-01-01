# res://scripts/resources/CompanionKit.gd
# Gear you lend your companions (the Character screen's Companions tab).
#
#   - companions are rebuilt for every expedition with gear of their own
#     (AutoBattler.build_hero); a piece you give them replaces theirs in that
#     slot, every time, until you take it back
#   - it stays yours: take it back any time, and it comes back to your pack
#     when they leave the party
#   - items (potions and the like) need no giving: the party shares your pack
#   - given mid-expedition, the piece goes on at once
# State: npc["kit"] = {slot: equipment save dict} (SaveManager.equipment_to_save)
class_name CompanionKit
extends RefCounted

const SLOTS := ["main_hand", "off_hand", "head", "chest", "hands", "legs", "feet"]
const SLOT_NAMES := {"main_hand": "Main hand", "off_hand": "Off hand", "head": "Head", "chest": "Chest",
	"hands": "Hands", "legs": "Legs", "feet": "Feet"}

static func kit(n: Dictionary) -> Dictionary:
	if not n.has("kit"):
		n["kit"] = {}
	return n.kit

static func given(n: Dictionary, slot: String) -> Equipment:
	var d = kit(n).get(slot)
	return SaveManager.equipment_from_save(d) if d is Dictionary else null

## The companion as they'd set out now (their own gear plus yours).
static func preview(n: Dictionary) -> CharacterData:
	return AutoBattler.build_hero(n)

## Put what you gave them on `hero` (called from AutoBattler.build_hero).
static func apply(hero: CharacterData, n: Dictionary) -> void:
	for slot in SLOTS:
		var e := given(n, slot)
		if e == null:
			continue
		_wear(hero, slot, e)
	hero.calculate_secondary_attributes()

static func _wear(hero: CharacterData, slot: String, e: Equipment) -> void:
	_strip(hero, slot)
	# a two-handed weapon leaves no room for an off hand (theirs goes)
	if slot == "main_hand" and e.blocks_offhand and hero.equipment.get("off_hand") is Equipment and not e.allows_offhand(hero, hero.equipment.off_hand):
		_strip(hero, "off_hand")
	if slot == "off_hand" and hero.equipment.get("main_hand") is Equipment and hero.equipment.main_hand.blocks_offhand \
			and not hero.equipment.main_hand.allows_offhand(hero, e):
		_strip(hero, "main_hand")
	hero.equipment[slot] = e
	e.apply_effects(hero)
	if e.has_method("apply_stat_modifiers"):
		e.apply_stat_modifiers(hero)

## Your pack's gear `n` could wear: [{key, item}].
static func offers(player: CharacterData, n: Dictionary, who: CharacterData = null) -> Array:
	var out: Array = []
	if who == null:
		who = preview(n)
	for key in player.inventory.items:
		var it = player.inventory.items[key].get("item")
		if it is Equipment and it.can_equip(who):
			out.append({"key": key, "item": it})
	out.sort_custom(func(a, b): return String(a.item.slot) + String(a.item.display_name) < String(b.item.slot) + String(b.item.display_name))
	return out

## The slot a piece goes in for `n` (a dual-wieldable blade fills an empty
## off hand when the main hand already holds one of yours).
static func slot_for(n: Dictionary, e: Equipment, who: CharacterData) -> String:
	if e.slot == "main_hand" and e.dual_wieldable and e.can_dual_wield(who) and kit(n).has("main_hand") and not kit(n).has("off_hand"):
		return "off_hand"
	return String(e.slot)

## Give the piece at inventory `key` to `n`. Returns {ok, text}.
static func give(player: CharacterData, n: Dictionary, key: Variant, slot := "") -> Dictionary:
	if not player.inventory.items.has(key):
		return {"ok": false, "text": "You don't have that."}
	var e = player.inventory.items[key].item
	if not (e is Equipment):
		return {"ok": false, "text": "Only gear can be given. Potions and other items are shared: the party uses your pack."}
	var who := preview(n)
	if not e.can_equip(who):
		return {"ok": false, "text": "%s can't use %s." % [n.get("name", "They"), e.display_name]}
	if slot == "":
		slot = slot_for(n, e, who)
	var back: Array = []
	if kit(n).has(slot):
		back.append(take_back(player, n, slot, false))
	# a two-handed weapon: they hand back the off hand you gave them
	if slot == "main_hand" and e.blocks_offhand and kit(n).has("off_hand"):
		var off := given(n, "off_hand")
		if off and not e.allows_offhand(who, off):
			back.append(take_back(player, n, "off_hand", false))
	player.inventory.remove_item(key, 1)
	kit(n)[slot] = SaveManager.equipment_to_save(e)
	_live(player, n, slot, e)
	var text := "%s now carries your %s (%s)." % [n.get("name", "?"), e.display_name, SLOT_NAMES.get(slot, slot)]
	back = back.filter(func(s): return s != "")
	if not back.is_empty():
		text += " " + " ".join(back)
	return {"ok": true, "text": text}

## Take the piece in `slot` back into your pack. Returns a log line.
static func take_back(player: CharacterData, n: Dictionary, slot: String, live := true) -> String:
	var e := given(n, slot)
	if e == null:
		return ""
	kit(n).erase(slot)
	player.inventory.add_item(e, 1, true)
	if live:
		_live(player, n, slot, null)
	return "%s hands back your %s." % [n.get("name", "?"), e.display_name]

## Everything back (they leave the party).
static func return_all(player: CharacterData, n: Dictionary) -> Array:
	var lines: Array = []
	for slot in kit(n).keys():
		var l := take_back(player, n, String(slot), false)
		if l != "":
			lines.append(l)
	return lines

## Mid-expedition: the companion already out with you changes at once.
static func _live(player: CharacterData, n: Dictionary, slot: String, e: Equipment) -> void:
	for a in PartyManager.allies:
		if int(a.get_meta("npc_id", -1)) == int(n.get("id", -2)):
			if e:
				var copy := SaveManager.equipment_from_save(SaveManager.equipment_to_save(e))
				_wear(a, slot, copy)
			else:
				_strip(a, slot)
			a.calculate_secondary_attributes()

## Take off what's in `slot` without putting it anywhere: a companion's own
## gear is rebuilt each expedition, and their pack is yours (no free copies).
static func _strip(hero: CharacterData, slot: String) -> void:
	var item = hero.equipment.get(slot)
	if item is Equipment:
		item.remove_effects(hero)
		if item.has_method("remove_stat_modifiers"):
			item.remove_stat_modifiers(hero)
		hero.equipment[slot] = null
