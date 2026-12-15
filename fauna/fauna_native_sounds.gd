class_name FaunaNativeSounds
extends RefCounted
## [wildlife] Verdance's own animals' calls: glasswing_call, skipper_click, mossback_tuck and
## longback_breath (driftbells are silent). Kept apart from fauna/fauna_sounds.gd (the sound track
## owns that file) and registered on Audio the same way (Audio.override), from Fauna.setup.
## data/sound.json puts them on the Ambience bus and caps how often each can sound.
## Measured, not heard: tools/dump_audio.tscn + tools/check_audio.py, tests/test_audio_quality.gd.

const RATE: int = 22050
const MusicSynth := preload("res://audio/music_synth.gd")
const NAMES: Array[String] = ["glasswing_call", "skipper_click", "mossback_tuck", "longback_breath"]

static var _done: bool = false
## [perf] The takes made ahead of time (synth_ahead), waiting for ensure() to register them.
static var _ahead: Dictionary = {}


## [perf] synth_all() alone (pure maths, no Audio calls): run on a worker thread during the load
## (scenes/slice_orbit.gd, beside the crickets), so the first Fauna.setup only registers the takes.
## Made in Fauna.setup it was the 420 ms frame of every first hub switch ("hub frame Fauna": the
## walk into Garden Row or Crane Court froze the game for almost half a second) and of the load.
static func synth_ahead() -> void:
	if _done or not _ahead.is_empty():
		return
	var bufs: Dictionary = {}
	synth_all(bufs)
	_ahead = bufs


static func ensure() -> void:
	if _done or Audio.has_sound("glasswing_call"):
		return
	_done = true
	var bufs: Dictionary = _ahead
	_ahead = {}
	if bufs.is_empty():
		synth_all(bufs)
	for nm: String in NAMES:
		Audio.override(nm, bufs[nm])


## Every take of every call (name -> Array of AudioStreamWAV), on an rng of its own.
static func synth_all(out: Dictionary) -> void:
	var nat := RandomNumberGenerator.new()
	nat.seed = 5151
	out["glasswing_call"] = []
	for v: int in 5:
		out["glasswing_call"].append(glasswing_call(nat, v))
	out["skipper_click"] = []
	for v: int in 6:
		out["skipper_click"].append(skipper_click(nat, v))
	out["mossback_tuck"] = []
	for v: int in 4:
		out["mossback_tuck"].append(mossback_tuck(nat, v))
	out["longback_breath"] = []
	for v: int in 4:
		out["longback_breath"].append(longback_breath(nat, v))
	for nm: String in NAMES:
		out[nm] = (out[nm] as Array).map(func(b: PackedFloat32Array) -> AudioStreamWAV: return FaunaSounds.wav(b))


static func _buf(seconds: float) -> PackedFloat32Array:
	return FaunaSounds._buf(seconds)


# --- [wildlife] Verdance's own animals -----------------------------------------------------------
# Owner's history: rattling wind, a cat that read as a helicopter, too much wind and birds, reward
# sounds too loud, the same chirp over and over. So these are soft, short of bass, never pulsed
# 15-45 times a second, and come in several takes that differ in shape. Driftbells are silent.
# Measured, not heard: tools/dump_audio.tscn + tools/check_audio.py (kind "animal").


## One step of a TPT state-variable filter (stable up to Nyquist). st = [ic1, ic2]; g = tan(PI*fc/RATE),
## k = 1/Q. Returns the band-pass output; st[2] gets the low-pass.
static func _svf(st: PackedFloat32Array, x: float, g: float, k: float) -> float:
	var a1: float = 1.0 / (1.0 + g * (g + k))
	var v3: float = x - st[1]
	var v1: float = a1 * st[0] + g * a1 * v3
	var v2: float = st[1] + g * v1
	st[0] = 2.0 * v1 - st[0]
	st[1] = 2.0 * v2 - st[1]
	st[2] = v2
	return v1


