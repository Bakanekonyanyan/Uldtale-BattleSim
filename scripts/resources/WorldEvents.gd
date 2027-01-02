class_name WorldEvents
extends RefCounted
## Market slice 3: the gods' festivals and the world events that shake the
## town market (data/world.json "festivals" and "events").
##
## Festivals are holy days fixed in the calendar: each god's begins on the
## god's own weekday, in a set week of a set season, and lasts a few days.
## They bring goods into town (supply), make the town want some goods more
## (demand), and change prices like events do (effects).
##
## Events with a kind (WorldClock rolls them like any other event):
##   - plague: adventurers in town fall sick and a few die; hauls shrink; the
##     shops hold their requests; then a slump
##   - slump: the market crashes (every good's price down, the town buys less)
##   - stampede: monsters overflow the Tower into town. Adventurers in town
##     fight them each day (parts flood the market, some get hurt) and the
##     Guild posts an urgent bounty: kill enough of them where they came from
##     and you drive the stampede back.

static func _cal() -> Dictionary:
	return WorldClock.cfg.get("calendar", {})

static func festivals() -> Dictionary:
	return WorldClock.cfg.get("festivals", {}).get("list", {})

## Weekday index (0-based) of a day.
static func weekday(d: int) -> int:
	return (d - 1) % WorldClock.days_per_week()

static func weekday_name(d: int) -> String:
	var wd: Array = _cal().get("weekdays", [])
	return String(wd[weekday(d) % wd.size()]) if not wd.is_empty() else ""

## The god whose day it is (may be "").
static func day_god(d: int) -> String:
	var g: Array = _cal().get("weekday_gods", [])
	return String(g[weekday(d) % g.size()]) if not g.is_empty() else ""

static func _year_days() -> int:
	var c := _cal()
	return WorldClock.days_per_week() * int(c.get("weeks_per_season", 4)) * maxi(1, (c.get("seasons", ["", "", "", ""]) as Array).size())

## First day (1-based, within a year) of festival `f`.
static func start_in_year(f: Dictionary) -> int:
	var c := _cal()
	var seasons: Array = c.get("seasons", [])
	var si := maxi(0, seasons.find(String(f.get("season", ""))))
	var dpw := WorldClock.days_per_week()
	var wk := si * int(c.get("weeks_per_season", 4)) + int(f.get("week", 1)) - 1
	var gods: Array = c.get("weekday_gods", [])
	var off := maxi(0, gods.find(String(f.get("god", ""))))
	return wk * dpw + off + 1

## The festival on day `d`: {id, ...data, start, day_of, days} or {}.
static func festival_on(d: int) -> Dictionary:
	var yd := _year_days()
	var in_year := (d - 1) % yd + 1
	for id in festivals():
		var f: Dictionary = festivals()[id]
		var n := int(f.get("days", 1))
		for s in [start_in_year(f), start_in_year(f) - yd]:   # one that runs past the year's end
			if in_year >= s and in_year < s + n:
				var out := f.duplicate()
				out["id"] = id
				out["start"] = d - (in_year - s)
				out["day_of"] = in_year - s + 1
				return out
	return {}

static func festival(player: CharacterData) -> Dictionary:
	return festival_on(WorldClock.day(player)) if player != null else {}

## Festivals that begin within the week starting on day `d`.
static func festivals_in_week(d: int) -> Array:
	var out: Array = []
	for i in WorldClock.days_per_week():
		var f := festival_on(d + i)
		if not f.is_empty() and int(f.day_of) == 1:
			out.append(f)
	return out

## Every festival in a year, in order: [{id, name, god, season, week, weekday, days}].
static func calendar() -> Array:
	var out: Array = []
	for id in festivals():
		var f: Dictionary = festivals()[id]
		out.append({"id": id, "name": f.get("name", id), "god": f.get("god", ""), "season": f.get("season", ""), "week": int(f.get("week", 1)),
			"weekday": weekday_name(start_in_year(f)), "days": int(f.get("days", 1)), "start": start_in_year(f)})
	out.sort_custom(func(a, b): return a.start < b.start)
	return out

