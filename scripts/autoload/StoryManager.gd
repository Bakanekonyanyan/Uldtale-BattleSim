# res://scripts/autoload/StoryManager.gd
# Chained stories (data/stories.json).
#
# What you do with people carries on. A story starts from a trigger:
#   quest_done:<drive>  you fulfilled someone's drive (DriveQuests.quest_done)
#   social:<action>     a Tavern action (SocialActions)
#   vengeance           someone who swore vengeance on a dungeon trusts you
#   vengeance_npc       ... or on another adventurer
#   drama:<kind>        the Guild's own drama, when you know them (rapport):
#                       romance, breakup, company, brawl, hardens, mourning,
#                       widowed, withdraws, jealous, slandered, ambushed,
#                       snapped (DramaManager)
# A trigger can have variants ("<key>#2", "<key>#3"): one is picked at random.
# and moves through steps. A step is a beat due on a day: one with choices
# waits for you at the Tavern (pending()), one without resolves by itself
# (news, the Chronicle). Choices can hand out a story quest (DriveQuests),
# change traits, levels, rapport and affinity, pay you back, retire someone,
# and schedule the next step.
#
# State: town_state.stories = [{story, step, npc, other, due, data, n}]
# (data: location, floor, gold, protege...). Resolved beats leave lines in
# the news and the Chronicle (which becomes your Legend).
extends Node

func _ready() -> void:
	GameEvents.day_passed.connect(_on_day)
	DriveQuests.quest_done.connect(_on_quest_done)

func cfg() -> Dictionary:
	var d = DataRegistry.get_data("stories")
	return d if d is Dictionary else {}

func settings() -> Dictionary:
	return cfg().get("settings", {})

func story(key: String) -> Dictionary:
	return cfg().get("stories", {}).get(key, {})

func step_def(beat: Dictionary) -> Dictionary:
	return story(String(beat.story)).get("steps", {}).get(String(beat.step), {})

func beats(player: CharacterData) -> Array:
	if not player.town_state.has("stories"):
		player.town_state["stories"] = []
	return player.town_state["stories"]

# ------------------------------------------------------------------ starting

## Start `key` for `npc` (and `other`) if that story exists. Returns the beat.
func start(player: CharacterData, key: String, npc: Dictionary, other: Dictionary = {}, data: Dictionary = {}) -> Dictionary:
	if not bool(settings().get("enabled", true)) or player == null or npc.is_empty():
		return {}
	var keys: Array = cfg().get("stories", {}).keys().filter(func(k): return k == key or String(k).begins_with(key + "#"))
	if keys.is_empty():
		return {}
	if beats(player).size() >= int(settings().get("max_open", 12)):
		return {}
	if beats(player).any(func(b): return int(b.npc) == int(npc.id) and String(b.story).get_slice("#", 0) == key):
		return {}
	# the same trigger for the same person rests a while (jealousy is weekly)
	var last: Dictionary = player.town_state.get("story_last", {})
	var lk := "%d:%s" % [int(npc.id), key]
	if last.has(lk) and WorldClock.day(player) - int(last[lk]) < int(settings().get("cooldown_days", 30)):
		return {}
	last[lk] = WorldClock.day(player)
	player.town_state["story_last"] = last
	var pick := String(keys[RandomManager.randi() % keys.size()])
	return schedule(player, pick, String(story(pick).get("start", "")), npc, other, data)

func schedule(player: CharacterData, key: String, step: String, npc: Dictionary, other: Dictionary = {}, data: Dictionary = {}, n := 0) -> Dictionary:
	var sd: Dictionary = story(key).get("steps", {}).get(step, {})
	if sd.is_empty():
		return {}
	var dl: Array = sd.get("delay", [0, 0])
	var beat := {"story": key, "step": step, "npc": int(npc.id), "other": int(other.get("id", -1)),
		"due": WorldClock.day(player) + RandomManager.randi_range(int(dl[0]), int(dl[1])), "data": data.duplicate(), "n": n}
	beats(player).append(beat)
	if int(beat.due) <= WorldClock.day(player) and not sd.has("choices"):
		_resolve_auto(player, beat)
	return beat

