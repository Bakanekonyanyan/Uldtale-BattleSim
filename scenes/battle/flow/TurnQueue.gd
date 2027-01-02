# res://scenes/battle/flow/TurnQueue.gd
# Answers ONE question: "whose turn is it next?"
#
# - Orders combatants by an agility roll (agility +/- 10%).
# - After every living combatant has acted once (a "round"), it re-rolls the order.
# - Dead combatants are dropped automatically.
#
# It does not run turns, emit gameplay signals or know about UI - the
# BattleOrchestrator's turn loop calls current_actor() / advance().

class_name TurnQueue
extends RefCounted

var player: CharacterData
var heroes: Array[CharacterData] = []   # player + party
## Whose turn it is (current_actor), so advance() moves the right one.
var _current: CharacterData = null
var all_combatants: Array[CharacterData] = []
var queue: Array[CharacterData] = []
var turn_number: int = 0
var round_number: int = 1

# Who has acted in the current round. Kept here rather than as metadata on the
# CharacterData, because the player object is reused across battles and the old
# metadata leaked into the next fight.
var _acted_this_round: Dictionary = {}  # CharacterData -> true

func initialize(p_player: CharacterData, enemies: Array[CharacterData], allies: Array[CharacterData] = []) -> void:
	player = p_player
	heroes.clear()
	heroes.append(player)
	heroes.append_array(allies)
	all_combatants.clear()
	all_combatants.append_array(heroes)
	all_combatants.append_array(enemies)
	turn_number = 0
	round_number = 1
	_acted_this_round.clear()
	_roll_turn_order()

## The combatant whose turn it is (null when nobody is left).
func current_actor() -> CharacterData:
	remove_dead()
	_current = queue[0] if not queue.is_empty() else null
	return _current

func is_player(character: CharacterData) -> bool:
	return character == player

## The player or one of their party members.
func is_hero(character: CharacterData) -> bool:
	return character in heroes

## Called once at the start of each turn; used for logging/turn counters.
func begin_turn() -> int:
	turn_number += 1
	return turn_number

## Move the current actor to the back. Re-rolls order when the round completes.
func advance() -> void:
	# The actor whose turn just ended goes to the back. They may already be out
	# of the queue (died or was dismissed during their own turn): then nobody
	# else is moved, so the next in line doesn't lose their turn.
	var actor: CharacterData = _current
	_current = null
	if actor == null:   # advance() without current_actor(): the front one
		remove_dead()
		actor = queue[0] if not queue.is_empty() else null
	# Apex: a kill earned another action at once (talent on_kill extra_action)
	if actor != null and actor in queue and actor.is_alive() and actor.get_meta("extra_turn", false):
		actor.remove_meta("extra_turn")
		return
	if actor != null and actor in queue:
		queue.erase(actor)
		_acted_this_round[actor] = true
		queue.push_back(actor)
	remove_dead()
	if queue.is_empty():
		return

	if _everyone_has_acted() and queue.size() > 1:
		round_number += 1
		_acted_this_round.clear()
		Log.debug("battle", "TurnQueue: Round %d - re-rolling turn order" % round_number)
		_roll_turn_order()

## Push `character` back `places` positions in the order (never before the
## actor whose turn it is).
func delay(character: CharacterData, places: int) -> void:
	var i = queue.find(character)
	if i <= 0:
		return
	queue.remove_at(i)
	queue.insert(min(i + places, queue.size()), character)

## Pull `character` forward to act right after the current actor.
func haste(character: CharacterData) -> void:
	var i = queue.find(character)
	if i <= 1:
		return
	queue.remove_at(i)
	queue.insert(1, character)
	_acted_this_round.erase(character)

## Has `character` taken its turn this round?
func has_acted(character: CharacterData) -> bool:
	return _acted_this_round.has(character)

## The next `count` turns: [{character, next_round}] (next_round = after the
## current round ends; the order is re-rolled then, so it's a preview).
func upcoming(count: int = 8) -> Array:
	var out: Array = []
	for c in queue:
		if not c.is_alive():
			continue
		out.append({"character": c, "next_round": _acted_this_round.has(c) and c != queue[0]})
		if out.size() >= count:
			break
	return out

