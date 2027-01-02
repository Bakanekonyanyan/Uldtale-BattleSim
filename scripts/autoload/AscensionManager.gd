# res://scripts/autoload/AscensionManager.gd
# The endgame (data/ascension.json, GAME_ROADMAP.md section 9):
#   World Firsts    the first to clear a key floor at a location claims it
#                   (you on floor_cleared; adventurers from their boss jobs).
#   Ascension Trial at S-rank and #1 on the Ledger: solo duels with the
#                   Vanguard (top adventurers by renown), then the Ascension
#                   Guardian. Win = crowned Champion. A loss is a yield.
#   A bought seat   the underworld's Kingpin can bribe their way into the
#                   Trial (bribe): less rest, the purse lost on a loss, a
#                   scandal and twice the challengers on a win.
#   Title defence   while you are Champion, challengers rise every
#                   challenge_days (and at a crowning someone else topped):
#                   answer at the Guild Ledger or forfeit. Adventurer
#                   Champions are challenged too (decided by power).
# State: player.town_state["firsts"] {"loc:floor": {key, name, day}} and
# player.town_state["ascension"] (see _state). Battles run in the normal
# battle scene; SceneManager hands their result here (on_battle_completed).
extends Node

## The battle running now: {} or {kind: "trial"|"defense", ...}
var battle: Dictionary = {}

func _ready() -> void:
	GameEvents.floor_cleared.connect(_on_floor_cleared)
	GameEvents.day_passed.connect(_on_day)

func cfg() -> Dictionary:
	var d = DataRegistry.get_data("ascension")
	return d if d is Dictionary else {}

func _c(section: String) -> Dictionary:
	return cfg().get(section, {})

func _text(key: String, vars: Dictionary = {}) -> String:
	var t := String(_c("text").get(key, key))
	for k in vars:
		t = t.replace("{%s}" % k, str(vars[k]))
	return t

func _state(player: CharacterData) -> Dictionary:
	if not player.town_state.has("ascension"):
		player.town_state["ascension"] = {"retry_day": 0, "defenses": 0, "challenge": {}, "next_challenge_day": 0, "trials": 0}
	return player.town_state["ascension"]

func in_battle() -> bool:
	return not battle.is_empty()

# ================================================================ WORLD FIRSTS

func firsts(player: CharacterData) -> Dictionary:
	if not player.town_state.has("firsts"):
		player.town_state["firsts"] = {}
	return player.town_state["firsts"]

func is_key_floor(fl: int) -> bool:
	return _c("firsts").get("key_floors", []).any(func(k): return int(k) == fl)   # JSON numbers are floats

## {key, name, day} of whoever claimed it, or {}.
func claimed(player: CharacterData, location_id: String, fl: int) -> Dictionary:
	return firsts(player).get("%s:%d" % [location_id, fl], {})

func _on_floor_cleared(p: CharacterData, location_id: String, fl: int) -> void:
	if p == null or not p.is_player or not bool(_c("firsts").get("enabled", true)):
		return
	if not is_key_floor(fl) or not claimed(p, location_id, fl).is_empty():
		return
	firsts(p)["%s:%d" % [location_id, fl]] = {"key": "you", "name": p.name, "day": WorldClock.day(p)}
	LedgerManager.record_first(p)
	var gold := int(_c("firsts").get("player_gold_per_floor", 120)) * fl
	p.currency.add(gold)
	GuildManager.state(p).points = int(GuildManager.state(p).points) + int(_c("firsts").get("player_points_per_floor", 2)) * fl
	WorldClock.add_news(p, "World First! You are the first to clear %s floor %d. The Guild pays %s." % [LocationManager.get_display_name(location_id), fl, Currency.format_copper(gold)], "rank")
	_note_record(p, "first:%s:%d" % [location_id, fl], "%s floor %d" % [LocationManager.get_display_name(location_id), fl])

## A Hall of Fame record across worlds: news when you beat one that stood.
func _note_record(p: CharacterData, key: String, what: String) -> void:
	var beat := LegendManager.note_record(p, key, WorldClock.day(p))
	if not beat.is_empty() and not beat.has("none"):
		WorldClock.add_news(p, "Hall of Fame record! %s on day %d - faster than %s (day %d)." % [what, WorldClock.day(p), beat.get("name", "?"), int(beat.get("day", 0))], "rank")

