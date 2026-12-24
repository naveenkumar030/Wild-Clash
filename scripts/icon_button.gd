class_name IconButton
extends Button

var icon_kind: String = "menu" # "sound", "mute", "guide", "menu"
var _hover: bool = false
var _down: bool = false

func setup(kind: String, tooltip_txt: String) -> void:
	icon_kind = kind
	tooltip_text = tooltip_txt
	custom_minimum_size = Vector2(30, 30)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	if not mouse_entered.is_connected(_on_enter):
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)
		button_down.connect(_on_down)
		button_up.connect(_on_up)
	queue_redraw()

func set_kind(kind: String) -> void:
	icon_kind = kind
	queue_redraw()

func _on_enter() -> void:
	_hover = true
	queue_redraw()

func _on_exit() -> void:
	_hover = false
	_down = false
	queue_redraw()

func _on_down() -> void:
	_down = true
	queue_redraw()

func _on_up() -> void:
	_down = false
	queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var lip: float = 3.0
	var sink: float = (lip - 1.0) if _down else 0.0
	var fh: float = h - lip

	var rim: Color = Color("#ffe066") if _hover else Color(1.0, 0.773, 0.192, 0.55)
	var top_c: Color = Color("#1e4d37") if _hover else Color("#163d2c")
	var bot_c: Color = Color("#102e21") if _hover else Color("#0c2419")
	if icon_kind == "mute":
		rim = Color("#ff8a75") if _hover else Color(0.95, 0.42, 0.32, 0.7)
		top_c = Color("#59241e") if _hover else Color("#451b16")
		bot_c = Color("#36130f")

	DrawUtil.round_rect(self, Rect2(0, lip, w, fh), 9.0, Color("#05100b"))
	DrawUtil.round_rect(self, Rect2(0, sink, w, fh), 9.0, rim)
	DrawUtil.round_rect(self, Rect2(1.5, sink + 1.5, w - 3.0, fh - 3.0), 7.5, bot_c)
	DrawUtil.round_rect(self, Rect2(1.5, sink + 1.5, w - 3.0, (fh - 3.0) * 0.55), 7.5, top_c)
	DrawUtil.round_rect(self, Rect2(4.0, sink + 3.0, w - 8.0, 5.0), 2.5, Color(1, 1, 1, 0.16))

	var c := Vector2(w * 0.5, sink + fh * 0.5)
	var fg := Color("#fff8e7")
	match icon_kind:
		"sound", "mute":
			var poly := PackedVector2Array([
				Vector2(c.x - 7.5, c.y - 3.0),
				Vector2(c.x - 3.4, c.y - 3.0),
				Vector2(c.x + 1.0, c.y - 6.8),
				Vector2(c.x + 1.0, c.y + 6.8),
				Vector2(c.x - 3.4, c.y + 3.0),
				Vector2(c.x - 7.5, c.y + 3.0),
			])
			draw_colored_polygon(poly, fg if icon_kind == "sound" else Color("#ff9885"))
			if icon_kind == "sound":
				draw_arc(Vector2(c.x + 1.6, c.y), 4.0, -0.85, 0.85, 10, fg, 1.8, true)
				draw_arc(Vector2(c.x + 1.6, c.y), 6.8, -0.8, 0.8, 10, Color("#ffe266"), 1.6, true)
			else:
				draw_line(Vector2(c.x + 3.2, c.y - 3.4), Vector2(c.x + 7.8, c.y + 3.4), Color("#ff8470"), 2.1, true)
				draw_line(Vector2(c.x + 7.8, c.y - 3.4), Vector2(c.x + 3.2, c.y + 3.4), Color("#ff8470"), 2.1, true)
		"guide":
			DrawUtil.text_mid(self, "?", c.x, c.y + 1.0, 15, Color(0, 0, 0, 0.5))
			DrawUtil.text_mid(self, "?", c.x, c.y, 15, Color("#ffe47a"))
		"menu":
			for dy in [-4.5, 0.0, 4.5]:
				DrawUtil.round_rect(self, Rect2(c.x - 6.5, c.y + dy - 1.2, 13.0, 2.4), 1.2, fg)
		"gear":
			for ti in 8:
				var a: float = float(ti) * TAU / 8.0
				var p0 := c + Vector2(cos(a), sin(a)) * 4.5
				var p1 := c + Vector2(cos(a), sin(a)) * 7.6
				draw_line(p0, p1, Color("#ffe47a"), 2.4, true)
			DrawUtil.oval(self, c.x, c.y, 5.4, 5.4, Color("#ffe47a"), 14)
			DrawUtil.oval(self, c.x, c.y, 2.6, 2.6, bot_c, 12)
