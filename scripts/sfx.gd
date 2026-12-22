extends Node

const MIX_RATE: float = 22050.0
const MAX_VOICES: int = 24

var muted: bool = false
var _player: AudioStreamPlayer = null
var _playback: AudioStreamGeneratorPlayback = null
var _voices: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.25
	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.volume_db = -2.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback

func _exit_tree() -> void:
	_voices.clear()
	_playback = null
	if _player != null:
		_player.stop()
		_player.stream = null

func _process(_delta: float) -> void:
	if _playback == null:
		if _player != null:
			_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
		if _playback == null:
			return
	var avail: int = _playback.get_frames_available()
	if avail <= 0:
		return
	var to_fill: int = mini(avail, 1024)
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
				if t < 0.01:
					env = lerpf(0.0001, vol, t / 0.01)
				else:
					var dp: float = clampf((t - 0.01) / maxf(0.001, dur - 0.01), 0.0, 1.0)
					env = vol * pow(0.0001 / maxf(0.0002, vol), dp)
				sample *= env
			else:
				# Bandpass-filtered white noise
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
		var out_s: float = clampf(mix, -0.95, 0.95)
		_playback.push_frame(Vector2(out_s, out_s))

func unlock() -> void:
	if _player != null and not _player.playing:
		_player.play()

func tone(freq: float, dur: float, wave: String = "triangle", vol: float = 0.055, slide: float = 0.0, delay: float = 0.0) -> void:
	if muted:
		return
	if _voices.size() >= MAX_VOICES:
		_voices.remove_at(0)
	var f0: float = maxf(30.0, freq)
	var f1: float = maxf(30.0, freq + slide) if slide != 0.0 else f0
	_voices.append({
		"kind": "tone",
		"wave": wave,
		"f0": f0,
		"f1": f1,
		"dur": maxf(0.015, dur),
		"vol": vol * 2.2,
		"delay": maxf(0.0, delay),
		"t": 0.0,
		"phase": 0.0,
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
		"kind": "noise",
		"dur": maxf(0.02, dur),
		"vol": vol * 2.8,
		"delay": 0.0,
		"t": 0.0,
		"b0": alpha / a0,
		"b2": -alpha / a0,
		"a1": (-2.0 * cos(w0)) / a0,
		"a2": (1.0 - alpha) / a0,
		"x1": 0.0,
		"x2": 0.0,
		"y1": 0.0,
		"y2": 0.0,
	})

func deploy(lane: int) -> void:
	tone(240.0 + float(lane) * 35.0, 0.08, "triangle", 0.055, 65.0)

func swap() -> void:
	noise(0.08, 1500.0, 0.045)
	tone(380.0, 0.06, "sine", 0.035, 160.0)

func warn() -> void:
	tone(520.0, 0.14, "triangle", 0.05, 90.0, 0.0)
	tone(660.0, 0.15, "triangle", 0.045, 0.0, 0.13)

func splash() -> void:
	noise(0.24, 1700.0, 0.055)

func wind() -> void:
	noise(0.32, 420.0, 0.045)

func mud() -> void:
	tone(110.0, 0.16, "sine", 0.06, -45.0)
	noise(0.12, 320.0, 0.04)

func chomp() -> void:
	noise(0.06, 650.0, 0.042)
	tone(160.0, 0.055, "square", 0.025, -50.0)

func charge() -> void:
	tone(190.0, 0.14, "sawtooth", 0.06, -90.0)
	noise(0.11, 480.0, 0.05)

func thud() -> void:
	tone(92.0, 0.16, "sine", 0.09, -42.0)

func hit() -> void:
	tone(190.0 + _rng.randf() * 60.0, 0.05, "triangle", 0.028, -60.0)

func screech() -> void:
	tone(1120.0, 0.16, "sawtooth", 0.04, -680.0)

func evo(stage: int) -> void:
	var notes: Array[float] = []
	if stage >= 2:
		notes.assign([523.0, 659.0, 784.0, 1046.0])
	else:
		notes.assign([440.0, 554.0, 659.0])
	for i in notes.size():
		tone(notes[i], 0.22, "triangle", 0.06, 0.0, float(i) * 0.075)

func mut_tick(prog: float) -> void:
	tone(240.0 + prog * 460.0, 0.07, "sine", 0.045, 70.0)
	tone(480.0 + prog * 680.0, 0.05, "triangle", 0.025, 40.0, 0.02)

func mut_cancel() -> void:
	tone(320.0, 0.18, "sawtooth", 0.045, -180.0)
	noise(0.14, 520.0, 0.035)

func mut_climax(mut_id: String) -> void:
	tone(95.0, 0.34, "sine", 0.11, -59.0)
	var chord: Array[float] = [294.0, 440.0, 587.0, 880.0]
	if mut_id == "thickHide":
		chord.assign([220.0, 330.0, 440.0, 554.0])
	elif mut_id == "camo":
		chord.assign([330.0, 494.0, 659.0, 880.0])
	for i in chord.size():
		tone(chord[i], 0.28, "triangle", 0.055, 18.0, float(i) * 0.055)
	if mut_id == "amphibious":
		noise(0.32, 1900.0, 0.06)
	elif mut_id == "thickHide":
		tone(165.0, 0.36, "square", 0.04, -30.0, 0.04)
	elif mut_id == "camo":
		noise(0.28, 900.0, 0.045)

func wild_spawn(mut_id: String) -> void:
	if mut_id == "thorny":
		noise(0.16, 2200.0, 0.045)
		tone(520.0, 0.16, "triangle", 0.05, 180.0)
	else:
		tone(660.0, 0.1, "sawtooth", 0.045, 320.0)
		tone(990.0, 0.14, "triangle", 0.045, 120.0, 0.07)

func mutate() -> void:
	tone(360.0, 0.22, "sine", 0.05, 620.0, 0.0)
	tone(880.0, 0.24, "triangle", 0.045, 220.0, 0.06)

func poison() -> void:
	noise(0.18, 2600.0, 0.055)
	tone(175.0, 0.16, "sawtooth", 0.05, -60.0)

func absorb() -> void:
	tone(540.0, 0.11, "sine", 0.055, 280.0)

func discover() -> void:
	tone(660.0, 0.1, "triangle", 0.055, 0.0, 0.0)
	tone(880.0, 0.14, "triangle", 0.055, 0.0, 0.08)
	tone(1174.0, 0.22, "sine", 0.06, 0.0, 0.16)

func stampede() -> void:
	tone(150.0, 0.35, "sawtooth", 0.08, 60.0, 0.0)
	tone(220.0, 0.4, "sawtooth", 0.07, 45.0, 0.12)
	tone(330.0, 0.48, "triangle", 0.07, 0.0, 0.24)

func hurt() -> void:
	tone(145.0, 0.22, "sawtooth", 0.075, -80.0)
	noise(0.12, 300.0, 0.05)

func win() -> void:
	var notes: Array[float] = [523.0, 659.0, 784.0, 1046.0]
	for i in notes.size():
		tone(notes[i], 0.24, "triangle", 0.065, 0.0, float(i) * 0.09)
