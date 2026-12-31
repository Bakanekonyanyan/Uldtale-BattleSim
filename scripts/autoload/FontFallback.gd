# res://scripts/autoload/FontFallback.gd
# Our fonts have no arrows, stars, diamonds or ticks. Desktop builds borrow
# them from the system's fonts; the web build has none and showed boxes.
# This puts a small bundled symbol font (a DejaVu Sans subset) behind every
# game font. The symbols are placeholders until the icons become art.
extends Node

const SYMBOLS := "res://assets/fonts/SymbolsDejaVu.ttf"
const FONTS := [
	"res://assets/fonts/BarlowCondensed-SemiBold.ttf",
	"res://assets/fonts/BarlowCondensed-ExtraBold.ttf",
	"res://assets/fonts/MostWasted.ttf",
	"res://assets/fonts/PermanentMarker.woff2",
	"res://assets/fonts/SpecialElite-Regular.ttf",
]

func _ready() -> void:
	var sym: Font = load(SYMBOLS)
	if sym == null:
		return
	for path in FONTS:
		_add(load(path), sym)
	_add(ThemeDB.fallback_font, sym)

static func _add(f: Font, sym: Font) -> void:
	if f == null or f == sym or sym in f.fallbacks:
		return
	var list: Array[Font] = f.fallbacks.duplicate()
	list.append(sym)
	f.fallbacks = list
