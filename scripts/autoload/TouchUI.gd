# res://scripts/autoload/TouchUI.gd
# Touch screens (phones, tablets, the web build on mobile):
# - Drag to scroll any list: ItemList, Tree, RichTextLabel and ScrollContainer
#   (the Bazaar, the Tavern, your pack...). A drag that starts on an item
#   doesn't select it, and a button under the finger doesn't fire when the
#   finger lifts after a drag.
# - Multi-select lists become tap-to-toggle (ItemList.SELECT_TOGGLE): each tap
#   adds or removes an item, no Ctrl or Shift needed.
# Works on the mouse events Godot emulates from touches, so a real mouse is
# left alone.
extends Node

## How far (px) a finger moves before a press becomes a drag.
const DRAG_START := 12.0

## Multi-select lists tap-to-toggle (on when the device has a touch screen).
var toggle_multi := false

var _lists: Array[ItemList] = []        # every ItemList, for the press snapshot
var _pressed := false
var _start := Vector2.ZERO
var _dragging := false
var _target: Control = null
var _snapshots: Dictionary = {}         # ItemList -> PackedInt32Array at the press

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	toggle_multi = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") \
		or OS.has_feature("web_android") or OS.has_feature("web_ios")
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is ItemList:
		_lists.append(n)
		n.tree_exiting.connect(func(): _lists.erase(n), CONNECT_ONE_SHOT)
		if toggle_multi:
			_make_toggle.call_deferred(n)   # after the scene's _ready set its mode

func _make_toggle(l: ItemList) -> void:
	if is_instance_valid(l) and l.select_mode == ItemList.SELECT_MULTI:
		l.select_mode = ItemList.SELECT_TOGGLE

## A multi-select list's mode on this device: MULTI with a mouse, TOGGLE on touch.
func multi_mode() -> ItemList.SelectMode:
	return ItemList.SELECT_TOGGLE if toggle_multi else ItemList.SELECT_MULTI

static func _emulated(e: InputEvent) -> bool:
	return e.device == InputEvent.DEVICE_ID_EMULATION

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and _emulated(e):
		if e.pressed:
			_pressed = true
			_dragging = false
			_target = null
			_start = e.position
			_snapshots.clear()
			for l in _lists:
				if is_instance_valid(l) and l.is_visible_in_tree() and l.get_global_rect().has_point(e.position):
					_snapshots[l] = l.get_selected_items()
		else:
			if _dragging:
				# lift the finger "elsewhere", so no button fires
				e.position = Vector2(-10000, -10000)
				e.global_position = e.position
				if _target is ItemList and _snapshots.has(_target):
					_restore.call_deferred(_target, _snapshots[_target])
			_pressed = false
			_dragging = false
			_target = null
	elif e is InputEventMouseMotion and _pressed and _emulated(e):
		if not _dragging:
			if e.position.distance_to(_start) < DRAG_START:
				return
			_target = _scrollable_at(_start)
			if _target == null:
				_pressed = false
				return
			_dragging = true
			if _target is ItemList and _snapshots.has(_target):
				_restore.call_deferred(_target, _snapshots[_target])
		_scroll(_target, -e.relative)

func _restore(l: ItemList, sel: PackedInt32Array) -> void:
	if not is_instance_valid(l):
		return
	l.deselect_all()
	for i in sel:
		if i < l.item_count:
			l.select(i, false)

## The scrollable control under `p` that is drawn on top: the last visible,
## mouse-catching one in tree order (CanvasLayers by layer).
func _scrollable_at(p: Vector2) -> Control:
	var best := {"c": null, "k": Vector2i(-100000, -1)}   # a holder: lambdas copy plain locals
	_walk(get_tree().root, p, 0, [0], func(c: Control, layer: int, idx: int):
		var k := Vector2i(layer, idx)
		if k.x > best.k.x or (k.x == best.k.x and k.y > best.k.y):
			best.c = c
			best.k = k)
	return best.c

func _walk(n: Node, p: Vector2, layer: int, order: Array, hit: Callable) -> void:
	if n is CanvasLayer:
		if not n.visible:
			return
		layer = n.layer
	if n is CanvasItem and not n.visible:
		return
	if n is Window and n != get_tree().root and not n.visible:
		return
	order[0] += 1
	if n is Control and _is_scroller(n) and n.mouse_filter != Control.MOUSE_FILTER_IGNORE \
			and n.get_global_rect().has_point(p):
		hit.call(n, layer, order[0])
	for ch in n.get_children():
		_walk(ch, p, layer, order, hit)

static func _is_scroller(c: Control) -> bool:
	return c is ItemList or c is Tree or c is ScrollContainer or (c is RichTextLabel and c.scroll_active)

## The nearest scrollable control at or above `c`.
func _scrollable(c: Control) -> Control:
	while c:
		if c is ItemList or c is Tree or c is ScrollContainer:
			return c
		if c is RichTextLabel and c.scroll_active:
			return c
		c = c.get_parent() as Control
	return null

func _scroll(c: Control, by: Vector2) -> void:
	if not is_instance_valid(c):
		return
	if c is ScrollContainer:
		c.scroll_vertical += int(by.y)
		c.scroll_horizontal += int(by.x)
		return
	var v := _bar(c, VScrollBar)
	if v:
		v.value += by.y
	var h := _bar(c, HScrollBar)
	if h:
		h.value += by.x

## The control's own (internal) scroll bar of a kind.
func _bar(c: Control, kind) -> ScrollBar:
	if c is ItemList and kind == VScrollBar:
		return c.get_v_scroll_bar()
	if c is RichTextLabel and kind == VScrollBar:
		return c.get_v_scroll_bar()
	for ch in c.get_children(true):
		if is_instance_of(ch, kind) and ch.visible:
			return ch
	return null
