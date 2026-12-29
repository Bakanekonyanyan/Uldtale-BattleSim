# res://scripts/resources/TownStanding.gd
# Town standing and the townsfolk (data/social.json "town").
#
# Standing comes from your rank, World Firsts, the title, your reputation
# (Reputation.gd), help you give the townsfolk (town requests) - minus
# trouble (disturbance) and any overdue fine. Its tier sets shop and inn
# prices (the Wandering Bazaar keeps its own), lets the innkeeper tip you off
# to a rumour each week at Respected and above, and colours how the keepers
# greet you.
# Town law: hounding debtors and clan battles stir up trouble; enough of it
# and the Guild clerk fines you. Unpaid past the due day: a Guild demerit and
# a standing penalty until it's paid.
# State: player.town_state.town = {help, disturbance, fine: {amount, due, demerit}, requests: [...]}
class_name TownStanding
extends RefCounted

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("social")
	return d.get("town", {}) if d is Dictionary else {}

static func st(player: CharacterData) -> Dictionary:
	if not player.town_state.has("town"):
		player.town_state["town"] = {"help": 0.0, "disturbance": 0.0, "fine": {}, "requests": []}
	return player.town_state.town

# ------------------------------------------------------------------ standing

static func standing(player: CharacterData) -> int:
	if player == null:
		return 0
	var c := cfg()
	var s := RankManager.get_rank_index(player) * float(c.get("per_rank", 6))
	var mine := 0
	for k in AscensionManager.firsts(player):
		if String(AscensionManager.firsts(player)[k].get("key", "")) == "you":
			mine += 1
	s += mine * float(c.get("per_first", 4))
	if AscensionManager.is_champion(player):
		s += float(c.get("champion", 20))
	for a in c.get("rep_weights", {}):
		s += Reputation.score(player, String(a)) * float(c.rep_weights[a])
	var t := st(player)
	s += float(t.get("help", 0.0))
	s -= float(t.get("disturbance", 0.0)) * float(c.get("per_disturbance", 3))
	if fine_overdue(player):
		s -= float(c.get("overdue_penalty", 15))
	return clampi(int(round(s)), -100, 100)

static func tier(player: CharacterData) -> Dictionary:
	var v := standing(player)
	var best := {}
	for t in cfg().get("tiers", []):
		if v >= int(t.get("at", 0)):
			best = t
	return best

static func tier_name(player: CharacterData) -> String:
	return String(tier(player).get("name", "Known"))

## Shop and inn price multiplier.
static func price_mult(player: CharacterData) -> float:
	return float(tier(player).get("price", 1.0)) if player else 1.0

static func keeper(id: String) -> Dictionary:
	return cfg().get("keepers", {}).get(id, {"name": "The keeper", "role": ""})

## A keeper's greeting, by your standing.
static func greet(player: CharacterData, keeper_id: String) -> String:
	var lines: Array = cfg().get("greet", {}).get(tier_name(player), [])
	if lines.is_empty():
		return ""
	var t := String(lines[RandomManager.randi() % lines.size()]).format({"keeper": keeper(keeper_id).get("name", "The keeper")})
	var pm := price_mult(player)
	if pm < 1.0:
		t += "  (-%d%% prices)" % int(round((1.0 - pm) * 100))
	elif pm > 1.0:
		t += "  (+%d%% prices)" % int(round((pm - 1.0) * 100))
	return t

# ------------------------------------------------------------------ law

## Something that stirs up the town (data town.law.disturbance).
static func disturb(player: CharacterData, kind: String) -> void:
	if player == null:
		return
	var v := float(cfg().get("law", {}).get("disturbance", {}).get(kind, 0))
	if v != 0.0:
		st(player).disturbance = float(st(player).get("disturbance", 0.0)) + v

static func fine(player: CharacterData) -> Dictionary:
	return st(player).get("fine", {})

static func fine_overdue(player: CharacterData) -> bool:
	var f := fine(player)
	return not f.is_empty() and WorldClock.day(player) > int(f.due)

static func pay_fine(player: CharacterData) -> Dictionary:
	var f := fine(player)
	if f.is_empty():
		return {"ok": false, "reason": "You don't owe the town anything."}
	if player.currency.copper < int(f.amount):
		return {"ok": false, "reason": "The fine is %s." % Currency.format_copper(int(f.amount))}
	player.currency.subtract(int(f.amount))
	st(player).fine = {}
	return {"ok": true, "reason": "You pay %s %s. \"Mind the peace,\" they say, stamping the receipt." % [keeper("guild").get("name", "the clerk"), Currency.format_copper(int(f.amount))]}

# ------------------------------------------------------------------ requests

static func requests(player: CharacterData) -> Array:
	if not st(player).has("requests"):
		st(player)["requests"] = []
	return st(player).requests