## An adventurer party beat a boss on `fl` at `location_id` (AdventurerManager).
func npc_cleared(player: CharacterData, members: Array, location_id: String, fl: int) -> void:
	if not bool(_c("firsts").get("enabled", true)) or members.is_empty() or not is_key_floor(fl):
		return
	if not claimed(player, location_id, fl).is_empty():
		return
	var lead: Dictionary = members[0]
	firsts(player)["%s:%d" % [location_id, fl]] = {"key": "npc_%d" % int(lead.id), "name": String(lead.name), "day": WorldClock.day(player),
		"with": members.slice(1).map(func(m): return String(m.name))}
	var names: Array = members.map(func(m): return String(m.name))
	for m in members:
		LedgerManager.record_first(player, m)
		AdventurerManager._history(m, WorldClock.day(player), "World First: the first to clear %s floor %d." % [LocationManager.get_display_name(location_id), fl])
	WorldClock.add_news(player, "World First! %s %s the first to clear %s floor %d." % [" and ".join(names), "are" if names.size() > 1 else "is", LocationManager.get_display_name(location_id), fl], "rank")

## Every key floor of every location, claimed or open, for the Ledger.
func firsts_list(player: CharacterData) -> Array:
	var out: Array = []
	for loc in LocationManager.get_ids():
		for fl in _c("firsts").get("key_floors", []):
			var c := claimed(player, String(loc), int(fl))
			out.append({"location": String(loc), "floor": int(fl), "by": String(c.get("name", "")), "you": String(c.get("key", "")) == "you", "day": int(c.get("day", 0))})
	return out

# ============================================================= ASCENSION TRIAL

func is_champion(player: CharacterData) -> bool:
	return String(LedgerManager.champion(player).get("key", "")) == "you"

## "" if the Trial is open to you now, else why not.
func why_not_trial(player: CharacterData) -> String:
	var t := _c("trial")
	if is_champion(player):
		return "You are the Champion: defend the title instead."
	var need := String(t.get("rank", "S"))
	if RankManager.rank_index(RankManager.get_rank(player)) < RankManager.rank_index(need):
		return "The Ascension Trial is for %s-Rank adventurers." % need
	if LedgerManager.position(player) > int(t.get("position", 1)):
		return "Only the Ledger's #%d may face the Trial (you're #%d)." % [int(t.get("position", 1)), LedgerManager.position(player)]
	var wait := int(_state(player).get("retry_day", 0)) - WorldClock.day(player)
	if wait > 0:
		return "The Guild will let you try again in %d day%s." % [wait, "" if wait == 1 else "s"]
	if vanguard(player).is_empty():
		return "There is no Vanguard to face."
	return ""

## The Vanguard: the top adventurers by renown (not the injured or away).
func vanguard(player: CharacterData) -> Array:
	var out: Array = []
	for p in LedgerManager.standings(player):
		if p.is_player or p.get("is_pc", false) or p.npc.is_empty():
			continue
		if String(p.npc.get("status", "")) in ["injured", "jailed", "dead", "retired"]:
			continue
		out.append(p.npc)
		if out.size() >= int(_c("trial").get("vanguard", 3)):
			break
	return out

## The Trial's last fight: your deepest cleared floor's boss, at the location you know best.
func guardian_site(player: CharacterData) -> Dictionary:
	var best_loc := String(player.last_location) if LocationManager.has_location(String(player.last_location)) else LocationManager.DEFAULT_LOCATION
	var best := 0
	for loc in LocationManager.get_ids():
		var f := int(player.get_max_floor(String(loc))) - 1
		if f > best:
			best = f
			best_loc = String(loc)
	return {"location": best_loc, "floor": max(1, best)}

func start_trial(player: CharacterData) -> String:
	var why := why_not_trial(player)
	if why != "":
		return why
	var ids: Array = vanguard(player).map(func(n): return int(n.id))
	battle = {"kind": "trial", "ids": ids, "round": 0, "player": player}
	_state(player).trials = int(_state(player).get("trials", 0)) + 1
	_full_restore(player)
	_start_round()
	return ""

# ------------------------------------------------------------------ a bought seat

func _bc() -> Dictionary:
	return _c("bribe")

func bribe_cost(player: CharacterData) -> int:
	return int(_bc().get("copper_per_level", 4000)) * maxi(1, player.level)

