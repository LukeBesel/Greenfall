class_name FindSounds
extends RefCounted
## [finds] Discovery sounds, registered on the Audio autoload by the last line of
## Audio._generate_all() (FindSounds.register(self)). Struck and plucked things, built with the
## autoload's own modal helpers (_strike, _burst, _mallet, _fit) so they sit with the chime and the
## fanfare; each sound has its own seeded rng (Audio._rng and every other sound stay as they were).
##   find       a hidden treasure picked up: a soft wooden lift and 2-3 rising kalimba notes that
##              end open ("oh, what's this?"), about 0.85 s, four takes on different notes of D major.
##   find_rare  a rare find (a CD, a full set): the Greenfall motif's first notes (5, 8, 7 of D major:
##              A5, D6, C#6) on a soft celesta over a faint warm D-major bloom, 1.6 s, two takes.
##   cd_case    a plastic CD jewel case opening: the latch's tiny click, the hinge, the lid's stop.
##   shelf_set  something set down on a wooden shelf: a soft wooden tock and a tiny settling rattle.
## Peaks sit under the chime's (-9 dBFS); data/sound.json sends find / find_rare to the Jingles bus
## (Reward sounds slider) and cd_case / shelf_set to UI.

const RATE: int = 22050
## D major (Hz), the Greenfall motif's key: 5 - 8 - - - 7 - 6 - 5 - - - 3.
const A4: float = 440.0
const B4: float = 493.88
const D5: float = 587.33
const E5: float = 659.25
const FS5: float = 739.99
const A5: float = 880.0
const B5: float = 987.77
const CS6: float = 1108.73
const D6: float = 1174.66


## Adds every take of every find sound to `a` (the Audio autoload) by name.
static func register(a) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5301
	for notes: Array in [[A4, D5, E5], [B4, E5, FS5], [D5, FS5, B5], [A4, E5]]:
		a._add("find", find(a, r, notes))
	r.seed = 5302
	for take: int in 2:
		a._add("find_rare", find_rare(a, r, take))
	r.seed = 5303
	for take: int in 3:
		a._add("cd_case", cd_case(a, r, take))
	r.seed = 5304
	for take: int in 3:
		a._add("shelf_set", shelf_set(a, r, take))


## A small wooden knock (a lid or a little box lifted off the ground): three soft wood modes over
## 500 Hz under a felt contact, gone in about 60 ms.
static func _wood(a, b: PackedFloat32Array, at: float, f0: float, amp: float, r: RandomNumberGenerator) -> void:
	a._burst(b, at, r.randf_range(1000.0, 1300.0), 0.8, 0.004, 0.45 * amp, r)
	a._strike(b, at, [Vector3(f0, amp, 75.0), Vector3(f0 * 2.43 * r.randf_range(0.99, 1.01), 0.35 * amp, 120.0),
		Vector3(f0 * 3.89 * r.randf_range(0.99, 1.01), 0.12 * amp, 190.0)], 0.004)


## A treasure picked up: a soft wooden lift, then the notes plucked on a kalimba with a fingertip
## tick, each a little louder and a breath later than the last, the last ringing longest.
static func find(a, r: RandomNumberGenerator, notes: Array) -> PackedFloat32Array:
	var b: PackedFloat32Array = a._buf(0.85)
	_wood(a, b, 0.005, r.randf_range(520.0, 640.0), 0.45, r)  # after the 4 ms declick
	var at: float = 0.045
	for k: int in notes.size():
		var last: bool = k == notes.size() - 1
		var f: float = float(notes[k])
		var g: float = 0.7 + 0.3 * float(k) / maxf(1.0, notes.size() - 1)
		a._burst(b, at, f * 3.0, 1.2, 0.0015, 0.22 * g, r)
		a._strike(b, at, a._mallet("kalimba", f, g, 3.0 if last else 5.0, r), 0.0015)
		if last:  # a faint glint an octave up, as a music box tooth has
			a._strike(b, at + 0.002, [Vector3(f * 2.0 * r.randf_range(0.998, 1.002), 0.07, 7.0)], 0.002)
		at += r.randf_range(0.075, 0.09) + 0.015 * k
	return a._fit(b, -12.0, 0.2)


## One celesta note: a felt hammer on a small steel bar over a resonator: nearly all fundamental,
## a faint octave, the bar's own 2.76 and 5.4 modes dying fast, and a soft hammer tick.
static func _celesta(a, b: PackedFloat32Array, at: float, f: float, amp: float, decay: float, r: RandomNumberGenerator) -> void:
	a._burst(b, at, minf(f * 4.0, 6000.0), 1.5, 0.001, 0.12 * amp, r)
	var d: Callable = func() -> float: return r.randf_range(0.997, 1.003)
	a._strike(b, at, [Vector3(f * r.randf_range(0.999, 1.001), amp, decay), Vector3(f * 2.0 * d.call(), 0.09 * amp, decay * 2.0),
		Vector3(f * 2.76 * d.call(), 0.05 * amp, decay * 4.5), Vector3(f * 5.4 * d.call(), 0.025 * amp, decay * 8.0)], 0.0015)


