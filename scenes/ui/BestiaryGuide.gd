# res://scenes/ui/BestiaryGuide.gd
# What you've learned about each enemy race (Bestiary autoload): known
# weaknesses, kills, Breaks. Open with BestiaryGuide.open(parent, player). Built in code.
class_name BestiaryGuide
extends CanvasLayer

var player: CharacterData

var races: Array = []
var list: ZineList
var details: CardSheet

static func open(parent: Node, player: CharacterData) -> BestiaryGuide:
	var g = BestiaryGuide.new()
	g.player = player
	parent.add_child(g)
	return g

func _ready() -> void:
	(func(): HudStyle.dress_modal(self)).call_deferred()   # zine look (HudStyle)
	layer = 60
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.size = Vector2(1200, 720)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel = Panel.new()
	panel.position = Vector2(80, 50)
	panel.size = Vector2(1040, 620)
	add_child(panel)
	var title = Label.new()
	title.text = "Bestiary"
	title.position = Vector2(24, 12)
	title.add_theme_font_size_override("font_size", 24)
	panel.add_child(title)
	var hint = Label.new()
	hint.text = "Weaknesses you've found. Hit a weakness or Break an enemy to learn more."
	hint.position = Vector2(150, 20)
	hint.add_theme_font_size_override("font_size", 14)
	hint.modulate = Color(0.75, 0.72, 0.65)
	panel.add_child(hint)
	list = ZineList.new()
	list.position = Vector2(20, 66)
	list.size = Vector2(340, 484)
	list.selected.connect(_show)
	panel.add_child(list)
	var pane := ScrollContainer.new()   # the entry, as card blocks (CardSheet)
	pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.position = Vector2(384, 66)
	pane.size = Vector2(636, 484)
	panel.add_child(pane)
	details = CardSheet.new()
	details.text_width = 600
	pane.add_child(details)
	var close = Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(150, 40)
	close.position = Vector2(870, 564)
	close.pressed.connect(queue_free)
	panel.add_child(close)
	_fill()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		queue_free()
		get_viewport().set_input_as_handled()

func _fill() -> void:
	list.clear()
	var book = Bestiary.book(player)
	races = book.keys()
	races.sort()
	for r in races:
		var e: Dictionary = book[r]
		var studied: bool = e.get("studied", false)
		list.add_row(r, "%d defeated" % int(e.get("kills", 0)), HudStyle.PURPLE if studied else HudStyle.BRUISE,
			HudStyle.PURPLE if studied else Color(0, 0, 0, 0))
	if races.is_empty():
		details.clear()
		details.heading("Empty pages", "No entries yet.")
		details.text("[color=#a89cb0]Defeat enemies to start your bestiary. Hit a weakness or Break an enemy to learn what hurts it.[/color]", 15)
	else:
		list.select(0)

func _show(i: int) -> void:
	if i < 0 or i >= races.size():
		return
	var e: Dictionary = Bestiary.book(player)[races[i]]
	var studied: bool = e.get("studied", false)
	details.clear()
	details.heading(races[i], "Studied: everything it shows is everything it has." if studied else "Not studied yet: Break one, or bring a scholar and Inspect it.")
	details.chips([["STUDIED", HudStyle.PURPLE] if studied else ["NOT STUDIED", HudStyle.BRUISE]])
	details.section("Record")
	details.grid([["Defeated", int(e.get("kills", 0))], ["Broken", int(e.get("breaks", 0))]], 2)
	details.section("Weak to", HudStyle.MOSS)
	var weak: Array = e.get("weak", [])
	var w: Array = []
	for x in weak:
		w.append([String(x).to_upper(), HudStyle.MOSS])
	if w.is_empty():
		w.append(["NONE FOUND YET", HudStyle.BRUISE])
	elif not studied:
		w.append(["MAYBE MORE", HudStyle.BRUISE])
	details.chips(w)
	details.section("Notes", HudStyle.PURPLE)
	details.text("[color=#a89cb0]Armor changes weaknesses too: an individual in plate or cloth can differ from its race. Hitting a weakness is what fills its Break gauge.[/color]", 15)
