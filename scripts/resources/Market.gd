class_name Market
extends RefCounted
## The town market, slice 1 (data/market.json): supply and scarcity.
##   - every crafting material and monster part has a town supply level
##   - in: you sell to the shop or the Guild; adventurers bring back hauls
##     from won jobs (their location's drop tables, data/loot/material_tables)
##   - out: the town uses use_rate of its supply every day
##   - prices follow scarcity: what the shop and Guild pay for materials and
##     parts, and the price of brews (the average of their ingredients)
##   - weekly news names the scarcest and most plentiful goods
## Slice 2 (market.json "crafters"): the alchemist and blacksmith stock the
## shop from town supply, and commissions ask for what's short.
##   - a brew's weekly stock follows its scarcest ingredient; brewing uses some
##   - upgraded (+N) gear follows ore, hide and cloth; a piece whose material
##     is short can't be made, and making one uses some
##   - commissions lean toward scarce goods and pay by scarcity; delivered
##     goods go into town supply
## State: town_state.market = {supply: {id: float}}.

static var _recipe_index := {}   # output id -> ingredients

static func cfg() -> Dictionary:
	var d = DataRegistry.get_data("market")
	return d if d is Dictionary else {}

static func enabled() -> bool:
	return bool(cfg().get("enabled", true)) and not cfg().is_empty()

## The goods the market tracks: every material (data/items/materials.json).
static func goods() -> Array:
	var d = DataRegistry.get_data("items/materials")
	if not (d is Dictionary):
		return []
	var m: Dictionary = d.get("materials", d)
	return m.keys().filter(func(k): return not String(k).begins_with("_"))

static func tracks(id: String) -> bool:
	return enabled() and id in goods()

static func target(id: String) -> float:
	return maxf(1.0, float(cfg().get("targets", {}).get(id, cfg().get("default_target", 20))))

static func st(player: CharacterData) -> Dictionary:
	if not player.town_state.has("market"):
		player.town_state["market"] = {"supply": {}}
	var m: Dictionary = player.town_state["market"]
	var sup: Dictionary = m.supply
	for id in goods():
		if not sup.has(id):
			sup[id] = target(id)   # a new world (or an old save) starts at normal
	return m

static func supply(player: CharacterData, id: String) -> float:
	return float(st(player).supply.get(id, target(id)))

## Scarcity price multiplier for `id` (1.0 = normal).
static func mult(player: CharacterData, id: String) -> float:
	if player == null or not tracks(id):
		return 1.0
	var c := cfg()
	var ratio := target(id) / maxf(0.5, supply(player, id))
	return WorldClock.modifier(player, "market_price") * clampf(pow(ratio, float(c.get("elasticity", 0.6))), float(c.get("min_mult", 0.6)), float(c.get("max_mult", 2.0)))

static func add(player: CharacterData, id: String, qty: float) -> void:
	if player == null or not tracks(id):
		return
	var sup: Dictionary = st(player).supply
	sup[id] = maxf(0.0, float(sup.get(id, target(id))) + qty)

## Sell `qty` of `id` into the market at `unit_base` copper each (before
## scarcity): each unit is priced at the supply it meets, so a big stack
## lowers its own price. Records the supply. Returns the total copper.
static func sell(player: CharacterData, id: String, unit_base: float, qty: int) -> int:
	if player == null or not tracks(id):
		return int(unit_base) * qty
	var total := 0
	for i in qty:
		total += maxi(1, int(round(unit_base * mult(player, id))))
		add(player, id, 1)
	return total

## What `qty` would fetch, without selling.
static func quote(player: CharacterData, id: String, unit_base: float, qty: int) -> int:
	if player == null or not tracks(id):
		return int(unit_base) * qty
	var keep := supply(player, id)
	var total := sell(player, id, unit_base, qty)
	st(player).supply[id] = keep
	return total

# ------------------------------------------------------------------ brews

static func _recipes() -> Dictionary:
	if _recipe_index.is_empty():
		var d = DataRegistry.get_data("recipes")
		var r: Dictionary = d.get("recipes", d) if d is Dictionary else {}
		for k in r:
			if r[k] is Dictionary and r[k].has("ingredients"):
				_recipe_index[String(r[k].get("output", k))] = r[k].ingredients
	return _recipe_index

static func has_recipe(item_id: String) -> bool:
	return _recipes().has(item_id)

## A brew's price multiplier: the average scarcity of its ingredients
## (by quantity), softened by recipe_weight.
static func recipe_mult(player: CharacterData, item_id: String) -> float:
	var ing: Dictionary = _recipes().get(item_id, {})
	if player == null or ing.is_empty() or not enabled():
		return 1.0
	var sum := 0.0
	var n := 0.0
	for id in ing:
		sum += mult(player, String(id)) * float(ing[id])
		n += float(ing[id])
	var avg := sum / maxf(1.0, n)
	return 1.0 + float(cfg().get("recipe_weight", 0.7)) * (avg - 1.0)

# ------------------------------------------------------------------ the world

