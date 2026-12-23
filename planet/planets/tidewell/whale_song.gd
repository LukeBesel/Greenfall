extends RefCounted
## The whale's voice (whale.gd), made in code: long gliding calls with their echo in the deep, its
## breath, and the water it throws up. Made once on a worker thread, then kept.

const RATE: int = 11025
const SONGS: int = 3
## Each call: [seconds, pause after it, notes as [part of the time, Hz], roughness 0 to 1].
const CALLS: Array = [
	[[1.9, 0.35, [[0.0, 170.0], [0.3, 240.0], [0.75, 330.0], [1.0, 300.0]], 0.05], [1.5, 0.5, [[0.0, 420.0], [0.4, 520.0], [1.0, 260.0]], 0.1], [2.4, 0.0, [[0.0, 150.0], [0.5, 118.0], [1.0, 92.0]], 0.35]],
	[[2.6, 0.4, [[0.0, 210.0], [0.5, 196.0], [0.8, 294.0], [1.0, 392.0]], 0.05], [2.2, 0.0, [[0.0, 392.0], [0.2, 440.0], [0.7, 220.0], [1.0, 165.0]], 0.15]],
	[[0.7, 0.2, [[0.0, 260.0], [1.0, 480.0]], 0.1], [0.7, 0.3, [[0.0, 290.0], [1.0, 560.0]], 0.1], [3.0, 0.0, [[0.0, 330.0], [0.25, 247.0], [0.6, 262.0], [1.0, 110.0]], 0.2]],
]

static var _made: Dictionary = {}
static var _task: int = -1


## Starts making the sounds; cheap to call again.
static func warm() -> void:
	if _task < 0 and _made.is_empty():
		_task = WorkerThreadPool.add_task(_make_all)


## "song0" .. "song2", "blow", "splash", "horn"; null while they are still being made.
static func stream(what: String) -> AudioStreamWAV:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return null
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	if _made.is_empty():
		warm()
	return _made.get(what)


static func _make_all() -> void:
	var out: Dictionary = {}
	for i: int in SONGS:
		out["song%d" % i] = _wav(song(i))
	out["blow"] = _wav(breath())
	out["splash"] = _wav(splash())
	out["horn"] = _wav(horn())
	_made = out


static func song(which: int) -> PackedFloat32Array:
	var calls: Array = CALLS[which]
	var total: float = 2.6  # the echo's tail
	for c: Array in calls:
		total += float(c[0]) + float(c[1])
	var b := PackedFloat32Array()
	b.resize(int(total * RATE))
	var at: int = 0
	for c: Array in calls:
		_call(b, at, float(c[0]), c[2], float(c[3]))
		at += int((float(c[0]) + float(c[1])) * RATE)
	_deep(b)
	return _level(b, 0.8)


static func _call(b: PackedFloat32Array, at: int, secs: float, notes: Array, rough: float) -> void:
	var n: int = int(secs * RATE)
	var turn: float = 0.0
	var k: int = 0
	for i: int in n:
		var t: float = float(i) / n
		while k < notes.size() - 2 and t > float(notes[k + 1][0]):
			k += 1
		var w: float = clampf((t - float(notes[k][0])) / maxf(float(notes[k + 1][0]) - float(notes[k][0]), 0.001), 0.0, 1.0)
		w = w * w * (3.0 - 2.0 * w)
		var secs_in: float = float(i) / RATE
		var hz: float = lerpf(float(notes[k][1]), float(notes[k + 1][1]), w) * (1.0 + 0.012 * sin(secs_in * 32.0) * minf(1.0, secs_in * 2.0))
		turn += TAU * hz / RATE
		var env: float = smoothstep(0.0, 0.16, t) * smoothstep(1.0, 0.72, t)
		var x: float = sin(turn) + 0.42 * sin(turn * 2.0 + 0.4) * (0.5 + 0.5 * sin(secs_in * 5.0)) + 0.2 * sin(turn * 3.0) * w + 0.1 * sin(turn * 4.0)
		x *= 1.0 - rough * (0.5 + 0.5 * sin(secs_in * TAU * 23.0))
		b[at + i] += x * env


## The echo of a wide deep place: a few long delays that lose their top.
static func _deep(b: PackedFloat32Array) -> void:
	var dry: PackedFloat32Array = b.duplicate()
	for d: Array in [[0.113, 0.5, 0.45], [0.271, 0.55, 0.32], [0.437, 0.5, 0.26]]:
		var lag: int = int(float(d[0]) * RATE)
		var wet := PackedFloat32Array()
		wet.resize(b.size())
		var low: float = 0.0
		for i: int in range(lag, b.size()):
			low += ((dry[i - lag] + wet[i - lag] * float(d[1])) - low) * float(d[2])
			wet[i] = low
			b[i] += low * 0.55
	var fade: int = int(0.8 * RATE)
	for i: int in fade:
		b[b.size() - 1 - i] *= float(i) / fade


## A wet burst of air, then the breath in.
static func breath() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var b := PackedFloat32Array()
	b.resize(int(2.3 * RATE))
	var low: float = 0.0
	var high: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var out_: float = smoothstep(0.0, 0.05, t) * exp(-t * 3.4)
		var in_: float = smoothstep(1.15, 1.5, t) * smoothstep(2.25, 1.75, t) * 0.22
		var white: float = rng.randf_range(-1.0, 1.0)
		low += (white - low) * (0.62 if t < 1.1 else 0.3)
		high += (low - high) * 0.09
		b[i] = (low - high) * (out_ * (0.85 + 0.15 * sin(t * 170.0)) + in_)
	return _level(b, 0.75)


static func splash() -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	var b := PackedFloat32Array()
	b.resize(int(3.4 * RATE))
	var low: float = 0.0
	var top: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		var white: float = rng.randf_range(-1.0, 1.0)
		low += (white - low) * lerpf(0.09, 0.03, minf(t, 1.0))
		top += (white - top) * 0.5
		var rain: float = smoothstep(0.25, 0.7, t) * exp(-t * 1.3) * (0.4 + 0.6 * rng.randf())
		b[i] = low * 3.2 * smoothstep(0.0, 0.03, t) * exp(-t * 2.0) + (top - low) * (0.5 * smoothstep(0.0, 0.02, t) * exp(-t * 4.5) + 0.32 * rain)
	return _level(b, 0.85)


## The mail boat's horn: two notes close together, warm and low, with the same echo as the song.
static func horn() -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(3.2 * RATE))
	for i: int in int(1.5 * RATE):
		var t: float = float(i) / RATE
		var env: float = smoothstep(0.0, 0.12, t) * smoothstep(1.5, 1.15, t)
		for hz: float in [131.0, 165.0]:
			for k: int in range(1, 6):
				b[i] += sin(TAU * hz * k * t + 0.3 * k) * env / (k * 1.6)
	_deep(b)
	return _level(b, 0.7)


static func _level(b: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var most: float = 0.0001
	for x: float in b:
		most = maxf(most, absf(x))
	for i: int in b.size():
		b[i] *= peak / most
	return b


static func _wav(b: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i: int in b.size():
		data.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w
