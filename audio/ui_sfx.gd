class_name UISfx
extends RefCounted
## [menus] The interface's own sounds: one quiet family of soft felt clicks and small muted notes for
## the menus (title, pause, settings, save / load). Synthesised here at startup like the game's other
## built-in sounds (no files). Play one with `UISfx.play(&"confirm")`.
##
## Kinds: focus (the focus moved), confirm, back (cancel, Esc, B), tab (switch tab), tick (a slider
## step), on / off (a toggle), open / close (a panel), error (blocked: a soft padded thud).
##
## They play on the UI bus, so the Interface slider (Settings.ui_volume) sets their level, and they
## keep playing while the game is paused (Audio's pause only holds the world's buses).
##
## Owner (Lucas): reward sounds too loud, repeated chirps annoying. So every kind peaks 14 dB or
## more under the old menu "click" (-11 dBFS, played 4-8 dB down; PEAK_DB, measured by
## tools/check_audio.py after tools/dump_audio.tscn, which writes them as sfx_ui_<kind>_<take>), the
## quiet kinds (focus, tick) 22 dB or more; each kind has TAKES takes
## (never the same one twice running) and every play gets a little pitch and level spread. Rate
## limits run on real time (pause and time scale don't change them): a play sooner than GAP_MS after
## the last one of its kind is dropped (focus every 60 ms at most, a slider tick every 45 ms); a long
## quick run of one kind (holding the d-pad, dragging a slider) comes a little softer and slows to a
## patter under 9 a second (RUN_GAP_MS); and one gesture makes one sound (YIELD_TO: opening a panel
## grabs focus, a Back button closes its panel: one sound, not two).

const RATE: int = 22050
const TAKES: int = 3
const BUS: StringName = &"UI"
const VOICES: int = 6
## Audio's registry lists the takes under this prefix ("ui_focus", ...), for the dump tool.
const REG: String = "ui_"
const KINDS: Array[StringName] = [&"focus", &"confirm", &"back", &"tab", &"tick", &"on", &"off", &"open", &"close", &"error"]
## Designed peak of each kind's takes in dBFS (+-0.5 dB per take), as written and as played at
## 0 dB, before the UI bus. The old "click" peaks at -11..-13 dBFS and menus play it at -4..-8 dB.
const PEAK_DB: Dictionary = {
	&"focus": -34.0, &"tick": -36.0, &"confirm": -26.0, &"back": -27.5, &"tab": -29.0,
	&"on": -27.5, &"off": -29.0, &"open": -29.0, &"close": -30.5, &"error": -26.0,
}
## Shortest time between two plays of one kind (real ms): a play that comes sooner is dropped.
const GAP_MS: Dictionary = {
	&"focus": 60, &"tick": 45, &"confirm": 50, &"back": 50, &"tab": 50, &"on": 50, &"off": 50,
	&"open": 80, &"close": 80, &"error": 150,
}
## One gesture, one sound: a kind is not heard within YIELD_MS after a kind it lists here (a panel
## that opens grabs focus and may set its sliders; a Back or Resume button closes its panel; a button
## opens a panel). So a menu can wire both the button and the panel and still play one sound.
const YIELD_TO: Dictionary = {
	&"focus": [&"confirm", &"back", &"tab", &"on", &"off", &"open", &"close", &"error"],
	&"tick": [&"confirm", &"back", &"tab", &"on", &"off", &"open", &"close", &"error"],
	&"open": [&"confirm", &"back"],
	&"close": [&"confirm", &"back"],
}
const YIELD_MS: int = 100
## Per play: pitch +-share and level +-dB at random.
const PITCH_SPREAD: float = 0.025
const GAIN_SPREAD_DB: float = 0.8
## A play within SOFTEN_MS of the last one of its kind continues a run (holding the d-pad, dragging
## a slider): it comes SOFTEN_DB softer per repeat, at most SOFTEN_MAX_DB, and from the RUN_AFTER-th
## repeat on the gap widens to RUN_GAP_MS. A key's auto-repeat (25-33 a second) would otherwise keep
## a 15-22 a second click train going, a steady 15-45 Hz beat (a rotor, tools/check_audio.py); at
## RUN_GAP_MS it is a slow patter (under 9 a second).
const SOFTEN_MS: int = 260
const SOFTEN_DB: float = 0.6
const SOFTEN_MAX_DB: float = 4.0
const RUN_AFTER: int = 3
const RUN_GAP_MS: int = 115