## A glasswing, far overhead: two airy whistled notes that glide (up then down, down twice, up
## twice, level then a long fall, or a dip), breath noise riding each note, highs rolled off by
## distance and two faint open-air reflections. 0.8-1.4 s, peak about -22 dBFS.
static func glasswing_call(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var la: float = rng.randf_range(0.16, 0.28)
	var gap: float = rng.randf_range(0.07, 0.15)
	var lb: float = rng.randf_range(0.32, 0.55) * (1.2 if v == 3 else 1.0)
	var f0: float = rng.randf_range(1450.0, 2050.0)
	# per note: start and end as a share of f0
	var shapes: Array = [[0.92, 1.1, 1.12, 0.86], [1.12, 1.0, 1.02, 0.84], [0.9, 1.0, 1.0, 1.16], [1.0, 1.0, 1.08, 0.78], [1.08, 0.94, 0.96, 0.9]]
	var sh: Array = shapes[v % 5]
	var vib: float = rng.randf_range(3.5, 5.5)
	var tail: float = 0.32
	var b := _buf(la + gap + lb + tail)
	var ph: float = rng.randf() * TAU
	var st := PackedFloat32Array([0.0, 0.0, 0.0])
	var lp: float = 0.0
	var g: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var env: float = 0.0
		var f: float = f0
		var u: float = 0.0
		if t < la:
			u = t / la
			env = pow(sin(PI * u), 1.4)
			f = f0 * lerpf(float(sh[0]), float(sh[1]), smoothstep(0.0, 1.0, u))
		elif t >= la + gap and t < la + gap + lb:
			u = (t - la - gap) / lb
			env = pow(sin(PI * pow(u, 0.7)), 1.6)
			var w: float = smoothstep(0.0, 1.0, u)
			f = f0 * lerpf(float(sh[2]), float(sh[3]), w)
			if v == 4:  # a dip and a lift
				f *= 1.0 - 0.07 * sin(PI * u)
		f *= 1.0 + 0.012 * sin(TAU * vib * t)
		ph += TAU * f / RATE
		var tone: float = sin(ph) + 0.12 * sin(2.0 * ph)
		if i % 32 == 0:  # the glide is slow: the band's coefficient every 1.5 ms
			g = tan(PI * minf(f, 9000.0) / RATE)
		var air: float = _svf(st, rng.randf_range(-1.0, 1.0), g, 0.35)
		var s: float = (tone * 0.62 + air * 1.1) * env
		lp += (s - lp) * 0.55  # distance: the top end rolled off (~4 kHz)
		b[i] = lp
	# open air: two faint late reflections
	for d: Vector2 in [Vector2(0.095, 0.16), Vector2(0.19, 0.08)]:
		var n: int = int(d.x * RATE)
		for i: int in range(b.size() - 1, n - 1, -1):
			b[i] += b[i - n] * d.y
	var pk: float = 0.0
	for x: float in b:
		pk = maxf(pk, absf(x))
	var gain: float = 0.08 / maxf(pk, 1e-6)
	for i: int in b.size():
		b[i] *= gain
	return b


## Sand skipper feet: a few tiny dry ticks, in little runs with stops between (never an even
## rate), each a damped high ring with a soft 1 ms onset (a tick, not a click), over a whisper
## of sand. 0.2-0.9 s, peak about -30 dBFS.
static func skipper_click(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var hits: Array[Vector3] = []  # time, pitch, level
	var t0: float = 0.01
	var runs: int = [2, 1, 3, 2, 1, 2][v % 6]
	for r: int in runs:
		var steps: int = rng.randi_range(2, 4 if runs < 3 else 3)
		for k: int in steps:
			hits.append(Vector3(t0, rng.randf_range(2600.0, 5200.0) * (0.85 if v % 2 == 1 else 1.0), rng.randf_range(0.45, 1.0)))
			t0 += rng.randf_range(0.045, 0.1)  # mostly under 15 steps a second: a patter, never a buzz
		t0 += rng.randf_range(0.08, 0.16)
	var b := _buf(t0 + 0.04)
	var on: int = int(0.0012 * RATE)
	var st := PackedFloat32Array([0.0, 0.0, 0.0])
	var g: float = tan(PI * 3800.0 / RATE)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var s: float = 0.0
		var near: float = 0.0
		for h: Vector3 in hits:
			var d: float = t - h.x
			if d < 0.0 or d > 0.02:
				continue
			var a: float = minf(d * RATE / maxf(on, 1), 1.0)
			s += sin(TAU * h.y * d) * exp(-d / 0.004) * a * h.z
			near = maxf(near, exp(-d / 0.008) * h.z)
		var sand: float = _svf(st, rng.randf_range(-1.0, 1.0), g, 1.2) * near * 0.35
		b[i] = (s + sand) * 0.045
	return b


## A mossback tucking into its shell: a muffled hollow "tock" (two damped shell modes, a quick
## pitch drop, rolled-off highs), now and then a softer second settle, and a little breath before
## or after. 0.55-0.8 s, peak about -21 dBFS.
static func mossback_tuck(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var breath_first: bool = v % 2 == 0
	var dur: float = rng.randf_range(0.55, 0.8)
	var b := _buf(dur)
	var tk: float = rng.randf_range(0.16, 0.24) if breath_first else 0.02
	var f1: float = rng.randf_range(360.0, 500.0)
	var r2: float = rng.randf_range(2.3, 2.8)
	var settle: float = rng.randf_range(0.06, 0.1) if v >= 2 else -1.0
	var br0: float = 0.0 if breath_first else tk + rng.randf_range(0.06, 0.12)
	var br_len: float = rng.randf_range(0.26, 0.4)
	var br_f: float = rng.randf_range(650.0, 1000.0)
	var st := PackedFloat32Array([0.0, 0.0, 0.0])
	var st2 := PackedFloat32Array([0.0, 0.0, 0.0])
	var g: float = tan(PI * br_f / RATE)
	var g2: float = tan(PI * 2400.0 / RATE)
	var lp: float = 0.0
	var on: float = 0.0012
	for i: int in b.size():
		var t: float = float(i) / RATE
		var s: float = 0.0
		for kk: int in 2:
			var d: float = t - tk - (settle if kk == 1 else 0.0)
			if d < 0.0 or (kk == 1 and settle < 0.0):
				continue
			var lv: float = 1.0 if kk == 0 else 0.45
			var drop: float = 1.0 + 0.16 * exp(-d / 0.005)
			var a: float = minf(d / on, 1.0)
			s += lv * a * (sin(TAU * f1 * drop * d) * exp(-d / 0.03) + 0.4 * sin(TAU * f1 * r2 * drop * d) * exp(-d / 0.011))
			s += lv * a * rng.randf_range(-1.0, 1.0) * exp(-d / 0.003) * 0.25
		var bu: float = (t - br0) / br_len
		var br: float = 0.0
		if bu > 0.0 and bu < 1.0:
			var n: float = rng.randf_range(-1.0, 1.0)
			br = (_svf(st, n, g, 1.1) + 0.3 * _svf(st2, n, g2, 1.4)) * pow(sin(PI * pow(bu, 0.6)), 2.0) * 0.56
		lp += (s + br - lp) * 0.45  # muffled
		b[i] = lp
	var pk: float = 0.0
	for x: float in b:
		pk = maxf(pk, absf(x))
	var gain: float = 0.09 / maxf(pk, 1e-6)
	for i: int in b.size():
		b[i] *= gain
	return b


const BREATH_BODY := Vector2(230.0, 290.0)  # low-pass corner where the breath starts (Hz)
const BREATH_MIX := Vector3(1.4, 0.4, 0.03)  # body, hoo, mist


## A longback surfacing far out: a long, soft exhale through spray. Noise only (no tone, no pulse):
## a low body band that sinks as the breath runs out, a breathy middle and a fine mist hiss, an even
## swell with no beat in it, high-passed at 95 Hz so the depth lives over 80 Hz. Some takes end with
## a short quiet in-breath. 2.4-3.4 s, peak about -19 dBFS.
static func longback_breath(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var ex: float = rng.randf_range(1.9, 2.7)
	var inhale: bool = v % 2 == 1
	var in_at: float = ex + rng.randf_range(0.18, 0.3)
	var in_len: float = rng.randf_range(0.45, 0.6)
	var dur: float = (in_at + in_len if inhale else ex) + 0.15
	var b := _buf(dur)
	var body_hi: float = rng.randf_range(BREATH_BODY.x, BREATH_BODY.y)
	var body_lo: float = body_hi * rng.randf_range(0.6, 0.72)
	var hoo_f: float = rng.randf_range(380.0, 470.0)
	var att: float = rng.randf_range(0.12, 0.22)
	var sw: float = rng.randf_range(0.6, 1.1)  # one slow swell in the breath (about 1 Hz)
	# Three state-variable filters, written out (this is the longest sound): body low-pass (k 1.1),
	# hoo band-pass (k 0.5), mist band-pass at 2.6 kHz (k 1.4). ic = the integrators' states.
	var bi1: float = 0.0
	var bi2: float = 0.0
	var hi1: float = 0.0
	var hi2: float = 0.0
	var mi1: float = 0.0
	var mi2: float = 0.0
	var gm: float = tan(PI * 2600.0 / RATE)
	var am: float = 1.0 / (1.0 + gm * (gm + 1.4))
	var gb: float = 0.0
	var ab: float = 0.0
	var gh: float = 0.0
	var ah: float = 0.0
	var mist_lp: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var x: float = t / ex
		if i % 64 == 0:  # the bands sink slowly: their coefficients every 3 ms
			var xx: float = minf(x, 1.0)
			gb = tan(PI * lerpf(body_hi, body_lo, xx) / RATE)
			ab = 1.0 / (1.0 + gb * (gb + 1.1))
			gh = tan(PI * hoo_f * (1.0 - 0.15 * xx) / RATE)
			ah = 1.0 / (1.0 + gh * (gh + 0.5))
		var n: float = rng.randf_range(-1.0, 1.0)
		var v3: float = n - bi2
		var v1: float = ab * (bi1 + gb * v3)
		var body: float = bi2 + gb * v1  # low-pass: the deep part
		bi1 = 2.0 * v1 - bi1
		bi2 = 2.0 * body - bi2
		v3 = n - hi2
		var hoo: float = ah * (hi1 + gh * v3)  # band-pass: a hollow "hoo"
		hi2 = 2.0 * (hi2 + gh * hoo) - hi2
		hi1 = 2.0 * hoo - hi1
		v3 = n - mi2
		var mist: float = am * (mi1 + gm * v3)
		mi2 = 2.0 * (mi2 + gm * mist) - mi2
		mi1 = 2.0 * mist - mi1
		mist_lp += (mist - mist_lp) * 0.5
		var e: float = 0.0
		if t < ex:
			e = smoothstep(0.0, att, t) * pow(1.0 - x, 1.3) * (0.88 + 0.12 * sin(TAU * sw * t))
		var s: float = (body * BREATH_MIX.x + hoo * BREATH_MIX.y) * e + mist_lp * BREATH_MIX.z * e * smoothstep(0.0, 0.35, t)
		if inhale:
			var iu: float = (t - in_at) / in_len
			if iu > 0.0 and iu < 1.0:
				s += (hoo * 0.5 + mist_lp * 0.06) * pow(sin(PI * iu), 2.0) * 0.3
		b[i] = s
	MusicSynth.highpass(b, 95.0, 3, RATE)
	var pk: float = 0.0
	for y: float in b:
		pk = maxf(pk, absf(y))
	var gain: float = 0.11 / maxf(pk, 1e-6)
	for i: int in b.size():
		b[i] *= gain
	return b
