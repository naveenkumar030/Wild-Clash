extends Node

const MIX_RATE: float = 22050.0
const MAX_VOICES: int = 20
const POOL_SIZE: int = 6

# Only crisp, verified, well-matched Mixkit clips (bloated/mismatched clips removed!)
const CLIP_PATHS: Dictionary = {
	"deploy":          "res://audio/deploy.mp3",
	"win":             "res://audio/win.mp3",
	"lose":            "res://audio/lose.mp3",
	"coin":            "res://audio/coin.mp3",
	"evo":             "res://audio/evo.mp3",
	"discover":        "res://audio/discover.mp3",
	"crate_open":      "res://audio/crate_open.mp3",
	"crate_legendary": "res://audio/crate_legendary.mp3",
	"animal_lion":     "res://audio/animal_lion.mp3",
	"animal_tiger":    "res://audio/animal_tiger.mp3",
	"animal_eagle":    "res://audio/animal_eagle.mp3",
	"animal_sheep":    "res://audio/animal_sheep.mp3",
}

const ANIMAL_CALL_TUNE: Dictionary = {
	"lion":  {"vol": -10.0, "pitch": 1.02, "dur": 0.68},
	"tiger": {"vol": -10.5, "pitch": 1.06, "dur": 0.62},
	"eagle": {"vol": -11.0, "pitch": 1.00, "dur": 0.56},
	"sheep": {"vol": -11.0, "pitch": 1.00, "dur": 0.58},
}

var muted: bool = false
var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null
var _voices: Array[Dictionary] = []

var _clips: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _pool_timers: Array[Dictionary] = [] # {player, age, max_dur, fade_dur, base_db}

var _animal_player: AudioStreamPlayer = null
var _animal_timer: Dictionary = {}

var _jingle_player: AudioStreamPlayer = null
var _jingle_timer: Dictionary = {}

var _last_hit_ms: int = 0
var _last_thud_ms: int = 0
var _last_call_ms: int = 0
var _last_br_ms: int = 0
var _is_headless: bool = false
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_is_headless = (DisplayServer.get_name() == "headless")
	if not _is_headless:
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = MIX_RATE
		gen.buffer_length = 0.25
		_player = AudioStreamPlayer.new()
		_player.stream = gen
		_player.volume_db = -3.0
		add_child(_player)
		_player.play()
		_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

	for ck in CLIP_PATHS.keys():
		var path: String = str(CLIP_PATHS[ck])
		if ResourceLoader.exists(path):
			var st: AudioStream = load(path) as AudioStream
			if st != null:
				_clips[ck] = st

	for _i in POOL_SIZE:
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		_pool.append(ap)

	_animal_player = AudioStreamPlayer.new()
	add_child(_animal_player)

	_jingle_player = AudioStreamPlayer.new()
	add_child(_jingle_player)

func _exit_tree() -> void:
	_voices.clear()
	_pool_timers.clear()
	_animal_timer.clear()
	_jingle_timer.clear()
	if _player != null:
		_player.stop()
	if _playback != null:
		_playback = null
	if _player != null:
		_player.stream = null
		remove_child(_player)
		_player.free()
		_player = null
	for ap in _pool:
		ap.stop()
		ap.stream = null
	if _animal_player != null:
		_animal_player.stop()
		_animal_player.stream = null
	if _jingle_player != null:
		_jingle_player.stop()
		_jingle_player.stream = null
	_clips.clear()

func _tick_fade(timer: Dictionary, dt: float) -> bool:
	if timer.is_empty():
		return false
	var ap: AudioStreamPlayer = timer["player"]
	if ap == null or not ap.playing:
		return false
	var age: float = float(timer["age"]) + dt
	var max_dur: float = float(timer["max_dur"])
	var fade_dur: float = float(timer["fade_dur"])
	timer["age"] = age
	if age >= max_dur:
		ap.stop()
		return false
	var rem: float = max_dur - age
	if rem < fade_dur:
		var ratio: float = clampf(rem / maxf(0.01, fade_dur), 0.0, 1.0)
		ap.volume_db = float(timer["base_db"]) + linear_to_db(maxf(0.001, ratio))
	return true