func _on_quest_done(player: CharacterData, npc: Dictionary) -> void:
	var q: Dictionary = npc.get("quest", {})
	var data := {"location": String(q.get("location", "")), "floor": int(q.get("floor", 1)), "gold": int(q.get("gold", 0)), "protege": int(q.get("protege", -1))}
	if q.has("story"):
		if String(q.get("then", "")) != "":
			schedule(player, String(q.story), String(q.then), npc, AdventurerManager.get_npc(player, int(q.get("other", -1))), data)
		return
	var key := "quest_done:%s" % String(q.get("drive", ""))
	if story(key).is_empty():
		key = "quest_done:*"
	start(player, key, npc, {}, data)

## The Guild's own drama (DramaManager). Only for people you know: the one
## of the two you're closer to, if your rapport reaches drama_rapport.
func on_drama(player: CharacterData, kind: String, a: Dictionary, b: Dictionary = {}, data: Dictionary = {}) -> Dictionary:
	if player == null or a.is_empty():
		return {}
	var gate := int(settings().get("drama_rapport", 25))
	var npc := a
	var other := b
	if not b.is_empty() and bool(story("drama:" + kind).get("either", false)) and int(b.get("rapport", 0)) > int(a.get("rapport", 0)):
		npc = b
		other = a
	if int(npc.get("rapport", 0)) < gate:
		return {}
	return start(player, "drama:" + kind, npc, other, data)

## A Tavern action (SocialActions).
func on_social(player: CharacterData, action: String, npc: Dictionary, other: Dictionary) -> void:
	start(player, "social:%s" % action, npc, other)

# ------------------------------------------------------------------ each day

func _on_day(player: CharacterData, day: int) -> void:
	if player == null:
		return
	var expire := int(settings().get("expire_days", 30))
	for beat in beats(player).duplicate():
		if int(beat.due) <= day and not step_def(beat).has("choices"):
			_resolve_auto(player, beat)
		elif step_def(beat).is_empty() or (step_def(beat).has("choices") and day > int(beat.due) + int(step_def(beat).get("expire", expire))):
			beats(player).erase(beat)   # the moment passed (or the step is gone from the data)
			if step_def(beat).has("on_expire"):
				apply(player, beat, step_def(beat).on_expire)
	_check_vengeance(player)

## Someone who swore vengeance on a dungeon, and trusts you, asks you along.
func _check_vengeance(player: CharacterData) -> void:
	if story("vengeance").is_empty():
		return
	for n in AdventurerManager.active(player):
		var v: Dictionary = n.get("vengeance", {})
		if v.is_empty() or n.has("asked_vengeance") or int(n.get("rapport", 0)) < int(settings().get("vengeance_rapport", 30)):
			continue
		if String(n.get("quest", {}).get("status", "")) == "active":
			continue
		if v.has("location"):
			n["asked_vengeance"] = true
			start(player, "vengeance", n, {}, {"location": String(v.location), "floor": int(v.floor)})
		elif v.has("npc"):
			var target := AdventurerManager.get_npc(player, int(v.npc))
			if AdventurerManager.is_active(target):
				n["asked_vengeance"] = true
				start(player, "vengeance_npc", n, target)

## Beats waiting for your choice, due now (npc still around).
func pending(player: CharacterData) -> Array:
	var day := WorldClock.day(player)
	return beats(player).filter(func(b): return int(b.due) <= day and step_def(b).has("choices") and AdventurerManager.is_active(AdventurerManager.get_npc(player, int(b.npc))))

# ------------------------------------------------------------------ text

