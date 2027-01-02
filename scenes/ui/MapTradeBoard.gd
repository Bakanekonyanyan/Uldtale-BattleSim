# res://scenes/ui/MapTradeBoard.gd
# The Guild's map table (MapManager): sell the maps you drew, buy copies of
# maps other adventurers sold (anyone in this world) or the Guild's own
# surveys. A bought map fills in the blanks on yours (shown darker) but only
# what you chart yourself counts toward your completion and sale price.
class_name MapTradeBoard
extends CanvasLayer

var player: CharacterData
var locs: Array = []
var loc := ""
var rows: Array = []      # [{kind: "sell"/"buy", floor, ...}]
var picker: OptionButton
var list: ItemList
var details: RichTextLabel
var action: Button
var money: Label
var preview: MapView

static func open(parent: Node, p: CharacterData) -> MapTradeBoard:
	var b = MapTradeBoard.new()
	b.player = p
	parent.add_child(b)
	return b

func _ready() -> void:
	(func(): HudStyle.dress_modal(self)).call_deferred()   # zine look (HudStyle)
	layer = 60
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.size = Vector2(1200, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel = Panel.new()
	panel.position = Vector2(60, 40)
	panel.size = Vector2(1080, 640)
	add_child(panel)
	var title = Label.new()
	title.text = "Guild Maps"
	title.position = Vector2(24, 12)
	title.add_theme_font_size_override("font_size", 24)
	panel.add_child(title)
	var sub = Label.new()
	sub.text = "Sell the maps you draw. Buy what others have charted."
	sub.position = Vector2(200, 20)
	sub.add_theme_color_override("font_color", HudStyle.MUTED)
	panel.add_child(sub)
	money = Label.new()
	money.position = Vector2(820, 20)
	money.add_theme_color_override("font_color", HudStyle.GOLD)
	panel.add_child(money)

	for id in LocationManager.get_ids():
		if MapManager.is_explore(id):
			locs.append(id)
	picker = OptionButton.new()
	picker.position = Vector2(20, 60)
	picker.size = Vector2(300, 36)
	for id in locs:
		picker.add_item(LocationManager.get_display_name(id))
	picker.item_selected.connect(func(i): _show(String(locs[i])))
	panel.add_child(picker)

	list = ItemList.new()
	list.position = Vector2(20, 104)
	list.size = Vector2(500, 470)
	list.item_selected.connect(_on_pick)
	panel.add_child(list)

	preview = MapView.new()
	preview.show_player = false
	preview.position = Vector2(540, 60)
	preview.size = Vector2(240, 240)
	panel.add_child(preview)
	details = RichTextLabel.new()
	details.bbcode_enabled = true
	details.position = Vector2(796, 60)
	details.size = Vector2(264, 300)
	panel.add_child(details)
	var how = RichTextLabel.new()
	how.bbcode_enabled = true
	how.position = Vector2(540, 372)
	how.size = Vector2(520, 200)
	how.add_theme_font_size_override("normal_font_size", 13)
	how.text = "[color=#a89cb0]The Guild pays by completion (routes, landmarks, treasure, gathering, floor foes); a fuller map is worth far more. Improve a map and sell it again: you are paid the difference.\n\nA bought map fills in the blanks on yours (drawn darker). Only what you chart yourself counts toward your completion, so you can't resell it. Maps you sell go on the Guild's table for everyone in this world.[/color]"
	panel.add_child(how)

	action = Button.new()
	action.position = Vector2(540, 584)
	action.size = Vector2(240, 40)
	action.disabled = true
	action.pressed.connect(_on_action)
	panel.add_child(action)
	var close = Button.new()
	close.text = "Close"
	close.position = Vector2(900, 584)
	close.size = Vector2(160, 40)
	close.pressed.connect(func(): queue_free())
	panel.add_child(close)

	if locs.is_empty():
		details.text = "No location is explored by map yet."
		return
	var start = locs.find(player.last_location)
	picker.select(max(0, start))
	_show(String(locs[max(0, start)]))

func _show(id: String) -> void:
	loc = id
	money.text = ScreenChrome.money_text(player)
	rows.clear()
	list.clear()
	for fl in MapManager.mapped_floors(player, loc):
		var c = MapManager.completion(player, loc, fl)
		var q = MapManager.sell_quote(player, loc, fl)
		rows.append({"kind": "sell", "floor": fl, "quote": q})
		list.add_item("Your map  ·  Floor %d  ·  %d%%   %s" % [fl, int(round(float(c.total) * 100)), ("Sell: " + Currency.format_copper(int(q.pay))) if q.ok else "-"])
	for o in MapManager.offers(player, loc):
		rows.append({"kind": "buy", "floor": int(o.floor), "offer": o})
		list.add_item("For sale  ·  Floor %d  ·  routes %d%%  ·  %s   Buy: %s" % [int(o.floor), int(round(float(o.routes) * 100)), String(o.by), Currency.format_copper(int(o.price))])
	if rows.is_empty():
		details.text = "[color=#a89cb0]You have no maps of %s yet, and nobody is selling one you could use. Set out and start drawing.[/color]" % LocationManager.get_display_name(loc)
	else:
		details.text = "[color=#a89cb0]Pick a map.[/color]"
	action.disabled = true
	action.text = "Sell / Buy"
	preview.visible = false

func _on_pick(i: int) -> void:
	var r: Dictionary = rows[i]
	var fl = int(r.floor)
	preview.visible = true
	preview.setup(player, loc, fl)
	var f = MapManager.layout(player, loc, fl)
	if r.kind == "sell":
		var q: Dictionary = r.quote
		details.text = "[b]Your map of floor %d[/b]\n\n%s\n\n" % [fl, MapManager.completion_text(player, loc, fl).replace("   ", "\n")]
		details.text += ("[color=#dfa226]The Guild pays %s.[/color]" % Currency.format_copper(int(q.pay))) if q.ok else "[color=#a89cb0]%s[/color]" % String(q.reason)
		action.text = "Sell map"
		action.disabled = not q.ok
	else:
		var o: Dictionary = r.offer
		details.text = "[b]Floor %d, charted by %s[/b]\n\nRoutes drawn: %d%%\nYour routes: %d%%\n\n[color=#dfa226]Price: %s[/color]" % [fl, String(o.by), int(round(float(o.routes) * 100)),
			int(round(float(MapManager.completion(player, loc, fl).routes) * 100)), Currency.format_copper(int(o.price))]
		action.text = "Buy map"
		action.disabled = false
	if f.is_empty():
		preview.visible = false

func _on_action() -> void:
	var sel = list.get_selected_items()
	if sel.is_empty():
		return
	var r: Dictionary = rows[sel[0]]
	if r.kind == "sell":
		var pay = MapManager.sell(player, loc, int(r.floor))
		if pay > 0:
			Sound.play("coin")
			details.text = "[color=#dfa226]Sold. The Guild paid %s.[/color]" % Currency.format_copper(pay)
	else:
		if MapManager.buy(player, loc, int(r.floor)):
			Sound.play("loot")
			details.text = "[color=#7fd18a]Bought. Your map of floor %d is filled in.[/color]" % int(r.floor)
		else:
			Sound.play("ui_error")
			details.text = "[color=#e0503c]You can't afford that map.[/color]"
	SaveManager.save_game(player)
	var keep = details.text
	_show(loc)
	details.text = keep