func _process(delta: float) -> void:
	# Enforce crisp short clip durations & smooth fade-outs (zero lingering muddy tails!)
	if not _animal_timer.is_empty() and not _tick_fade(_animal_timer, delta):
		_animal_timer.clear()
	if not _jingle_timer.is_empty() and not _tick_fade(_jingle_timer, delta):
		_jingle_timer.clear()
	var kept_pt: Array[Dictionary] = []
	for pt in _pool_timers:
		if _tick_fade(pt, delta):
			kept_pt.append(pt)
	_pool_timers = kept_pt

	# Skip expensive synth loop when headless or muted with no active voices.
	if _is_headless or _player == null:
		return
	if _playback == null:
		_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
		if _playback == null:
			return
	if muted and _voices.is_empty():
		return
	var avail: int = _playback.get_frames_available()
	if avail <= 0:
		return
	var to_fill: int = mini(avail, 512)
	var inv_rate: float = 1.0 / MIX_RATE
	for _i in to_fill:
		if _voices.is_empty():
			_playback.push_frame(Vector2.ZERO)
			continue
		var mix: float = 0.0
		var idx: int = _voices.size() - 1
		while idx >= 0:
			var v: Dictionary = _voices[idx]
			var dly: float = v["delay"]
			if dly > 0.0:
				v["delay"] = dly - inv_rate
				idx -= 1
				continue
			var t: float = v["t"]
			var dur: float = v["dur"]
			if t >= dur:
				_voices.remove_at(idx)
				idx -= 1
				continue
			var prog: float = clampf(t / maxf(0.001, dur), 0.0, 1.0)
			var vol: float = v["vol"]
			var sample: float = 0.0
			if v["kind"] == "tone":
				var f0: float = v["f0"]
				var f1: float = v["f1"]
				var cur_f: float = f0 * pow(f1 / f0, prog)
				var ph: float = v["phase"]
				match v["wave"]:
					"sine":
						sample = sin(ph * TAU)
					"triangle":
						sample = 4.0 * absf(fposmod(ph + 0.75, 1.0) - 0.5) - 1.0
					"square":
						sample = 1.0 if ph < 0.5 else -1.0
					"sawtooth":
						sample = 2.0 * ph - 1.0
				v["phase"] = fposmod(ph + cur_f * inv_rate, 1.0)
				var env: float = 0.0
				if t < 0.008:
					env = lerpf(0.0001, vol, t / 0.008)
				else:
					var dp: float = clampf((t - 0.008) / maxf(0.001, dur - 0.008), 0.0, 1.0)
					env = vol * pow(0.0001 / maxf(0.0002, vol), dp)
				sample *= env
			else:
				var x: float = _rng.randf_range(-1.0, 1.0)
				var x1: float = v["x1"]
				var x2: float = v["x2"]
				var y1: float = v["y1"]
				var y2: float = v["y2"]
				var y: float = v["b0"] * x + v["b2"] * x2 - v["a1"] * y1 - v["a2"] * y2
				v["x2"] = x1
				v["x1"] = x
				v["y2"] = y1
				v["y1"] = y
				var n_env: float = vol * pow(0.0001 / maxf(0.0002, vol), prog)
				sample = y * n_env
			mix += sample
			v["t"] = t + inv_rate
			idx -= 1
		var out_s: float = clampf(mix, -0.92, 0.92)
		_playback.push_frame(Vector2(out_s, out_s))

func unlock() -> void:
	if _player != null and not _player.playing:
		_player.play()

func play_clip(clip_name: String, vol_db: float = -8.0, pitch: float = 1.0, max_dur: float = 0.9, fade_dur: float = 0.16) -> bool:
	if muted or _pool.is_empty() or not _clips.has(clip_name):
		return false
	var ap: AudioStreamPlayer = _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	ap.stream = _clips[clip_name] as AudioStream
	ap.volume_db = vol_db
	ap.pitch_scale = maxf(0.4, pitch)
	ap.play()
	_pool_timers.append({"player": ap, "age": 0.0, "max_dur": max_dur, "fade_dur": fade_dur, "base_db": vol_db})
	return true