## Tests: a fixed clock (ms) in place of the real one while >= 0.
static var clock_ms: int = -1
## kind -> [plays, drops] since reset() (tests, the dev log).
static var counts: Dictionary = {}

static var _streams: Dictionary = {}  # kind -> Array of AudioStreamWAV
static var _players: Array[AudioStreamPlayer] = []
static var _next: int = 0
static var _last_ms: Dictionary = {}  # kind -> clock of its last play
static var _run: Dictionary = {}  # kind -> repeats in the current quick run
static var _last_take: Dictionary = {}
static var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


# --- Playing -----------------------------------------------------------------------

## Plays interface sound `kind` (see KINDS). `pitch` multiplies the pitch (e.g. a slider can pass
## 0.95..1.05 by its value), `volume_db` is added. Returns false when the rate limit dropped it.
static func play(kind: StringName, pitch: float = 1.0, volume_db: float = 0.0) -> bool:
	if not GAP_MS.has(kind):
		push_warning("UISfx: no interface sound '%s'" % kind)
		return false
	var now: int = now_ms()
	var last: int = int(_last_ms.get(kind, -1000000))
	var gap: int = int(GAP_MS[kind])
	if now - last < SOFTEN_MS and int(_run.get(kind, 0)) >= RUN_AFTER:
		gap = maxi(gap, RUN_GAP_MS)
	if now - last < gap or _yields(kind, now):
		_count(kind, 1)
		_log("dropped", kind, null)
		return false
	var p: AudioStreamPlayer = _player()
	if p == null:
		return false
	var list: Array = streams(kind)
	var run: int = int(_run.get(kind, 0)) + 1 if now - last < SOFTEN_MS else 0
	_run[kind] = run
	_last_ms[kind] = now
	p.stream = list[_pick(kind, list.size())]
	p.pitch_scale = clampf(pitch, 0.5, 2.0) * (1.0 + _rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD))
	p.volume_db = volume_db + _rng.randf_range(-GAIN_SPREAD_DB, GAIN_SPREAD_DB) - minf(SOFTEN_DB * run, SOFTEN_MAX_DB)
	p.play()
	_count(kind, 0)
	_log("played", kind, p)
	return true


static func has_kind(kind: StringName) -> bool:
	return GAP_MS.has(kind)


## The takes of `kind` (built on first use).
static func streams(kind: StringName) -> Array:
	ensure()
	return _streams.get(kind, [])


## The voice that played last (tests).
static func last_player() -> AudioStreamPlayer:
	if _players.size() != VOICES:
		return null
	return _players[(_next + VOICES - 1) % VOICES]


static func now_ms() -> int:
	return clock_ms if clock_ms >= 0 else Time.get_ticks_msec()


## Forgets the rate-limit clocks and counts (tests).
static func reset() -> void:
	_last_ms.clear()
	_run.clear()
	counts.clear()


## Builds every take once.
static func ensure() -> void:
	if not _streams.is_empty():
		return
	for k: StringName in KINDS:
		var list: Array = []
		for v: int in TAKES:
			list.append(_take(k, v))
		_streams[k] = list


## Audio (autoload/Audio.gd) calls this at startup: builds the takes and lists them in its registry
## as "ui_<kind>", so tools/dump_audio.tscn writes them for tools/check_audio.py. Play them with
## UISfx.play(), not Audio.play() (that one would put them on the SFX bus, with no rate limit).
static func register(audio: Node) -> void:
	ensure()
	for k: StringName in KINDS:
		audio.call("override", REG + String(k), _streams[k])


static func _yields(kind: StringName, now: int) -> bool:
	for other: StringName in YIELD_TO.get(kind, []):
		if now - int(_last_ms.get(other, -1000000)) < YIELD_MS:
			return true
	return false


