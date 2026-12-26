# res://ui/UiKit.gd
# Small building blocks for screens, so dialogs and panels look and behave the
# same everywhere (and the 1080p / theme move has one place to change).
#
#   UiKit.info(self, "Rumours", bbcode_text)                 # a closable text dialog
#   UiKit.confirm(self, "Retire?", text, "Write my Legend", on_ok)
#   var d = UiKit.info(self, "Training", text); d.add_button("Train: Mail", false, "mail")
#   var label = UiKit.text_panel(ui, Rect2(496, 72, 672, 440))
#   UiKit.button(ui, "Rumours", Rect2(496, 644, 148, 40), _on_rumours)
#
# Dialogs free themselves when closed; pass on_close / on_ok to act on that.
class_name UiKit
extends RefCounted

const DIALOG_WIDTH := 560

## A dialog showing BBCode text with an OK button. `height` 0 = fit the text.
## `on_close` runs when it closes (OK, X or Esc).
static func info(parent: Node, title: String, bbcode: String, width: int = DIALOG_WIDTH, height: int = 0, on_close: Callable = Callable()) -> AcceptDialog:
	var d := AcceptDialog.new()
	d.title = title
	d.add_child(_body(bbcode, width, height))
	var closed := func():
		if on_close.is_valid():
			on_close.call()
		d.queue_free()
	d.confirmed.connect(closed)
	d.canceled.connect(closed)
	parent.add_child(d)
	d.popup_centered(Vector2i(width + 40, 0))
	return d

## A yes/no dialog. `on_ok` runs on the OK button; `on_cancel` on Cancel, X or Esc.
## `content` (optional) replaces the text with your own controls.
static func confirm(parent: Node, title: String, text: String, ok_text: String, on_ok: Callable,
		cancel_text := "Cancel", on_cancel: Callable = Callable(), width: int = DIALOG_WIDTH, content: Control = null) -> ConfirmationDialog:
	var d := ConfirmationDialog.new()
	d.title = title
	d.ok_button_text = ok_text
	d.cancel_button_text = cancel_text
	d.add_child(content if content else _body(text, width, 0))
	d.confirmed.connect(func():
		if on_ok.is_valid():
			on_ok.call()
		d.queue_free())
	d.canceled.connect(func():
		if on_cancel.is_valid():
			on_cancel.call()
		d.queue_free())
	parent.add_child(d)
	d.popup_centered(Vector2i(width + 40, 0))
	return d

## A panel with a scrolling BBCode label inside (12 px padding). Returns the label.
static func text_panel(parent: Node, rect: Rect2) -> RichTextLabel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	parent.add_child(panel)
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.position = Vector2(12, 10)
	label.size = rect.size - Vector2(24, 20)
	panel.add_child(label)
	return label

## A button at `rect` that calls `on_pressed`.
static func button(parent: Node, text: String, rect: Rect2, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.custom_minimum_size = rect.size
	b.pressed.connect(on_pressed)
	parent.add_child(b)
	return b

static func _body(bbcode: String, width: int, height: int) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.text = bbcode
	if height > 0:
		label.custom_minimum_size = Vector2(width, height)
	else:
		label.fit_content = true
		label.custom_minimum_size = Vector2(width, 0)
	return label