func _play_jingle(clip_name: String, vol_db: float, max_dur: float, fade_dur: float = 0.35) -> bool:
	if muted or _jingle_player == null or not _clips.has(clip_name):
		return false
	_jingle_player.stop()
	_jingle_player.stream = _clips[clip_name] as AudioStream
	_jingle_player.volume_db = vol_db
	_jingle_player.pitch_scale = 1.0
	_jingle_player.play()
	_jingle_timer = {"player": _jingle_player, "age": 0.0, "max_dur": max_dur, "fade_dur": fade_dur, "base_db": vol_db}
	return true

func tone(freq: float, dur: float, wave: String = "triangle", vol: float = 0.055, slide: float = 0.0, delay: float = 0.0) -> void:
	if muted:
		return
	if _voices.size() >= MAX_VOICES:
		_voices.remove_at(0)
	var f0: float = maxf(30.0, freq)
	var f1: float = maxf(30.0, freq + slide) if slide != 0.0 else f0
	_voices.append({
		"kind": "tone", "wave": wave, "f0": f0, "f1": f1,
		"dur": maxf(0.015, dur), "vol": vol * 1.9,
		"delay": maxf(0.0, delay), "t": 0.0, "phase": 0.0,
	})

func noise(dur: float, freq: float = 800.0, vol: float = 0.045, q: float = 1.2) -> void:
	if muted:
		return
	if _voices.size() >= MAX_VOICES:
		_voices.remove_at(0)
	var f: float = clampf(freq, 40.0, MIX_RATE * 0.45)
	var w0: float = TAU * f / MIX_RATE
	var alpha: float = sin(w0) / (2.0 * q)
	var a0: float = 1.0 + alpha
	_voices.append({
		"kind": "noise", "dur": maxf(0.02, dur), "vol": vol * 2.4,
		"delay": 0.0, "t": 0.0,
		"b0": alpha / a0, "b2": -alpha / a0,
		"a1": (-2.0 * cos(w0)) / a0, "a2": (1.0 - alpha) / a0,
		"x1": 0.0, "x2": 0.0, "y1": 0.0, "y2": 0.0,
	})

# === Tight, Punchy Arcade Gameplay SFX (Zero muddy MP3 tails!) ===
func deploy(lane: int) -> void:
	if not play_clip("deploy", -9.0, 0.94 + float(lane) * 0.05, 0.25, 0.05):
		tone(240.0 + float(lane) * 35.0, 0.075, "triangle", 0.048, 60.0)

func swap() -> void:
	noise(0.07, 1500.0, 0.036)
	tone(380.0, 0.055, "sine", 0.03, 160.0)

func warn() -> void:
	tone(520.0, 0.12, "triangle", 0.04, 80.0, 0.0)
	tone(660.0, 0.14, "triangle", 0.038, 0.0, 0.12)

func splash() -> void:
	noise(0.20, 1700.0, 0.042)

func wind() -> void:
	noise(0.26, 420.0, 0.036)

func mud() -> void:
	tone(110.0, 0.14, "sine", 0.05, -40.0)
	noise(0.10, 320.0, 0.032)

func chomp() -> void:
	noise(0.05, 650.0, 0.032)
	tone(160.0, 0.05, "square", 0.018, -45.0)

func charge() -> void:
	tone(185.0, 0.13, "sawtooth", 0.042, -85.0)
	noise(0.10, 480.0, 0.038)

func thud() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_thud_ms < 85:
		return
	_last_thud_ms = now_ms
	tone(96.0, 0.14, "sine", 0.075, -48.0)

func hit() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_hit_ms < 65:
		return
	_last_hit_ms = now_ms
	tone(205.0 + _rng.randf() * 55.0, 0.045, "triangle", 0.022, -65.0)

func screech() -> void:
	animal_call("eagle", 2)

