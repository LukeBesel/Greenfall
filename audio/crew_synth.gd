class_name CrewSynth
extends RefCounted
## The crew's own sounds (audio/crew_sounds.gd), for the robot kinds whose work the shared sounds
## do not fit. Every robot used to sound the same: a Scoopie, a Multibot and a Skimmer took a piece
## with Lumi's own scoop clink, a Haul Bug loaded and tipped with the baler's clunk and the cube's
## thud. Now each kind has a small character of its own (crew_sounds.gd VOICES picks the sound and
## the pitch range per kind); these are the timbres the shared set had none of:
##   crew_pick  a Scoopie's small plastic hopper taking a light piece (a dry, short knock and a
##              rattle: lighter and drier than Lumi's tin chest, the highest of the crew)
##   crew_net   a Skimmer's net arm coming out of the lake (a soft lift of water, drops falling
##              back: noise, no tone that glides, so nothing chirps)
##   crew_bed   a bale set on a Haul Bug's steel bed (a padded thump, the bed's low ring, a small
##              second bounce on the springs)
##   crew_tip   a Haul Bug tipping at the bin (the latch, the bales sliding off the bed, landing)
##   crew_roll  a Haul Bug driving past close by (tyres on dirt and grit, a faint geared motor,
##              swelling and fading as it passes; played at most once in 30-60 s, near only)
## Modal synthesis (a few damped partials per object) and band-passed noise, as the work sounds in
## autoload/Audio.gd. Static, 22050 Hz, each sound with its own seeded rng: nothing here changes
## the draws of any other sound. Audio._generate_all() registers them with one line.

const RATE: int = 22050


## Adds every crew sound to the Audio autoload (its _add: declick, WAV, takes).
static func register(audio: Node) -> void:
	for nm: String in ["crew_pick", "crew_net", "crew_bed", "crew_tip", "crew_roll"]:
		for b: PackedFloat32Array in takes(nm):
			audio.call("_add", nm, b)


## The takes of one crew sound, built fresh (same seed: the same takes every time).
static func takes(sound: String) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	var r := RandomNumberGenerator.new()
	match sound:
		"crew_pick":
			r.seed = 6101
			for v: int in 6:
				out.append(pick(r, v))
		"crew_net":
			r.seed = 6102
			for v: int in 5:
				out.append(net(r, v))
		"crew_bed":
			r.seed = 6103
			for v: int in 4:
				out.append(bed(r, v))
		"crew_tip":
			r.seed = 6104
			for v: int in 4:
				out.append(tip(r, v))
		"crew_roll":
			r.seed = 6105
			for v: int in 3:
				out.append(roll(r, v))
	return out


