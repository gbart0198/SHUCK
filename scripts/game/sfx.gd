extends Node
## Synthesized one-shots and the two looping stems rendered by tools/score.mjs.

const RATE := 22050
var _cache: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var music: AudioStreamPlayer
var waves: AudioStreamPlayer
var _music_gain := 0.0
var _surf_gain := 0.0

# D major pentatonic, shared with Borrowed Tide. Each fifth stroke resolves the phrase.
const STEPS := [1.0, 1.122462, 1.259921, 1.498307, 2.0]
var _pickup_gap := 0.0
var _duck := 0.0

func pickup(count: int, full: bool) -> void:
	if full:
		play("bucket", -5.0)
	elif _pickup_gap <= 0.0:
		play("pop", -6.0, STEPS[(count - 1) % STEPS.size()])
	_pickup_gap = 0.055

func streak(count: int, tier: bool) -> void:
	if tier:
		play("tier", -5.0)
	else:
		play("perfect", -6.0, STEPS[(count - 1) % STEPS.size()])

## Bake staggered, struck-glass notes once. Each note has a short woody attack,
## a slightly inharmonic overtone and a soft tail; no delayed playback timers.
func _chimes(notes: Array, spacing: float, tail: float) -> AudioStreamWAV:
	var n := int((spacing * (notes.size() - 1) + tail) * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var sample := 0.0
		for j in notes.size():
			var t := float(i) / RATE - spacing * j
			if t < 0.0 or t >= tail:
				continue
			var phase := TAU * float(notes[j]) * t
			var env := minf(1.0, t * 500.0) * exp(-5.5 * t / tail)
			var bell := sin(phase) + 0.29 * sin(phase * 2.013) + 0.14 * sin(phase * 4.07) * exp(-45.0 * t)
			sample += (bell * 0.36 + sin(phase * 0.5) * 0.22 * exp(-33.0 * t)) * env
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	return _wav(data)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music = _loop(preload("res://audio/borrowed_tide.wav"))
	waves = _loop(preload("res://audio/breakers.wav"))
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)
	_build()

func _loop(stream: AudioStreamWAV) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -80.0
	add_child(player)
	if DisplayServer.get_name() != "headless":
		player.play()
	return player

func _process(dt: float) -> void:
	_pickup_gap = maxf(0.0, _pickup_gap - dt)
	_duck = maxf(0.0, _duck - dt * 2.5)
	var working := Game.in_session and Game.empire.phase == "work"
	var target := 0.32 if working else 0.52
	if working and Game.empire.day_left < 15.0:
		target *= 0.25
	if get_tree().paused:
		target *= 0.45
	_music_gain = move_toward(_music_gain, Settings.music * target, dt * 0.32)
	_surf_gain = move_toward(_surf_gain, Settings.surf * (0.29 if working else 0.16), dt * 0.35)
	music.volume_db = linear_to_db(maxf(0.00001, _music_gain * (1.0 - _duck * 0.3)))
	waves.volume_db = linear_to_db(maxf(0.00001, _surf_gain))

func stop_all() -> void:
	music.stop()
	waves.stop()
	for player in _players:
		player.stop()

func play(id: String, volume_db := -6.0, pitch := 1.0) -> void:
	if DisplayServer.get_name() == "headless" or Settings.effects <= 0.0 or not _cache.has(id):
		return
	if id in ["tier", "paid", "bucket", "pearl"]:
		_duck = Settings.effects
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _cache[id]
	p.volume_db = volume_db + linear_to_db(Settings.effects)
	p.pitch_scale = pitch
	p.play()

