class_name UITheme
extends RefCounted

# Unified Wild Clash visual design tokens shared across PC and Android UI screens.
const BG_DEEP: Color = Color("#091913")
const BG_PANEL: Color = Color(0.045, 0.132, 0.096, 0.95)
const BG_CARD: Color = Color(0.068, 0.180, 0.130, 0.92)
const BG_INNER: Color = Color(0.025, 0.075, 0.055, 0.78)

const GOLD: Color = Color("#ffc531")
const GOLD_LIGHT: Color = Color("#ffe885")
const CYAN: Color = Color("#4ef2dc")
const EMERALD: Color = Color("#49e368")
const CRIMSON: Color = Color("#ff6452")
const PURPLE: Color = Color("#c45cff")
const TEXT_MAIN: Color = Color("#fffdf5")
const TEXT_SUB: Color = Color("#c5dfd0")
const TEXT_DIM: Color = Color("#7f9c8d")

static func panel_box(border_col: Color = GOLD, radius: int = 14, pad_h: int = 14, pad_v: int = 12) -> StyleBoxFlat:
	var sb := DrawUtil.make_stylebox(BG_PANEL, border_col, radius, 2, pad_h, pad_v)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 10
	return sb

static func card_box(border_col: Color = Color(1, 1, 1, 0.16), radius: int = 12, pad_h: int = 12, pad_v: int = 10) -> StyleBoxFlat:
	return DrawUtil.make_stylebox(BG_CARD, border_col, radius, 1, pad_h, pad_v)

static func pill_box(fill_col: Color, border_col: Color, radius: int = 8) -> StyleBoxFlat:
	return DrawUtil.make_stylebox(fill_col, border_col, radius, 1, 8, 4)

static func make_header_label(txt: String, font_size: int = 20, col: Color = GOLD) -> Label:
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l

static func make_body_label(txt: String, font_size: int = 11, col: Color = TEXT_SUB) -> Label:
	var l := Label.new()
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l
