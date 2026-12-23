class_name GlossyButton
extends Button

var style_kind: String = "gold" # "gold", "blue", "emerald", "red", "glass", "amber_pill"
var icon_kind: String = ""      # "levels", "cpu", "duo", "book", "back", "shield", "play", "next", "retry", "home", "coin", "check"
var corner_r: float = 12.0
var lip_h: float = 4.0
var text_size: int = 15
var icon_size: float = 8.0
var _is_hovered: bool = false
var _is_down: bool = false

func setup(p_text: String, p_style: String = "gold", p_icon: String = "", p_font_size: int = 15, p_corner: float = 12.0, p_lip: float = 4.0) -> void:
	text = "" # We draw crisp text + vector icon ourselves for true 3D sink offset!
	set_meta("label_text", p_text)
	style_kind = p_style
	icon_kind = p_icon
	text_size = p_font_size
	corner_r = p_corner
	lip_h = p_lip
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# Clear default Button styleboxes so our custom _draw() owns 100% of visuals
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, empty)
	if not mouse_entered.is_connected(_on_enter):
		mouse_entered.connect(_on_enter)
		mouse_exited.connect(_on_exit)
		button_down.connect(_on_down)
		button_up.connect(_on_up)
	queue_redraw()

func set_label(p_text: String) -> void:
	set_meta("label_text", p_text)
	queue_redraw()

func get_label() -> String:
	return str(get_meta("label_text", ""))

func set_style(p_style: String, p_icon: String = "") -> void:
	style_kind = p_style
	if not p_icon.is_empty():
		icon_kind = p_icon
	queue_redraw()

func _on_enter() -> void:
	_is_hovered = true
	queue_redraw()

func _on_exit() -> void:
	_is_hovered = false
	_is_down = false
	queue_redraw()

func _on_down() -> void:
	_is_down = true
	queue_redraw()

func _on_up() -> void:
	_is_down = false
	queue_redraw()