# Single-voice animal call with crisp fade cap (zero overlap spam!)
func animal_call(animal_k: String, lane: int = 2) -> bool:
	if muted:
		return false
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_call_ms < 450:
		return false
	_last_call_ms = now_ms

	# Authentic short Mixkit recordings (trimmed tightly to ~0.6s with fade-out!)
	if ANIMAL_CALL_TUNE.has(animal_k):
		var clip_k: String = "animal_" + animal_k
		if _animal_player != null and _clips.has(clip_k):
			var tune: Dictionary = ANIMAL_CALL_TUNE[animal_k]
			_animal_player.stop()
			_animal_player.stream = _clips[clip_k] as AudioStream
			var p: float = float(tune["pitch"]) + (float(lane) - 2.0) * 0.015 + _rng.randf_range(-0.03, 0.03)
			var vol_db: float = float(tune["vol"])
			_animal_player.volume_db = vol_db
			_animal_player.pitch_scale = p
			_animal_player.play()
			_animal_timer = {"player": _animal_player, "age": 0.0, "max_dur": float(tune["dur"]), "fade_dur": 0.18, "base_db": vol_db}
			return true

	# Clean, unmistakable short signature calls for the 4 species without real Mixkit clips
	match animal_k:
		"elephant":
			# Classic punchy elephant trumpet synth
			tone(340.0, 0.18, "sawtooth", 0.032, 260.0, 0.0)
			tone(580.0, 0.24, "sawtooth", 0.026, -150.0, 0.14)
			return true
		"rhino":
			# Heavy double snort puff
			noise(0.09, 240.0, 0.048, 2.2)
			tone(82.0, 0.12, "sine", 0.055, -24.0, 0.04)
			return true
		"croc":
			# Crisp jaw snap + subtle hiss
			tone(190.0, 0.045, "square", 0.032, -120.0, 0.0)
			noise(0.11, 2100.0, 0.022, 1.8)
			return true
		"deer":
			# Gentle playful woodland chirp/hoof tap
			tone(540.0, 0.09, "triangle", 0.028, 180.0, 0.0)
			tone(660.0, 0.10, "sine", 0.022, -90.0, 0.08)
			return true
	return false

# === Crisp Reward / Event Chimes ===
func evo(stage: int) -> void:
	if not play_clip("evo", -8.0, 1.06 if stage >= 2 else 0.98, 0.95, 0.25):
		tone(440.0, 0.18, "triangle", 0.048, 0.0, 0.0)
		tone(659.0, 0.20, "triangle", 0.048, 0.0, 0.07)

func mut_tick(prog: float) -> void:
	tone(240.0 + prog * 440.0, 0.06, "sine", 0.036, 65.0)

func mut_cancel() -> void:
	tone(300.0, 0.15, "sawtooth", 0.035, -160.0)

func mut_climax(mut_id: String) -> void:
	tone(95.0, 0.28, "sine", 0.085, -55.0)
	var chord: Array[float] = [294.0, 440.0, 587.0, 880.0]
	if mut_id == "thickHide":
		chord.assign([220.0, 330.0, 440.0, 554.0])
	elif mut_id == "camo":
		chord.assign([330.0, 494.0, 659.0, 880.0])
	for i in chord.size():
		tone(chord[i], 0.22, "triangle", 0.042, 16.0, float(i) * 0.05)

func wild_spawn(mut_id: String) -> void:
	if mut_id == "thorny":
		noise(0.14, 2100.0, 0.035)
		tone(520.0, 0.14, "triangle", 0.04, 160.0)
	else:
		tone(660.0, 0.09, "sawtooth", 0.036, 280.0)

func mutate() -> void:
	tone(360.0, 0.18, "sine", 0.04, 520.0, 0.0)
	tone(880.0, 0.20, "triangle", 0.036, 180.0, 0.05)

func poison() -> void:
	noise(0.15, 2400.0, 0.04)
	tone(175.0, 0.14, "sawtooth", 0.038, -55.0)

func absorb() -> void:
	if not play_clip("coin", -10.5, 1.12, 0.45, 0.12):
		tone(540.0, 0.10, "sine", 0.04, 240.0)

func discover() -> void:
	if not play_clip("discover", -8.5, 1.0, 0.85, 0.22):
		tone(660.0, 0.10, "triangle", 0.04, 0.0, 0.0)
		tone(880.0, 0.14, "triangle", 0.04, 0.0, 0.08)

func coin() -> void:
	if not play_clip("coin", -8.5, _rng.randf_range(0.96, 1.06), 0.50, 0.14):
		tone(880.0, 0.08, "triangle", 0.04, 200.0)