func _build() -> void:
	_build_gus()
	_cache["tick"] = _tone([880.0], 0.04, 0.25, "sine")
	_cache["tock"] = _tone([1500.0, 2300.0], 0.10, 0.5, "sine", 22.0)
	_cache["click"] = _tone([520.0], 0.05, 0.35, "triangle")
	_cache["crack"] = _noise(0.14, 0.55, 1400.0)
	_cache["plink"] = _tone([1150.0, 1750.0, 2600.0], 0.30, 0.4, "sine", 16.0)
	_cache["thud"] = _tone([110.0, 70.0], 0.28, 0.7, "sine", 9.0)
	_cache["stamp"] = _tone([200.0, 140.0], 0.12, 0.45, "square", 30.0)
	_cache["gull"] = _noise(0.40, 0.4, 900.0)
	_cache["beep"] = _tone([760.0, 760.0], 0.18, 0.35, "square", 4.0)
	_cache["coin"] = _tone([1320.0, 1760.0], 0.22, 0.35, "triangle", 14.0)
	_cache["money"] = _chimes([587.33, 880, 1174.66], 0.052, 0.32)
	_cache["fail"] = _tone([180.0, 120.0], 0.45, 0.4, "saw", 6.0)
	_cache["splash"] = _noise(0.25, 0.4, 2200.0)
	_cache["drill"] = _noise(0.30, 0.25, 3000.0)
	_cache["door"] = _tone([90.0], 0.5, 0.3, "sine", 8.0)
	_cache["pop"] = _chimes([293.66], 0.0, 0.19)
	_cache["bucket"] = _chimes([440, 587.33, 880], 0.065, 0.34)
	_cache["tier"] = _chimes([587.33, 739.99, 880, 1174.66], 0.047, 0.32)
	_cache["paid"] = _chimes([293.66, 440, 587.33, 739.99, 880, 1174.66], 0.076, 0.52)
	_cache["pearl"] = _chimes([880, 1174.66, 1479.98], 0.096, 0.52)
	_cache["stab"] = _noise(0.06, 0.45, 2600.0)
	_cache["perfect"] = _chimes([440], 0.0, 0.41)
	_cache["fanfare"] = _tone([523.0, 659.0, 784.0, 1046.0], 0.7, 0.35, "triangle", 3.5)
	_cache["swing"] = _noise(0.08, 0.2, 900.0)

func _envelope(i: int, n: int, decay: float) -> float:
	var t := float(i) / float(RATE)
	return exp(-t * decay) * minf(1.0, float(i) / 80.0) * minf(1.0, float(n - i - 1) / 160.0)

