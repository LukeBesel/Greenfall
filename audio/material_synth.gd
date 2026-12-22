class_name MaterialSynth
extends RefCounted
## What each material sounds like when a piece is picked up, knocked loose or lands
## ("mat_metal", "mat_paper", ...), and a heap of junk settling ("pile_slump").
## Played by Audio.pile(), Audio.pile_slump() and Lumi's scoop (autoload/Audio.gd).
## Modal synthesis (a few damped partials per object) and band-passed noise, like the crew's
## sounds (audio/crew_synth.gd, whose helpers these use). Every take of a material is set to the
## same loudness, so no material jumps out. Own seeded rngs: no other sound's draws change.

const RATE: int = 22050
const MATERIALS: Array[String] = ["metal", "plastic", "glass", "paper", "rubber", "wood", "cloth", "electronics", "organic"]
const TAKES: int = 6
const SLUMP_TAKES: int = 4
const PEAK_DB: float = -6.0  # no take peaks above this
const WINDOW_S: float = 0.05  # loudness: the loudest window of this length

## Loudness of the loudest 50 ms, dBFS. The low, dull ones sit a little higher: the ear hears
## less of them at the same level. The bright ones (glass, metal) sit a little lower.
const RMS_DB: Dictionary = {"metal": -22.0, "plastic": -21.0, "glass": -23.0, "paper": -22.0,
	"rubber": -19.0, "wood": -20.0, "cloth": -21.0, "electronics": -22.0, "organic": -21.0}
const SLUMP_RMS_DB: float = -20.0


## Adds every material sound to the Audio autoload (its _add: declick, WAV, takes).
static func register(audio: Node) -> void:
	for m: String in MATERIALS:
		for b: PackedFloat32Array in takes("mat_" + m):
			audio.call("_add", "mat_" + m, b)
	for b: PackedFloat32Array in takes("pile_slump"):
		audio.call("_add", "pile_slump", b)


## The takes of one sound, built fresh (same seed: the same takes every time).
static func takes(sound: String) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	var r := RandomNumberGenerator.new()
	if sound == "pile_slump":
		r.seed = 7400
		for v: int in SLUMP_TAKES:
			out.append(_level(slump(r), SLUMP_RMS_DB, 0.2))
		return out
	var m: String = sound.trim_prefix("mat_")
	if not MATERIALS.has(m):
		return out
	r.seed = 7410 + MATERIALS.find(m)
	for v: int in TAKES:
		out.append(_level(_take(m, r, v), float(RMS_DB[m]), 0.03))
	return out