func win() -> void:
	if not _play_jingle("win", -6.5, 2.4, 0.45):
		evo(2)

func lose() -> void:
	if not _play_jingle("lose", -6.5, 2.0, 0.40):
		tone(220.0, 0.28, "sawtooth", 0.042, -90.0)

func crate_open(is_legendary: bool = false) -> void:
	if is_legendary:
		if not _play_jingle("crate_legendary", -6.0, 2.8, 0.55):
			evo(2)
	else:
		if not _play_jingle("crate_open", -6.0, 1.7, 0.35):
			discover()

func stampede() -> void:
	tone(150.0, 0.28, "sawtooth", 0.055, 55.0, 0.0)
	tone(220.0, 0.32, "sawtooth", 0.05, 40.0, 0.10)

func hurt() -> void:
	tone(145.0, 0.18, "sawtooth", 0.055, -75.0)
	noise(0.10, 300.0, 0.036)

# === Battle Royale distance-friendly SFX ===
func br_ability(animal_k: String, vol_scale: float = 1.0) -> void:
	if muted or vol_scale <= 0.15:
		return
	var now_ms: int = Time.get_ticks_msec()
	if now_ms - _last_br_ms < 120:
		return
	_last_br_ms = now_ms
	match animal_k:
		"lion":
			tone(135.0, 0.28, "sawtooth", 0.06 * vol_scale, 95.0)
			animal_call("lion", 2)
		"tiger":
			tone(360.0, 0.14, "sawtooth", 0.045 * vol_scale, -140.0)
			animal_call("tiger", 2)
		"croc":
			tone(180.0, 0.09, "square", 0.04 * vol_scale, -110.0)
			noise(0.14, 1500.0, 0.03 * vol_scale)
		"sheep":
			tone(520.0, 0.18, "sine", 0.045 * vol_scale, 220.0)
		"deer":
			noise(0.16, 1200.0, 0.038 * vol_scale)
			tone(420.0, 0.11, "triangle", 0.03 * vol_scale, 180.0)
		"elephant":
			tone(86.0, 0.28, "sine", 0.08 * vol_scale, -44.0)
			noise(0.18, 340.0, 0.045 * vol_scale)
		"rhino":
			charge()
		"eagle":
			animal_call("eagle", 2)
			noise(0.18, 1900.0, 0.035 * vol_scale)

func br_dash() -> void:
	if muted:
		return
	noise(0.09, 1300.0, 0.034)
	tone(280.0, 0.08, "sine", 0.028, 190.0)

func br_pickup() -> void:
	coin()

func br_kill() -> void:
	if muted:
		return
	tone(520.0, 0.10, "triangle", 0.05, 160.0)
	tone(780.0, 0.16, "triangle", 0.05, 120.0, 0.06)

func br_zone_tick() -> void:
	if muted:
		return
	tone(160.0, 0.10, "sawtooth", 0.03, -40.0)

# === Polished UI SFX & Master Volume ===
var master_volume: float = 0.9

func set_master_volume(linear_val: float) -> void:
	master_volume = clampf(linear_val, 0.0, 1.0)
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		if master_volume <= 0.001:
			AudioServer.set_bus_mute(bus_idx, true)
		else:
			AudioServer.set_bus_mute(bus_idx, false)
			AudioServer.set_bus_volume_db(bus_idx, linear_to_db(master_volume))

func ui_click() -> void:
	if muted:
		return
	tone(540.0, 0.045, "triangle", 0.026, 90.0)

func ui_confirm() -> void:
	if muted:
		return
	tone(520.0, 0.06, "triangle", 0.032, 110.0)
	tone(780.0, 0.09, "triangle", 0.032, 80.0, 0.045)

func ui_back() -> void:
	if muted:
		return
	tone(420.0, 0.055, "sine", 0.028, -110.0)

func match_found() -> void:
	if muted:
		return
	tone(440.0, 0.10, "triangle", 0.045, 0.0, 0.0)
	tone(554.0, 0.10, "triangle", 0.045, 0.0, 0.08)
	tone(659.0, 0.14, "triangle", 0.050, 0.0, 0.16)
	tone(880.0, 0.22, "triangle", 0.055, 0.0, 0.24)