## A day passes: the town uses its goods.
static func daily(player: CharacterData) -> void:
	if not enabled():
		return
	var rate := clampf(float(cfg().get("use_rate", 0.1)), 0.0, 1.0)
	var sup: Dictionary = st(player).supply
	for id in sup:   # festivals and events change what the town wants (WorldEvents)
		sup[id] = float(sup[id]) * (1.0 - clampf(rate * WorldEvents.demand(player, String(id)), 0.0, 0.9))

## Adventurers back from a won job sell their haul in town. Returns {id: qty}.
static func haul(player: CharacterData, members: int, location: String, fl: int, boss: bool) -> Dictionary:
	var out := {}
	if player == null or not enabled():
		return out
	var t: Dictionary = RewardsManager._get_material_tables()
	if t.is_empty():
		return out
	var races: Array = t.get("races", {}).keys()
	var lr = LocationManager.get_location(location).get("races", "all")
	if lr is Array and not lr.is_empty():
		races = lr.filter(func(r): return t.races.has(r))
	if races.is_empty():
		return out
	var waves := int(round(float(cfg().get("haul_waves", 3)) * maxi(1, members) * (float(cfg().get("boss_mult", 2.0)) if boss else 1.0) * WorldClock.modifier(player, "haul")))   # a plague: few go out, less comes back
	var trophies: Dictionary = t.get("trophies", {})
	for w in waves:
		var race: String = races[RandomManager.randi() % races.size()]
		var table: Dictionary = t.races[race]
		var rolls := RandomManager.randi_range(int(t.get("per_wave_min", 1)), int(t.get("per_wave_max", 2))) + int((fl - 1) / maxi(1, int(t.get("floor_bonus_every", 5))))
		for i in rolls:
			var pool: Array = table.get("uncommon", []) if RandomManager.randf() < float(t.get("uncommon_chance", 0.25)) else table.get("common", [])
			if not pool.is_empty():
				var id: String = pool[RandomManager.randi() % pool.size()]
				out[id] = int(out.get(id, 0)) + 1
		for e in t.get("floor_materials", []):
			if fl >= int(e.min_floor) and RandomManager.randf() < float(e.chance_per_wave):
				out[e.id] = int(out.get(e.id, 0)) + 1
		if trophies.has(race) and RandomManager.randf() < float(trophies[race].get("chance", 0.0)):
			out[trophies[race].id] = int(out.get(trophies[race].id, 0)) + 1
	if boss:
		for id in t.get("boss_drops", {}):
			if RandomManager.randf() < float(t.boss_drops[id]):
				out[id] = int(out.get(id, 0)) + 1
	for id in out:
		add(player, String(id), float(out[id]))
	return out

static func _name(id: String) -> String:
	var it = ItemManager.get_item(id)
	return it.display_name if it else id.capitalize()

## Start of a week: the scarcest good, the most plentiful, and a brew whose
## ingredients are short make the news.
static func weekly_news(player: CharacterData) -> Array:
	var lines: Array = []
	if player == null or not enabled():
		return lines
	var c := cfg()
	var hi := ""
	var lo := ""
	for id in goods():
		if hi == "" or mult(player, id) > mult(player, hi):
			hi = id
		if lo == "" or mult(player, id) < mult(player, lo):
			lo = id
	if hi != "" and mult(player, hi) >= float(c.get("news_short_at", 1.3)):
		lines.append(String(c.get("news_short", "{good} is scarce.")).format({"good": _name(hi), "pct": int(round((mult(player, hi) - 1.0) * 100))}))
	if lo != "" and mult(player, lo) <= float(c.get("news_glut_at", 0.8)):
		lines.append(String(c.get("news_glut", "{good} is plentiful.")).format({"good": _name(lo), "pct": int(round((1.0 - mult(player, lo)) * 100))}))
	var brew := ""
	for id in _recipes():
		if ShopManager.consumable_inventory.has(id) and (brew == "" or recipe_mult(player, id) > recipe_mult(player, brew)):
			brew = id
	if brew != "" and recipe_mult(player, brew) >= float(c.get("news_short_at", 1.3)):
		lines.append(String(c.get("news_brew", "{good} costs more.")).format({"good": _name(brew), "pct": int(round((recipe_mult(player, brew) - 1.0) * 100))}))
	for l in lines:
		WorldClock.add_news(player, l, "shop")
	return lines

## A short report for the shop: [{id, name, supply, target, mult}] scarcest first.
static func report(player: CharacterData) -> Array:
	var out: Array = []
	for id in goods():
		out.append({"id": id, "name": _name(id), "supply": supply(player, id), "target": target(id), "mult": mult(player, id)})
	out.sort_custom(func(a, b): return float(a.mult) > float(b.mult))
	return out

