class_name FaunaSounds
extends RefCounted
## [wild] Synthesized animal sounds, registered on the Audio autoload by name the first time a
## district with animals loads (Audio.override), like the rest of the game's SFX: mew, meow,
## coo, chirp, song (a few robin phrases), quack, gull, frog, seal, flutter (a flock taking
## off) and a seamless cricket bed (crickets_loop(), played by Fauna on its own player).

const RATE: int = 22050
const MusicSynth := preload("res://audio/music_synth.gd")

static var _done: bool = false
static var _crickets: AudioStreamWAV


static func ensure() -> void:
	if _done:
		return
	_done = true
	# [v1menu] The synthesis is pure maths: behind the loading screen it runs on a worker thread
	# (one task, so the rng order and the sounds are unchanged) and the loader keeps animating;
	# the streams are registered on the main thread afterwards. Synchronous without a budget.
	var bufs: Dictionary = {}
	if BuildBudget.active():
		var task: int = WorkerThreadPool.add_task(_synth_all.bind(bufs), false, "fauna sounds")
		while not WorkerThreadPool.is_task_completed(task):
			await BuildBudget.pause("sounds (thread)")
		WorkerThreadPool.wait_for_task_completion(task)
	else:
		_synth_all(bufs)
	for name: String in ["mew", "meow", "coo", "chirp", "song", "quack", "gull", "frog", "seal", "flutter"]:
		Audio.override(name, bufs[name])
	await BuildBudget.check("sounds")


