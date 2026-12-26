class_name StorySfx
extends RefCounted
## Extra synthesized sounds for story beats and easter eggs (original, generated at first use).
## Registered into the Audio autoload by name with Audio.override(), so Audio.play("quack") works.

const RATE: int = 22050
## The jukebox's music-box tune: an original little waltz in C (semitones from C5, beats).
const TUNE: Array = [
	[0, 1], [4, 1], [7, 1], [12, 2], [11, 1], [9, 1], [7, 2], [4, 1],
	[5, 1], [9, 1], [12, 1], [14, 2], [12, 1], [11, 1], [7, 3],
	[0, 1], [4, 1], [7, 1], [9, 2], [7, 1], [5, 1], [4, 2], [2, 1],
	[4, 1], [7, 1], [11, 1], [12, 3], [7, 1.5], [12, 4.5],
]

static var _done: bool = false
static var _streams: Dictionary = {}


static func ensure() -> void:
	if _done:
		return
	_done = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	_reg("quack", [_quack(1.0), _quack(1.12), _quack(0.92)])
	_reg("glitch", [_glitch(rng, 0.35), _glitch(rng, 0.5), _glitch(rng, 0.25)])
	for i: int in int(2.4 * FaunaSounds.RATE):  # [v10snd] the old purr's draws, so the takes after it stay as checked
		rng.randf()
	_reg("mew", [FaunaSounds.mew(0.0), FaunaSounds.mew(0.1), FaunaSounds.mew(-0.07)])
	_reg("phone_ring", [_ring()])
	_reg("arcade", [_arcade(0), _arcade(1)])
	_reg("tv_static", [_static(rng)])
	_reg("tine", [_tine()])


static var _box: AudioStreamWAV
static var _box_task: int = -1


## Starts building the (long) music-box tune on a worker thread.
static func prewarm_music_box() -> void:
	if _box == null and _box_task < 0:
		_box_task = WorkerThreadPool.add_task(func() -> void: _box = wav(_music_box()))


static func music_box() -> AudioStreamWAV:
	finish_pending()
	if _box == null:
		_box = wav(_music_box())
	return _box


## [health] Waits for the music-box worker task. WorkerThreadPool keeps a task (and its lambda,
## which holds a reference to this GDScript) until it is waited on; one left over at quit is freed
## after the GDScript language has shut down and crashes the exit (SIGABRT, exit code 134).
## Called from Audio._exit_tree() so every quit path waits before scripting is torn down.
static func finish_pending() -> void:
	if _box_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_box_task)
		_box_task = -1
	if _vision_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_vision_task)
		_vision_task = -1
		_visions.merge(_vision_made, true)
		_vision_made = {}


static func stream(id: String) -> AudioStream:
	ensure()
	return _streams.get(id, null)


static func _reg(id: String, bufs: Array) -> void:
	var list: Array = []
	for b: PackedFloat32Array in bufs:
		list.append(wav(b))
	_streams[id] = list[0]
	if not Audio.has_sound(id):
		Audio.override(id, list)


static func wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	@warning_ignore("integer_division")
	var n: int = mini(int(0.004 * RATE), samples.size() / 2)
	if not loop:
		for i: int in n:
			var g: float = float(i) / n
			samples[i] *= g
			samples[samples.size() - 1 - i] *= g
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## Rubber duck squeeze: a nasal, pitch-bending buzz with a formant-ish second partial.
static func _quack(p: float) -> PackedFloat32Array:
	var b := _buf(0.32)
	var ph: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var f: float = (620.0 + 380.0 * sin(PI * minf(t / 0.3, 1.0)) - 300.0 * t) * p
		ph += TAU * f / RATE
		var saw: float = fmod(ph / TAU, 1.0) * 2.0 - 1.0
		var env: float = minf(t * 60.0, 1.0) * exp(-t * 6.0)
		b[i] = (saw * 0.5 + sin(ph * 2.0) * 0.35 + sin(ph * 3.0) * 0.2) * env * 0.3
	return b


