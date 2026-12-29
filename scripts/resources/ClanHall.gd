# res://scripts/resources/ClanHall.gd
# Clan jobs and clan halls (data/social.json clans.hall).
#
# Clan jobs: each week a clan whose acting head (Leader, or Sub Leader while
#   the Leader is away) is in town may send a team of 2-3 idle members on a
#   job a floor harder than usual. The captain leads it (AdventurerManager
#   job with job.clan). Success: glory and coin for the treasury. In your
#   own clan you send teams yourself; while you're away your Sub Leader does.
# Clan rank: from glory (Fledgling .. Legendary): job success, stash room,
#   cheaper hires of clan-mates.
# Clan hall: built for `cost` (treasury first, then your purse; NPC clans
#   build when the treasury allows). Opens a shared stash (consumables and
#   materials) and a notice board where members post what they need -
#   fill a post for glory and rapport; members fill each other's too.
class_name ClanHall
extends RefCounted

static func cfg() -> Dictionary:
	return Clans.cfg().get("hall", {})

static func _jc() -> Dictionary:
	return cfg().get("jobs", {})

static func _bd() -> Dictionary:
	return cfg().get("board", {})

# ------------------------------------------------------------------ rank

static func rank_index(c: Dictionary) -> int:
	var best := 0
	var rs: Array = cfg().get("ranks", [])
	for i in range(rs.size()):
		if int(c.get("glory", 0)) >= int(rs[i].get("glory", 0)):
			best = i
	return best

static func rank(c: Dictionary) -> Dictionary:
	var rs: Array = cfg().get("ranks", [])
	return rs[rank_index(c)] if not rs.is_empty() else {}

static func perk(c: Dictionary, key: String) -> float:
	return float(rank(c).get(key, 0.0)) if not c.is_empty() else 0.0

static func next_rank(c: Dictionary) -> Dictionary:
	var rs: Array = cfg().get("ranks", [])
	var i := rank_index(c) + 1
	return rs[i] if i < rs.size() else {}

# ------------------------------------------------------------------ jobs

## Idle members in town who could go out, strongest first.
static func available(player: CharacterData, c: Dictionary) -> Array:
	var out := Clans.members(player, c).filter(func(m): return m is Dictionary and String(m.status) == "idle" and AdventurerManager.in_town(m) \
		and WorldClock.day(player) - int(m.get("back_day", -99)) >= 1)
	out.sort_custom(func(a, b): return int(a.level) > int(b.level))
	return out

static func on_job(player: CharacterData, c: Dictionary) -> Array:
	return Clans.members(player, c).filter(func(m): return m is Dictionary and String(m.status) == "job" and int(m.get("job", {}).get("clan", -1)) == int(c.id))

## Send a team of `team` from `c` to `loc`. Returns the members sent ([] if none).
static func send(player: CharacterData, c: Dictionary, loc: String, day: int, team: Array = []) -> Array:
	if team.is_empty():
		var av := available(player, c)
		var size := AdventurerManager._range(_jc().get("team", [2, 3]))
		team = av.slice(0, mini(size, av.size()))
	if team.size() < 2:
		return []
	var cap: Dictionary = team[0]
	var lv := 0.0
	for m in team:
		lv += int(m.level)
	lv /= team.size()
	var fl := maxi(1, int(round(lv * 0.5)) + int(_jc().get("floor_bonus", 1)))
	var fc := int(RankManager.info(String(cap.rank)).get("floor_cap", 0))
	if fc > 0:
		fl = mini(fl, fc)
	var kind := "boss" if RandomManager.randf() < float(_jc().get("boss_chance", 0.2)) else "job"
	if kind == "boss":
		fl = maxi(1, fl - 1)
	AdventurerManager._start_job(cap, day, kind, loc, fl)
	cap.job["clan"] = int(c.id)
	cap.job["partners"] = team.slice(1).map(func(m): return int(m.id))
	for m in team.slice(1):
		m.status = "job"
		m.job = cap.job.duplicate()
		m.job.erase("partners")
		m.job["lead"] = int(cap.id)
	for m in team:
		AdventurerManager._history(m, day, "Went to %s on a clan job for %s%s." % [LocationManager.get_display_name(loc), c.name, "" if m == cap else " (captain %s)" % cap.name])
	c["last_job"] = day
	return team

static func _team_text(team: Array) -> String:
	return ", ".join(team.map(func(m): return String(m.name)))