func _tone(freqs: Array, dur: float, amp: float, wave: String, decay := 10.0) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(RATE)
		var v := 0.0
		for k in freqs.size():
			var f: float = freqs[k] * (1.0 + 0.002 * k)
			match wave:
				"square":
					v += 0.5 * (1.0 if sin(TAU * f * t) >= 0.0 else -1.0)
				"triangle":
					v += 0.6 * (2.0 / PI) * asin(sin(TAU * f * t))
				"saw":
					v += 0.4 * (2.0 * (t * f - floor(t * f + 0.5)))
				_:
					v += sin(TAU * f * t)
		v /= float(freqs.size())
		var s := int(clampf(v * amp * _envelope(i, n, decay), -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, s)
	return _wav(data)

func _noise(dur: float, amp: float, filter_hz: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234567
	var prev := 0.0
	var a := clampf(filter_hz / float(RATE) * TAU, 0.02, 1.0)
	for i in n:
		var raw := rng.randf_range(-1.0, 1.0)
		prev += (raw - prev) * a
		var v := prev * amp * _envelope(i, n, 7.0)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(data)

func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w

# ------------------------------------------------------------------ Old Gus's voice
## A gravelly old voice: a wobbly glottal buzz through two vowel formants, plus breath.
## Each segment: [seconds, pitch from, pitch to, vowel, loudness]. Vowel "h"/"s" = breath only.
const VOWELS := {"a": [720.0, 1150.0], "e": [520.0, 1750.0], "o": [480.0, 820.0], "u": [320.0, 800.0], "m": [260.0, 1000.0], "r": [450.0, 1250.0]}

func _voice(segments: Array, seed := 3) -> AudioStreamWAV:
	var total := 0.0
	for s in segments:
		total += float(s[0])
	var n := int(total * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var phase := 0.0
	var f1 := [0.0, 0.0]
	var f2 := [0.0, 0.0]
	var i := 0
	for s in segments:
		var len := int(float(s[0]) * RATE)
		var v := str(s[3])
		var amp := float(s[4])
		var fm: Array = VOWELS.get(v, [600.0, 1500.0])
		var c1 := _reson(float(fm[0]), 90.0)
		var c2 := _reson(float(fm[1]), 140.0)
		for k in len:
			if i >= n:
				break
			var t := float(k) / maxf(1.0, float(len))
			var f0 := lerpf(float(s[1]), float(s[2]), t) * (1.0 + 0.035 * sin(float(i) / RATE * TAU * 5.5) + rng.randf_range(-0.01, 0.01))
			phase = fmod(phase + f0 / RATE, 1.0)
			var buzz := (1.0 - 2.0 * phase) * 0.6 if v != "h" and v != "s" else 0.0
			if v == "r":
				buzz *= 0.6 + 0.4 * sin(float(i) / RATE * TAU * 26.0)   # a growl
			var breath := rng.randf_range(-1.0, 1.0) * (0.9 if v == "h" or v == "s" else 0.18)
			var x := buzz + breath
			var y1: float = c1[0] * x + c1[1] * f1[0] + c1[2] * f1[1]
			f1[1] = f1[0]
			f1[0] = y1
			var y2: float = c2[0] * x + c2[1] * f2[0] + c2[2] * f2[1]
			f2[1] = f2[0]
			f2[0] = y2
			var out := y1 + y2 * (0.25 if v == "m" else 0.6)
			if v == "s":
				out = y2 * 0.4 + breath * 0.35
			var env := minf(1.0, t * float(len) / (0.018 * RATE)) * minf(1.0, (1.0 - t) * float(len) / (0.05 * RATE))
			buf[i] = out * amp * env
			i += 1
	# every grunt is normalised to the same peak, so a quiet "tsk" is as audible as a "hmph"
	var peak := 0.0001
	for x in buf:
		peak = maxf(peak, absf(x))
	var data := PackedByteArray()
	data.resize(n * 2)
	for k in n:
		data.encode_s16(k * 2, int(clampf(buf[k] / peak * 0.42, -1.0, 1.0) * 32767.0))
	return _wav(data)

## Two-pole resonator coefficients [gain, b1, b2] for a formant at freq with bandwidth bw.
func _reson(freq: float, bw: float) -> Array:
	var r := exp(-PI * bw / RATE)
	return [1.0 - r, 2.0 * r * cos(TAU * freq / RATE), -r * r]

func _build_gus() -> void:
	_cache["gus_hmph"] = _voice([[0.06, 110.0, 110.0, "h", 0.8], [0.2, 118.0, 92.0, "m", 1.3], [0.08, 90.0, 90.0, "s", 0.7]], 11)
	_cache["gus_hmm"] = _voice([[0.22, 104.0, 116.0, "m", 1.2], [0.3, 116.0, 96.0, "m", 1.2]], 12)
	_cache["gus_laugh"] = _voice([[0.04, 150.0, 150.0, "h", 0.9], [0.1, 168.0, 150.0, "e", 1.0], [0.05, 140.0, 140.0, "h", 0.6],
		[0.1, 158.0, 140.0, "e", 0.95], [0.05, 130.0, 130.0, "h", 0.6], [0.14, 150.0, 118.0, "e", 0.9]], 13)
	_cache["gus_bah"] = _voice([[0.03, 90.0, 90.0, "m", 0.9], [0.3, 132.0, 88.0, "a", 1.1], [0.06, 85.0, 85.0, "h", 0.5]], 14)
	_cache["gus_tsk"] = _voice([[0.025, 100.0, 100.0, "s", 1.6], [0.07, 100.0, 100.0, "h", 0.0], [0.025, 100.0, 100.0, "s", 1.4]], 15)
	_cache["gus_grumble"] = _voice([[0.5, 96.0, 84.0, "r", 1.3], [0.2, 90.0, 80.0, "u", 1.0]], 16)