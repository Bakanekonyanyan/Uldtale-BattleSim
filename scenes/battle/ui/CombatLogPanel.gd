# res://scenes/battle/ui/CombatLogPanel.gd
# The battle's combat log: one block per turn, names in their side's colour,
# numbers in bold, a calmer colour per kind of line, companion speech set apart,
# and a "Key moments" filter that hides the small print.
#
# Callers keep using BattleUIDisplay.add_combat_log(message, colour); the colour
# (plus the text) decides the kind of line. Speech goes through say().
class_name CombatLogPanel
extends PanelContainer

const MAX_ENTRIES := 300
const STYLE := {
	"turn": "#8b93a1", "action": "#f3e6d8", "damage": "#f3e6d8", "heal": "#93dd9b",
	"status": "#c4a8ff", "rule": "#f2c14e", "info": "#8f98a6", "speech": "#d8cbff", "level": "#7fd8ff",
}
const HERO_COLOR := "#8fd18f"
const ENEMY_COLOR := "#f0956f"

var entries: Array = []          # {text, kind, key, who}
var heroes: Array = []
var enemies: Array = []
var key_only := false
var text: RichTextLabel
var filter_btn: Button
var _name_cache: Array = []      # [[name, colour]] longest first

func _init() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.07, 0.09, 0.86)
	sb.border_color = Color(1, 1, 1, 0.08)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := Label.new()
	title.text = "Combat Log"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("#c9b98f"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	filter_btn = Button.new()
	filter_btn.text = "Key moments"
	filter_btn.toggle_mode = true
	filter_btn.flat = true
	filter_btn.add_theme_font_size_override("font_size", 13)
	filter_btn.tooltip_text = "Show only turns, big hits, knockouts, Breaks and what your companions say."
	filter_btn.toggled.connect(func(on): key_only = on; _rebuild())
	head.add_child(filter_btn)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.scroll_following = true
	text.selection_enabled = true
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 14)
	text.add_theme_font_size_override("bold_font_size", 14)
	text.add_theme_font_size_override("italics_font_size", 14)
	box.add_child(text)

func set_sides(p_heroes: Array, p_enemies: Array) -> void:
	heroes = p_heroes
	enemies = p_enemies
	_name_cache.clear()
	for h in heroes:
		if h:
			_name_cache.append([String(h.name), HERO_COLOR])
	for e in enemies:
		if e:
			_name_cache.append([String(e.name), ENEMY_COLOR])
	_name_cache.sort_custom(func(a, b): return a[0].length() > b[0].length())

# ------------------------------------------------------------------ adding

## A line from the battle. `color` is what the caller asked for (it picks the kind).
func add(message: String, color: String = "white") -> void:
	var m := message.strip_edges()
	if m == "":
		return
	for line in m.split("\n"):
		var l: String = line.strip_edges()
		if l != "":
			_push(_classify(l, color), l)

## A companion (or anyone) speaking.
func say(who: String, line: String) -> void:
	_push("speech", line, who)

func _push(kind: String, line: String, who: String = "") -> void:
	var e := {"text": line, "kind": kind, "key": _is_key(kind, line), "who": who}
	entries.append(e)
	if entries.size() > MAX_ENTRIES:
		entries = entries.slice(entries.size() - MAX_ENTRIES)
		_rebuild()
		return
	if not key_only or e.key:
		text.append_text(_render(e))

func _classify(l: String, color: String) -> String:
	if l.ends_with("'s turn") or l == "Opponent's turn":
		return "turn"
	var c := color.to_lower()
	if c == "#c9b8ff":
		return "speech"
	if c in ["gold", "yellow"]:
		return "rule"
	if c in ["green", "lime"]:
		return "heal"
	if c in ["purple", "pink"]:
		return "status"
	if c == "cyan" and ("level" in l.to_lower()):
		return "level"
	if c in ["cyan", "gray", "grey", "white", ""]:
		return "info"
	if " uses " in l and l.ends_with("!"):
		return "action"
	return "damage"

func _is_key(kind: String, l: String) -> bool:
	if kind in ["turn", "speech", "rule", "level", "action"]:
		return true
	var low := l.to_lower()
	if kind == "damage":
		return "defeated" in low or "critical" in low or "knocked out" in low or "falls" in low or "damage" in low
	if kind == "heal":
		return true
	return false

# ------------------------------------------------------------------ drawing

func _render(e: Dictionary) -> String:
	var col: String = STYLE.get(e.kind, "#e6dccb")
	var l: String = _escape(e.text)
	match e.kind:
		"turn":
			var name := l.trim_suffix("'s turn")
			var side := ENEMY_COLOR if _is_enemy_name(name) else HERO_COLOR
			return "\n[color=%s]──  [/color][b][color=%s]%s[/color][/b][color=%s]  ──[/color]\n" % [col, side, name, col]
		"speech":
			var who := _escape(String(e.who))
			return "   [color=%s][b]%s[/b] [i]“%s”[/i][/color]\n" % [col, who, l] if who != "" else "   [color=%s][i]%s[/i][/color]\n" % [col, l]
		"info":
			return "   [font_size=12][color=%s]%s[/color][/font_size]\n" % [col, _names(l, col)]
	var mark: String = {"heal": "+", "status": "~", "rule": "★", "level": "▲", "action": "›", "damage": "•"}.get(e.kind, "•")
	return "[color=%s] %s [/color][color=%s]%s[/color]\n" % [col, mark, col, _numbers(_names(l, col))]

func _rebuild() -> void:
	text.clear()
	for e in entries:
		if not key_only or e.key:
			text.append_text(_render(e))

func _names(l: String, base: String) -> String:
	for pair in _name_cache:
		if pair[0] in l:
			l = l.replace(pair[0], "[/color][color=%s]%s[/color][color=%s]" % [pair[1], pair[0], base])
	return l

func _numbers(l: String) -> String:
	var re := RegEx.new()
	re.compile("(\\d+)( damage| HP| points)")
	return re.sub(l, "[b]$1[/b]$2", true)

func _is_enemy_name(n: String) -> bool:
	for e in enemies:
		if e and String(e.name) == n:
			return true
	return false

## Keep the caller's bold / italics; drop their colours and sizes (the log picks
## its own); neutralise anything else that looks like markup.
func _escape(s: String) -> String:
	var re := RegEx.new()
	re.compile("\\[/?(color|font_size|font|url|outline_color|outline_size|bgcolor|fgcolor)[^\\]]*\\]")
	s = re.sub(s, "", true)
	for tag in ["b", "/b", "i", "/i"]:
		s = s.replace("[%s]" % tag, "\u0001%s\u0002" % tag)
	s = s.replace("[", "(").replace("]", ")")
	return s.replace("\u0001", "[").replace("\u0002", "]")
