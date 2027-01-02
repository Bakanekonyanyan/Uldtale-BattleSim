# res://scripts/autoload/Bestiary.gd
# What the player has learned about each enemy race: which weaknesses are known,
# kills and Breaks. Enemy weaknesses show as "???" until discovered:
#   - a weakness hit reveals that weakness for the race
#   - Breaking an enemy reveals all of its weaknesses ("studied")
#   - Inspect reveals them when the party has a scholar (class or companion
#     trait; data/combat.json "bestiary")
# Only battles the current player fights count (not NPC sims).
# State: player.town_state["bestiary"] = {race: {"weak": [...], "kills": n,
#   "breaks": n, "studied": bool}}
extends Node

func cfg() -> Dictionary:
	var d = DataRegistry.get_data("combat")
	return d.get("bestiary", {}) if d is Dictionary else {}

func enabled() -> bool:
	return bool(cfg().get("enabled", true))

## The bestiary dictionary of `player` ({} without one).
func book(player: CharacterData) -> Dictionary:
	if player == null:
		return {}
	if not player.town_state.has("bestiary"):
		player.town_state["bestiary"] = {}
	return player.town_state["bestiary"]

func entry(player: CharacterData, race: String) -> Dictionary:
	var b = book(player)
	if player == null:
		return {}
	if not b.has(race):
		b[race] = {"weak": [], "kills": 0, "breaks": 0, "studied": false}
	return b[race]

## Does this battle belong to a player character (so discoveries count)?
## Headless fights build their heroes fresh, so what they learn goes nowhere.
func tracks(ctx: BattleContext) -> bool:
	return enabled() and ctx != null and ctx.player != null and ctx.player.is_player

# === DISCOVERY ===

func reveal(player: CharacterData, e: CharacterData, names: Array) -> Array:
	var en = entry(player, String(e.race))
	var fresh: Array = []
	if en.is_empty():
		return fresh
	for n in names:
		if not n in en.weak:
			en.weak.append(n)
			fresh.append(n)
	return fresh

## Reveal everything about `e` (Break, scholar Inspect).
func study(player: CharacterData, e: CharacterData) -> Array:
	var fresh = reveal(player, e, BattleRules.weaknesses(e))
	var en = entry(player, String(e.race))
	if not en.is_empty():
		en.studied = true
	return fresh

func add_kill(player: CharacterData, e: CharacterData) -> void:
	var en = entry(player, String(e.race))
	if not en.is_empty():
		en.kills += 1

func add_break(player: CharacterData, e: CharacterData) -> void:
	var en = entry(player, String(e.race))
	if not en.is_empty():
		en.breaks += 1

# === DISPLAY ===

## Weaknesses of `e` as `player` sees them: known ones, plus "???" while any
## remain unknown. Everything is known when the bestiary is off.
func shown_weaknesses(player: CharacterData, e: CharacterData) -> Array:
	var all = BattleRules.weaknesses(e)
	if RunState.flag("hide_weaknesses"):   # Omen: Dim Sight
		return ["???"]
	if not enabled() or player == null or RunState.flag("reveal_weaknesses"):   # boon: Keen Eye
		return all
	var en: Dictionary = book(player).get(String(e.race), {})
	var known: Array = en.get("weak", [])
	var out = all.filter(func(n): return n in known)
	var hidden = all.size() - out.size()
	if hidden > 0 or (all.is_empty() and not en.get("studied", false)):
		out.append("???")
	return out

## Can `player`'s party learn an enemy's weaknesses by inspecting it?
func party_can_study(player: CharacterData, heroes: Array) -> bool:
	var classes: Array = cfg().get("scholar_classes", [])
	var traits: Array = cfg().get("scholar_traits", [])
	for h in heroes:
		if h == null:
			continue
		if String(h.character_class) in classes:
			return true
		if player and h != player:
			var npc = PartyManager.npc_of(h, player)
			for t in npc.get("traits", []):
				if String(t) in traits:
					return true
	return false