## "" if you can send a team from your clan now, else why not.
static func why_not_send(player: CharacterData) -> String:
	var c := Clans.player_clan(player)
	if c.is_empty():
		return "You aren't in a clan."
	if not Clans.you_lead(player):
		return "Only the Leader sends clan teams."
	if WorldClock.day(player) - int(c.get("last_job", -99)) < int(_jc().get("cooldown_days", 3)):
		return "A team only just went out. Give it a few days."
	if available(player, c).size() < 2:
		return "You need at least two clan-mates idle in town."
	return ""

static func send_team(player: CharacterData, loc: String) -> Dictionary:
	var why := why_not_send(player)
	if why != "":
		return {"ok": false, "reason": why}
	var c := Clans.player_clan(player)
	var team := send(player, c, loc, WorldClock.day(player))
	Clans._log(player, c, "Sent %s to %s." % [_team_text(team), LocationManager.get_display_name(loc)])
	return {"ok": true, "reason": "%s set out for %s on clan business, %s leading." % [_team_text(team), LocationManager.get_display_name(loc), team[0].name]}

## Weekly: NPC heads send teams; your Sub Leader does while you're away.
static func weekly(player: CharacterData, day: int) -> void:
	for c in Clans.all(player).duplicate():
		var head := Clans.acting(player, c)
		if head == "":
			continue
		var by_sub := Clans.is_player_led(c)
		if by_sub and head != "sub":
			continue   # you're in town: you decide
		if not on_job(player, c).is_empty() or RandomManager.randf() >= float(_jc().get("weekly_chance", 0.6)):
			continue
		var ids := LocationManager.get_ids()
		var team := send(player, c, String(ids[RandomManager.randi() % ids.size()]), day)
		if not team.is_empty() and by_sub:
			Clans._log(player, c, "While you were away, %s sent %s out on a clan job." % [Clans.sub_leader(player, c).get("name", "your Sub Leader"), _team_text(team)])
		_maybe_build(player, c, day)

## Extra success for a clan job (clan rank).
static func job_bonus(player: CharacterData, job: Dictionary) -> float:
	if not job.has("clan"):
		return 0.0
	return perk(Clans.get_clan(player, int(job.clan)), "job_bonus")

## A clan job came back (AdventurerManager._resolve_job). Returns the glory.
static func on_job_done(player: CharacterData, clan_id: int, members: Array, won: bool, fl: int, kind: String, where: String) -> int:
	var c := Clans.get_clan(player, clan_id)
	if c.is_empty():
		return 0
	if not won:
		Clans._log(player, c, "%s came back from %s empty-handed." % [_team_text(members), where])
		return 0
	var g := int(_jc().get("boss_glory" if kind == "boss" else "glory", 4))
	var coin := int(_jc().get("coin_per_floor", 120)) * fl * members.size()
	c.glory = int(c.get("glory", 0)) + g
	var mine := int(player.town_state.get("clan", -1)) == int(c.id)
	if mine and not Clans.is_player_led(c):
		var cut := int(round(coin * float(_jc().get("your_share", 0.25))))
		player.currency.add(cut)
		coin -= cut
		WorldClock.add_news(player, "%s's clan job paid off: your share is %s." % [c.name, Currency.format_copper(cut)], "adventurer")
	c["treasury"] = int(c.get("treasury", 0)) + coin
	Clans._log(player, c, "%s did a clan job in %s (floor %d): +%d glory, %s to the treasury." % [_team_text(members), where, fl, g, Currency.format_copper(coin)])
	if mine:
		WorldClock.add_news(player, "Clan job done: %s came back from %s (+%d glory)." % [_team_text(members), where, g], "adventurer")
	_maybe_build(player, c, WorldClock.day(player))
	return g

# ------------------------------------------------------------------ hall

static func has_hall(c: Dictionary) -> bool:
	return bool(c.get("hall", false))

static func _maybe_build(player: CharacterData, c: Dictionary, day: int) -> void:
	if has_hall(c) or Clans.is_player_led(c) or int(c.get("treasury", 0)) < int(cfg().get("cost", 8000)):
		return
	c.treasury = int(c.treasury) - int(cfg().get("cost", 8000))
	c["hall"] = true
	Clans._log(player, c, "Built a clan hall.")
	WorldClock.add_news(player, "%s have built themselves a clan hall." % c.name, "adventurer")

static func why_not_build(player: CharacterData) -> String:
	var c := Clans.player_clan(player)
	if c.is_empty() or not Clans.you_lead(player):
		return "Only a clan's Leader can build its hall."
	if has_hall(c):
		return "Your clan already has a hall."
	if int(c.get("treasury", 0)) + player.currency.copper < int(cfg().get("cost", 8000)):
		return "A hall costs %s (treasury first, then your purse)." % Currency.format_copper(int(cfg().get("cost", 8000)))
	return ""