## A festival's or event's effect, 1.0 if none.
static func festival_modifier(player: CharacterData, key: String) -> float:
	var f := festival(player)
	return float(f.get("effects", {}).get(key, 1.0)) if not f.is_empty() else 1.0

## x the town's daily use of good `id` (festival and event demand).
static func demand(player: CharacterData, id: String) -> float:
	var m := 1.0
	for src in [festival(player), WorldClock.current_event(player)]:
		var dm: Dictionary = (src as Dictionary).get("demand", {})
		m *= float(dm.get(id, dm.get("all", 1.0)))
	return m

## The current event's kind ("" if none or plain).
static func event_kind(player: CharacterData) -> String:
	return String(WorldClock.current_event(player).get("kind", ""))

static func requests_on_hold(player: CharacterData) -> bool:
	return event_kind(player) == "plague"

# ------------------------------------------------------------------ the day

## WorldClock._daily, before the market's daily use.
static func daily(player: CharacterData) -> void:
	var d := WorldClock.day(player)
	_festival_day(player, d)
	match event_kind(player):
		"plague":
			_plague_day(player, d)
		"stampede":
			_stampede_day(player, d)

## A week's news (the restock day): festivals coming up this week.
static func weekly(player: CharacterData) -> void:
	var d := WorldClock.day(player)
	for f in festivals_in_week(d):
		if int(f.start) != d:   # one starting today has its own news
			WorldClock.add_news(player, "This week: %s begins on %s." % [f.name, weekday_name(int(f.start))], "event")

static func _festival_day(player: CharacterData, d: int) -> void:
	var f := festival_on(d)
	var y := festival_on(d - 1)
	if not y.is_empty() and (f.is_empty() or String(f.id) != String(y.id)) and String(y.get("end_news", "")) != "":
		WorldClock.add_news(player, String(y.end_news), "event")
	if f.is_empty() or int(f.day_of) != 1:
		return
	WorldClock.add_news(player, String(f.get("news", f.name)), "event")
	for id in f.get("supply", {}):
		Market.add(player, String(id), float(f.supply[id]))
	if f.get("remember_dead", false):
		var names: Array = []
		for n in AdventurerManager.all_adventurers(player):
			if String(n.get("status", "")) == "dead" and d - int(n.get("died_day", -99999)) <= _year_days():
				names.append(String(n.name))
		if not names.is_empty():
			WorldClock.add_news(player, "Lanterns are lit for %s." % _join(names), "event")
		else:
			WorldClock.add_news(player, "For once, no adventurer's lantern is lit this year.", "event")

static func _join(a: Array) -> String:
	if a.size() <= 1:
		return "".join(a)
	return ", ".join(a.slice(0, a.size() - 1)) + " and " + String(a[-1])

static func _range(v: Array, lo: int, hi: int) -> int:
	return RandomManager.randi_range(int(v[0]) if v.size() > 0 else lo, int(v[1]) if v.size() > 1 else hi)

## The Grey Cough: adventurers in town fall sick; a few die of it.
static func _plague_day(player: CharacterData, d: int) -> void:
	var e := WorldClock.current_event(player)
	for n in AdventurerManager.active(player).duplicate():
		if String(n.status) != "idle" or RandomManager.randf() >= float(e.get("sick_chance", 0.05)):
			continue
		if RandomManager.randf() < float(e.get("death_chance", 0.05)):
			n.status = "dead"
			n.died_day = d
			var cause := String(e.get("cause", "the plague"))
			n["died_of"] = cause
			AdventurerManager._history(n, d, "Died of %s." % cause)
			AdventurerManager._news(player, "%s (%s-Rank %s) died of %s." % [n.name, n.rank, n.cls, cause], "death")
			DramaManager.on_death(player, n, d)
		else:
			var days := _range(e.get("sick_days", [4, 8]), 4, 8)
			n.status = "injured"
			n.injured_until = d + days
			n["sick"] = true
			AdventurerManager._history(n, d, "Laid up with %s (%d days)." % [e.get("cause", "the plague"), days])