## "" if you can buy a seat at the Trial now, else why not.
func why_not_bribe(player: CharacterData) -> String:
	if is_champion(player):
		return "You are the Champion: defend the title instead."
	var need := int(_bc().get("shadow_rank", 5))
	if Underworld.shadow_index(player) < need:
		var ranks: Array = Underworld._sh().get("ranks", [])
		return "Only a %s could buy a seat at the Trial." % String(ranks[mini(need, ranks.size() - 1)].get("name", "Kingpin")) if not ranks.is_empty() else "Not for sale."
	var wait := int(_state(player).get("retry_day", 0)) - WorldClock.day(player)
	if wait > 0:
		return "Nobody will take your money for %d more day%s." % [wait, "" if wait == 1 else "s"]
	if vanguard(player).is_empty():
		return "There is no Vanguard to face."
	if player.currency.copper < bribe_cost(player):
		return "A seat costs %s." % Currency.format_copper(bribe_cost(player))
	return ""

func start_bribed_trial(player: CharacterData) -> String:
	var why := why_not_bribe(player)
	if why != "":
		return why
	player.currency.subtract(bribe_cost(player))
	var ids: Array = vanguard(player).map(func(n): return int(n.id))
	battle = {"kind": "trial", "ids": ids, "round": 0, "player": player, "bribed": true}
	_state(player).trials = int(_state(player).get("trials", 0)) + 1
	_full_restore(player)
	_start_round()
	return ""

func is_crooked_champion(player: CharacterData) -> bool:
	return is_champion(player) and bool(_state(player).get("crooked", false))

func _start_round() -> void:
	var player: CharacterData = battle.player
	var r := int(battle.round)
	var ids: Array = battle.ids
	var enemies: Array[CharacterData] = []
	var desc := ""
	var site := guardian_site(player)
	if r < ids.size():
		var npc = AdventurerManager.get_npc(player, int(ids[r]))
		enemies.append(build_duelist(player, npc, _c("trial")))
		desc = _text("duel", {"n": r + 1, "total": ids.size(), "name": npc.name, "title": short_title(npc)})
	else:
		enemies.append(build_guardian(player, String(site.location), int(site.floor)))
		desc = _text("guardian", {"location": LocationManager.get_display_name(String(site.location)), "floor": int(site.floor)})
	_run(player, enemies, desc, r >= ids.size(), int(site.floor), String(site.location))

## "S-Rank Ironhide" (rank and playstyle, else class) for battle headers.
func short_title(npc: Dictionary) -> String:
	var st := NpcBuilds.style_name(npc)
	return "%s-Rank %s" % [String(npc.get("rank", "")), st if st != "" else String(npc.get("cls", ""))]

## An adventurer as a duel opponent at full strength (their build, gear and playstyle).
## The Trial is fought alone, which classes built around a party (healers,
## summoners, protectors) feel most: their opponents' HP and damage are scaled
## by trial.solo_handicap[class] (1.0 if unlisted). Tuned with the trial sim.
func solo_handicap(player: CharacterData) -> float:
	return float(_c("trial").get("solo_handicap", {}).get(player.character_class, 1.0))

func build_duelist(player: CharacterData, npc: Dictionary, c: Dictionary) -> CharacterData:
	var spec: Dictionary = npc.duplicate()
	spec.level = max(int(npc.level), player.level) + int(c.get("duel_level_bonus", 0))
	# gear from your deepest floor (or their own if better): the level-based
	# formula NPC jobs use would hand a level-100 duelist floor-60 gear
	spec.gear_floor = max(int(npc.get("gear_floor", 1)), int(guardian_site(player).floor))
	var foe = AutoBattler.build_hero(spec)
	foe.is_player = false
	foe.set_meta("npc_id", int(npc.id))
	foe.set_meta("hero_side", true)   # the combat rhythm applies to them as to you
	foe.set_meta("duelist", true)
	foe.set_meta("ai_role", {"Cleric": "healer", "Druid": "healer", "Kannagi": "healer", "Elementalist": "caster", "Necromancer": "controller", "Beastmaster": "controller", "Paladin": "tank"}.get(String(npc.cls), "skirmisher"))
	var h := solo_handicap(player)
	foe.hp_multiplier = float(c.get("duel_hp_mult", 1.0)) * h
	foe.damage_multiplier = float(c.get("duel_damage_mult", 1.0)) * h
	foe.calculate_secondary_attributes()
	foe.current_hp = foe.max_hp
	foe.current_mp = foe.max_mp
	foe.current_sp = foe.max_sp
	return foe