static func request_text(r: Dictionary) -> String:
	var lines: Array = cfg().get("requests", {}).get("lines", ["{who} needs {qty} {item}."])
	return String(lines[int(r.get("line", 0)) % lines.size()]).format({"who": r.who, "qty": int(r.qty), "item": Favours._item_name(String(r.item)), "due": int(r.due)})

static func can_fill(player: CharacterData, r: Dictionary) -> bool:
	return player.inventory.get_quantity(String(r.item)) >= int(r.qty)

static func fill(player: CharacterData, r: Dictionary) -> Dictionary:
	if not r in requests(player):
		return {"ok": false, "reason": "That's been sorted out already."}
	if not can_fill(player, r):
		return {"ok": false, "reason": "You need %d %s." % [int(r.qty), Favours._item_name(String(r.item))]}
	var rc: Dictionary = cfg().get("requests", {})
	player.inventory.remove_item(String(r.item), int(r.qty))
	requests(player).erase(r)
	var it := ItemManager.get_item(String(r.item))
	var pay := int(round((it.value if it else 50) * int(r.qty) * float(rc.get("pay_mult", 1.5))))
	player.currency.add(pay)
	st(player).help = float(st(player).get("help", 0.0)) + float(rc.get("help", 5))
	return {"ok": true, "reason": "%s thanks you warmly and pays %s. The town will remember (+standing)." % [String(r.who).left(1).to_upper() + String(r.who).substr(1), Currency.format_copper(pay)]}

# ------------------------------------------------------------------ weekly

static func weekly(player: CharacterData, day: int) -> void:
	if player == null:
		return
	var c := cfg()
	var t := st(player)
	t.help = float(t.get("help", 0.0)) * float(c.get("help_fade", 0.95))
	# requests
	var rc: Dictionary = c.get("requests", {})
	for r in requests(player).duplicate():
		if day > int(r.due):
			requests(player).erase(r)
	if requests(player).size() < int(rc.get("max", 3)) and RandomManager.randf() < float(rc.get("weekly_chance", 0.7)):
		var who: Array = rc.get("who", ["a townsperson"])
		var item := String(SocialLife._gift_for(player, {"level": player.level, "rapport": 0}).get("item", "health_potion"))
		var it := ItemManager.get_item(item)
		if it == null or it is Equipment:
			item = "health_potion"
		requests(player).append({"who": String(who[RandomManager.randi() % who.size()]), "item": item, "qty": AdventurerManager._range(rc.get("qty", [1, 2])),
			"due": day + AdventurerManager._range(rc.get("days", [6, 10])), "line": RandomManager.randi() % 8})
	# the innkeeper's tip
	if bool(tier(player).get("tip", false)):
		var r := RumorManager._make(player, day)
		if not r.is_empty():
			RumorManager.list(player).append(r)
			WorldClock.add_news(player, "%s leans over the bar: \"Heard something you'll want to know.\" %s" % [keeper("inn").get("name", "The innkeeper"), RumorManager.text(r)], "info")
	# the law
	var law: Dictionary = c.get("law", {})
	var f := fine(player)
	if not f.is_empty() and day > int(f.due) and not f.get("demerit", false):
		f["demerit"] = true
		GuildManager.state(player).demerits = int(GuildManager.state(player).get("demerits", 0)) + 1
		WorldClock.add_news(player, String(law.get("overdue_news", "Your fine is overdue.")), "guild")
	if f.is_empty() and float(t.get("disturbance", 0.0)) >= float(law.get("fine_at", 4)):
		var amt := int(law.get("fine_per_level", 40)) * maxi(1, player.level)
		t.fine = {"amount": amt, "due": day + int(law.get("fine_days", 14))}
		t.disturbance = 0.0
		WorldClock.add_news(player, String(law.get("fine_news", "You've been fined {amount}.")).format({"amount": Currency.format_copper(amt), "due": int(t.fine.due)}), "guild")
	t.disturbance = float(t.get("disturbance", 0.0)) * float(law.get("decay", 0.7))

## BBCode block for the Guild.
static func describe(player: CharacterData) -> String:
	var t := "[b]Town standing:[/b] %s (%d)" % [tier_name(player), standing(player)]
	var pm := price_mult(player)
	if pm != 1.0:
		t += "  [color=gray]shop and inn prices %s%d%%[/color]" % ["-" if pm < 1.0 else "+", int(round(absf(1.0 - pm) * 100))]
	t += "\n"
	var f := fine(player)
	if not f.is_empty():
		t += "  [color=#ff6b6b]You owe a fine of %s%s.[/color]\n" % [Currency.format_copper(int(f.amount)), " - overdue" if fine_overdue(player) else " (by day %d)" % int(f.due)]
	return t + "\n"