## Scoopie: a light piece into a small hard plastic hopper with a thin metal lip. The cup's
## modes start at 1.35-1.75 kHz and die in 30-50 ms (plastic is damped), so it is a dry, light
## knock, not a ring; most takes have a smaller rattle as the piece settles; half touch the lip.
static func pick(r: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := _buf(0.16)
	var f0: float = r.randf_range(1350.0, 1750.0)
	var hits: int = 1 if v in [1, 4] else 2
	for h: int in hits:
		var at: float = 0.0045 + (0.0 if h == 0 else r.randf_range(0.03, 0.06))
		var g: float = 1.0 if h == 0 else r.randf_range(0.3, 0.45)
		_burst(b, at, r.randf_range(3800.0, 5200.0), 1.2, 0.001, 0.3 * g, r)
		var modes: Array = []
		var ratios: Array = [1.0, 1.62, 2.41, 3.3]
		var amps: Array = [1.0, 0.6, 0.35, 0.15]
		for k: int in ratios.size():
			var a: float = float(amps[k]) * g * (1.0 if h == 0 else r.randf_range(0.5, 1.3))
			modes.append(Vector3(f0 * float(ratios[k]) * r.randf_range(0.995, 1.005), a, 85.0 * (1.0 + 0.6 * k)))
		_strike(b, at, modes, 0.0005)
	if v % 2 == 0:  # the thin metal lip
		var fl: float = r.randf_range(3000.0, 3800.0)
		_strike(b, 0.0055, [Vector3(fl, 0.22, 95.0), Vector3(fl * 2.4, 0.07, 150.0)], 0.0004)
	return _fit(b, -9.0, 0.03)


## Skimmer: the net comes up out of the water and drips. A soft lift of water (noise in a band
## that opens from 500 Hz to 1.4 kHz and fades), then a few drops falling back: each a short
## band-passed tick with a very damped little resonance (a bubble that does not get to sing).
static func net(r: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := _buf(0.5)
	var lo: float = 0.0
	var bp: float = 0.0
	var o: float = 0.0
	var top: float = r.randf_range(1200.0, 1500.0)
	for i: int in int(0.24 * RATE):
		var t: float = float(i) / RATE
		var fc: float = lerpf(500.0, top, smoothstep(0.0, 0.12, t))
		var fq: float = 2.0 * sin(PI * fc / RATE)
		var hi: float = r.randf_range(-1.0, 1.0) - lo - 1.3 * bp
		bp += fq * hi
		lo += fq * bp
		o += (bp - o) * 0.4  # a gentle low-pass: water, not hiss
		b[i] += o * smoothstep(0.0, 0.035, t) * exp(-maxf(0.0, t - 0.035) * 14.0) * 0.5
	var drops: int = 4 + v % 3
	for k: int in drops:
		var at: float = r.randf_range(0.07, 0.42)
		var g: float = r.randf_range(0.15, 0.35) * (1.0 - 0.5 * at)
		_burst(b, at, r.randf_range(1800.0, 3200.0), 2.5, 0.003, g, r)
		_strike(b, at, [Vector3(r.randf_range(900.0, 1400.0), g * 0.35, 120.0)], 0.0008)
	return _fit(b, -10.0, 0.05)


## Haul Bug: a pressed bale set on the steel bed. A padded body (170-210 Hz modes under an 8 ms
## felt onset) with the straw and dirt of the bale, the bed's low ring (sheet steel, soft, gone
## in a quarter second) and a small second bounce as the bed settles on its springs.
static func bed(r: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := _buf(0.36)
	var f: float = r.randf_range(170.0, 210.0)
	_strike(b, 0.0045, [Vector3(f, 1.0, 30.0), Vector3(f * 1.58, 0.5, 45.0), Vector3(f * 2.3, 0.28, 70.0)], 0.008)
	_burst(b, 0.0045, r.randf_range(600.0, 900.0), 0.7, 0.015, 0.7, r)
	var fb: float = r.randf_range(380.0, 450.0)
	_strike(b, 0.006, [Vector3(fb, 0.22, 16.0), Vector3(fb * 1.73, 0.16, 22.0), Vector3(fb * 2.85, 0.09, 30.0), Vector3(fb * 4.1, 0.04, 40.0)], 0.002)
	var at2: float = r.randf_range(0.06, 0.09)
	var g2: float = r.randf_range(0.25, 0.35) * (1.2 if v == 3 else 1.0)
	_strike(b, at2, [Vector3(f * 1.04, g2, 34.0), Vector3(f * 1.62, g2 * 0.4, 50.0)], 0.006)
	_burst(b, at2, r.randf_range(600.0, 900.0), 0.7, 0.01, 0.3 * g2, r)
	return _fit(b, -8.0, 0.06)


## Haul Bug: tipping at the bin. The latch knocks open, the bales slide off the steel bed (a
## band of noise that falls a little as they go, no flutter in it), and land in the bin: a padded
## thud and a second, smaller one.
static func tip(r: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var b := _buf(0.9)
	var fl: float = r.randf_range(780.0, 900.0)
	_burst(b, 0.0045, r.randf_range(2200.0, 2800.0), 1.0, 0.0015, 0.3, r)
	_strike(b, 0.0045, [Vector3(fl, 0.5, 60.0), Vector3(fl * 2.3, 0.2, 90.0), Vector3(fl * 3.9, 0.08, 130.0)], 0.001)
	var s0: float = r.randf_range(0.06, 0.1)
	var s1: float = r.randf_range(0.38, 0.46)
	var lo: float = 0.0
	var bp: float = 0.0
	var o: float = 0.0
	for i: int in range(int(s0 * RATE), int((s1 + 0.06) * RATE)):
		var t: float = float(i) / RATE
		var u: float = clampf((t - s0) / (s1 - s0), 0.0, 1.0)
		var fc: float = lerpf(950.0, 650.0, u)
		var fq: float = 2.0 * sin(PI * fc / RATE)
		var hi: float = r.randf_range(-1.0, 1.0) - lo - 0.9 * bp
		bp += fq * hi
		lo += fq * bp
		o += (bp - o) * 0.35
		var env: float = smoothstep(s0, s0 + 0.06, t) * (1.0 - smoothstep(s1 - 0.04, s1 + 0.06, t))
		b[i] += o * env * 0.2
	var land: float = s1 + r.randf_range(0.02, 0.05)
	for k: int in 2:
		var at: float = land + (0.0 if k == 0 else r.randf_range(0.07, 0.12))
		var g: float = 1.0 if k == 0 else 0.6
		var f: float = r.randf_range(200.0, 250.0)
		_strike(b, at, [Vector3(f, g, 35.0), Vector3(f * 1.62, 0.5 * g, 52.0), Vector3(f * 2.35, 0.3 * g, 80.0)], 0.006)
		_burst(b, at, r.randf_range(700.0, 1000.0), 0.7, 0.014, 0.85 * g, r)
	if v == 2:  # a loose piece on the bed
		_strike(b, s1 * 0.6, [Vector3(r.randf_range(1300.0, 1700.0), 0.12, 70.0)], 0.0008)
	return _fit(b, -8.0, 0.05)


## Haul Bug: driving past close by. Tyres on dirt (a soft low-mid band of noise) and grit popping
## under them (sparse short ticks at random, no steady rate), a faint geared whir with a slight
## fall in pitch as it passes, all swelling to the moment it is nearest and fading after.
static func roll(r: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var dur: float = 1.8
	var b := _buf(dur)
	var tc: float = r.randf_range(0.75, 0.95)  # nearest
	var w: float = r.randf_range(0.3, 0.4)
	var fm: float = r.randf_range(230.0, 270.0)  # motor
	var lo: float = 0.0
	var bp: float = 0.0
	var o1: float = 0.0
	var o2: float = 0.0
	var ph: float = 0.0
	var fc: float = r.randf_range(380.0, 480.0)
	var fq: float = 2.0 * sin(PI * fc / RATE)
	var env := PackedFloat32Array()
	env.resize(b.size())
	for i: int in b.size():
		var t: float = float(i) / RATE
		var x: float = (t - tc) / w
		var e: float = 1.0 / (1.0 + x * x) * smoothstep(0.0, 0.2, t)
		env[i] = e
		var hi: float = r.randf_range(-1.0, 1.0) - lo - 1.25 * bp
		bp += fq * hi
		lo += fq * bp
		o1 += (bp - o1) * 0.3
		o2 += (o1 - o2) * 0.3
		var dop: float = 1.0 + 0.03 * (-atan(x) / (PI * 0.5))  # a little higher coming, lower going
		ph += TAU * fm * dop / RATE
		var motor: float = (sin(ph) * 0.5 + sin(ph * 2.0) * 0.3 + sin(ph * 3.0) * 0.12) * 0.035
		b[i] = (o2 * 0.6 + motor) * e
	var n_grit: int = 14 + 4 * v
	for k: int in n_grit:
		var at: float = r.randf_range(0.1, dur - 0.3)
		var e: float = env[int(at * RATE)]
		_burst(b, at, r.randf_range(1400.0, 2600.0), 1.6, 0.0015, r.randf_range(0.05, 0.14) * e, r)
	return _fit(b, -14.0, 0.25)


static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## Damped partials from `at`: Vector3(Hz, amplitude, decay per second); soft: a raised-cosine onset.
static func _strike(b: PackedFloat32Array, at: float, partials: Array, soft: float = 0.001) -> void:
	var s0: int = int(at * RATE)
	var na: int = maxi(1, int(soft * RATE))
	for p: Vector3 in partials:
		if p.x <= 0.0 or p.x >= RATE * 0.45 or p.y <= 0.0:
			continue
		var wv: float = TAU * p.x / RATE
		var k: float = exp(-p.z / RATE)
		var n: int = mini(b.size() - s0, int(log(p.y / 0.00005) / p.z * RATE) + 1)
		var amp: float = p.y
		for j: int in n:
			var on: float = 1.0 if j >= na else 0.5 - 0.5 * cos(PI * float(j) / na)
			b[s0 + j] += sin(wv * j) * amp * on
			amp *= k


## A band-passed noise burst (centre fc Hz, quality q, decay time constant tau s) from `at`.
static func _burst(b: PackedFloat32Array, at: float, fc: float, q: float, tau: float, gain: float, r: RandomNumberGenerator) -> void:
	var w0: float = TAU * minf(fc, RATE * 0.45) / RATE
	var alpha: float = sin(w0) / (2.0 * q)
	var c0: float = alpha / (1.0 + alpha)
	var d1: float = -2.0 * cos(w0) / (1.0 + alpha)
	var d2: float = (1.0 - alpha) / (1.0 + alpha)
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	var k: float = exp(-1.0 / (tau * RATE))
	var env: float = gain
	var rise: float = maxf(1.0, 0.0004 * RATE)
	var s0: int = int(at * RATE)
	var i: int = s0
	while i < b.size() and env > gain * 0.0001:
		var x: float = r.randf_range(-1.0, 1.0)
		var y: float = c0 * (x - x2) - d1 * y1 - d2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		b[i] += y * env * minf(float(i - s0) / rise, 1.0)
		env *= k
		i += 1


## Peak to `peak_db` dBFS (every take at one level) and a raised-cosine fade over the last tail_s.
static func _fit(b: PackedFloat32Array, peak_db: float, tail_s: float = 0.0) -> PackedFloat32Array:
	var nt: int = mini(int(tail_s * RATE), b.size())
	for i: int in nt:
		b[b.size() - nt + i] *= 0.5 + 0.5 * cos(PI * float(i) / nt)
	var pk: float = 0.0
	for x: float in b:
		pk = maxf(pk, absf(x))
	if pk > 0.0:
		var g: float = db_to_linear(peak_db) / pk
		for i: int in b.size():
			b[i] *= g
	return b