func build_guardian(player: CharacterData, location_id: String, fl: int) -> CharacterData:
	var saved_loc = EnemyFactory.current_location
	EnemyFactory.set_location(location_id)
	var g = EnemyGroup.new()
	g.initialize(fl, 6, true)
	EnemyFactory.current_location = saved_loc
	var boss: CharacterData = g.enemies[0]
	var t := _c("trial")
	boss.name = "Ascension Guardian %s" % boss.name
	var h := solo_handicap(player)
	boss.hp_multiplier *= float(t.get("guardian_hp_mult", 1.5)) * h
	boss.damage_multiplier *= float(t.get("guardian_damage_mult", 1.1)) * h
	boss.calculate_secondary_attributes()
	boss.current_hp = boss.max_hp
	return boss

func _run(player: CharacterData, enemies: Array[CharacterData], desc: String, boss: bool, fl: int, location_id: String) -> void:
	DungeonStateManager.active_player = player
	DungeonStateManager.is_boss_fight = boss
	SceneManager.start_battle({"player_character": player, "enemies": enemies, "current_wave": int(battle.get("round", 0)) + 1,
		"current_floor": max(1, fl), "location_id": location_id, "player_class": player.character_class, "is_boss_fight": boss,
		"max_floor": DungeonStateManager.max_floor, "waves_per_floor": 1, "momentum_level": 0, "description": desc,
		"solo": true, "no_encounter": true})

## SceneManager: a Trial or title battle ended.
func on_battle_completed(won: bool) -> void:
	var b := battle
	var player: CharacterData = b.player
	MomentumSystem.reset_momentum()
	DungeonStateManager.is_boss_fight = false
	if String(b.kind) == "trial":
		if won and int(b.round) < (b.ids as Array).size():
			b.round = int(b.round) + 1
			_rest(player, float((_bc() if b.get("bribed", false) else _c("trial")).get("rest_restore", 0.5)))
			_start_round()
			return
		battle = {}
		if won:
			crown_by_trial(player, "bribe" if b.get("bribed", false) else "trial")
		else:
			var r := int(b.round)
			var who := "the Ascension Guardian"
			if r < (b.ids as Array).size():
				who = String(AdventurerManager.get_npc(player, int(b.ids[r])).get("name", "your opponent"))
			if b.get("bribed", false):
				bribed_loss(player, who)
			else:
				var days := int(_c("trial").get("retry_days", 14))
				_state(player).retry_day = WorldClock.day(player) + days
				WorldClock.add_news(player, _text("trial_lost", {"name": who, "days": days}), "rank")
	else:
		battle = {}
		_resolve_defense(player, b, won)
	_full_restore(player)
	SaveManager.save_game(player)
	SceneManager.change_to_town(player)

## A bought seat lost: the purse is gone, the watch may hear of it.
func bribed_loss(player: CharacterData, who: String) -> void:
	_state(player).retry_day = WorldClock.day(player) + int(_bc().get("retry_days", 28))
	Outlaw.add_notoriety(player, float(_bc().get("lost_notoriety", 15)))
	WorldClock.add_news(player, _text("trial_lost_bribed", {"you": player.name, "name": who}), "rank")
	if Outlaw.pending_arrest(player).is_empty() and RandomManager.randf() < float(_bc().get("arrest_chance", 0.35)):
		Outlaw.st(player)["arrest"] = Outlaw.arrest_terms(player, "bribing a Guild official")

func crown_by_trial(player: CharacterData, how := "trial") -> void:
	var t := _c("trial") if how != "bribe" else _bc()
	var day := WorldClock.day(player)
	var rec := {"year": LedgerManager.year_of(day), "key": "you", "name": player.name, "is_player": true,
		"renown": int(LedgerManager.profile_player(player).renown), "rank": RankManager.get_rank(player), "how": how, "day": day}
	var s = LedgerManager._state(player)
	s.crownings.append(rec)
	s.crowns = int(s.get("crowns", 0)) + 1
	var gold := int(t.get("champion_gold", 5000))
	player.currency.add(gold)
	GuildManager.state(player).points = int(GuildManager.state(player).points) + int(t.get("champion_points", 100 if how != "bribe" else 0))
	var st := _state(player)
	st.crooked = how == "bribe"
	st.challenge = {}
	st.next_challenge_day = day + challenge_days(player)
	if how == "bribe":
		Outlaw.add_notoriety(player, float(_bc().get("won_notoriety", 20)))
		WorldClock.add_news(player, _text("trial_won_bribed", {"you": player.name}), "rank")
	else:
		WorldClock.add_news(player, _text("trial_won") + " The Guild awards you %s." % Currency.format_copper(gold), "rank")
	GameEvents.champion_crowned.emit(player, player.name, int(rec.year), true)
	_note_record(player, "ascension", "The Ascension")