## Someone joining mid-battle (encounter reinforcements) acts from next round.
func join(character: CharacterData, is_hero_side: bool) -> void:
	if character in all_combatants:
		return
	if is_hero_side and not character in heroes:
		heroes.append(character)
	all_combatants.append(character)
	# a summon acts right after its caster, starting this round
	var caster = Summons.summoner(character) if Summons.is_summon(character) else null
	var at = queue.find(caster) if caster else -1
	if at >= 0:
		var after = at + 1
		while after < queue.size() and Summons.is_summon(queue[after]) and Summons.summoner(queue[after]) == caster:
			after += 1   # behind the caster's earlier summons
		queue.insert(after, character)
		return
	queue.append(character)
	_acted_this_round[character] = true

## A revived hero rejoins at the back of the current round.
func rejoin(character: CharacterData) -> void:
	if character in all_combatants or not character.is_alive():
		return
	all_combatants.append(character)
	queue.append(character)
	_acted_this_round[character] = true

## Heroes that are alive again but out of the order (after a revive).
func rejoin_revived() -> Array[CharacterData]:
	var back: Array[CharacterData] = []
	for h in heroes:
		if h.is_alive() and not h in all_combatants:
			rejoin(h)
			back.append(h)
	return back

func remove(character: CharacterData) -> void:
	all_combatants.erase(character)
	queue.erase(character)
	_acted_this_round.erase(character)

## Gone for good (a companion who ran): out of the order and never rejoined.
func leave(character: CharacterData) -> void:
	remove(character)
	heroes.erase(character)

func remove_dead() -> void:
	var before = queue.size()
	queue = queue.filter(func(c): return c.is_alive())
	if queue.size() != before:
		Log.debug("battle", "TurnQueue: Removed %d dead combatant(s)" % (before - queue.size()))

## Human-readable order, e.g. "Hero (AGI 12) → Goblin (AGI 8)"
func describe_order() -> String:
	var parts: PackedStringArray = []
	for c in queue:
		parts.append("%s (AGI: %d)" % [c.name, c.agility])
	return " → ".join(parts)

# === INTERNAL ===

func _everyone_has_acted() -> bool:
	for c in queue:
		if not _acted_this_round.has(c):
			return false
	return true

func _roll_turn_order() -> void:
	# Roll in a stable order (by name) and use RandomManager rather than the
	# global RNG, so two PvP clients sharing a match seed get the same turn
	# order even though each lists itself as "player" first.
	var ordered: Array[CharacterData] = all_combatants.duplicate()
	ordered.sort_custom(func(a, b): return a.name < b.name)

	var rolls: Array = []
	for c in ordered:
		if not c.is_alive() or Summons.is_summon(c):
			continue
		var agi = float(c.agility)
		rolls.append({"character": c, "roll": agi + RandomManager.randf_range(-agi * 0.1, agi * 0.1)})

	rolls.sort_custom(func(a, b): return a.roll > b.roll)

	queue.clear()
	for entry in rolls:
		queue.append(entry.character)
	# a hero hosting the Behemoth acts last (SpiritHost)
	for c in queue.duplicate():
		if SpiritHost.acts_last(c):
			queue.erase(c)
			queue.append(c)
	# Tiger Pounce, Ghost Draw...: "act first next round" (SkillSpecials meta)
	var firsts: Array = queue.filter(func(c): return c.get_meta("act_first", false))
	for c in firsts:
		queue.erase(c)
		c.remove_meta("act_first")
	for i in range(firsts.size() - 1, -1, -1):
		queue.push_front(firsts[i])
	# summons act right after their caster (at the end if the caster is down)
	for c in ordered:
		if Summons.is_summon(c) and c.is_alive():
			var caster = Summons.summoner(c)
			var at = queue.find(caster)
			var after = at + 1 if at >= 0 else queue.size()
			while at >= 0 and after < queue.size() and Summons.is_summon(queue[after]) and Summons.summoner(queue[after]) == caster:
				after += 1
			queue.insert(after, c)

	Log.debug("battle", "TurnQueue: Turn order - %s" % describe_order())