static func _count(kind: StringName, i: int) -> void:
	var c: Array = counts.get(kind, [0, 0])
	c[i] = int(c[i]) + 1
	counts[kind] = c


## Never the same take twice running.
static func _pick(kind: StringName, n: int) -> int:
	if n <= 1:
		return 0
	var last: int = int(_last_take.get(kind, -1))
	var k: int = _rng.randi() % (n - 1 if last >= 0 else n)
	if last >= 0 and k >= last:
		k += 1
	_last_take[kind] = k
	return k


## A free voice (else the oldest), on the UI bus, under the Audio autoload: it runs while the tree
## is paused, and Audio's --sound-log leaves its stream-less pool players to the played() reports.
static func _player() -> AudioStreamPlayer:
	if _players.size() != VOICES or not is_instance_valid(_players[0]) or not _players[0].is_inside_tree():
		if not _make_players():
			return null
	for i: int in VOICES:
		var p: AudioStreamPlayer = _players[(_next + i) % VOICES]
		if not p.playing:
			_next = (_next + i + 1) % VOICES
			return p
	var q: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % VOICES
	return q


static func _make_players() -> bool:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return false
	var host: Node = tree.root.get_node_or_null(^"Audio")
	if host == null or not host.is_node_ready():
		host = tree.root
	for old: AudioStreamPlayer in _players:
		if is_instance_valid(old):
			old.queue_free()
	_players.clear()
	_next = 0
	for i: int in VOICES:
		var p := AudioStreamPlayer.new()
		p.name = "UISfx%d" % i
		p.bus = BUS
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(p)
		_players.append(p)
	return _players[0].is_inside_tree()


static func _log(what: String, kind: StringName, p: AudioStreamPlayer) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var audio: Node = tree.root.get_node_or_null(^"Audio") if tree != null and tree.root != null else null
	var sl: Variant = audio.get("sound_log") if audio != null else null
	if sl == null or not is_instance_valid(sl):
		return
	if what == "dropped":
		(sl as Object).call("dropped", REG + String(kind))
	else:
		(sl as Object).call("played", REG + String(kind), String(BUS), p.volume_db, p.stream.get_length() / p.pitch_scale,
			str(p.stream.get_instance_id()), p.pitch_scale)


# --- Synthesis ---------------------------------------------------------------------
# One family: a felt-damped click (a short burst of band-passed noise), the small body resonance
# of a key or switch (a damped sine), small muted notes (a damped sine with a soft attack and a
# faint octave), and for panels a soft breath of noise through a sliding band-pass. Notes come from
# D major, the menu score's key. Every take: a high-pass (no rumble, no DC) and a low-pass (muted,
# never bright), the tail trimmed at -40 dB under its peak, levelled to its PEAK_DB (_finish).