## Every sound's streams, synthesized in the original rng order (name -> Array of AudioStreamWAV).
static func _synth_all(out: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	for i: int in 3 * int(2.4 * RATE):  # [v10snd] the purr's draws: every later take stays as it was checked
		rng.randf()
	out["mew"] = [mew(0.0), mew(0.1), mew(-0.07), mew(0.18)]
	out["meow"] = [meow(0.0), meow(0.12), meow(-0.08)]
	# [v9s] Owner: "the same bird chirp so many times over and over". More takes per call, each
	# its own phrase (length, notes, shape), not one call at a few pitches. Audio.play never plays
	# the same take twice running.
	out["coo"] = [coo(0.0), coo(0.1), coo(-0.06), coo3(rng, 0.04), coo3(rng, -0.1)]
	out["chirp"] = []
	for v: int in 8:
		out["chirp"].append(chirp(rng, v))
	out["song"] = []
	for v: int in 8:
		out["song"].append(song(rng, v))
	out["quack"] = [quack(rng, 0.0), quack(rng, 0.08), quack(rng, -0.06), quack(rng, 0.14)]
	out["gull"] = [gull(0.0), gull(0.1), gull(-0.08), gull(0.05, 2), gull(-0.04, 4)]
	out["frog"] = []
	for v: int in 6:
		out["frog"].append(frog(rng, [0.0, 0.12, -0.1, 0.06, -0.05, 0.18][v], v))
	out["seal"] = [seal(0.0), seal(0.1), seal(-0.1)]
	out["flutter"] = [flutter(rng, 0.8), flutter(rng, 1.0), flutter(rng, 1.3)]
	for name: String in out:
		out[name] = (out[name] as Array).map(func(b: PackedFloat32Array) -> AudioStreamWAV: return wav(b))


static func crickets_loop() -> AudioStreamWAV:
	if _crickets == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		_crickets = wav(crickets(rng), true)
	return _crickets


static func wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n: int = samples.size()
	var fade: int = mini(64, n / 4)
	if not loop:
		for i: int in fade:
			samples[i] *= float(i) / fade
			samples[n - 1 - i] *= float(i) / fade
	var data := PackedByteArray()
	data.resize(n * 2)
	for i: int in n:
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = n
	return w


static func _buf(seconds: float) -> PackedFloat32Array:
	return _zeros(int(seconds * RATE))


## [v10snd] A cat being petted: a small soft "mew", a clear rising-then-falling voiced note with no
## pulsing at all. The purr is gone. Owner, third report: "cats still sound like helicopter". A
## purr is breath noise pulsed about 25 times a second, and noise pulsed 8-45 times a second is
## what a rotor is, however soft or band-limited: recorded in the real mix (--cat-probe
## --audio-capture) every purr put a 25-27 Hz beat of depth 0.2-0.36 on the Ambience bus, 14 dB over
## the bed. tools/check_audio.py passed it because it only failed a chop on a bass-heavy sound.
static func mew(v: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()  # its own draws: the shared order stays as it was
	rng.seed = 8100 + int(v * 1000.0)
	var b := _buf(0.36)
	var ph: float = 0.0
	var nz: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var x: float = t / 0.36
		var f: float = (640.0 + 190.0 * sin(PI * minf(x * 1.5, 1.0)) - 120.0 * x) * (1.0 + v)
		ph += TAU * f / RATE
		nz += (rng.randf_range(-1.0, 1.0) - nz) * 0.1
		b[i] = _cat_sample(ph, f, 900.0 + 700.0 * sin(PI * minf(x * 1.3, 1.0)), nz) * pow(sin(PI * pow(x, 0.8)), 1.5)
	return _norm(b, -21.6)


static func meow(v: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()  # its own draws: the shared order stays as it was
	rng.seed = 8200 + int(v * 1000.0)
	var b := _buf(0.62)
	var ph: float = 0.0
	var nz: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var x: float = t / 0.62
		var f: float = (560.0 + 260.0 * sin(PI * minf(x * 1.3, 1.0)) - 180.0 * x) * (1.0 + v)
		ph += TAU * f / RATE
		nz += (rng.randf_range(-1.0, 1.0) - nz) * 0.1
		b[i] = _cat_sample(ph, f, 800.0 + 900.0 * sin(PI * minf(x * 1.2, 1.0)), nz) * sin(PI * pow(x, 0.7))
	return _norm(b, -18.0)


## [birds] One sample of a cat's voice: eight partials of `f` (phases spread, so no spiky sum)
## shaped by a formant at `fm` that opens from a nasal "m" to an open "a" and closes to "ow", and a
## breath of noise `nz` in the loudness. The mew and meow were near-pure tones.
static func _cat_sample(ph: float, f: float, fm: float, nz: float) -> float:
	var s: float = 0.0
	for h: int in 8:
		var hf: float = f * (h + 1)
		s += (0.3 / (h + 1) + exp(-pow((hf - fm) / 420.0, 2.0))) * sin((h + 1) * ph + PI * h * h / 8.0)
	return s * (1.0 + 1.2 * nz)


## Sets `b`'s peak to `peak_db`, in place.
static func _norm(b: PackedFloat32Array, peak_db: float) -> PackedFloat32Array:
	var pk: float = 0.0
	for x: float in b:
		pk = maxf(pk, absf(x))
	var gain: float = db_to_linear(peak_db) / maxf(pk, 1e-6)
	for i: int in b.size():
		b[i] *= gain
	return b


## [birds] A pigeon's coo note into `b` from `t0`: a round, breathy, low voice. The fundamental
## starts at `f0` and bends by `bend` Hz over the note, a hollow 2nd partial, breath noise around
## the tone, a slow swell and a gentle 6-8 Hz wobble (under the rotor band).
static func _coo_note(b: PackedFloat32Array, rng: RandomNumberGenerator, t0: float, dur: float, f0: float, bend: float, amp: float) -> void:
	var i0: int = int(t0 * RATE)
	var m: int = int(dur * RATE)
	var ph: float = 0.0
	var nz: float = 0.0
	var nz2: float = 0.0
	var wob: float = rng.randf_range(6.0, 8.5)
	for j: int in m:
		var i: int = i0 + j
		if i >= b.size():
			break
		var u: float = float(j) / m
		ph += TAU * (f0 + bend * u) / RATE
		nz += (rng.randf_range(-1.0, 1.0) - nz) * 0.12
		nz2 += (nz - nz2) * 0.12
		var env: float = smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(0.5, 1.0, u)) * (0.88 + 0.12 * sin(TAU * wob * j / RATE))
		var voice: float = sin(ph) + 0.4 * sin(2.0 * ph) + 0.1 * sin(3.0 * ph)
		b[i] += (voice * (1.0 + 1.5 * nz2) + nz2 * 2.0 * sin(2.0 * ph) + nz * 0.2) * env * amp


## [v9s] A three-part coo (the pigeon's longer call), its own rhythm per take.
## [birds] Owner: the game sounded "AI techy". Was a pure 370-420 Hz sine: now a breathy, round
## 440-560 Hz voice heard from a little way off (low-passed, a soft short tail).
static func coo3(rng: RandomNumberGenerator, v: float) -> PackedFloat32Array:
	var parts: Array[Vector2] = []  # start, length
	var t0: float = 0.0
	for k: int in 3:
		var ln: float = rng.randf_range(0.18, 0.32) * (1.5 if k == 2 else 1.0)
		parts.append(Vector2(t0, ln))
		t0 += ln + rng.randf_range(0.06, 0.14)
	var b := _buf(t0)
	for k: int in 3:
		var p: Vector2 = parts[k]
		var f: float = (450.0 + 40.0 * k) * (1.0 + v)
		_coo_note(b, rng, p.x, p.y, f, -f * (0.16 if k == 2 else 0.06), [0.75, 1.0, 0.85][k])
	MusicSynth.highpass(b, 200.0)
	return _distant(b, 2400.0, -22.0, -16.5, 0.2)


static func coo(v: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()  # its own draws: the shared order stays as it was
	rng.seed = 5150 + int(v * 1000.0)
	var b := _buf(1.0)
	var f: float = 470.0 * (1.0 + v)
	_coo_note(b, rng, 0.0, 0.26, f * 0.9, f * 0.12, 0.8)  # a short rising "coo"
	_coo_note(b, rng, 0.33, 0.62, f * 1.04, -f * 0.18, 1.0)  # a long falling "cooo"
	MusicSynth.highpass(b, 200.0)
	return _distant(b, 2400.0, -22.0, -16.5, 0.2)


# --- [birds] Songbirds -----------------------------------------------------------------------------
# Owner: "bird chirping was constant and annoying", the game sounded "AI techy". The calls were pure
# sine / FM whistles at 2.5-7 kHz, right in the ear. A real small bird is fast sweeps with a little
# 2nd and 3rd partial, a flutter in the loudness and a breath of noise, in notes of 15-140 ms with
# tiny gaps, rarely a steady tone; and at a natural distance the air takes the top off and the
# ground and trees add a soft short tail. Measured, not heard: tools/check_audio.py and the dump.

## One songbird syllable added into `b` from `t0`: a sweep from `f0` to `f1` Hz (kind 0 a glide,
## 1 a chevron up to `f1` and back, 2 a buzzy note), weak 2nd and 3rd partials, a flutter of the
## loudness at 55-110 Hz (over the rotor band) and a breath of noise around the tone.
static func _syll(b: PackedFloat32Array, rng: RandomNumberGenerator, t0: float, dur: float, f0: float, f1: float, amp: float, kind: int = 0) -> void:
	var i0: int = int(t0 * RATE)
	var m: int = maxi(int(dur * RATE), 8)
	var ph: float = rng.randf() * TAU
	var h2: float = rng.randf_range(0.08, 0.22)
	var h3: float = rng.randf_range(0.02, 0.07)
	var fl_hz: float = rng.randf_range(55.0, 110.0)
	var fl_d: float = rng.randf_range(0.06, 0.2) if kind != 2 else rng.randf_range(0.45, 0.6)
	var breath: float = rng.randf_range(0.2, 0.4)
	var curve: float = rng.randf_range(0.6, 1.7)  # how the sweep bends
	var atk: float = rng.randf_range(0.08, 0.25)
	var nz: float = 0.0
	for j: int in m:
		var i: int = i0 + j
		if i >= b.size():
			break
		var u: float = float(j) / m
		var f: float = f0 + (f1 - f0) * (sin(PI * pow(u, curve)) if kind == 1 else pow(u, curve))
		if kind == 2:
			f *= 1.0 + 0.03 * sin(TAU * fl_hz * 1.3 * j / RATE)
		ph += TAU * clampf(f, 1500.0, 5600.0) / RATE
		nz += (rng.randf_range(-1.0, 1.0) - nz) * 0.35
		var env: float = smoothstep(0.0, atk, u) * pow(1.0 - u, 0.9)
		var am: float = 1.0 - fl_d * (0.5 + 0.5 * sin(TAU * fl_hz * j / RATE))
		var s: float = sin(ph) + h2 * sin(2.0 * ph) + h3 * sin(3.0 * ph) + breath * nz * sin(ph)
		b[i] += s * env * am * amp


## Appends one song figure (a syllable, or a run of them) at `t` around pitch `c` to `notes`
## ([start, length, from Hz, to Hz, level, kind]); returns when it ends. `type`: 0 a whistled
## down-slur, 1 an up-slur, 2 a chevron, 3 a trill of very short down-sweeps, 4 a buzzy note,
## 5 a chip.
static func _fig(notes: Array, rng: RandomNumberGenerator, t: float, type: int, c: float, amp: float) -> float:
	var d: float = 0.0
	match type:
		0:
			d = rng.randf_range(0.07, 0.14)
			notes.append([t, d, c * 1.15, c * 0.8, amp, 0])
		1:
			d = rng.randf_range(0.05, 0.11)
			notes.append([t, d, c * 0.8, c * 1.2, amp, 0])
		2:
			d = rng.randf_range(0.06, 0.12)
			notes.append([t, d, c * 0.85, c * 1.2, amp, 1])
		3:
			var k: int = rng.randi_range(5, 10)
			var e_s: float = rng.randf_range(0.014, 0.026)
			var g: float = rng.randf_range(0.008, 0.016)
			var drop: float = rng.randf_range(0.0, 0.025)
			for e: int in k:
				var cc: float = c * (1.0 - drop * e)
				notes.append([t + d, e_s, cc * 1.25, cc * 0.85, amp * rng.randf_range(0.75, 1.0), 0])
				d += e_s + (g if e < k - 1 else 0.0)
		4:
			d = rng.randf_range(0.09, 0.16)
			notes.append([t, d, c, c * 0.92, amp * 0.8, 2])
		_:
			d = rng.randf_range(0.018, 0.035)
			notes.append([t, d, c * 1.45, c * 0.9, amp, 0])
	return t + d


## Renders `notes` (see _fig) into a `len_s` buffer and sets it at a distance (see _distant).
static func _render(rng: RandomNumberGenerator, notes: Array, len_s: float, lp_hz: float, wet_db: float, peak_db: float) -> PackedFloat32Array:
	var b := _buf(len_s)
	for nt: Array in notes:
		_syll(b, rng, float(nt[0]), float(nt[1]), float(nt[2]), float(nt[3]), float(nt[4]), int(nt[5]))
	return _distant(b, lp_hz, wet_db, peak_db, 0.25)


## A sparrow's call. [v9s] Eight takes that differ in shape, not only pitch: 1-4 notes, falling,
## rising or a chevron, short or drawn out, some ending in a trill.
## [birds] Notes of 35-130 ms at 2.4-5 kHz (was 60-190 ms pure whistles at 3.4-7.2 kHz), heard
## from a little way off, the peak just under the old one.
static func chirp(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var n: int = [2, 3, 1, 4, 2, 3, 1, 2][v % 8]
	var shape: int = v % 3  # 0 a falling chip, 1 a rising cheep, 2 a chevron
	var note_s: float = rng.randf_range(0.035, 0.08) * (1.6 if n == 1 else 1.0)
	var rest_s: float = rng.randf_range(0.05, 0.12)
	var c: float = rng.randf_range(2700.0, 3900.0)
	var sweep: float = rng.randf_range(0.25, 0.45)
	var notes: Array = []
	var t: float = 0.01
	for k: int in n:
		var cc: float = c * (1.0 + rng.randf_range(-0.06, 0.06) - (0.04 * k if v % 2 == 0 else -0.03 * k))
		var d: float = note_s * rng.randf_range(0.85, 1.15)
		if v >= 5 and k == n - 1:  # ends on a short rattle
			t = _fig(notes, rng, t, 3, cc * 0.95, 0.7)
		else:
			match shape:
				0: notes.append([t, d, cc * (1.0 + sweep), cc * (1.0 - sweep * 0.5), 1.0, 0])
				1: notes.append([t, d, cc * (1.0 - sweep * 0.5), cc * (1.0 + sweep * 0.4), 1.0, 0])
				_: notes.append([t, d, cc * (1.0 - sweep * 0.4), cc * (1.0 + sweep * 0.4), 1.0, 1])
			t += d
		t += rest_s * rng.randf_range(0.8, 1.25)
	return _render(rng, notes, t, 5200.0, -20.0, -20.5)


## A songbird's phrase. [v9s] Eight takes, each its own pitches, tempo and figures, 0.6-1.8 s.
## [birds] Built of syllables, not long whistles: by take, a robin-like motif of slurs said twice,
## a warble of mixed figures, a chaffinch-like run of chips into a falling trill and a flourish, or
## a short phrase with a buzzy note.
static func song(rng: RandomNumberGenerator, v: int) -> PackedFloat32Array:
	var base: float = rng.randf_range(2400.0, 3500.0)
	var notes: Array = []
	var t: float = 0.02
	match v % 4:
		0:  # a motif said twice (or three times), each a little higher or lower
			var motif: Array[int] = []
			for _k: int in rng.randi_range(2, 3):
				motif.append([0, 1, 2][rng.randi_range(0, 2)])
			var pitches: Array[float] = []
			for k: int in motif.size():
				pitches.append(base * rng.randf_range(0.85, 1.3))
			var reps: int = 2 if v % 8 == 0 else 3
			var gap: float = rng.randf_range(0.03, 0.07)
			for r: int in reps:
				var up: float = 1.0 + (0.05 * r if v % 8 == 0 else -0.04 * r)
				for k: int in motif.size():
					t = _fig(notes, rng, t, motif[k], pitches[k] * up, 1.0 - 0.1 * r) + gap
				t += rng.randf_range(0.06, 0.15)
		1:  # a warble: mixed figures, one each
			for _k: int in rng.randi_range(5, 7):
				t = _fig(notes, rng, t, rng.randi_range(0, 5), base * rng.randf_range(0.8, 1.35), rng.randf_range(0.6, 1.0))
				t += rng.randf_range(0.025, 0.09)
		2:  # chips that speed up, a falling trill, a flourish
			var g: float = rng.randf_range(0.08, 0.13)
			for _k: int in rng.randi_range(2, 4):
				t = _fig(notes, rng, t, 5, base * rng.randf_range(1.05, 1.2), 0.7) + g
				g *= 0.75
			t = _fig(notes, rng, t, 3, base * 1.05, 0.9) + rng.randf_range(0.03, 0.06)
			t = _fig(notes, rng, t, [0, 4][(v >> 2) & 1], base * 0.9, 1.0)
		_:  # a short phrase: a slur, then a buzz or a trill
			t = _fig(notes, rng, t, 2, base * rng.randf_range(0.95, 1.2), 1.0) + rng.randf_range(0.04, 0.09)
			t = _fig(notes, rng, t, [4, 3][(v >> 2) & 1], base * rng.randf_range(0.85, 1.05), 0.85) + rng.randf_range(0.04, 0.09)
			t = _fig(notes, rng, t, 0, base * rng.randf_range(0.9, 1.1), 0.9)
	# never longer than 1.8 s
	var keep: Array = []
	for nt: Array in notes:
		if float(nt[0]) + float(nt[1]) <= 1.8:
			keep.append(nt)
	var end_s: float = 0.0
	for nt: Array in keep:
		end_s = maxf(end_s, float(nt[0]) + float(nt[1]))
	return _render(rng, keep, end_s + 0.03, 5500.0, -19.0, -21.0)


## [birds] A call heard across a meadow, not in the ear: the air takes the top off (two poles at
## `lp_hz`), then a soft tail of scattered reflections (sparse taps from `wet_db` down 2.5 dB each,
## darker than the call, smeared by two all-passes), and the take's peak is set to `peak_db`.
## Three passes over the samples: it runs at load for every take.
const _TAP_S: Array[float] = [0.017, 0.037, 0.061, 0.089, 0.127, 0.181]


static func _distant(b: PackedFloat32Array, lp_hz: float, wet_db: float, peak_db: float, tail_s: float) -> PackedFloat32Array:
	var n0: int = b.size()
	var n: int = n0 + int(tail_s * RATE)
	var pad: int = int(_TAP_S[_TAP_S.size() - 1] * RATE) + 1
	var out := _zeros(n)
	var dark := _zeros(n + pad)  # the darker copy the reflections are made of, after `pad` zeros
	var a: float = 1.0 - exp(-TAU * lp_hz / RATE)
	var a2: float = 1.0 - exp(-TAU * lp_hz * 0.5 / RATE)
	var y1: float = 0.0
	var y2: float = 0.0
	var y3: float = 0.0
	for i: int in n0:
		y1 += (b[i] - y1) * a
		y2 += (y1 - y2) * a
		y3 += (y2 - y3) * a2
		out[i] = y2
		dark[pad + i] = y3
	var o: Array[int] = []
	var g: Array[float] = []
	for k: int in 6:
		o.append(pad - int(_TAP_S[k] * RATE))
		g.append(db_to_linear(wet_db - 2.5 * k))
	var o0: int = o[0]
	var o1: int = o[1]
	var o2: int = o[2]
	var o3: int = o[3]
	var o4: int = o[4]
	var o5: int = o[5]
	var g0: float = g[0]
	var g1: float = g[1]
	var g2: float = g[2]
	var g3: float = g[3]
	var g4: float = g[4]
	var g5: float = g[5]
	var d1: int = int(0.0051 * RATE)
	var d2: int = int(0.0137 * RATE)
	var l1 := _zeros(d1)
	var l2 := _zeros(d2)
	var p1: int = 0
	var p2: int = 0
	var pk: float = 0.0
	for i: int in n:
		var x: float = dark[o0 + i] * g0 + dark[o1 + i] * g1 + dark[o2 + i] * g2 + dark[o3 + i] * g3 + dark[o4 + i] * g4 + dark[o5 + i] * g5
		var z: float = l1[p1]
		var w: float = x + 0.6 * z
		l1[p1] = w
		x = z - 0.6 * w
		p1 = p1 + 1 if p1 < d1 - 1 else 0
		z = l2[p2]
		w = x + 0.5 * z
		l2[p2] = w
		x = z - 0.5 * w + out[i]
		p2 = p2 + 1 if p2 < d2 - 1 else 0
		out[i] = x
		pk = maxf(pk, absf(x))
	var gain: float = db_to_linear(peak_db) / maxf(pk, 1e-6)
	var fade: int = maxi(int(minf(0.05, tail_s * 0.5) * RATE), 1)
	for i: int in n:
		out[i] *= gain * minf(float(n - 1 - i) / fade, 1.0)
	return out


static func _zeros(n: int) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(n)
	b.fill(0.0)
	return b


## [birds] A mallard's quack: a nasal voice (band-limited harmonics of 235-265 Hz shaped by two
## formants near 950 and 1800 Hz) with a rough, irregular rasp; was a raw sawtooth (aliasing steps).
static func quack(rng: RandomNumberGenerator, v: float) -> PackedFloat32Array:
	var dur: float = rng.randf_range(0.2, 0.28)
	var b := _buf(dur + 0.01)
	var f0: float = rng.randf_range(235.0, 265.0) * (1.0 + v)
	var fm1: float = rng.randf_range(850.0, 1050.0)
	var fm2: float = rng.randf_range(1650.0, 1950.0)
	var w := PackedFloat32Array()
	for h: int in 14:
		var hf: float = f0 * (h + 1)
		w.append((0.12 + exp(-pow((hf - fm1) / 300.0, 2.0)) + 0.6 * exp(-pow((hf - fm2) / 400.0, 2.0))) / pow(h + 1.0, 0.3))
	var ph: float = 0.0
	var jit: float = 0.0
	var m: int = int(dur * RATE)
	for i: int in m:
		var u: float = float(i) / m
		jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.08
		ph += TAU * f0 * (1.06 - 0.22 * u) * (1.0 + 0.04 * jit) / RATE
		var s: float = 0.0
		for h: int in 14:
			s += w[h] * sin((h + 1) * ph + PI * h * h / 14.0)
		b[i] = s * smoothstep(0.0, 0.07, u) * pow(1.0 - u, 0.6) * (1.0 + 0.8 * jit)
	MusicSynth.highpass(b, 180.0)
	return _distant(b, 4500.0, -24.0, -19.0, 0.15)


## [birds] A gull's cries: "kee-ow", a nasal voice (six partials, the 2nd and 3rd strongest) that
## jumps up and falls away, with a little jitter and shimmer; heard over the water, with a longer
## tail. Was a pure 0.8-1.5 kHz sine glide. 2, 3 or 4 cries, each its own length.
static func gull(v: float, calls: int = 3) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()  # its own draws: the shared order stays as it was
	rng.seed = 6400 + calls * 97 + int(v * 1000.0)
	var cries: Array[Vector2] = []
	var t: float = 0.02
	for k: int in calls:
		var d: float = rng.randf_range(0.2, 0.27) * (1.3 if k == 0 else 1.0)
		cries.append(Vector2(t, d))
		t += d + rng.randf_range(0.07, 0.13)
	var b := _buf(t)
	var w: Array[float] = [0.45, 0.8, 0.6, 0.35, 0.2, 0.1]
	for k: int in calls:
		var c: Vector2 = cries[k]
		var f0: float = rng.randf_range(560.0, 640.0) * (1.0 + v) * (1.0 - 0.04 * k)
		var amp: float = (1.0 - 0.2 * k / maxf(calls - 1, 1)) * rng.randf_range(0.85, 1.0)
		var i0: int = int(c.x * RATE)
		var m: int = int(c.y * RATE)
		var ph: float = 0.0
		var jit: float = 0.0
		for j: int in m:
			var u: float = float(j) / m
			var f: float = f0 * (1.0 + 0.35 * u / 0.2 if u < 0.2 else 1.35 - 0.45 * (u - 0.2) / 0.8)
			jit += (rng.randf_range(-1.0, 1.0) - jit) * 0.03
			ph += TAU * f * (1.0 + 0.1 * jit) / RATE
			var s: float = 0.0
			for h: int in 6:
				s += w[h] * sin((h + 1) * ph + PI * h * h / 6.0)
			b[i0 + j] += s * smoothstep(0.0, 0.08, u) * pow(1.0 - u, 0.7) * amp * (1.0 + 1.5 * jit)
	return _distant(b, 4500.0, -18.0, -25.5, 0.35)


## [v9s] Six takes: pulse rate, length and pitch differ; two of them croak twice.
## [birds] Each pulse is now a short ringing burst (three resonances near 400, 650 and 1100 Hz, as a
## frog's vocal sac), not a sine gated by a sine; softer (peak 4 dB under the old one).
static func frog(rng: RandomNumberGenerator, v: float, take: int = 0) -> PackedFloat32Array:
	var one: float = [0.42, 0.3, 0.5, 0.26, 0.36, 0.45][take % 6]
	var two: bool = take == 3 or take == 5
	var len_s: float = one * (2.0 + 0.25) if two else one
	var rate: float = [32.0, 26.0, 38.0, 30.0, 23.0, 35.0][take % 6]
	var b := _buf(len_s + 0.03)
	var f1: float = rng.randf_range(380.0, 470.0) * (1.0 + v)
	var f2: float = f1 * rng.randf_range(2.4, 2.9)
	var m: int = int(0.024 * RATE)
	var t: float = 0.0
	while t < len_s:
		var tt: float = t if t < one else t - one * 1.25
		if tt >= 0.0 and tt < one:
			var x: float = tt / one
			var a: float = pow(sin(PI * x), 0.7) * rng.randf_range(0.75, 1.0)
			var g: float = 1.0 + 0.12 * sin(PI * x)  # the croak bends up a little in the middle
			var i0: int = int(t * RATE)
			for j: int in m:
				if i0 + j >= b.size():
					break
				var tau: float = float(j) / RATE
				var e: float = (1.0 - exp(-tau / 0.0012)) * exp(-tau / 0.0045)
				b[i0 + j] += (sin(TAU * f1 * g * tau) + 0.35 * sin(TAU * f1 * 1.6 * g * tau) + 0.6 * sin(TAU * f2 * g * tau)) * e * a
		t += rng.randf_range(0.93, 1.07) / rate
	MusicSynth.highpass(b, 160.0, 1)
	return _distant(b, 3200.0, -24.0, -18.0, 0.15)


## [birds] A seal's bark-moan: band-limited partials with a formant near 1 kHz and a breath of
## noise (was a raw sawtooth: aliasing steps), heard from the rocks.
static func seal(v: float) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()  # its own draws: the shared order stays as it was
	rng.seed = 7300 + int(v * 1000.0)
	var b := _buf(0.5)
	var w: Array[float] = [0.5, 0.8, 0.6, 0.4, 0.25, 0.15, 0.08, 0.05]
	var ph: float = 0.0
	var nz: float = 0.0
	for i: int in b.size():
		var x: float = float(i) / b.size()
		nz += (rng.randf_range(-1.0, 1.0) - nz) * 0.1
		ph += TAU * (420.0 - 160.0 * x) * (1.0 + v) * (1.0 + 0.05 * nz) / RATE
		var s: float = 0.0
		for h: int in 8:
			s += w[h] * sin((h + 1) * ph + PI * h * h / 8.0)
		b[i] = s * (1.0 + 1.2 * nz) * sin(PI * pow(x, 0.6))
	MusicSynth.highpass(b, 180.0)
	return _distant(b, 3500.0, -20.0, -24.7, 0.3)


## [birds] A few birds taking off: each wingbeat a soft whump of dark noise (3 ms rise, 10-16 ms
## fall), 3-5 birds each beating 7-14 times a second with its own jitter, slowing and fading as
## they go. No steady beat (the old one was noise under a sine at 9 Hz: a buzz).
static func flutter(rng: RandomNumberGenerator, rate: float) -> PackedFloat32Array:
	var b := _buf(1.0)
	var n: int = b.size()
	var env := _zeros(n)
	for _k: int in rng.randi_range(3, 5):
		var t: float = rng.randf_range(0.0, 0.12)
		var hz: float = rng.randf_range(8.0, 11.0) * rate
		var amp: float = rng.randf_range(0.5, 1.0)
		var fall: float = rng.randf_range(0.010, 0.016)
		while t < 0.9:
			var g: float = amp * (1.0 - smoothstep(0.15, 0.9, t)) * rng.randf_range(0.7, 1.0)
			var i0: int = int(t * RATE)
			for j: int in int(fall * 5.0 * RATE):
				if i0 + j >= n:
					break
				var tau: float = float(j) / RATE
				env[i0 + j] += g * (1.0 - exp(-tau / 0.003)) * exp(-tau / fall)
			t += rng.randf_range(0.85, 1.15) / hz * (1.0 + 0.5 * t)
	var lp: float = 0.0
	var lp2: float = 0.0
	for i: int in n:
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.35
		lp2 += (lp - lp2) * 0.5
		b[i] = lp2 * env[i]
	MusicSynth.highpass(b, 280.0)
	return _distant(b, 4000.0, -26.0, -18.0, 0.12)


## [birds] One cricket chirp from `t0`: 3-5 pulses of an `fc` tone (a faint 2nd partial) at 62-72 a second (well over
## the rotor band), written round the end of the buffer so the loop has no seam.
static func _cricket_chirp(b: PackedFloat32Array, rng: RandomNumberGenerator, t0: float, fc: float, amp: float) -> void:
	var n: int = b.size()
	var pulses: int = rng.randi_range(3, 5)
	var per: float = 1.0 / rng.randf_range(62.0, 72.0)
	var plen: int = int(per * 0.62 * RATE)
	for p: int in pulses:
		var i0: int = int((t0 + p * per) * RATE)
		var a: float = amp * (0.75 + 0.25 * sin(PI * (p + 0.5) / pulses)) * rng.randf_range(0.85, 1.0)
		for j: int in plen:
			var i: int = i0 + j
			var ph: float = TAU * fc * float(i) / RATE
			b[i % n] += (sin(ph) + 0.08 * sin(2.0 * ph)) * pow(sin(PI * float(j) / plen), 2.0) * a


## Twelve seconds of crickets that loop cleanly. [birds] Was three chirpers going without a break
## at one steady rate (4 s): now two to three crickets, each singing in bouts of a few chirps at
## its own slightly uneven rate, then resting a few seconds, so the night has long quiet gaps; 3 dB
## softer at the peak.
static func crickets(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur: float = 12.0
	var b := _buf(dur)
	# carrier Hz, chirp period s, level; then bout length (chirps) and rest (s) ranges
	var voices: Array = [[4400.0, 0.5, 1.0, Vector2i(3, 8), Vector2(2.0, 5.0)],
		[4800.0, 0.42, 0.6, Vector2i(2, 6), Vector2(3.0, 6.0)],
		[4050.0, 0.62, 0.4, Vector2i(2, 4), Vector2(4.0, 8.0)]]
	for vo: Array in voices:
		var start: float = rng.randf_range(0.0, dur)
		var t: float = start
		while t < start + dur - 1.0:
			for _c: int in rng.randi_range(vo[3].x, vo[3].y):
				if t > start + dur - 0.6:
					break
				_cricket_chirp(b, rng, t, float(vo[0]) * rng.randf_range(0.996, 1.004), float(vo[2]) * rng.randf_range(0.6, 1.0))
				t += float(vo[1]) * rng.randf_range(0.88, 1.15)
			t += rng.randf_range(vo[4].x, vo[4].y)
	return _norm(b, -27.0)


# --- [fauna2] Frontier ambience ------------------------------------------------------------------

static var _loops: Dictionary = {}


## Registers the frontier one-shots (ice creaks, heron calls) with Audio.
static func ensure_frontier() -> void:
	if Audio.has_sound("ice_creak"):
		return
	var made: Dictionary = _synth_frontier()
	for name: String in made:
		Audio.override(name, made[name])


## The frontier calls (name -> takes), in the original rng order. Pure maths: worker-safe.
static func _synth_frontier() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6161
	var out: Dictionary = {}
	out["ice_creak"] = [wav(ice_creak(rng, 0.0)), wav(ice_creak(rng, 0.25)), wav(ice_creak(rng, -0.2))]
	out["heron"] = [wav(heron(rng, 0.0)), wav(heron(rng, 0.08)), wav(heron(rng, -0.06))]
	return out


## Seamless ambience beds, made on first use: wind (desert gusts), insects (cicadas and a
## buzz), lapping (water against stones).
static func loop_stream(id: String) -> AudioStreamWAV:
	if not _loops.has(id):
		_loops[id] = _synth_loop(id)
	return _loops[id]


static func _synth_loop(id: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var b := PackedFloat32Array()
	match id:
		"wind": b = wind(rng)
		"insects": b = insects(rng)
		"lapping": b = lapping(rng)
	return wav(b, true)


static var _frontier_busy: bool = false

## [perf] ensure_frontier() and loop_stream() for `ids`, for a caller that can wait frames (a
## frontier hub's FaunaAmbience while the hub builds behind the loader or in play): the synthesis
## runs on a worker (it was 250 ms of one frame on Ochre's first hub), the same calls in the same
## order, so the sounds are the same; they are registered here on the main thread.
static func prepare_frontier_async(ids: Array) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	while _frontier_busy and tree:
		await tree.process_frame  # another hub's ambience is making them: wait for it
	var need_calls: bool = not Audio.has_sound("ice_creak")
	var need: Array = ids.filter(func(id: Variant) -> bool: return not _loops.has(str(id)))
	if not need_calls and need.is_empty():
		return
	if tree == null:
		ensure_frontier()
		for id: Variant in need:
			loop_stream(str(id))
		return
	_frontier_busy = true
	var out: Dictionary = {}
	var task: int = WorkerThreadPool.add_task(func() -> void:
		if need_calls:
			out["_calls"] = _synth_frontier()
		for id: Variant in need:
			out[str(id)] = _synth_loop(str(id)), false, "frontier sounds")
	while not WorkerThreadPool.is_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	_frontier_busy = false
	if out.has("_calls") and not Audio.has_sound("ice_creak"):
		var calls: Dictionary = out["_calls"]
		for name: String in calls:
			Audio.override(name, calls[name])
	for id: Variant in need:
		if not _loops.has(str(id)):
			_loops[str(id)] = out[str(id)]


## Makes a buffer loop seamlessly: its last `fade` seconds are crossfaded into its start and
## then dropped.
static func loopify(b: PackedFloat32Array, fade: float) -> PackedFloat32Array:
	var f: int = int(fade * RATE)
	var n: int = b.size() - f
	var out := PackedFloat32Array()
	out.resize(n)
	for i: int in n:
		out[i] = b[i]
	for i: int in f:
		var k: float = float(i) / f
		out[i] = b[i] * k + b[n + i] * (1.0 - k)
	return out


## Desert wind: low rumbling noise with slow gusts and a faint whistle on the strong ones.
static func wind(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur: float = 9.0
	var b := _buf(dur + 1.5)
	var lp: float = 0.0
	var lp2: float = 0.0
	var bp: float = 0.0
	var bv: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var gust: float = 0.55 + 0.3 * sin(TAU * t / 4.5) + 0.15 * sin(TAU * t / 1.7 + 1.3)
		var n: float = rng.randf_range(-1.0, 1.0)
		var cut: float = 0.02 + 0.05 * gust
		lp += (n - lp) * cut
		lp2 += (lp - lp2) * cut
		# A resonant band (~700 Hz) for the whistle.
		var w: float = TAU * (650.0 + 120.0 * gust) / RATE
		bv += (n - bp) * w * 0.08 - bv * 0.02
		bp += bv * w
		b[i] = lp2 * 0.9 * gust + bp * 0.01 * maxf(gust - 0.7, 0.0)
	MusicSynth.highpass(b, 100.0)  # [v8snd] was 49% under 80 Hz
	return loopify(b, 1.5)


## Insects: a cicada drone (pulsed high buzz, swelling and fading) and a softer second voice.
static func insects(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur: float = 8.0
	var b := _buf(dur)
	for i: int in b.size():
		var t: float = float(i) / RATE
		var swell: float = pow(0.5 + 0.5 * sin(TAU * t / 8.0 - PI * 0.5), 1.5)
		var swell2: float = pow(0.5 + 0.5 * sin(TAU * t / 4.0 + 1.0), 2.0)
		var pulse: float = pow(0.5 + 0.5 * sin(TAU * 110.0 * t), 3.0)
		var pulse2: float = pow(0.5 + 0.5 * sin(TAU * 72.0 * t), 2.0)
		var s: float = sin(TAU * 5200.0 * t) * pulse * swell + sin(TAU * 3800.0 * t) * pulse2 * swell2 * 0.5
		b[i] = s * 0.03 + rng.randf_range(-0.003, 0.003)
	return b


## Water lapping against stones and walls: soft, irregular sloshes with the odd plip.
static func lapping(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var dur: float = 8.0
	var b := _buf(dur + 1.0)
	var lp: float = 0.0
	var lp2: float = 0.0
	var next: float = 0.0
	var env: float = 0.0
	var plips: Array[Vector2] = []
	for k: int in 5:
		plips.append(Vector2(rng.randf_range(0.0, dur), rng.randf_range(900.0, 1600.0)))
	for i: int in b.size():
		var t: float = float(i) / RATE
		if t >= next:
			next = t + rng.randf_range(0.7, 1.8)
			env = rng.randf_range(0.6, 1.0)
		env *= 0.99985
		var n: float = rng.randf_range(-1.0, 1.0)
		lp += (n - lp) * 0.08
		lp2 += (lp - lp2) * 0.08
		var s: float = lp2 * env * 1.6
		for pl: Vector2 in plips:
			var d: float = t - pl.x
			if d >= 0.0 and d < 0.12:
				s += sin(TAU * pl.y * (1.0 + d * 3.0) * d) * exp(-d * 40.0) * 0.08
		b[i] = s
	return loopify(b, 1.0)


## Sea ice under strain: a stick-slip groan that speeds up, then a small crack.
static func ice_creak(rng: RandomNumberGenerator, v: float) -> PackedFloat32Array:
	var b := _buf(1.4)
	var ph: float = 0.0
	var lp: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var x: float = t / 1.4
		var f: float = (90.0 + 60.0 * x + rng.randf_range(-6.0, 6.0)) * (1.0 + v)
		ph += TAU * f / RATE
		var saw: float = fmod(ph / TAU, 1.0) * 2.0 - 1.0
		var slip: float = pow(0.5 + 0.5 * sin(TAU * (14.0 + 30.0 * x) * t), 6.0)
		var crack: float = 0.0
		if x > 0.78 and x < 0.86:
			crack = rng.randf_range(-1.0, 1.0) * exp(-(x - 0.78) * 60.0)
		lp += (saw * slip - lp) * 0.3
		b[i] = (lp * 0.5 + crack * 0.6) * sin(PI * minf(x / 0.9, 1.0)) * 0.22
	return b


## A grey heron's harsh "fraank": a rough low call with a noisy edge.
static func heron(rng: RandomNumberGenerator, v: float) -> PackedFloat32Array:
	var b := _buf(0.55)
	var ph: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var x: float = t / 0.55
		ph += TAU * (330.0 - 90.0 * x) * (1.0 + v) / RATE
		var saw: float = fmod(ph / TAU, 1.0) * 2.0 - 1.0
		var rough: float = 0.65 + 0.35 * sin(TAU * 48.0 * t)
		var s: float = (saw * 0.6 + sin(ph * 3.0) * 0.25 + rng.randf_range(-0.3, 0.3)) * rough
		b[i] = s * sin(PI * pow(x, 0.4)) * 0.1
	return b
