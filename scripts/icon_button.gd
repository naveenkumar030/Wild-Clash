class_name IconButton
extends Button

var icon_kind: String = "menu" # "sound", "mute", "guide", "menu"

func setup(kind: String, tooltip_txt: String) -> void:
	icon_kind = kind
	tooltip_text = tooltip_txt
	custom_minimum_size = Vector2(28, 28)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := DrawUtil.make_stylebox(Color(0.055, 0.141, 0.098, 0.85), Color(1.0, 0.773, 0.192, 0.38), 8, 1, 0, 0)
	var hover := DrawUtil.make_stylebox(Color(0.118, 0.278, 0.200, 0.95), Color(1.0, 0.773, 0.192, 0.75), 8, 1, 0, 0)
	var pressed := DrawUtil.make_stylebox(Color(0.08, 0.20, 0.14, 1.0), Color("#ffc531"), 8, 1, 0, 0)
	add_theme_stylebox_override("normal", normal)
	add_theme_stylebox_override("hover", hover)
	add_theme_stylebox_override("pressed", pressed)
	add_theme_stylebox_override("focus", normal)

func set_kind(kind: String) -> void:
	icon_kind = kind
	queue_redraw()

func _draw() -> void:
	var c: Vector2 = size * 0.5
	var fg := Color("#fff8e7")
	match icon_kind:
		"sound", "mute":
			# Speaker cone
			var poly := PackedVector2Array([
				Vector2(c.x - 7.0, c.y - 3.0),
				Vector2(c.x - 3.2, c.y - 3.0),
				Vector2(c.x + 1.0, c.y - 6.5),
				Vector2(c.x + 1.0, c.y + 6.5),
				Vector2(c.x - 3.2, c.y + 3.0),
				Vector2(c.x - 7.0, c.y + 3.0),
			])
			draw_colored_polygon(poly, fg if icon_kind == "sound" else Color("#ff8470"))
			if icon_kind == "sound":
				draw_arc(Vector2(c.x + 1.8, c.y), 4.0, -0.85, 0.85, 10, fg, 1.6, true)
				draw_arc(Vector2(c.x + 1.8, c.y), 6.8, -0.8, 0.8, 10, Color("#ffe9a8"), 1.5, true)
			else:
				draw_line(Vector2(c.x + 3.2, c.y - 3.2), Vector2(c.x + 7.6, c.y + 3.2), Color("#ff8470"), 1.8, true)
				draw_line(Vector2(c.x + 7.6, c.y - 3.2), Vector2(c.x + 3.2, c.y + 3.2), Color("#ff8470"), 1.8, true)
		"guide":
			DrawUtil.text_mid(self, "?", c.x, c.y, 15, Color("#ffe9a8"))
		"menu":
			for dy in [-4.5, 0.0, 4.5]:
				draw_line(Vector2(c.x - 6.5, c.y + dy), Vector2(c.x + 6.5, c.y + dy), fg, 2.0, true)
