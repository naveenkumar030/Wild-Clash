class_name ScreenTransition
extends CanvasLayer

# Lightweight smooth fade transition between major game screens.
var _rect: ColorRect = null
var _t: float = 0.0
var _dur: float = 0.22
var _active: bool = false
var _phase: int = 0 # 0=fade_in_cover, 1=reveal
var _midpoint_cb: Callable = Callable()

func _ready() -> void:
	layer = 50
	_rect = ColorRect.new()
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.color = Color(0.03, 0.09, 0.065, 0.0)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)

func play(on_midpoint: Callable, duration: float = 0.22) -> void:
	if DisplayServer.get_name() == "headless":
		if on_midpoint.is_valid():
			on_midpoint.call()
		return
	_midpoint_cb = on_midpoint
	_dur = maxf(0.10, duration)
	_t = 0.0
	_phase = 0
	_active = true
	_rect.mouse_filter = Control.MOUSE_FILTER_STOP

func _process(delta: float) -> void:
	if not _active or _rect == null:
		return
	_t += minf(0.05, delta)
	var half: float = _dur * 0.5
	if _phase == 0:
		var a: float = clampf(_t / half, 0.0, 1.0)
		_rect.color.a = a * a
		if _t >= half:
			_t = 0.0
			_phase = 1
			if _midpoint_cb.is_valid():
				_midpoint_cb.call()
				_midpoint_cb = Callable()
	else:
		var a: float = clampf(1.0 - _t / half, 0.0, 1.0)
		_rect.color.a = a
		if _t >= half:
			_rect.color.a = 0.0
			_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_active = false