static func _take(m: String, r: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	match m:
		"metal":  # a can or a bit of scrap: inharmonic modes that ring a moment, one bounce
			var b := _buf(0.3)
			var f: float = r.randf_range(1100.0, 2400.0)
			_hits(b, r, f, [1.0, 1.59, 2.76, 4.1], [1.0, 0.6, 0.35, 0.15], 30.0, 4600.0, 0.3, 2)
			return b
		"plastic":  # an empty tub or bottle: a light hollow clack, damped, with a small rattle
			var b := _buf(0.18)
			var f: float = r.randf_range(620.0, 1050.0)
			_hits(b, r, f, [1.0, 2.31, 3.9], [1.0, 0.45, 0.2], 80.0, 2800.0, 0.5, 2 + v % 2)
			return b
		"glass":  # a bottle against a bottle: high clean modes, two or three quick chinks
			var b := _buf(0.26)
			var f: float = r.randf_range(2300.0, 3300.0)
			_hits(b, r, f, [1.0, 1.52, 2.32, 3.1], [1.0, 0.5, 0.3, 0.12], 36.0, 6200.0, 0.22, 2 + v % 2)
			return b
		"paper":  # paper and cardboard: a dry crisp rustle and a flat flap
			var b := _buf(0.24)
			var at: float = 0.0045
			for k: int in r.randi_range(9, 13):
				var g: float = r.randf_range(0.35, 1.0) * (1.0 - at * 3.0)
				_burst(b, at, r.randf_range(1800.0, 5000.0), 0.8, r.randf_range(0.003, 0.008), 0.7 * g, r)
				at += r.randf_range(0.006, 0.022)
				if at > 0.18:
					break
			_burst(b, 0.0045, r.randf_range(380.0, 560.0), 1.1, 0.016, 1.3, r)
			return b
		"rubber":  # a tyre or a boot: a dull bouncy thud, hardly any contact noise
			var b := _buf(0.24)
			var f: float = r.randf_range(190.0, 260.0)
			for h: int in 2:
				var at: float = 0.0045 + h * r.randf_range(0.07, 0.1)
				var g: float = 1.0 if h == 0 else 0.35
				_strike(b, at, [Vector3(f * (1.0 + 0.12 * h), g, 34.0), Vector3(f * 2.2, 0.35 * g, 60.0),
					Vector3(f * 3.6, 0.1 * g, 90.0)], 0.004)
				_burst(b, at, 800.0, 0.8, 0.008, 0.25 * g, r)
			return b
		"wood":  # a plank or a crate slat: a warm hollow knock
			var b := _buf(0.2)
			var f: float = r.randf_range(380.0, 620.0)
			_hits(b, r, f, [1.0, 2.57, 4.2], [1.0, 0.4, 0.15], 75.0, 1900.0, 0.6, 1 + v % 2)
			return b
		"cloth":  # clothes and bin bags: a soft padded whump and a short crinkle of the bag
			var b := _buf(0.26)
			_burst(b, 0.0045, r.randf_range(260.0, 420.0), 0.7, 0.03, 1.2, r)
			_burst(b, 0.012, r.randf_range(900.0, 1500.0), 0.6, 0.04, 0.45, r)
			var at: float = 0.02
			for k: int in r.randi_range(4, 7):
				_burst(b, at, r.randf_range(2200.0, 4200.0), 1.2, 0.003, r.randf_range(0.08, 0.2), r)
				at += r.randf_range(0.012, 0.03)
			return b
		"electronics":  # a plastic case with a board inside: a clack, then small parts ticking
			var b := _buf(0.24)
			var f: float = r.randf_range(800.0, 1150.0)
			_hits(b, r, f, [1.0, 2.43, 3.6], [1.0, 0.5, 0.25], 90.0, 3400.0, 0.4, 1)
			var at: float = r.randf_range(0.025, 0.04)
			for k: int in r.randi_range(3, 5):
				var t: float = r.randf_range(2600.0, 4800.0)
				var g: float = r.randf_range(0.12, 0.3)
				_strike(b, at, [Vector3(t, g, 130.0), Vector3(t * 1.47, g * 0.4, 190.0)], 0.0005)
				_burst(b, at, 5200.0, 1.4, 0.0012, g * 0.6, r)
				at += r.randf_range(0.014, 0.032)
			return b
		_:  # organic: branches, roots, food scraps: a soft leafy crush with a twig or two
			var b := _buf(0.24)
			_burst(b, 0.0045, r.randf_range(300.0, 480.0), 0.9, 0.022, 0.9, r)
			var at: float = 0.006
			for k: int in r.randi_range(7, 10):
				_burst(b, at, r.randf_range(900.0, 2600.0), 0.9, r.randf_range(0.004, 0.01), r.randf_range(0.2, 0.6), r)
				at += r.randf_range(0.008, 0.02)
				if at > 0.16:
					break
			var tw: float = r.randf_range(1300.0, 2100.0)
			_strike(b, r.randf_range(0.02, 0.07), [Vector3(tw, 0.14, 160.0), Vector3(tw * 1.8, 0.06, 220.0)], 0.0005)
			return b


## `hits` strikes of one small object: a noise contact and its modes, each bounce softer and
## weighing the upper modes differently.
static func _hits(b: PackedFloat32Array, r: RandomNumberGenerator, f: float, ratios: Array, amps: Array,
		decay: float, contact_hz: float, contact: float, hits: int) -> void:
	var at: float = 0.0045
	for h: int in hits:
		var g: float = 1.0 if h == 0 else r.randf_range(0.22, 0.42)
		_burst(b, at, contact_hz * r.randf_range(0.9, 1.1), 1.1, 0.0012, contact * g, r)
		var modes: Array = []
		for k: int in ratios.size():
			var a: float = float(amps[k]) * g * (1.0 if h == 0 or k == 0 else r.randf_range(0.4, 1.4))
			modes.append(Vector3(f * float(ratios[k]) * r.randf_range(0.994, 1.006), a, decay * (1.0 + 0.6 * k)))
		_strike(b, at, modes, 0.0006)
		at += r.randf_range(0.03, 0.06)


## A heap settling: a soft low shift, a mixed rustle that swells and dies, and small pieces
## ticking down into the gaps, further apart as it comes to rest.
static func slump(r: RandomNumberGenerator) -> PackedFloat32Array:
	var b := _buf(1.1)
	_burst(b, 0.0045, r.randf_range(150.0, 210.0), 1.0, 0.09, 1.1, r)
	_burst(b, 0.05, r.randf_range(130.0, 170.0), 1.2, 0.07, 0.6, r)
	var at: float = 0.0045
	var k: int = 0
	while at < 0.6:  # the rustle: many short grains under one falling envelope
		var g: float = (1.0 - at / 0.65) * minf(0.25 + at * 8.0, 1.0)
		_burst(b, at, r.randf_range(500.0, 2200.0), 0.7, 0.018, r.randf_range(0.2, 0.45) * g, r)
		at += r.randf_range(0.014, 0.03)
	at = r.randf_range(0.06, 0.12)
	while at < 0.85:
		var g: float = r.randf_range(0.1, 0.3) * (1.0 - at)
		var f: float = r.randf_range(600.0, 2800.0)
		_strike(b, at, [Vector3(f, g, 70.0), Vector3(f * 2.4, g * 0.3, 120.0)], 0.0008)
		_burst(b, at, f * 1.8, 1.1, 0.002, g * 0.8, r)
		at += r.randf_range(0.03, 0.08) * (1.0 + 0.25 * k)
		k += 1
	return b


## Sets the loudest WINDOW_S to `rms_db`, never peaking above PEAK_DB, and fades the tail.
static func _level(b: PackedFloat32Array, rms_db: float, tail_s: float) -> PackedFloat32Array:
	_fit(b, PEAK_DB, tail_s)
	var loud: float = loudest_rms(b)
	if loud > 0.0:
		var g: float = minf(1.0, db_to_linear(rms_db) / loud)
		for i: int in b.size():
			b[i] *= g
	return b


static func loudest_rms(b: PackedFloat32Array) -> float:
	var n: int = mini(int(WINDOW_S * RATE), b.size())
	if n <= 0:
		return 0.0
	var sum: float = 0.0
	var best: float = 0.0
	for i: int in b.size():
		sum += b[i] * b[i]
		if i >= n:
			sum -= b[i - n] * b[i - n]
		best = maxf(best, sum)
	return sqrt(best / n)


static func _buf(seconds: float) -> PackedFloat32Array:
	return CrewSynth._buf(seconds)


static func _strike(b: PackedFloat32Array, at: float, partials: Array, soft: float) -> void:
	CrewSynth._strike(b, at, partials, soft)


static func _burst(b: PackedFloat32Array, at: float, fc: float, q: float, tau: float, gain: float, r: RandomNumberGenerator) -> void:
	CrewSynth._burst(b, at, fc, q, tau, gain, r)


static func _fit(b: PackedFloat32Array, peak_db: float, tail_s: float) -> PackedFloat32Array:
	return CrewSynth._fit(b, peak_db, tail_s)