## Days between challenges: a crooked Champion is challenged twice as often.
func challenge_days(player: CharacterData) -> int:
	var d := int(_c("defense").get("challenge_days", 28))
	return maxi(1, int(round(d * float(_bc().get("challenge_days_mult", 0.5))))) if bool(_state(player).get("crooked", false)) else d

func _rest(c: CharacterData, frac: float) -> void:
	c.current_hp = min(c.max_hp, c.current_hp + int(round((c.max_hp - c.current_hp) * frac)))
	c.current_mp = min(c.max_mp, c.current_mp + int(round((c.max_mp - c.current_mp) * frac)))
	c.current_sp = min(c.max_sp, c.current_sp + int(round((c.max_sp - c.current_sp) * frac)))
	if c.status_manager:
		c.status_manager.clear_all_effects()

func _full_restore(c: CharacterData) -> void:
	_rest(c, 1.0)

# ============================================================== TITLE DEFENCE

func challenge(player: CharacterData) -> Dictionary:
	return _state(player).get("challenge", {})

## The strongest adventurer to challenge the Champion: the top of the Ledger
## at challenger_min_rank or better, else the top of the Ledger ({} if none).
func challenger(player: CharacterData, exclude_key := "") -> Dictionary:
	var need := RankManager.rank_index(String(_c("defense").get("challenger_min_rank", "A")))
	var fallback := {}
	for p in LedgerManager.standings(player):   # a former apprentice sworn to surpass you comes first
		if not p.is_player and not p.get("is_pc", false) and not p.npc.is_empty() and p.npc.get("surpass", false) and String(p.key) != exclude_key \
				and not String(p.npc.get("status", "")) in ["injured", "jailed", "dead", "retired"] and RankManager.rank_index(String(p.npc.rank)) >= need:
			return p.npc
	for p in LedgerManager.standings(player):
		if p.is_player or p.get("is_pc", false) or p.npc.is_empty() or String(p.key) == exclude_key:
			continue
		if String(p.npc.get("status", "")) in ["injured", "jailed", "dead", "retired"]:
			continue
		if RankManager.rank_index(String(p.npc.rank)) >= need:
			return p.npc
		if fallback.is_empty():
			fallback = p.npc
	return fallback

## Someone challenges you for the title. why: "rise" (a challenger rose) or "crowning".
func issue_challenge(player: CharacterData, npc: Dictionary, why := "rise") -> void:
	if npc.is_empty() or not challenge(player).is_empty():
		return
	var days := int(_c("defense").get("answer_days", 7))
	_state(player).challenge = {"npc_id": int(npc.id), "deadline": WorldClock.day(player) + days, "why": why}
	AdventurerManager._history(npc, WorldClock.day(player), "Challenged %s for the title of Champion." % player.name)
	WorldClock.add_news(player, _text("challenge", {"name": npc.name, "days": days}), "rival")

func _on_day(player: CharacterData, day: int) -> void:
	if player == null or in_battle():
		return
	var st := _state(player)
	var d := _c("defense")
	if is_champion(player):
		var ch := challenge(player)
		if not ch.is_empty() and day > int(ch.deadline):
			var npc = AdventurerManager.get_npc(player, int(ch.npc_id))
			st.challenge = {}
			if not npc.is_empty() and AdventurerManager.is_active(npc):
				_pass_title(player, npc, "forfeit")
				WorldClock.add_news(player, _text("forfeit", {"name": npc.name}), "rank")
		elif ch.is_empty() and day >= int(st.get("next_challenge_day", 0)) and int(st.get("next_challenge_day", 0)) > 0:
			st.next_challenge_day = day + challenge_days(player)
			issue_challenge(player, challenger(player))
		return
	# an adventurer Champion is challenged among adventurers too
	var champ := LedgerManager.champion(player)
	var key := String(champ.get("key", ""))
	if not key.begins_with("npc_") or day < int(st.get("next_npc_challenge_day", 0)):
		return
	st.next_npc_challenge_day = day + int(d.get("challenge_days", 28))
	var holder = AdventurerManager.get_npc(player, int(key.substr(4)))
	if holder.is_empty() or not AdventurerManager.is_active(holder):
		return
	var rival := challenger(player, key)
	if rival.is_empty():
		return
	var pw := func(n): return int(n.level) * 0.5 + int(n.get("gear_floor", 1))
	var chance: float = clamp(0.5 + float(d.get("npc_upset_per_power", 0.06)) * (float(pw.call(rival)) - float(pw.call(holder))), 0.15, 0.85)
	if RandomManager.randf() < chance:
		_pass_title(player, rival, "challenge", String(holder.name))
		AdventurerManager._history(holder, day, "Lost the title of Champion to %s." % rival.name)
		WorldClock.add_news(player, _text("npc_took", {"name": rival.name, "champ": holder.name}), "rank")
	else:
		LedgerManager._deeds(holder)["defenses"] = int(LedgerManager._deeds(holder).get("defenses", 0)) + 1
		AdventurerManager._history(holder, day, "Defended the title of Champion against %s." % rival.name)
		WorldClock.add_news(player, _text("npc_defended", {"name": rival.name, "champ": holder.name}), "rank")