## The stampede: adventurers in town fight in the streets.
static func _stampede_day(player: CharacterData, d: int) -> void:
	var e := WorldClock.current_event(player)
	var loc := String(e.get("location", ""))
	var defenders: Array = AdventurerManager.active(player).filter(func(n): return String(n.status) == "idle")
	if defenders.is_empty():
		return
	var fl := 1
	for n in defenders:
		fl = maxi(fl, int(n.get("level", 1)) / 2)
	var haul := Market.haul(player, defenders.size(), loc, fl, false)
	for id in haul:   # monster parts by the cartload
		Market.add(player, String(id), float(haul[id]) * (float(e.get("stampede_haul", 2.0)) - 1.0))
	for n in defenders:
		if RandomManager.randf() >= float(e.get("injury_chance", 0.15)):
			continue
		if RandomManager.randf() < float(e.get("death_chance", 0.03)):
			n.status = "dead"
			n.died_day = d
			AdventurerManager._history(n, d, "Fell holding the streets against the stampede.")
			AdventurerManager._news(player, "%s (%s-Rank %s) fell holding the streets against the stampede." % [n.name, n.rank, n.cls], "death")
			DramaManager.on_death(player, n, d)
		else:
			var days := _range(e.get("injury_days", [2, 5]), 2, 5)
			n.status = "injured"
			n.injured_until = d + days
			AdventurerManager._history(n, d, "Hurt fighting the stampede in the streets (%d days)." % days)

# ------------------------------------------------------------------ event starts and ends

## WorldClock.start_event: set up an event with a kind.
static func on_start(player: CharacterData, ev: Dictionary) -> void:
	var e := WorldClock._event_data(String(ev.id))
	if String(e.get("kind", "")) == "stampede":
		_post_stampede_bounty(player, ev, e)

## WorldClock: an event ran its course. Returns the event to chain into ("" none).
static func on_end(player: CharacterData, ev: Dictionary) -> String:
	var e := WorldClock._event_data(String(ev.id))
	if String(e.get("kind", "")) == "stampede":
		_clear_stampede_bounty(player)
	return String(e.get("then", ""))

static func _post_stampede_bounty(player: CharacterData, ev: Dictionary, e: Dictionary) -> void:
	var loc := String(ev.get("location", ""))
	var b: Dictionary = e.get("bounty", {})
	var g := GuildManager.state(player)
	g.next_uid = int(g.next_uid) + 1
	var fl := maxi(1, player.get_max_floor(loc) if loc != "" else player.max_floor_unlocked)
	var count := _range(b.get("count", [10, 14]), 10, 14)
	g.active = g.active.filter(func(x): return not x.get("stampede", false))
	g.active.append({
		"uid": int(g.next_uid), "template": "stampede", "type": "KILL", "stampede": true, "urgent": true,
		"title": "Drive back the stampede: %d monsters in %s" % [count, LocationManager.get_display_name(loc)],
		"target": {"location": loc}, "count": count, "progress": 0, "floor": 0, "item": "",
		"deadline": int(e.get("duration_days", 4)),
		"rewards": {"gold": int(b.get("gold_per_floor", 120)) * fl, "points": int(b.get("points", 6)), "materials": {}, "chance": {}, "recipe": ""}})

static func _clear_stampede_bounty(player: CharacterData) -> void:
	var g := GuildManager.state(player)
	g.active = g.active.filter(func(x): return not (x.get("stampede", false) and not GuildManager.is_complete(player, x)))

## GuildManager.turn_in: you drove the stampede back. Ends it now.
static func stampede_repelled(player: CharacterData) -> String:
	var ev := WorldClock.current_event(player)
	if String(ev.get("kind", "")) != "stampede":
		return ""
	var b: Dictionary = ev.get("bounty", {})
	TownStanding.st(player).help = float(TownStanding.st(player).get("help", 0.0)) + float(b.get("standing", 6))
	var line := String(ev.get("repelled_news", "{hero} drove the stampede back.")).format({"hero": player.name, "location": LocationManager.get_display_name(String(ev.get("location", "")))})
	WorldClock.state(player).event = {}
	WorldClock.add_news(player, line, "event")
	return line