func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 2.0 or h <= 2.0:
		return

	var pressed: bool = _is_down and not disabled
	var hover: bool = _is_hovered and not disabled

	var face_top: Color
	var face_bot: Color
	var lip_col: Color
	var rim_col: Color
	var fg_col: Color
	var shadow_col: Color

	if disabled and style_kind != "gold_dim":
		face_top = Color("#344940")
		face_bot = Color("#293b34")
		lip_col = Color("#18241f")
		rim_col = Color("#4d665b")
		fg_col = Color("#8aa396")
		shadow_col = Color(0, 0, 0, 0.25)
	else:
		match style_kind:
			"gold":
				face_top = Color("#ffe04a") if hover else Color("#ffca28")
				face_bot = Color("#f5a30a") if hover else Color("#e89207")
				lip_col = Color("#965400")
				rim_col = Color("#fff5b8")
				fg_col = Color("#2e1c00")
				shadow_col = Color(1, 1, 1, 0.35)
			"blue":
				face_top = Color("#57beff") if hover else Color("#3ca4f2")
				face_bot = Color("#2182d9") if hover else Color("#1b6ec2")
				lip_col = Color("#0f4378")
				rim_col = Color("#bfe8ff")
				fg_col = Color("#fffdf5")
				shadow_col = Color(0, 0, 0, 0.42)
			"emerald":
				face_top = Color("#4ee37b") if hover else Color("#31c962")
				face_bot = Color("#1fa84d") if hover else Color("#178f3e")
				lip_col = Color("#0c5222")
				rim_col = Color("#c8ffb8")
				fg_col = Color("#fffdf5")
				shadow_col = Color(0, 0, 0, 0.42)
			"red":
				face_top = Color("#ff745c") if hover else Color("#f0533c")
				face_bot = Color("#d93b25") if hover else Color("#c22f1b")
				lip_col = Color("#73160a")
				rim_col = Color("#ffc4b8")
				fg_col = Color("#fffdf5")
				shadow_col = Color(0, 0, 0, 0.42)
			"gold_dim":
				face_top = Color(0.55, 0.42, 0.12, 0.55)
				face_bot = Color(0.42, 0.31, 0.08, 0.55)
				lip_col = Color(0.24, 0.17, 0.04, 0.7)
				rim_col = Color("#ffc531")
				fg_col = Color("#ffe999")
				shadow_col = Color(0, 0, 0, 0.35)
			_: # "glass"
				face_top = Color(0.11, 0.27, 0.20, 0.94) if hover else Color(0.065, 0.175, 0.125, 0.92)
				face_bot = Color(0.07, 0.20, 0.14, 0.94) if hover else Color(0.045, 0.130, 0.092, 0.92)
				lip_col = Color("#04100b")
				rim_col = Color("#ffe082") if hover else Color(1.0, 0.773, 0.192, 0.45)
				fg_col = Color("#fff6d6")
				shadow_col = Color(0, 0, 0, 0.45)

	var sink_y: float = (lip_h - 1.0) if pressed else 0.0
	var face_h: float = h - lip_h

	# Grounded drop shadow
	DrawUtil.round_rect(self, Rect2(1.0, 3.0, w - 2.0, h - 2.0), corner_r, Color(0, 0, 0, 0.30))
	# Extruded 3D bottom lip
	DrawUtil.round_rect(self, Rect2(0.0, lip_h, w, face_h), corner_r, lip_col)
	# Main button outer rim
	DrawUtil.round_rect(self, Rect2(0.0, sink_y, w, face_h), corner_r, rim_col)
	# Lower face body
	DrawUtil.round_rect(self, Rect2(1.8, sink_y + 1.8, w - 3.6, face_h - 3.6), maxf(2.0, corner_r - 1.5), face_bot)
	# Upper dome band
	DrawUtil.round_rect(self, Rect2(1.8, sink_y + 1.8, w - 3.6, (face_h - 3.6) * 0.56), maxf(2.0, corner_r - 1.5), face_top)
	# Glossy top specular sheen pill
	if not disabled:
		DrawUtil.round_rect(self, Rect2(7.0, sink_y + 3.5, maxf(4.0, w - 14.0), maxf(3.0, face_h * 0.24)), maxf(2.0, (face_h * 0.16)), Color(1.0, 1.0, 1.0, 0.28 if style_kind != "glass" else 0.10))

	# Layout icon + text centered nicely
	var lbl: String = get_label()
	var f: Font = DrawUtil.font()
	var tw: float = f.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x if not lbl.is_empty() else 0.0
	var has_icon: bool = not icon_kind.is_empty()
	var gap: float = 7.0 if (has_icon and not lbl.is_empty()) else 0.0
	var ic_w: float = (icon_size * 2.0) if has_icon else 0.0
	var total_w: float = ic_w + gap + tw
	var start_x: float = (w - total_w) * 0.5
	var mid_y: float = sink_y + face_h * 0.5

	if has_icon:
		var ix: float = start_x + icon_size
		_draw_vec_icon(icon_kind, ix, mid_y, icon_size, fg_col)
		if not lbl.is_empty():
			DrawUtil.text_mid(self, lbl, start_x + ic_w + gap, mid_y + 1.0, text_size, shadow_col, HORIZONTAL_ALIGNMENT_LEFT)
			DrawUtil.text_mid(self, lbl, start_x + ic_w + gap, mid_y, text_size, fg_col, HORIZONTAL_ALIGNMENT_LEFT)
	elif not lbl.is_empty():
		DrawUtil.text_mid(self, lbl, w * 0.5, mid_y + 1.0, text_size, shadow_col)
		DrawUtil.text_mid(self, lbl, w * 0.5, mid_y, text_size, fg_col)

