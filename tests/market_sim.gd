# res://tests/market_sim.gd
# Town market sim (Market.gd, data/market.json): the Guild lives on its own
# while you stay in town; adventurers' hauls are the only supply. Reports per
# good the supply over time (after a warm-up), the price it fetches with the
# current targets, and a suggested target (the mean supply), so prices sit
# near normal when nobody interferes.
#
#   godot --headless res://tests/market_sim.tscn -- [--days=224] [--warmup=56] [--seed=1]
#   [--dump=60] sell 60 of the most common good on day 112 and watch it recover
#   [--force=plague@60,stampede@150] start events on those days; prints a
#   TIMELINE every 4 days (event, festival, mean price, potion price and stock,
#   adventurers idle/hurt/dead)
extends Node

func _ready() -> void:
	var days := 224
	var warm := 56
	var dump := 0
	var force := {}
	for a in OS.get_cmdline_user_args():
		var kv = String(a).trim_prefix("--").split("=", true, 1)
		if kv.size() != 2:
			continue
		match kv[0]:
			"days": days = int(kv[1])
			"warmup": warm = int(kv[1])
			"seed": RandomManager._init_rng(int(kv[1]))
			"dump": dump = int(kv[1])
			"force":
				for f in kv[1].split(","):
					var pr = f.split("@")
					if pr.size() == 2:
						force[int(pr[1])] = pr[0]
	var p = CharacterFactory.create_character("Hero", "Hume", "Paladin", true)
	CharacterManager.current_character_resource.set_meta("current_character", p)
	AdventurerManager.state(p)
	var seen := {}   # id -> [sum, n, min, max, mult_min, mult_max]
	var news: Array = []
	var dump_id := ""
	var dump_trace: Array = []
	var stock := {}   # brew id -> weekly stock
	var gear_up: Array = []
	var asks := {}
	var pay := {}
	for d in range(1, days + 1):
		if force.has(d):
			WorldClock.state(p).event = {}
			WorldClock.start_event(p, String(force[d]))
		WorldClock.advance(p, 1)
		if not force.is_empty() and d % 4 == 0:
			var mm := 0.0
			for id in Market.goods():
				mm += Market.mult(p, id)
			var ad: Array = AdventurerManager.all_adventurers(p)
			print("TIMELINE|day %d|%s|%s|goods x%.2f|potion %dc, %d in stock|idle %d hurt %d dead %d" % [WorldClock.day(p), WorldClock.current_event(p).get("name", "-"), WorldEvents.festival(p).get("name", "-"),
				mm / Market.goods().size(), ShopManager.get_consumable_price("health_potion", p), ShopManager.stock_left(p, "health_potion"),
				ad.filter(func(n): return n.status == "idle").size(), ad.filter(func(n): return n.status == "injured").size(), ad.filter(func(n): return n.status == "dead").size()])
		for e in WorldClock.state(p).news:
			if String(e.get("kind", "")) == "event" or String(e.get("kind", "")) == "death" and String(e.text).contains("stampede") or String(e.text).contains("died of"):
				news.append("day %d: %s" % [d, e.text])
			elif String(e.get("kind", "")) == "shop" and (String(e.text).contains("scarce") or String(e.text).contains("flooded") or String(e.text).contains("ingredients") or String(e.text).contains("could only brew")):
				news.append("day %d: %s" % [d, e.text])
		WorldClock.state(p).news.clear()
		if d == 112 and dump > 0:
			var best := ""
			for id in Market.goods():
				if best == "" or Market.supply(p, id) > Market.supply(p, best):
					best = id
			dump_id = best
			var got := Market.sell(p, best, 10.0, dump)
			print("MARKET DUMP|day %d: sold %d %s for %d copper at base 10 (x%.2f after)" % [d, dump, best, got, Market.mult(p, best)])
		if dump_id != "" and d >= 112 and d <= 140:
			dump_trace.append("%d:x%.2f" % [d, Market.mult(p, dump_id)])
		if d < warm:
			continue
		if (d - 1) % WorldClock.days_per_week() == 0:   # what the crafters put in the shop this week, and what the commissions ask for
			var v: Dictionary = ShopManager.vendor(p, "shop")
			for id in v.left:
				if Market.has_recipe(String(id)):
					if not stock.has(id):
						stock[id] = []
					stock[id].append(int(v.left[id]))
			gear_up.append(v.gear.filter(func(g): return int(g.save.get("upgrade_level", 0)) > 0).size())
			for shop in ["blacksmith", "alchemist"]:
				var c: Dictionary = CommissionManager._new_request(p, shop, d)
				if not c.is_empty():
					asks[c.item] = int(asks.get(c.item, 0)) + 1
					pay[c.item] = float(pay.get(c.item, 0.0)) + float(c.reward)
		for id in Market.goods():
			var s := Market.supply(p, id)
			var m := Market.mult(p, id)
			if not seen.has(id):
				seen[id] = [0.0, 0, s, s, m, m]
			var r: Array = seen[id]
			r[0] += s
			r[1] += 1
			r[2] = minf(r[2], s)
			r[3] = maxf(r[3], s)
			r[4] = minf(r[4], m)
			r[5] = maxf(r[5], m)
	print("MARKET|good|mean supply|min|max|price now (min..max)|suggested target")
	var sugg := {}
	var ids: Array = seen.keys()
	ids.sort_custom(func(a, b): return seen[a][0] / seen[a][1] > seen[b][0] / seen[b][1])
	for id in ids:
		var r: Array = seen[id]
		var mean: float = r[0] / r[1]
		sugg[id] = maxi(1, int(round(mean)))
		print("MARKET|%s|%.1f|%.1f|%.1f|x%.2f..x%.2f|%d" % [id, mean, r[2], r[3], r[4], r[5], sugg[id]])
	print("MARKET TARGETS|", JSON.stringify(sugg))
	for l in (news if not force.is_empty() else news.slice(0, 12)):
		print("MARKET NEWS|", l)
	print("MARKET NEWS COUNT|", news.size())
	if not dump_trace.is_empty():
		print("MARKET RECOVERY|", dump_id, " ", " ".join(dump_trace))
	for id in stock:
		var a: Array = stock[id]
		var usual := int(DataRegistry.get_data("shop").get("stock", {}).get("items", {}).get(id, DataRegistry.get_data("shop").get("stock", {}).get("default", 10)))
		print("SHOP|%s|usual %d|weekly %s|mean %.1f" % [id, usual, " ".join(a.slice(0, 20).map(func(x): return str(x))), a.reduce(func(t, x): return t + x, 0) / float(maxi(1, a.size()))])
	print("SHOP|upgraded gear per week|%s" % " ".join(gear_up.slice(0, 30).map(func(x): return str(x))))
	var ak: Array = asks.keys()
	ak.sort_custom(func(x, y): return asks[x] > asks[y])
	print("COMMISSIONS|%s" % " ".join(ak.map(func(k): return "%s:%d(avg %dc)" % [k, asks[k], int(pay[k] / asks[k])])))
	print("MARKET DONE")
	get_tree().quit()
