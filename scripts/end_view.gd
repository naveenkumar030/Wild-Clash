class_name EndView
extends Control

signal primary_pressed
signal armory_pressed
signal map_pressed
signal menu_pressed

const W: float = 440.0
const H: float = 736.0

var is_campaign: bool = false
var won: bool = true
var two_player: bool = false
var title_txt: String = "VICTORY!"
var subtitle_txt: String = ""
var reward_txt: String = ""
var stars_earned: int = 0
var head0: String = "YOU"
var head1: String = "CPU"
var champion_k: String = "lion"
var champion_side: int = 0
var champion_tier: int = 0
var stats_data: Dictionary = {}

var _t: float = 0.0
var _pop_t: float = 0.0
var _sun_tex: GradientTexture2D = null
var _confetti: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

var _btn_primary: GlossyButton = null
var _btn_armory: GlossyButton = null
var _btn_map: GlossyButton = null
var _btn_menu: GlossyButton = null

func _init() -> void:
	_rng.randomize()
	position = Vector2.ZERO
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sun_tex = DrawUtil.make_radial_tex(Color(1.0, 0.85, 0.30, 0.40), Color(0.05, 0.14, 0.09, 0.0), 128)

func _ready() -> void:
	_btn_primary = GlossyButton.new()
	_btn_primary.setup("REMATCH", "gold", "retry", 16, 14.0, 5.0)
	_btn_primary.position = Vector2(46, 560)
	_btn_primary.size = Vector2(W - 92, 50)
	_btn_primary.pressed.connect(func() -> void: primary_pressed.emit())
	add_child(_btn_primary)

	_btn_armory = GlossyButton.new()
	_btn_armory.setup("ARMORY", "emerald", "shield", 12, 12.0, 4.0)
	_btn_armory.icon_size = 7.0
	_btn_armory.position = Vector2(46, 619)
	_btn_armory.size = Vector2((W - 92 - 10) * 0.5, 42)
	_btn_armory.pressed.connect(func() -> void: armory_pressed.emit())
	add_child(_btn_armory)

	_btn_map = GlossyButton.new()
	_btn_map.setup("LEVEL MAP", "blue", "levels", 12, 12.0, 4.0)
	_btn_map.icon_size = 7.0
	_btn_map.position = Vector2(46 + (W - 92 - 10) * 0.5 + 10, 619)
	_btn_map.size = Vector2((W - 92 - 10) * 0.5, 42)
	_btn_map.pressed.connect(func() -> void: map_pressed.emit())
	add_child(_btn_map)

	_btn_menu = GlossyButton.new()
	_btn_menu.setup("MENU / MODES", "glass", "home", 12, 12.0, 3.5)
	_btn_menu.icon_size = 7.0
	_btn_menu.position = Vector2(46, 669)
	_btn_menu.size = Vector2(W - 92, 40)
	_btn_menu.pressed.connect(func() -> void: menu_pressed.emit())
	add_child(_btn_menu)

func configure(cfg: Dictionary) -> void:
	is_campaign = bool(cfg.get("is_campaign", false))
	won = bool(cfg.get("won", true))
	two_player = bool(cfg.get("two_player", false))
	title_txt = str(cfg.get("title", "VICTORY!"))
	subtitle_txt = str(cfg.get("subtitle", ""))
	reward_txt = str(cfg.get("reward", ""))
	stars_earned = int(cfg.get("stars", 0))
	head0 = str(cfg.get("head0", "YOU"))
	head1 = str(cfg.get("head1", "CPU"))
	champion_k = str(cfg.get("champion_k", "lion"))
	champion_side = int(cfg.get("champion_side", 0))
	champion_tier = int(cfg.get("champion_tier", 0))
	stats_data = cfg.get("stats", {})

	_pop_t = 0.0
	_confetti.clear()
	if won or two_player:
		var cols: Array[Color] = [Color("#ffd53d"), Color("#4ef2dc"), Color("#ff7c5c"), Color("#78e86a"), Color("#fff6cc")]
		for i in 36:
			_confetti.append({
				"x": _rng.randf_range(20.0, W - 20.0),
				"y": _rng.randf_range(-160.0, 40.0),
				"vx": _rng.randf_range(-32.0, 32.0),
				"vy": _rng.randf_range(65.0, 145.0),
				"w": _rng.randf_range(5.0, 9.0),
				"h": _rng.randf_range(3.0, 6.0),
				"rot": _rng.randf_range(0.0, TAU),
				"vr": _rng.randf_range(-6.0, 6.0),
				"c": cols[i % cols.size()],
			})

	if _btn_primary != null:
		_btn_primary.set_label(str(cfg.get("primary_label", "REMATCH")))
		_btn_primary.set_style(str(cfg.get("primary_style", "gold")), str(cfg.get("primary_icon", "retry")))
	if _btn_armory != null:
		_btn_armory.visible = is_campaign
	if _btn_map != null:
		_btn_map.visible = is_campaign
	if _btn_menu != null:
		_btn_menu.position.y = 669.0 if is_campaign else 622.0
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var dt: float = minf(0.05, delta)
	_t += dt
	_pop_t += dt
	for c in _confetti:
		c["x"] = float(c["x"]) + (float(c["vx"]) + sin(_t * 3.0 + float(c["rot"])) * 16.0) * dt
		c["y"] = float(c["y"]) + float(c["vy"]) * dt
		c["rot"] = float(c["rot"]) + float(c["vr"]) * dt
		if float(c["y"]) > H + 16.0:
			c["y"] = _rng.randf_range(-60.0, -10.0)
			c["x"] = _rng.randf_range(20.0, W - 20.0)
	queue_redraw()