## BBCode text of report(): what's scarce and what's plentiful.
static func report_text(player: CharacterData) -> String:
	var rows := report(player)
	var parts: PackedStringArray = ["[b]Town market[/b]: what materials and parts fetch this week (adventurers' hauls and your sales fill the town; it uses them up day by day).\n"]
	for r in rows:
		var pct := int(round((float(r.mult) - 1.0) * 100))
		var col := "#ff9f6b" if pct >= 15 else ("#8fd18f" if pct <= -15 else "#cccccc")
		parts.append("[color=%s]%s: %s%d%%[/color]  [color=#888888](supply %d / %d)[/color]" % [col, r.name, "+" if pct >= 0 else "", pct, int(round(float(r.supply))), int(round(float(r.target)))])
	return "\n".join(parts)

# ------------------------------------------------------------------ crafters (slice 2)

static func _cc() -> Dictionary:
	return cfg().get("crafters", {})

static func crafters_on() -> bool:
	return enabled() and bool(_cc().get("enabled", true))

## Supply against normal (1.0 = normal), for one good.
static func ratio(player: CharacterData, id: String) -> float:
	return supply(player, id) / target(id) if tracks(id) else 1.0

## How many of brew `item_id` the alchemist makes this week out of a usual
## `base`: base x (its ingredients' average ratio) ^ stock_curve
## (stock_min..stock_max).
## Brewing uses brew_use of each ingredient per brew. Not a brew: base.
static func brew_stock(player: CharacterData, item_id: String, base: int) -> int:
	var ing: Dictionary = _recipes().get(item_id, {})
	if player == null or ing.is_empty() or not crafters_on():
		return base
	var c := _cc()
	var r := 0.0
	var q := 0.0
	for id in ing:   # the ingredients' average supply against normal, by quantity
		r += ratio(player, String(id)) * float(ing[id])
		q += float(ing[id])
	r /= maxf(1.0, q)
	var n := int(round(base * clampf(pow(r, float(c.get("stock_curve", 0.75))), float(c.get("stock_min", 0.25)), float(c.get("stock_max", 1.5)))))
	for id in ing:
		add(player, String(id), -float(ing[id]) * n * float(c.get("brew_use", 0.2)))
	return n

## Upgraded pieces the blacksmith makes this week out of a usual `base`:
## x the average ratio of the smith's staples (smith_min..smith_max).
static func smith_count(player: CharacterData, base: int) -> int:
	if player == null or not crafters_on():
		return base
	var c := _cc()
	var staples: Array = c.get("smith_staples", ["iron_ore", "rawhide", "linen_cloth"])
	var sum := 0.0
	for id in staples:
		sum += ratio(player, String(id))
	var r := pow(sum / maxf(1.0, staples.size()), float(c.get("stock_curve", 0.75)))
	return int(round(base * clampf(r, float(c.get("smith_min", 0.34)), float(c.get("smith_max", 1.5)))))

## Can the smith make this upgraded piece? Its upgrade materials must not be
## short (short_at). If so, the materials are used (smith_use per unit).
static func smith_make(player: CharacterData, e: Equipment) -> bool:
	if player == null or not crafters_on():
		return true
	var mats: Dictionary = BlacksmithManager.get_upgrade_cost(e).get("materials", {})
	for id in mats:
		if ratio(player, String(id)) < float(_cc().get("short_at", 0.5)):
			return false
	for id in mats:
		add(player, String(id), -float(mats[id]) * maxi(1, e.upgrade_level) * float(_cc().get("smith_use", 0.5)))
	return true

## Pick a commission good from `pool`: scarce goods weigh more (mult ^ bias).
static func pick_commission(player: CharacterData, pool: Array) -> String:
	if pool.is_empty():
		return ""
	if player == null or not crafters_on():
		return String(pool[RandomManager.randi() % pool.size()])
	var bias := float(_cc().get("commission_bias", 3.0))
	var total := 0.0
	var w: Array = []
	for id in pool:
		var x := pow(mult(player, String(id)), bias)
		w.append(x)
		total += x
	var roll := RandomManager.randf() * total
	for i in pool.size():
		roll -= float(w[i])
		if roll <= 0.0:
			return String(pool[i])
	return String(pool[-1])

## A commission's pay x the good's scarcity (commission_pay).
static func commission_mult(player: CharacterData, id: String) -> float:
	return mult(player, id) if crafters_on() and bool(_cc().get("commission_pay", true)) else 1.0

## News lines for a thin week at the shop (brews well under their usual stock).
static func thin_notes(player: CharacterData, stock: Dictionary, usual: Dictionary) -> Array:
	var out: Array = []
	if not crafters_on():
		return out
	for id in stock:
		if not has_recipe(String(id)) or int(usual.get(id, 0)) <= 0:
			continue
		if float(stock[id]) <= float(usual[id]) * float(_cc().get("thin_at", 0.5)):
			var short := ""
			for ing in _recipes()[id]:
				if short == "" or ratio(player, String(ing)) < ratio(player, short):
					short = String(ing)
			out.append(String(_cc().get("news_thin", "The Alchemist could only brew {n} {brew} this week: {good} is short.")).format({"n": int(stock[id]), "brew": _name(String(id)), "good": _name(short)}))
	return out