## Digital interference: bit-crushed noise bursts with a falling square tone.
static func _glitch(rng: RandomNumberGenerator, seconds: float) -> PackedFloat32Array:
	var b := _buf(seconds)
	var hold: float = 0.0
	var hold_n: int = 0
	for i: int in b.size():
		var t: float = float(i) / RATE
		if hold_n <= 0:
			hold = rng.randf_range(-1.0, 1.0)
			hold_n = rng.randi_range(4, 40)
		hold_n -= 1
		var sq: float = 1.0 if fmod(t * (880.0 - 1200.0 * t), 1.0) < 0.5 else -1.0
		var gate: float = 1.0 if fmod(t * 23.0, 1.0) < 0.7 else 0.2
		b[i] = (hold * 0.5 + sq * 0.18) * gate * exp(-t * 3.0) * 0.32
	return b


static func _ring() -> PackedFloat32Array:
	var b := _buf(1.4)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var on: float = 1.0 if fmod(t, 0.7) < 0.42 else 0.0
		var trem: float = 0.5 + 0.5 * sin(TAU * 18.0 * t)
		b[i] = (sin(TAU * 1180.0 * t) + sin(TAU * 1420.0 * t)) * on * trem * 0.12
	return b


static func _arcade(v: int) -> PackedFloat32Array:
	var b := _buf(0.9)
	var notes: Array = [523.25, 659.25, 783.99, 1046.5, 1318.5] if v == 0 else [392.0, 523.25, 392.0, 659.25, 783.99]
	var step: float = 0.9 / notes.size()
	for i: int in b.size():
		var t: float = float(i) / RATE
		var k: int = mini(int(t / step), notes.size() - 1)
		var lt: float = fmod(t, step)
		var sq: float = 1.0 if fmod(t * float(notes[k]), 1.0) < 0.5 else -1.0
		b[i] = sq * exp(-lt * 9.0) * 0.12
	return b