func _draw() -> void:
	var accent: Color = Color("#ffc531") if (won or two_player) else Color("#ff6e5a")
	if two_player and champion_side == 0:
		accent = Color("#5bb8ff")

	# Translucent emerald scrim over finished battlefield
	draw_rect(Rect2(0, 0, W, H), Color(0.03, 0.09, 0.065, 0.84))

	# Confetti shower on win
	for c in _confetti:
		draw_set_transform(Vector2(float(c["x"]), float(c["y"])), float(c["rot"]), Vector2.ONE)
		draw_rect(Rect2(-float(c["w"]) * 0.5, -float(c["h"]) * 0.5, float(c["w"]), float(c["h"])), c["c"])
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Rotating radiant burst behind hero medallion
	var hero_c := Vector2(W * 0.5, 212.0)
	if _sun_tex != null:
		draw_texture_rect(_sun_tex, Rect2(hero_c.x - 165.0, hero_c.y - 165.0, 330.0, 330.0), false, Color(accent.r, accent.g, accent.b, 0.85))
	var ray_rot: float = _t * 0.28
	for i in 12:
		var a: float = ray_rot + float(i) * (TAU / 12.0)
		var pts := PackedVector2Array([
			hero_c,
			hero_c + Vector2(cos(a - 0.12), sin(a - 0.12)) * 220.0,
			hero_c + Vector2(cos(a + 0.12), sin(a + 0.12)) * 220.0,
		])
		draw_colored_polygon(pts, Color(accent.r, accent.g, accent.b, 0.075 if (i % 2 == 0) else 0.02))

	# Banner Header Ribbon
	var banner_r := Rect2(34.0, 44.0, W - 68.0, 62.0)
	DrawUtil.round_rect(self, Rect2(banner_r.position.x, banner_r.position.y + 5.0, banner_r.size.x, banner_r.size.y), 16.0, accent.darkened(0.55))
	DrawUtil.round_rect(self, banner_r, 16.0, accent.darkened(0.28), Color("#fff5c2") if (won or two_player) else Color("#ffc4b8"), 2.5)
	DrawUtil.round_rect(self, Rect2(banner_r.position.x + 3.0, banner_r.position.y + 3.0, banner_r.size.x - 6.0, 24.0), 12.0, Color(1, 1, 1, 0.16))
	DrawUtil.text_mid(self, title_txt, W * 0.5, 67.0 + 2.0, 24, Color(0, 0, 0, 0.45))
	DrawUtil.text_mid(self, title_txt, W * 0.5, 67.0, 24, Color("#fffdf5"))
	DrawUtil.text_mid(self, subtitle_txt, W * 0.5, 92.0, 11, Color("#fff3bf"))

	# Campaign popping vector Stars row!
	if is_campaign:
		for si in 3:
			var sx: float = W * 0.5 + float(si - 1) * 58.0
			var sy: float = 136.0 if si == 1 else 144.0
			var base_r: float = 21.0 if si == 1 else 16.5
			var delay: float = 0.12 + float(si) * 0.14
			var p: float = clampf((_pop_t - delay) / 0.28, 0.0, 1.0)
			var pop_sc: float = 1.0 if p >= 1.0 else (p * (1.5 - 0.5 * p) if p > 0.0 else 0.01)
			var filled: bool = (si < stars_earned)
			if filled and pop_sc > 0.2:
				DrawUtil.draw_star(self, sx, sy + 2.0, base_r * pop_sc, base_r * 0.44 * pop_sc, Color("#965400"))
				DrawUtil.draw_star(self, sx, sy, base_r * pop_sc, base_r * 0.44 * pop_sc, Color("#ffd53d"))
				DrawUtil.draw_star(self, sx, sy - 1.0, base_r * 0.72 * pop_sc, base_r * 0.30 * pop_sc, Color("#fff5b8"))
			else:
				DrawUtil.draw_star(self, sx, sy, base_r, base_r * 0.44, Color(0.11, 0.22, 0.17, 0.92))
				DrawUtil.draw_star(self, sx, sy, base_r * 0.78, base_r * 0.34, Color(0.06, 0.13, 0.10, 0.92))

	# Champion pedestal + live animated hero!
	var ped_y: float = 254.0 if is_campaign else 242.0
	DrawUtil.oval(self, W * 0.5, ped_y + 10.0, 62.0, 17.0, Color(0, 0, 0, 0.4), 24)
	DrawUtil.oval(self, W * 0.5, ped_y + 5.0, 56.0, 14.5, accent.darkened(0.5), 24)
	DrawUtil.oval(self, W * 0.5, ped_y, 56.0, 14.5, accent, 24)
	DrawUtil.oval(self, W * 0.5, ped_y - 1.0, 46.0, 10.5, Color("#173a2b"), 24)

	var hop: float = absf(sin(_t * 3.8)) * 8.0 if (won or two_player) else 0.0
	var hero_anim: Dictionary = {
		"breath": sin(_t * 3.2) * 0.04,
		"tail_sway": sin(_t * 4.5) * 6.0,
		"walk_phase": _t * 3.4,
	}
	AnimalRenderer.draw_animal(self, champion_k, W * 0.5, ped_y - 42.0 - hop, 32.0, champion_side, champion_tier >= 4, 2 if won else 0, "", null, 0.0, 1.0, Transform2D.IDENTITY, hero_anim, champion_tier)

	# Reward badge pill
	if is_campaign and not reward_txt.is_empty():
		DrawUtil.round_rect(self, Rect2(34.0, 286.0, W - 68.0, 30.0), 11.0, Color(0.14, 0.10, 0.02, 0.92), Color("#ffc531"), 1.6)
		DrawUtil.text_mid(self, reward_txt, W * 0.5, 301.0, 10, Color("#ffe885"))

	# Sleek Versus Tug-of-War Stat Bars Card
	var card_y: float = 326.0 if is_campaign else 292.0
	var card_h: float = 216.0
	DrawUtil.round_rect(self, Rect2(28.0, card_y, W - 56.0, card_h), 16.0, Color(0.04, 0.11, 0.08, 0.90), Color(1, 1, 1, 0.16), 1.5)

	# Headers
	DrawUtil.round_rect(self, Rect2(44.0, card_y + 12.0, 92.0, 24.0), 8.0, Color(0.14, 0.42, 0.72, 0.65), Color("#6cc0ff"), 1.2)
	DrawUtil.text_mid(self, head0, 90.0, card_y + 24.0, 11, Color("#e8f6ff"))
	DrawUtil.text_mid(self, "MATCH STATS", W * 0.5, card_y + 24.0, 10, Color("#b9d8c4"))
	DrawUtil.round_rect(self, Rect2(W - 136.0, card_y + 12.0, 92.0, 24.0), 8.0, Color(0.68, 0.20, 0.16, 0.65), Color("#ff8470"), 1.2)
	DrawUtil.text_mid(self, head1, W - 90.0, card_y + 24.0, 11, Color("#fff0ed"))

	var rows: Array[Array] = [
		["kos", "KOs"],
		["eats", "MEALS"],
		["evos", "EVOS"],
		["muts", "MUTS"],
		["peak_mom", "PEAK MOM"],
	]
	for ri in rows.size():
		var key: String = rows[ri][0]
		var lbl: String = rows[ri][1]
		var v0: int = 0
		var v1: int = 0
		if stats_data.has(key):
			v0 = int(stats_data[key][0])
			v1 = int(stats_data[key][1])
		var s0: String = ("%d/5" % v0) if key == "peak_mom" else str(v0)
		var s1: String = ("%d/5" % v1) if key == "peak_mom" else str(v1)
		var ry: float = card_y + 52.0 + float(ri) * 32.0

		DrawUtil.text_mid(self, s0, 56.0, ry, 14, Color("#99d4ff"))
		DrawUtil.text_mid(self, s1, W - 56.0, ry, 14, Color("#ffa899"))

		# Center proportional tug-of-war bar
		var bar_x: float = 98.0
		var bar_w: float = W - 196.0
		var bar_h: float = 14.0
		DrawUtil.round_rect(self, Rect2(bar_x, ry - bar_h * 0.5, bar_w, bar_h), 7.0, Color(0, 0, 0, 0.45))
		var tot: float = maxf(1.0, float(v0 + v1))
		var frac0: float = 0.5 if (v0 == 0 and v1 == 0) else clampf(float(v0) / tot, 0.08, 0.92)
		var w0: float = bar_w * frac0
		DrawUtil.round_rect(self, Rect2(bar_x, ry - bar_h * 0.5, w0, bar_h), 7.0, Color("#3ca4f2"))
		DrawUtil.round_rect(self, Rect2(bar_x + w0, ry - bar_h * 0.5, bar_w - w0, bar_h), 7.0, Color("#f0533c"))
		draw_line(Vector2(bar_x + w0, ry - bar_h * 0.5 + 1.0), Vector2(bar_x + w0, ry + bar_h * 0.5 - 1.0), Color(1, 1, 1, 0.65), 1.6, true)
		DrawUtil.round_rect(self, Rect2(bar_x + 3.0, ry - bar_h * 0.5 + 2.0, bar_w - 6.0, 3.5), 1.7, Color(1, 1, 1, 0.22))
		var pill_w: float = 58.0 if key == "peak_mom" else 42.0
		DrawUtil.round_rect(self, Rect2(W * 0.5 - pill_w * 0.5, ry - 7.5, pill_w, 15.0), 7.5, Color(0.04, 0.11, 0.08, 0.86), Color(1, 1, 1, 0.18), 1.0)
		DrawUtil.text_mid(self, lbl, W * 0.5, ry, 8, Color("#fffdf5"))