func fmt(player: CharacterData, beat: Dictionary, text: String) -> String:
	var npc := AdventurerManager.get_npc(player, int(beat.npc))
	var other := AdventurerManager.get_npc(player, int(beat.get("other", -1)))
	var d: Dictionary = beat.get("data", {})
	var pr := AdventurerManager.get_npc(player, int(d.get("protege", -1)))
	return text.format({"name": String(npc.get("name", "Someone")), "other": String(other.get("name", "someone")),
		"location": LocationManager.get_display_name(String(d.get("location", ""))) if String(d.get("location", "")) != "" else "the depths",
		"floor": int(d.get("floor", 1)), "gold": Currency.format_copper(_stake(player, beat)), "protege": String(pr.get("name", "their protege")),
		"trait": String(d.get("trait", "cold")).capitalize(), "company": String(d.get("company", "their company")), "dead": String(d.get("dead", "their friend"))})

func _stake(player: CharacterData, beat: Dictionary) -> int:
	var sd := step_def(beat)
	if sd.has("stake_per_level"):
		return int(sd.stake_per_level) * max(1, int(AdventurerManager.get_npc(player, int(beat.npc)).get("level", 1)))
	return int(beat.get("data", {}).get("gold", 0))

func title(player: CharacterData, beat: Dictionary) -> String:
	return fmt(player, beat, String(step_def(beat).get("title", "A story")))

func text(player: CharacterData, beat: Dictionary) -> String:
	return fmt(player, beat, String(step_def(beat).get("text", "")))

## [[id, label], ...] for a beat with choices (ones you can't afford left out).
func choices(player: CharacterData, beat: Dictionary) -> Array:
	var out: Array = []
	for c in step_def(beat).get("choices", []):
		if bool(c.get("effects", {}).get("pay_stake", false)) and player.currency.copper < _stake(player, beat):
			continue
		out.append([String(c.id), fmt(player, beat, String(c.label))])
	return out

# ------------------------------------------------------------------ resolving

## Pick a choice on a pending beat. Returns the lines to show.
func choose(player: CharacterData, beat: Dictionary, choice_id: String) -> String:
	var c: Dictionary = {}
	for x in step_def(beat).get("choices", []):
		if String(x.id) == choice_id:
			c = x
	beats(player).erase(beat)
	if c.is_empty():
		return ""
	return _apply_outcome(player, beat, c)

func _resolve_auto(player: CharacterData, beat: Dictionary) -> void:
	beats(player).erase(beat)
	var sd := step_def(beat)
	if not _requires_ok(player, beat, sd.get("requires", {})):
		# away on a job: wait for them (up to `wait` times), else the moment passed
		if bool(sd.get("requires", {}).get("in_town", false)) and int(beat.get("waited", 0)) < 5:
			beat["waited"] = int(beat.get("waited", 0)) + 1
			beat.due = WorldClock.day(player) + 3
			beats(player).append(beat)
		return
	var npc := AdventurerManager.get_npc(player, int(beat.npc))
	if npc.is_empty():
		return
	# someone who'd retire while in your party waits until you're back
	if bool(sd.get("effects", {}).get("retire", false)) and PartyManager.is_member(player, int(npc.id)):
		beat.due = WorldClock.day(player) + 3
		beats(player).append(beat)
		return
	_apply_outcome(player, beat, sd)
	if int(beat.get("n", 0)) < int(sd.get("repeat", 0)):
		schedule(player, String(beat.story), String(beat.step), npc, AdventurerManager.get_npc(player, int(beat.other)), beat.data, int(beat.n) + 1)

func _requires_ok(player: CharacterData, beat: Dictionary, req: Dictionary) -> bool:
	var npc := AdventurerManager.get_npc(player, int(beat.npc))
	var other := AdventurerManager.get_npc(player, int(beat.get("other", -1)))
	if req.has("affinity_min") and RelationsManager.affinity(player, npc, other) < int(req.affinity_min):
		return false
	if bool(req.get("other_not_cowed", false)) and (other.is_empty() or other.has("bully_cowed") or not AdventurerManager.is_active(other)):
		return false
	if bool(req.get("other_active", false)) and not AdventurerManager.is_active(other):
		return false
	if req.has("rapport_min") and int(npc.get("rapport", 0)) < int(req.rapport_min):
		return false
	if bool(req.get("partners", false)) and (other.is_empty() or int(npc.get("partner", -1)) != int(other.id)):
		return false
	if bool(req.get("single", false)) and (npc.has("partner") or other.is_empty() or other.has("partner")):
		return false
	if bool(req.get("in_town", false)) and not AdventurerManager.in_town(npc):
		return false
	return true