static func build(player: CharacterData) -> Dictionary:
	var why := why_not_build(player)
	if why != "":
		return {"ok": false, "reason": why}
	var c := Clans.player_clan(player)
	var cost := int(cfg().get("cost", 8000))
	var from_t := mini(int(c.get("treasury", 0)), cost)
	c["treasury"] = int(c.get("treasury", 0)) - from_t
	player.currency.subtract(cost - from_t)
	c["hall"] = true
	Clans._log(player, c, "Built a clan hall.")
	WorldClock.add_news(player, "%s have built a clan hall." % c.name, "adventurer")
	return {"ok": true, "reason": "%s has a hall of its own now: a stash and a notice board." % c.name}

static func take_treasury(player: CharacterData) -> Dictionary:
	var c := Clans.player_clan(player)
	if c.is_empty() or not Clans.you_lead(player):
		return {"ok": false, "reason": "Only the Leader can draw on the treasury."}
	var t := int(c.get("treasury", 0))
	if t <= 0:
		return {"ok": false, "reason": "The treasury is empty."}
	c.treasury = 0
	player.currency.add(t)
	Clans._log(player, c, "%s drew %s from the treasury." % [player.name, Currency.format_copper(t)])
	return {"ok": true, "reason": "You take %s from the clan treasury." % Currency.format_copper(t)}

# --- stash (consumables and materials, by item id)

static func stash(c: Dictionary) -> Dictionary:
	if not c.has("stash"):
		c["stash"] = {}
	return c.stash

static func stash_room(c: Dictionary) -> int:
	return int(cfg().get("base_stash", 4)) + int(perk(c, "stash")) if has_hall(c) else 0

static func stash_count(c: Dictionary) -> int:
	var n := 0
	for k in stash(c):
		n += int(stash(c)[k])
	return n

## Inventory keys you could put in the stash.
static func depositable(player: CharacterData) -> Array:
	var out: Array = []
	for k in player.inventory.items:
		var it: Item = player.inventory.items[k].item
		if not it is Equipment:
			out.append(k)
	return out

static func deposit(player: CharacterData, inventory_key: String) -> Dictionary:
	var c := Clans.player_clan(player)
	if c.is_empty() or not has_hall(c):
		return {"ok": false, "reason": "Your clan has no hall."}
	if stash_count(c) >= stash_room(c):
		return {"ok": false, "reason": "The stash is full (%d)." % stash_room(c)}
	if not player.inventory.items.has(inventory_key):
		return {"ok": false, "reason": "You don't have that."}
	var it: Item = player.inventory.items[inventory_key].item
	if it is Equipment:
		return {"ok": false, "reason": "The stash takes supplies, not gear."}
	var id := String(it.id)
	player.inventory.remove_item(inventory_key, 1)
	stash(c)[id] = int(stash(c).get(id, 0)) + 1
	return {"ok": true, "reason": "You leave a %s in the clan stash." % it.display_name}

static func withdraw(player: CharacterData, item_id: String) -> Dictionary:
	var c := Clans.player_clan(player)
	if c.is_empty() or int(stash(c).get(item_id, 0)) <= 0:
		return {"ok": false, "reason": "It isn't in the stash."}
	var it := ItemManager.get_item(item_id)
	if it == null:
		stash(c).erase(item_id)
		return {"ok": false, "reason": "That's gone."}
	stash(c)[item_id] = int(stash(c)[item_id]) - 1
	if int(stash(c)[item_id]) <= 0:
		stash(c).erase(item_id)
	player.inventory.add_item(it, 1)
	return {"ok": true, "reason": "You take a %s from the clan stash." % it.display_name}

# --- notice board

static func board(c: Dictionary) -> Array:
	if not c.has("board"):
		c["board"] = []
	return c.board