static func _static(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(0.8)
	for i: int in b.size():
		var t: float = float(i) / RATE
		b[i] = rng.randf_range(-1.0, 1.0) * (0.6 + 0.4 * sin(TAU * 60.0 * t)) * sin(PI * t / 0.8) * 0.12
	return b


## One note of the music box (C5), for what only knows the start of the tune (story/odd_bales.gd).
static func _tine() -> PackedFloat32Array:
	var b := _buf(0.9)
	for i: int in b.size():
		var t: float = float(i) / RATE
		b[i] = (sin(TAU * 523.25 * t) * exp(-t * 4.0) + 0.3 * sin(TAU * 1046.5 * t) * exp(-t * 7.0) + 0.12 * sin(TAU * 2825.0 * t) * exp(-t * 16.0)) * 0.24
	return b


## Music box: plucked tines (fundamental + inharmonic partials), long decay, gentle tempo.
static func _music_box() -> PackedFloat32Array:
	var beat: float = 0.3
	var total: float = 0.0
	for n: Array in TUNE:
		total += float(n[1]) * beat
	var b := _buf(total + 2.0)
	var start: float = 0.0
	for n: Array in TUNE:
		var f: float = 523.25 * pow(2.0, float(n[0]) / 12.0)
		var s0: int = int(start * RATE)
		var len_s: int = mini(int(1.8 * RATE), b.size() - s0)
		for i: int in len_s:
			var t: float = float(i) / RATE
			var v: float = sin(TAU * f * t) * exp(-t * 3.2)
			v += 0.35 * sin(TAU * f * 2.0 * t) * exp(-t * 6.0)
			v += 0.18 * sin(TAU * f * 5.4 * t) * exp(-t * 14.0)
			v += 0.08 * sin(TAU * f * 8.9 * t) * exp(-t * 30.0)
			b[s0 + i] += v * 0.17
		# A soft lower harmony tine on the downbeats of long notes.
		if float(n[1]) >= 2.0:
			var fl: float = f * 0.5
			for i: int in len_s:
				var t: float = float(i) / RATE
				b[s0 + i] += sin(TAU * fl * t) * exp(-t * 2.5) * 0.08
		start += float(n[1]) * beat
	return b


# --- The visions on the old TVs (story/vision_player.gd) ------------------------------------------
# Long quiet beds, made on a worker thread when Lumi comes near a set, kept for the session.

## What each vision plays: [bed, volume dB, loops].
const VISION_BEDS: Dictionary = {
	"static": [["v_static", -16.0, true]],
	"sea": [["v_deep", -15.0, true], ["v_songs", -12.0, false]],
	"ferns": [["v_insects", 0.0, true], ["v_herd", -6.0, false]],
	"birds": [["v_wind", -2.0, true], ["v_cranes", 0.0, false]],
	"town": [["v_crickets", 2.0, true], ["v_street", 3.0, true], ["v_box", -17.0, false]],
	"leaving": [["v_wind", -2.0, true], ["v_rocket", -10.0, false], ["v_empty", -6.0, false]],
}

## The beds of a vision, a later planet's from its own file (VisionScenes.own_script).
static func vision_beds(kind: String) -> Array:
	var own: GDScript = VisionScenes.own_script(kind)
	return own.BEDS if own else VISION_BEDS.get(kind, [])


static var _visions: Dictionary = {}      # bed -> AudioStreamWAV
static var _vision_made: Dictionary = {}  # filled by the worker, merged when it is done
static var _vision_task: int = -1


## Starts making a vision's sounds; cheap to call again.
static func prewarm_vision(kind: String) -> void:
	if _vision_task >= 0:
		if not WorkerThreadPool.is_task_completed(_vision_task):
			return
		finish_pending()
	var want: Array[String] = []
	for k: String in ["static", kind]:
		for b: Array in vision_beds(k):
			if not _visions.has(b[0]) and not str(b[0]) in want:
				want.append(str(b[0]))
	if want.is_empty():
		return
	var own: GDScript = VisionScenes.own_script(kind)
	_vision_task = WorkerThreadPool.add_task(func() -> void:
		for id: String in want:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(id)
			var made: AudioStreamWAV = own.bed(id, rng) if own else null  # null: one of the shared beds
			_vision_made[id] = made if made else _vision_bed(id))


static func vision_ready(kind: String) -> bool:
	if _vision_task >= 0 and WorkerThreadPool.is_task_completed(_vision_task):
		finish_pending()
	for b: Array in vision_beds(kind):
		if not _visions.has(b[0]):
			return false
	return true


## A bed, or null while it is still being made.
static func vision_bed(id: String) -> AudioStreamWAV:
	return _visions.get(id) as AudioStreamWAV


## A recording of an old TV, looping, when there is one (data/sound_files.json): "tv_hiss" for its
## static, "tv_bed_<scene>" for a vision's background. Null: the made one plays.
static func vision_recording(id: String) -> AudioStream:
	var takes: Array = Audio.streams_of(id)
	if takes.is_empty():
		return null
	var st: AudioStream = takes[0]
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamWAV:
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(st as AudioStreamWAV).loop_end = int(st.get_length() * (st as AudioStreamWAV).mix_rate)
	return st


static func _vision_bed(id: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	match id:
		"v_static": return wav(FaunaSounds.loopify(_v_static(rng), 0.4), true)
		"v_deep": return wav(FaunaSounds.loopify(_v_deep(rng), 1.5), true)
		"v_songs": return wav(_v_songs())
		"v_insects": return FaunaSounds.wav(FaunaSounds.insects(rng), true)
		"v_herd": return wav(_v_herd(rng))
		"v_wind": return FaunaSounds.wav(FaunaSounds.wind(rng), true)
		"v_cranes": return wav(_v_cranes(rng))
		"v_crickets": return FaunaSounds.wav(FaunaSounds.crickets(rng), true)
		"v_street": return wav(FaunaSounds.loopify(_v_street(rng), 1.0), true)
		"v_box": return wav(_music_box())
		"v_rocket": return wav(_v_rocket(rng))
		"v_empty": return wav(_v_empty(rng))
	return wav(_buf(0.1))


## Snow on an old set, with the edge taken off.
static func _v_static(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(2.4)
	var lp: float = 0.0
	var slow: float = 0.0
	for i: int in b.size():
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.32
		slow += (rng.randf_range(-1.0, 1.0) - slow) * 0.0006
		b[i] = lp * (0.55 + 6.0 * slow) * 0.7
	return b


## Under water: a slow pressure, and small bubbles far off.
static func _v_deep(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(9.5)
	var a: float = 0.0
	var c: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.03
		c += (a - c) * 0.03
		b[i] = c * 3.2 * (0.7 + 0.3 * sin(TAU * t / 4.0))
	for k: int in 26:
		var at: int = int(rng.randf_range(0.0, 9.0) * RATE)
		var f: float = rng.randf_range(260.0, 620.0)
		var amp: float = rng.randf_range(0.01, 0.035)
		var ph: float = 0.0
		for i: int in mini(int(0.09 * RATE), b.size() - at):
			var u: float = float(i) / (0.09 * RATE)
			ph += TAU * f * (1.0 + u * 0.9) / RATE
			b[at + i] += sin(ph) * sin(PI * u) * amp
	return b


## Adds one long voiced call, gliding through `path` (Hz), soft at both ends, with an echo.
static func _v_call(b: PackedFloat32Array, at_s: float, dur: float, path: Array, amp: float, bright: float, echo_s: float) -> void:
	var n: int = int(dur * RATE)
	for e: int in 3:
		var start: int = int((at_s + echo_s * e) * RATE)
		var g: float = amp * pow(0.42, e)
		var ph: float = 0.0
		for i: int in n:
			if start + i >= b.size():
				break
			var u: float = float(i) / n
			var x: float = u * (path.size() - 1)
			var k: int = mini(int(x), path.size() - 2)
			var s: float = x - k
			s = s * s * (3.0 - 2.0 * s)
			ph += TAU * lerpf(float(path[k]), float(path[k + 1]), s) * (1.0 + 0.006 * sin(TAU * 4.3 * u * dur)) / RATE
			var v: float = sin(ph) + bright * (0.5 * sin(ph * 2.0) + 0.3 * sin(ph * 3.0) + 0.16 * sin(ph * 4.0))
			b[start + i] += v * pow(sin(PI * u), 1.4) * g


## The giants of the warm sea: long, low and unhurried.
static func _v_songs() -> PackedFloat32Array:
	var b := _buf(20.0)
	_v_call(b, 1.4, 4.2, [96.0, 128.0, 112.0, 84.0], 0.26, 0.35, 0.7)
	_v_call(b, 6.6, 2.6, [188.0, 214.0, 170.0], 0.1, 0.3, 0.8)
	_v_call(b, 9.2, 5.0, [72.0, 88.0, 132.0, 96.0], 0.3, 0.4, 0.75)
	_v_call(b, 15.0, 3.2, [150.0, 126.0, 168.0], 0.13, 0.3, 0.8)
	return b


## Heavy feet on soft ground, and two low calls through the trees.
static func _v_herd(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(20.0)
	var t: float = 0.6
	while t < 19.0:
		var amp: float = rng.randf_range(0.1, 0.26)
		var f: float = rng.randf_range(38.0, 50.0)
		var ph: float = 0.0
		var lp: float = 0.0
		for i: int in int(0.42 * RATE):
			var at: int = int(t * RATE) + i
			if at >= b.size():
				break
			var s: float = float(i) / RATE
			ph += TAU * f * (1.0 + 0.8 * exp(-s * 30.0)) / RATE
			lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.12
			b[at] += (sin(ph) * exp(-s * 11.0) + lp * 0.7 * exp(-s * 16.0)) * minf(s * 120.0, 1.0) * amp
		t += rng.randf_range(0.42, 0.95)
	_v_call(b, 4.2, 2.6, [104.0, 142.0, 118.0], 0.13, 0.9, 0.35)
	_v_call(b, 11.8, 3.0, [88.0, 120.0, 134.0, 96.0], 0.11, 0.9, 0.4)
	return b


## Rolling two-part calls of big birds, near and then far.
static func _v_cranes(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(20.0)
	var t: float = 1.5
	while t < 17.5:
		var far: float = rng.randf_range(0.35, 1.0)
		var base: float = rng.randf_range(430.0, 560.0)
		for k: int in rng.randi_range(2, 4):
			_v_call(b, t, 0.36, [base, base * 1.32, base * 1.26, base * 1.05], 0.075 * far, 0.8, 0.27)
			t += 0.44
		t += rng.randf_range(0.7, 2.2)
	return b


## People at tables down the street: many voices, no words, now and then a laugh.
static func _v_street(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(12.0)
	for v: int in 9:
		var f0: float = rng.randf_range(105.0, 235.0)
		var t: float = rng.randf_range(0.0, 1.5)
		while t < 11.4:
			for w: int in rng.randi_range(3, 9):
				_v_syll(b, t, rng.randf_range(0.09, 0.2), f0 * rng.randf_range(0.88, 1.2), rng.randf_range(420.0, 820.0), rng.randf_range(0.012, 0.03))
				t += rng.randf_range(0.12, 0.25)
			t += rng.randf_range(0.5, 2.2)
	for l: Array in [[2.3, 230.0], [6.1, 310.0], [8.8, 185.0]]:
		for k: int in 5:
			_v_syll(b, float(l[0]) + k * 0.17, 0.11, float(l[1]) * (1.12 - 0.05 * k), 760.0, 0.05 * pow(0.84, k))
	return b


## One voiced syllable: a buzz through a single soft formant.
static func _v_syll(b: PackedFloat32Array, at_s: float, dur: float, f: float, formant: float, amp: float) -> void:
	var at: int = int(at_s * RATE)
	var ph: float = 0.0
	var lo: float = 0.0
	var bp: float = 0.0
	var g: float = TAU * formant / RATE
	for i: int in int(dur * RATE):
		if at + i >= b.size():
			return
		var u: float = float(i) / (dur * RATE)
		ph = fmod(ph + f * (1.0 - 0.1 * u) / RATE, 1.0)
		var x: float = ph * 2.0 - 1.0
		lo += g * bp
		bp += g * (x - lo - 0.45 * bp)
		b[at + i] += (bp * 0.6 + lo * 0.5) * sin(PI * u) * amp


## The last big engine, a long way off: it arrives late, fills the street and goes.
static func _v_rocket(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(17.0)
	var a: float = 0.0
	var c: float = 0.0
	var crk: float = 1.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var env: float = smoothstep(1.7, 5.0, t) * (1.0 - smoothstep(8.0, 16.5, t))
		var n: float = rng.randf_range(-1.0, 1.0)
		a += (n - a) * 0.05
		c += (a - c) * 0.05
		if i % 260 == 0:
			crk = rng.randf_range(0.65, 1.25)
		b[i] = (c * 4.6 + (n * 0.05 + a * 0.5) * crk * smoothstep(3.0, 6.0, t) * 0.5) * env * 0.8
	return b


## After it: a can turning over on the road, paper, nothing else.
static func _v_empty(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(20.0)
	for t0: float in [9.4, 9.9, 10.25, 12.6, 13.0, 15.7, 16.0, 16.5, 18.1]:
		var f: float = rng.randf_range(1500.0, 2100.0)
		var amp: float = rng.randf_range(0.05, 0.13)
		for i: int in int(0.16 * RATE):
			var s: float = float(i) / RATE
			b[int(t0 * RATE) + i] += (sin(TAU * f * s) + 0.6 * sin(TAU * f * 1.53 * s) + 0.4 * sin(TAU * f * 2.31 * s)) * exp(-s * 45.0) * minf(s * 900.0, 1.0) * amp
	for k: int in 7:
		var at: float = 8.0 + k * 1.6 + rng.randf_range(-0.4, 0.4)
		var lp: float = 0.0
		for i: int in int(0.5 * RATE):
			var u: float = float(i) / (0.5 * RATE)
			var n: float = rng.randf_range(-1.0, 1.0)
			lp += (n - lp) * 0.3
			b[int(at * RATE) + i] += (n - lp) * pow(sin(PI * u), 2.0) * 0.045 * (0.5 + 0.5 * sin(u * 60.0))
	return b