## effects, or chance -> success / fail.
func _apply_outcome(player: CharacterData, beat: Dictionary, o: Dictionary) -> String:
	if o.has("chance"):
		var ch: Dictionary = o.chance
		var npc := AdventurerManager.get_npc(player, int(beat.npc))
		var other := AdventurerManager.get_npc(player, int(beat.get("other", -1)))
		var p := float(ch.get("base", 0.5))
		if ch.has("rapport_div"):
			p += float(npc.get("rapport", 0)) / float(ch.rapport_div)
		if ch.has("level_div") and not other.is_empty():
			p += float(int(player.level) - int(other.get("level", 1))) / float(ch.level_div)
		var ok := RandomManager.randf() < clampf(p, 0.05, 0.95)
		return apply(player, beat, o.get("success", {}) if ok else o.get("fail", {}))
	return apply(player, beat, o.get("effects", {}))

## Apply effects. Returns the lines (news and the like) to show.
func apply(player: CharacterData, beat: Dictionary, fx: Dictionary) -> String:
	var npc := AdventurerManager.get_npc(player, int(beat.npc))
	var other := AdventurerManager.get_npc(player, int(beat.get("other", -1)))
	var d: Dictionary = beat.get("data", {})
	var day := WorldClock.day(player)
	var lines: Array = []
	if npc.is_empty():
		return ""
	if fx.has("rapport"):
		AdventurerManager._set_rapport(player, npc, int(fx.rapport))
	if fx.has("other_rapport") and not other.is_empty():
		AdventurerManager._set_rapport(player, other, int(fx.other_rapport))
	if fx.has("affinity") and not other.is_empty():
		RelationsManager.change(player, npc, other, int(fx.affinity), day)
	if fx.has("trait_add") and not String(fx.trait_add) in npc.traits:
		npc.traits.append(String(fx.trait_add))
	if fx.has("trait_remove"):
		var tr := String(fx.trait_remove)
		npc.traits.erase(String(d.get("trait", "")) if tr == "$trait" else tr)
	if fx.has("levels"):
		npc.level = int(npc.level) + int(fx.levels)
	if bool(fx.get("pay_stake", false)):
		var st := _stake(player, beat)
		player.currency.subtract(st)
		d["gold"] = st
	if fx.has("gold"):
		player.currency.add(int(fx.gold))
	if fx.has("gold_per_level"):
		var gp: int = int(fx.gold_per_level) * maxi(1, int(npc.get("level", 1)))
		player.currency.add(gp)
		lines.append("You receive %s." % Currency.format_copper(gp))
	if fx.has("injure"):
		npc.status = "injured"
		npc.injured_until = day + int(fx.injure)
		AdventurerManager._history(npc, day, "Hurt (%d days to recover)." % int(fx.injure))
	if bool(fx.get("pair_up", false)) and not other.is_empty() and not npc.has("partner") and not other.has("partner"):
		DramaManager.pair_up(player, npc, other, day)
	if bool(fx.get("brawl", false)) and AdventurerManager.is_active(other) and AdventurerManager.in_town(other):
		var res: Dictionary = DramaManager.confront(player, npc, other, day, false)
		lines.append("%s won the fight." % String(res.winner.name))
		d["won"] = res.winner == npc
	if fx.has("gold_back"):
		var g := int(round(int(d.get("gold", 0)) * float(fx.gold_back)))
		if g > 0:
			player.currency.add(g)
			lines.append("You receive %s." % Currency.format_copper(g))
	if fx.has("material"):
		var m := ItemManager.get_random_material()
		var it = ItemManager.get_item(m) if m != "" else null
		if it:
			player.inventory.add_item(it, int(fx.material))
			lines.append("You receive %s x%d." % [it.display_name, int(fx.material)])
	if fx.has("memory"):
		var mm: Dictionary = fx.memory
		var holder := other if String(mm.get("of", "npc")) == "other" else npc
		if not holder.is_empty():
			MemoryManager.add(holder, String(mm.kind), "you", day, null, "", player)
	if bool(fx.get("cow_other", false)) and not other.is_empty():
		other["bully_cowed"] = day
	if bool(fx.get("clear_vengeance", false)):
		npc.erase("vengeance")
	if fx.has("protege_level") or fx.has("protege_affinity"):
		var pr := AdventurerManager.get_npc(player, int(d.get("protege", -1)))
		if not pr.is_empty():
			pr.level = int(pr.level) + int(fx.get("protege_level", 0))
			RelationsManager.change(player, npc, pr, int(fx.get("protege_affinity", 0)), day)
	if bool(fx.get("retire", false)) and not PartyManager.is_member(player, int(npc.id)) and AdventurerManager.is_active(npc):
		npc.status = "retired"
		npc.erase("leaving")
		AdventurerManager._history(npc, day, String(fx.get("retire_note", "Retired.")))
		DramaManager.on_retire(player, npc, day)
	if bool(fx.get("stay", false)):
		npc.erase("leaving")
	if bool(fx.get("unbreak", false)):
		npc.erase("broken")
		npc.erase("rival")
		npc["rivalry"] = 0
		AdventurerManager._history(npc, day, "Came back to themselves.")
	if fx.has("other_memory") and not other.is_empty():
		MemoryManager.add(npc, String(fx.other_memory), MemoryManager.key_npc(other), day, null, "", player)
	if fx.has("quest"):
		var q: Dictionary = fx.quest.duplicate(true)
		q["story"] = String(beat.story)
		q["other"] = int(beat.get("other", -1))
		if bool(q.get("at_vengeance", false)) and npc.has("vengeance"):
			q["location"] = String(npc.vengeance.get("location", d.get("location", "the_dungeon")))
			q["floor"] = int(npc.vengeance.get("floor", d.get("floor", 1)))
		else:
			q["location"] = String(d.get("location", "")) if String(d.get("location", "")) != "" else DriveQuests._deepest_location(player)
			q["floor"] = clampi(int(d.get("floor", player.get_max_floor(String(q.location)))) + int(q.get("floor_offset", 0)), 1, DungeonStateManager.max_floor)
		for k in ["offer", "done", "found"]:
			if q.has(k):
				var b2 := beat.duplicate()
				b2["data"] = {"location": q.location, "floor": q.floor}
				q[k] = fmt(player, b2, String(q[k]))
		DriveQuests.start_story_quest(player, npc, q)
		lines.append(String(q.get("offer", "")))
		lines.append(DriveQuests.task_text(player, npc))
	var imp := int(settings().get("chronicle_importance", 3))
	if fx.has("chronicle"):
		ChronicleManager.record(player, fmt(player, beat, String(fx.chronicle)), "story", imp)
	if fx.has("news"):
		var t := fmt(player, beat, String(fx.news))
		WorldClock.add_news(player, t, "adventurer")
		lines.append(t)
	if fx.has("next"):
		schedule(player, String(beat.story), String(fx.next), npc, other, d)
	if fx.has("next_if_won") and bool(d.get("won", false)):
		schedule(player, String(beat.story), String(fx.next_if_won), npc, other, d)
	if fx.has("next_if_lost") and d.has("won") and not bool(d.won):
		schedule(player, String(beat.story), String(fx.next_if_lost), npc, other, d)
	return "\n".join(PackedStringArray(lines.filter(func(l): return String(l) != "")))