## Daily: members post what they need; members fill each other's; posts expire.
static func daily(player: CharacterData, day: int) -> void:
	var bd := _bd()
	for c in Clans.all(player):
		if not has_hall(c):
			continue
		var b := board(c)
		for post in b.duplicate():
			var by := AdventurerManager.get_npc(player, int(post.by))
			if by.is_empty() or not AdventurerManager.is_active(by) or day > int(post.due):
				b.erase(post)
				continue
			if RandomManager.randf() < float(bd.get("npc_fill_chance", 0.12)):
				var helpers := Clans.members(player, c).filter(func(m): return m is Dictionary and int(m.id) != int(by.id) and AdventurerManager.in_town(m))
				if not helpers.is_empty():
					var h: Dictionary = helpers[RandomManager.randi() % helpers.size()]
					RelationsManager.change(player, h, by, int(bd.get("npc_fill_aff", 6)), day)
					c.glory = int(c.get("glory", 0)) + 1
					Clans._log(player, c, "%s filled %s's request for a %s." % [h.name, by.name, Favours._item_name(String(post.item))])
					b.erase(post)
		if b.size() < int(bd.get("max_posts", 4)) and RandomManager.randf() < float(bd.get("post_chance", 0.12)) * Clans.members(player, c).size():
			var ms := Clans.members(player, c).filter(func(m): return m is Dictionary and AdventurerManager.in_town(m) and not b.any(func(x): return int(x.by) == int(m.id)))
			if ms.is_empty():
				continue
			var m: Dictionary = ms[RandomManager.randi() % ms.size()]
			var item := String(SocialLife._gift_for(player, m).get("item", "health_potion"))
			var it := ItemManager.get_item(item)
			if it == null or it is Equipment:
				item = "health_potion"
			b.append({"by": int(m.id), "item": item, "due": day + int(bd.get("days", 10)), "day": day})

static func can_fill(player: CharacterData, post: Dictionary) -> bool:
	return player.inventory.get_quantity(String(post.item)) > 0

static func fill(player: CharacterData, post: Dictionary) -> Dictionary:
	var c := Clans.player_clan(player)
	if c.is_empty() or not post in board(c):
		return {"ok": false, "reason": "That request is gone."}
	if not can_fill(player, post):
		return {"ok": false, "reason": "You don't have a %s." % Favours._item_name(String(post.item))}
	var by := AdventurerManager.get_npc(player, int(post.by))
	var bd := _bd()
	player.inventory.remove_item(String(post.item), 1)
	board(c).erase(post)
	var it := ItemManager.get_item(String(post.item))
	var pay := int(round((it.value if it else 50) * float(bd.get("pay_mult", 1.0))))
	player.currency.add(pay)
	c.glory = int(c.get("glory", 0)) + int(bd.get("glory", 2))
	AdventurerManager._set_rapport(player, by, int(bd.get("rapport", 4)))
	Reputation.deed(player, "gift", by)
	Clans._log(player, c, "%s filled %s's request for a %s." % [player.name, by.get("name", "?"), Favours._item_name(String(post.item))])
	return {"ok": true, "reason": "%s takes the %s gratefully and pays you %s (+%d glory, +%d rapport)." % [by.get("name", "They"), Favours._item_name(String(post.item)), Currency.format_copper(pay), int(bd.get("glory", 2)), int(bd.get("rapport", 4))]}

# ------------------------------------------------------------------ text

## BBCode block for the clan overview.
static func describe(player: CharacterData, c: Dictionary) -> String:
	var r := rank(c)
	var t := "[b]Clan rank:[/b] %s" % r.get("name", "?")
	var nx := next_rank(c)
	if not nx.is_empty():
		t += "  [color=gray](%s at %d glory)[/color]" % [nx.get("name", "?"), int(nx.get("glory", 0))]
	t += "\n"
	var mine := int(player.town_state.get("clan", -1)) == int(c.id)
	var out := on_job(player, c).filter(func(m): return not m.get("job", {}).has("lead"))
	for cap in out:
		t += "[color=#ffd166]Team out:[/color] %s in %s (floor %d), back day %d\n" % [_team_text(AdventurerManager.job_members(player, cap)), LocationManager.get_display_name(String(cap.job.location)), int(cap.job.floor), int(cap.job.ends)]
	if not mine:
		return t + ("[b]Hall:[/b] yes\n" if has_hall(c) else "")
	t += "[b]Treasury:[/b] %s   [b]Hall:[/b] %s\n" % [Currency.format_copper(int(c.get("treasury", 0))), "yes" if has_hall(c) else "[color=gray]none yet (%s)[/color]" % Currency.format_short(int(cfg().get("cost", 8000)))]
	if has_hall(c):
		var items: Array = []
		for k in stash(c):
			items.append("%s x%d" % [Favours._item_name(k), int(stash(c)[k])])
		t += "[b]Stash (%d/%d):[/b] %s\n" % [stash_count(c), stash_room(c), ", ".join(items) if not items.is_empty() else "empty"]
		if not board(c).is_empty():
			t += "[b]Notice board[/b]\n"
			for post in board(c):
				t += "  %s needs a %s (until day %d)\n" % [AdventurerManager.get_npc(player, int(post.by)).get("name", "?"), Favours._item_name(String(post.item)), int(post.due)]
	return t