## The rare find: A5, D6, C#6 on the motif's rhythm (slots 0, 2, 6 of 0.12 s), with a faint warm
## bloom of D major under it (felt-mallet notes that swell in over 0.15-0.25 s and fade; no drone).
static func find_rare(a, r: RandomNumberGenerator, take: int) -> PackedFloat32Array:
	var b: PackedFloat32Array = a._buf(1.6)
	var slot: float = 0.12 + 0.008 * take
	var notes: Array = [[A5, 0.0, 0.8, 3.2], [D6, 2.0, 0.9, 3.0], [CS6, 6.0, 1.0, 2.1]]
	for n: Array in notes:
		var at: float = 0.03 + float(n[1]) * slot + r.randf_range(0.0, 0.006)
		_celesta(a, b, at, float(n[0]), float(n[2]), float(n[3]), r)
	var bloom: Array = [293.66, 440.0, 739.99] if take == 0 else [369.99, 587.33, 880.0]
	for k: int in bloom.size():
		var f: float = float(bloom[k]) * r.randf_range(0.999, 1.001)
		var at2: float = 0.02 + 0.03 * k
		a._strike(b, at2, [Vector3(f, 0.11, 1.6), Vector3(f * 2.0 * r.randf_range(0.998, 1.002), 0.025, 3.0)],
			r.randf_range(0.15, 0.25))
	return a._fit(b, -13.5, 0.4)


## A jewel case opening: the latch lets go (a tiny bright plastic click), the hinge turns (a few
## soft stick-slip ticks), the lid stops open (a second, duller click). About 0.25 s.
static func cd_case(a, r: RandomNumberGenerator, take: int) -> PackedFloat32Array:
	var b: PackedFloat32Array = a._buf(0.26)
	var s: float = r.randf_range(0.94, 1.06)
	a._burst(b, 0.004, 4200.0 * s, 1.4, 0.0007, 0.8, r)
	a._strike(b, 0.004, [Vector3(2900.0 * s, 0.35, 320.0), Vector3(4650.0 * s, 0.22, 450.0), Vector3(6900.0 * s, 0.1, 650.0)], 0.0003)
	var t: float = 0.035 + r.randf_range(0.0, 0.01)
	var stop: float = 0.15 + 0.012 * take + r.randf_range(0.0, 0.015)
	while t < stop - 0.02:
		var g: float = r.randf_range(0.5, 1.0) * sin(PI * (t - 0.03) / (stop - 0.03))
		a._burst(b, t, r.randf_range(1700.0, 2600.0), 2.0, 0.0008, g, r)
		t += r.randf_range(0.007, 0.013)
	a._burst(b, stop, 3200.0 * s, 1.2, 0.0009, 0.6, r)
	a._strike(b, stop, [Vector3(2150.0 * s, 0.3, 260.0), Vector3(3700.0 * s, 0.16, 380.0), Vector3(5600.0 * s, 0.06, 560.0)], 0.0004)
	return a._fit(b, -15.0, 0.03)


## Something set down on a wooden shelf: the board's low-mid modes under a soft contact (a 3 ms felt
## onset: it is set, not dropped), then the thing settles: two or three tiny ticks a few tens of ms
## apart, each softer. About 0.25 s.
static func shelf_set(a, r: RandomNumberGenerator, take: int) -> PackedFloat32Array:
	var b: PackedFloat32Array = a._buf(0.26)
	var f0: float = r.randf_range(290.0, 360.0)
	a._burst(b, 0.004, r.randf_range(800.0, 1100.0), 0.7, 0.006, 0.7, r)
	a._strike(b, 0.004, [Vector3(f0, 1.0, 55.0), Vector3(f0 * 2.31 * r.randf_range(0.99, 1.01), 0.45, 85.0),
		Vector3(f0 * 3.74 * r.randf_range(0.99, 1.01), 0.2, 130.0), Vector3(f0 * 5.6 * r.randf_range(0.99, 1.01), 0.08, 200.0)], 0.003)
	var t: float = 0.004 + r.randf_range(0.03, 0.045)
	var g: float = r.randf_range(0.25, 0.35)
	for k: int in 2 + (take % 2):
		var fr: float = r.randf_range(1900.0, 2900.0)
		a._burst(b, t, fr * 1.4, 1.5, 0.0006, g * 0.8, r)
		a._strike(b, t, [Vector3(fr, g, 260.0), Vector3(fr * 2.2, g * 0.4, 380.0)], 0.0004)
		t += r.randf_range(0.022, 0.04) * (1.0 - 0.2 * k)
		g *= r.randf_range(0.45, 0.6)
	return a._fit(b, -13.0, 0.03)