func _draw_vec_icon(kind: String, cx: float, cy: float, r: float, col: Color) -> void:
	match kind:
		"play":
			DrawUtil.tri(self, col, Vector2(cx - r * 0.6, cy - r * 0.8), Vector2(cx - r * 0.6, cy + r * 0.8), Vector2(cx + r * 0.85, cy))
		"next":
			DrawUtil.tri(self, col, Vector2(cx - r * 0.82, cy - r * 0.7), Vector2(cx - r * 0.82, cy + r * 0.7), Vector2(cx + r * 0.25, cy))
			draw_rect(Rect2(cx + r * 0.3, cy - r * 0.65, r * 0.35, r * 1.3), col)
		"back":
			DrawUtil.tri(self, col, Vector2(cx + r * 0.5, cy - r * 0.75), Vector2(cx + r * 0.5, cy + r * 0.75), Vector2(cx - r * 0.65, cy))
		"levels":
			# Mini 3-node saga map trail icon!
			draw_line(Vector2(cx - r * 0.6, cy + r * 0.5), Vector2(cx, cy), col, 2.0, true)
			draw_line(Vector2(cx, cy), Vector2(cx + r * 0.6, cy - r * 0.5), col, 2.0, true)
			draw_circle(Vector2(cx - r * 0.6, cy + r * 0.5), r * 0.34, col)
			draw_circle(Vector2(cx, cy), r * 0.34, col)
			DrawUtil.draw_star(self, cx + r * 0.6, cy - r * 0.5, r * 0.48, r * 0.22, col)
		"cpu":
			# Sword / battle icon (single crossed blade + shield dot)
			draw_line(Vector2(cx - r * 0.65, cy + r * 0.65), Vector2(cx + r * 0.65, cy - r * 0.65), col, 2.5, true)
			draw_line(Vector2(cx - r * 0.5, cy - r * 0.1), Vector2(cx + r * 0.1, cy + r * 0.5), col, 2.2, true)
			DrawUtil.tri(self, col, Vector2(cx + r * 0.3, cy - r * 0.7), Vector2(cx + r * 0.85, cy - r * 0.85), Vector2(cx + r * 0.7, cy - r * 0.3))
		"duo":
			# Twin player silhouettes
			draw_circle(Vector2(cx - r * 0.38, cy - r * 0.32), r * 0.32, col)
			DrawUtil.oval(self, cx - r * 0.38, cy + r * 0.48, r * 0.45, r * 0.36, col, 10)
			draw_circle(Vector2(cx + r * 0.38, cy - r * 0.32), r * 0.32, col)
			DrawUtil.oval(self, cx + r * 0.38, cy + r * 0.48, r * 0.45, r * 0.36, col, 10)
		"book":
			DrawUtil.round_rect(self, Rect2(cx - r * 0.72, cy - r * 0.8, r * 1.44, r * 1.6), 2.5, col)
			draw_line(Vector2(cx - r * 0.28, cy - r * 0.75), Vector2(cx - r * 0.28, cy + r * 0.75), Color("#153123"), 1.6)
			draw_line(Vector2(cx + r * 0.05, cy - r * 0.28), Vector2(cx + r * 0.48, cy - r * 0.28), Color("#153123"), 1.5)
			draw_line(Vector2(cx + r * 0.05, cy + r * 0.12), Vector2(cx + r * 0.48, cy + r * 0.12), Color("#153123"), 1.5)
		"shield":
			DrawUtil.draw_shield_icon(self, cx, cy, r * 0.92, col, Color(0, 0, 0, 0.35))
		"retry":
			draw_arc(Vector2(cx, cy), r * 0.65, -PI * 0.15, PI * 1.45, 16, col, 2.2, true)
			DrawUtil.tri(self, col, Vector2(cx + r * 0.32, cy - r * 0.92), Vector2(cx + r * 0.95, cy - r * 0.3), Vector2(cx + r * 0.15, cy - r * 0.18))
		"home":
			DrawUtil.tri(self, col, Vector2(cx - r * 0.9, cy - r * 0.05), Vector2(cx, cy - r * 0.85), Vector2(cx + r * 0.9, cy - r * 0.05))
			draw_rect(Rect2(cx - r * 0.6, cy - r * 0.08, r * 1.2, r * 0.9), col)
		"coin":
			DrawUtil.draw_coin_icon(self, cx, cy, r * 0.9)
		"star":
			DrawUtil.draw_star(self, cx, cy, r * 0.95, r * 0.42, col)
		"check":
			draw_line(Vector2(cx - r * 0.65, cy + r * 0.05), Vector2(cx - r * 0.15, cy + r * 0.58), col, 2.4, true)
			draw_line(Vector2(cx - r * 0.15, cy + r * 0.58), Vector2(cx + r * 0.72, cy - r * 0.5), col, 2.4, true)