## The title passes to an adventurer (they won it from the holder, or you forfeited).
func _pass_title(player: CharacterData, npc: Dictionary, how: String, _from := "") -> void:
	var day := WorldClock.day(player)
	if is_champion(player):
		_state(player).crooked = false   # the scandal goes with the title
	var p := LedgerManager.profile_npc(npc)
	LedgerManager._state(player).crownings.append({"year": LedgerManager.year_of(day), "key": p.key, "name": p.name, "is_player": false,
		"renown": int(p.renown), "rank": p.rank, "how": how, "day": day})
	AdventurerManager._history(npc, day, "Became Champion of the Guild.")
	_state(player).next_npc_challenge_day = day + int(_c("defense").get("challenge_days", 28))
	GameEvents.champion_crowned.emit(player, String(npc.name), LedgerManager.year_of(day), false)

## "" if you can answer the pending challenge now, else why not.
func why_not_answer(player: CharacterData) -> String:
	var ch := challenge(player)
	if ch.is_empty():
		return "No one has challenged you."
	var npc = AdventurerManager.get_npc(player, int(ch.npc_id))
	if npc.is_empty() or not AdventurerManager.is_active(npc):
		return "Your challenger is gone."
	return ""

func answer_challenge(player: CharacterData) -> String:
	var why := why_not_answer(player)
	if why != "":
		return why
	var npc = AdventurerManager.get_npc(player, int(challenge(player).npc_id))
	battle = {"kind": "defense", "npc_id": int(npc.id), "player": player}
	_full_restore(player)
	var site := guardian_site(player)
	var enemies: Array[CharacterData] = [build_duelist(player, npc, {"duel_level_bonus": int(_c("defense").get("duel_level_bonus", 1)),
		"duel_hp_mult": float(_c("trial").get("duel_hp_mult", 1.0)), "duel_damage_mult": float(_c("trial").get("duel_damage_mult", 1.0))})]
	_run(player, enemies, "Title defence: %s (%s)" % [npc.name, short_title(npc)], false, int(site.floor), String(site.location))
	return ""

func _resolve_defense(player: CharacterData, b: Dictionary, won: bool) -> void:
	var npc = AdventurerManager.get_npc(player, int(b.npc_id))
	var st := _state(player)
	st.challenge = {}
	var day := WorldClock.day(player)
	if won:
		st.defenses = int(st.get("defenses", 0)) + 1
		st.next_challenge_day = day + challenge_days(player)
		var gold := int(_c("defense").get("defense_gold", 1500))
		player.currency.add(gold)
		if not npc.is_empty():
			npc.rivalry = int(npc.get("rivalry", 0)) + 1
			AdventurerManager._history(npc, day, "Lost a title challenge to %s." % player.name)
		WorldClock.add_news(player, _text("defended", {"name": npc.get("name", "your challenger")}) + " (%s)" % Currency.format_copper(gold), "rank")
	elif not npc.is_empty():
		_pass_title(player, npc, "challenge", player.name)
		WorldClock.add_news(player, _text("lost_title", {"name": npc.name}), "rank")

## The yearly crowning while you hold the title: someone else at #1 challenges you.
func on_crowning_while_champion(player: CharacterData, top: Dictionary) -> void:
	if top.get("is_player", false) or top.get("npc", {}).is_empty():
		return
	issue_challenge(player, top.npc, "crowning")