static func _take(kind: StringName, v: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 + 101 * KINDS.find(kind) + 7 * v
	var d: float = 1.0 + rng.randf_range(-0.03, 0.03)  # each take's body a little apart
	var n: float = 1.0 + (d - 1.0) * 0.25  # and its note a hair apart
	var b := PackedFloat32Array()
	var hp: float = 300.0
	var lp: float = 6000.0
	match kind:
		&"focus":  # a fingertip on a felt key: barely there
			b.resize(int(0.04 * RATE))
			b = _felt(b, 0.0, 2600.0 * d, 1.1, 0.0022, 1.0, rng)
			b = _mode(b, 0.0004, 1600.0 * d, 0.006, 0.4)
			hp = 450.0
			lp = 5500.0
		&"tick":  # one detent: the smallest, driest click
			b.resize(int(0.03 * RATE))
			b = _felt(b, 0.0, 3300.0 * d, 1.4, 0.0013, 1.0, rng)
			b = _mode(b, 0.0003, 2200.0 * d, 0.0035, 0.35)
			hp = 700.0
			lp = 7000.0
		&"confirm":  # a key pressed home, a small muted E5 under it
			b.resize(int(0.18 * RATE))
			b = _felt(b, 0.0, 2200.0 * d, 1.0, 0.0028, 1.0, rng)
			b = _mode(b, 0.0005, 1150.0 * d, 0.008, 0.45)
			b = _mode(b, 0.003, 659.26 * n, 0.036, 0.6, 0.003, 0.0, 0.05, [[2.0, 0.12, 0.5]])
			hp = 200.0
			lp = 4800.0
		&"back":  # the same key, lighter and lower; its B4 settles a touch down
			b.resize(int(0.15 * RATE))
			b = _felt(b, 0.0, 1800.0 * d, 1.0, 0.0026, 0.85, rng)
			b = _mode(b, 0.0005, 900.0 * d, 0.007, 0.45)
			b = _mode(b, 0.003, 493.88 * n, 0.03, 0.6, 0.003, -0.035, 0.06, [[2.0, 0.1, 0.5]])
			hp = 180.0
			lp = 4000.0
		&"tab":  # a slide switch moving one notch: two small detents, a breath of felt between
			b.resize(int(0.07 * RATE))
			b = _felt(b, 0.0, 2400.0 * d, 1.1, 0.0022, 1.0, rng)
			b = _swish(b, 0.002, 0.03, 1300.0 * d, 2100.0 * d, 0.9, 0.14, 0.3, rng)
			b = _felt(b, 0.027, 2900.0 * d, 1.2, 0.0018, 0.6, rng)
			b = _mode(b, 0.0005, 1250.0 * d, 0.006, 0.35)
			b = _mode(b, 0.0275, 1500.0 * d, 0.005, 0.2)
			hp = 350.0
			lp = 6000.0
		&"on":  # a small rocker switch going on: a firm click, a faint F#5
			b.resize(int(0.14 * RATE))
			b = _felt(b, 0.0, 2600.0 * d, 1.1, 0.0024, 1.0, rng)
			b = _mode(b, 0.0005, 1450.0 * d, 0.007, 0.5)
			b = _mode(b, 0.003, 739.99 * n, 0.028, 0.42, 0.003, 0.0, 0.05, [[2.0, 0.1, 0.5]])
			hp = 250.0
			lp = 5200.0
		&"off":  # the same switch going off: duller, a lower C#5
			b.resize(int(0.125 * RATE))
			b = _felt(b, 0.0, 1900.0 * d, 1.0, 0.0024, 0.9, rng)
			b = _mode(b, 0.0005, 1000.0 * d, 0.007, 0.5)
			b = _mode(b, 0.003, 554.37 * n, 0.025, 0.38, 0.003, 0.0, 0.05, [[2.0, 0.08, 0.5]])
			hp = 220.0
			lp = 4300.0
		&"open":  # a panel sliding open: a soft rising breath, a muted A4 as it settles
			b.resize(int(0.26 * RATE))
			b = _swish(b, 0.0, 0.11, 650.0 * d, 2000.0 * d, 1.1, 0.5, 0.5, rng)
			b = _mode(b, 0.03, 440.0 * n, 0.045, 0.45, 0.012, 0.0, 0.05, [[2.0, 0.12, 0.5], [3.0, 0.04, 0.35]])
			b = _felt(b, 0.085, 1800.0 * d, 1.0, 0.002, 0.22, rng)
			hp = 220.0
			lp = 4200.0
		&"close":  # the panel sliding shut: a falling breath, a low muted F#4, a soft latch
			b.resize(int(0.24 * RATE))
			b = _swish(b, 0.0, 0.09, 1900.0 * d, 600.0 * d, 1.1, 0.45, 0.3, rng)
			b = _mode(b, 0.05, 369.99 * n, 0.038, 0.42, 0.006, 0.0, 0.05, [[2.0, 0.1, 0.5]])
			b = _felt(b, 0.06, 1500.0 * d, 1.0, 0.0025, 0.35, rng)
			hp = 200.0
			lp = 3800.0
		&"error":  # blocked: a soft padded thud, a latch that will not give (D4 falling, then B3; low,
			# but over 200 Hz so small speakers still play it)
			b.resize(int(0.24 * RATE))
			b = _mode(b, 0.0, 293.66 * n, 0.04, 1.0, 0.0015, -0.1, 0.06, [[2.76, 0.4, 0.35]])
			b = _felt(b, 0.0, 700.0 * d, 0.8, 0.004, 0.6, rng)
			b = _mode(b, 0.07, 246.94 * n, 0.034, 0.4, 0.0015, -0.08, 0.05, [[2.76, 0.3, 0.35]])
			b = _felt(b, 0.07, 650.0 * d, 0.8, 0.0035, 0.2, rng)
			hp = 150.0
			lp = 2400.0
	return _finish(b, float(PEAK_DB[kind]) + rng.randf_range(-0.5, 0.5), hp, lp)


## A felt-damped click at `at` s: noise with a 0.7 ms rise and a `decay` s (1/e) fall, band-passed twice
## round `fc`, levelled to `amp` and mixed in.
static func _felt(b: PackedFloat32Array, at: float, fc: float, q: float, decay: float, amp: float,
		rng: RandomNumberGenerator) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(int((decay * 5.0 + 0.003) * RATE))
	var rise: int = int(0.0007 * RATE)
	var env: float = 1.0
	var k: float = exp(-1.0 / (decay * RATE))
	for i: int in x.size():
		var r: float = 1.0 if i >= rise else 0.5 - 0.5 * cos(PI * float(i) / rise)
		x[i] = rng.randf_range(-1.0, 1.0) * r * env
		env *= k
	x = _filter(x, 2, fc, q)
	x = _filter(x, 2, fc, q)
	return _mix(b, x, at, amp)


## A damped sine at `at` s: a key's body resonance or a small muted note. `attack` s raised-cosine
## rise, 1/e fall in `decay` s; the pitch moves by `glide` (a share, negative is down) with a
## `glide_s` time constant. partials: [ratio, level share, decay share] each.
static func _mode(b: PackedFloat32Array, at: float, f: float, decay: float, amp: float, attack: float = 0.0008,
		glide: float = 0.0, glide_s: float = 0.05, partials: Array = []) -> PackedFloat32Array:
	var start: int = int(at * RATE)
	var parts: Array = [[1.0, 1.0, 1.0]]
	parts.append_array(partials)
	var rise: int = maxi(1, int(attack * RATE))
	var gk: float = exp(-1.0 / (glide_s * RATE))
	for pa: Array in parts:
		var dk: float = decay * float(pa[2])
		var n: int = mini(b.size() - start, int((attack + dk * 4.7) * RATE))  # to -40 dB
		var w: float = TAU * f * float(pa[0]) / RATE
		var a: float = amp * float(pa[1])
		var k: float = exp(-1.0 / (dk * RATE))
		var env: float = a
		if glide == 0.0:  # a steady pitch: a recursive oscillator, no sin() per sample
			var c2: float = 2.0 * cos(w)
			var s0: float = 0.0
			var s1: float = sin(w)
			for i: int in n:
				var r: float = 1.0 if i >= rise else 0.5 - 0.5 * cos(PI * float(i) / rise)
				b[start + i] += r * env * s1
				var s2: float = c2 * s1 - s0
				s0 = s1
				s1 = s2
				env *= k
		else:
			var ge: float = 1.0
			var ph: float = 0.0
			for i: int in n:
				ph += w * (1.0 + glide * (1.0 - ge))
				var r: float = 1.0 if i >= rise else 0.5 - 0.5 * cos(PI * float(i) / rise)
				b[start + i] += r * env * sin(ph)
				env *= k
				ge *= gk
	return b


## A soft breath at `at` s, `length` s long: noise through a band-pass sliding from f0 to f1, rising
## over `rise` of its length and falling over the rest; levelled to `amp` and mixed in.
static func _swish(b: PackedFloat32Array, at: float, length: float, f0: float, f1: float, q: float, amp: float,
		rise: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var x := PackedFloat32Array()
	x.resize(int(length * RATE))
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	var c: PackedFloat32Array
	for i: int in x.size():
		var u: float = float(i) / x.size()
		if i % 16 == 0:  # the band slides; new coefficients every 16 samples are smooth enough
			c = _coef(2, f0 * pow(f1 / f0, u), q)
		var e: float = sin(0.5 * PI * u / rise) if u < rise else cos(0.5 * PI * (u - rise) / (1.0 - rise))
		var xi: float = rng.randf_range(-1.0, 1.0) * e * e
		var y: float = c[0] * xi + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2
		x2 = x1
		x1 = xi
		y2 = y1
		y1 = y
		x[i] = y
	return _mix(b, x, at, amp)


static func _peak(x: PackedFloat32Array) -> float:
	var pk: float = 0.0
	for s: float in x:
		pk = maxf(pk, absf(s))
	return pk


## Mixes `x`, levelled to peak `amp`, into `b` from `at` s.
static func _mix(b: PackedFloat32Array, x: PackedFloat32Array, at: float, amp: float) -> PackedFloat32Array:
	var g: float = amp / maxf(_peak(x), 1e-9)
	var start: int = int(at * RATE)
	for i: int in mini(x.size(), b.size() - start):
		b[start + i] += x[i] * g
	return b


## RBJ biquad coefficients [b0, b1, b2, a1, a2]: kind 0 low-pass, 1 high-pass, 2 band-pass (0 dB peak).
static func _coef(kind: int, fc: float, q: float) -> PackedFloat32Array:
	var w0: float = TAU * clampf(fc, 10.0, RATE * 0.45) / RATE
	var cw: float = cos(w0)
	var al: float = sin(w0) / (2.0 * q)
	var a0: float = 1.0 + al
	var c := PackedFloat32Array([0.0, 0.0, 0.0, -2.0 * cw / a0, (1.0 - al) / a0])
	match kind:
		0:
			c[0] = (1.0 - cw) * 0.5 / a0
			c[1] = (1.0 - cw) / a0
			c[2] = c[0]
		1:
			c[0] = (1.0 + cw) * 0.5 / a0
			c[1] = -(1.0 + cw) / a0
			c[2] = c[0]
		_:
			c[0] = al / a0
			c[1] = 0.0
			c[2] = -al / a0
	return c


static func _filter(x: PackedFloat32Array, kind: int, fc: float, q: float) -> PackedFloat32Array:
	var c: PackedFloat32Array = _coef(kind, fc, q)
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	for i: int in x.size():
		var xi: float = x[i]
		var y: float = c[0] * xi + c[1] * x1 + c[2] * x2 - c[3] * y1 - c[4] * y2
		x2 = x1
		x1 = xi
		y2 = y1
		y1 = y
		x[i] = y
	return x


## A gentle one-pole high-pass (no rumble, no DC) and low-pass (muted) in one pass, the tail trimmed
## at -40 dB under the peak with a 3 ms fade, levelled to `peak_db` dBFS and written as 16-bit PCM.
static func _finish(b: PackedFloat32Array, peak_db: float, hp: float, lp: float) -> AudioStreamWAV:
	var rh: float = exp(-TAU * hp / RATE)
	var al: float = 1.0 - exp(-TAU * lp / RATE)
	var x1: float = 0.0
	var h: float = 0.0
	var z: float = 0.0
	var pk: float = 1e-9
	for i: int in b.size():
		var xi: float = b[i]
		h = rh * (h + xi - x1)
		x1 = xi
		z += al * (h - z)
		b[i] = z
		pk = maxf(pk, absf(z))
	var end: int = b.size()
	while end > 1 and absf(b[end - 1]) < pk * 0.01:
		end -= 1
	end = mini(b.size(), end + int(0.003 * RATE))
	var fade: int = mini(int(0.003 * RATE), end)
	for i: int in fade:
		b[end - 1 - i] *= 0.5 - 0.5 * cos(PI * float(i) / fade)
	b[0] = 0.0
	var g: float = db_to_linear(peak_db) / pk * 32767.0
	var data := PackedByteArray()
	data.resize(end * 2)
	for i: int in end:
		data.encode_s16(i * 2, roundi(b[i] * g))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
