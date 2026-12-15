class_name RainBed
extends Node
## The sound of rain. Rain came back to Verdance as a picture first (planet/rainfall.gd: a light,
## straight, calm shower over cleaned land); this is what it sounds like, in the same spirit:
##   far   a soft, steady hiss of rain on open ground, no rumble and no roar;
##   near  a thin patter of single drops close by, joining only once the shower has set in.
## Both follow the Rainfall node's `amount` (0 dry .. 1 a steady shower) and are silent when the
## drops are not drawn (in space, on the map) or when there is no Rainfall node at all, so this
## file is harmless on a branch without rain. Ambience bus: the "Wind and animals" slider sets it
## and the pause holds it like every other world sound. Numbers: data/rain_sound.json.
##
## The owner's ear has been hurt before by this kind of bed (items 80 and 90: a wind made of raw
## spikes "like my speakers blew out", too much wind), so: every drop is a short filtered grain
## with a soft start, never a raw spike; drops fall at random, never on a beat; nothing under
## 150 Hz; and a full shower sits only a little over the wind bed. Measured, not heard:
## tools/render_rain.tscn and tests/test_rain_bed.gd.

const Amb := preload("res://audio/ambience_synth.gd")
const CFG_PATH: String = "res://data/rain_sound.json"
const RATE: int = 22050
const LOOP_S: float = 11.0
const DEFAULTS: Dictionary = {"enabled": true, "far_db": -27.0, "near_db": -31.0, "near_from": 0.25, "fade_s": 3.0, "drops_per_s": 7.0}

var world: Node
var cfg: Dictionary = {}
var amount: float = 0.0  # what is heard now (eased), 0..1

var _far: AudioStreamPlayer
var _near: AudioStreamPlayer
var _task: int = -1
var _pcm: Dictionary = {}
var _pinned: float = -1.0  # dev --rain-sound=0..1


static func load_cfg() -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate()
	if FileAccess.file_exists(CFG_PATH):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
		if v is Dictionary:
			for k: String in v:
				out[k] = (v as Dictionary)[k]
	return out


## Linear gains (far, near) for a rain amount 0..1. The hiss comes in gently from the first drops;
## the patter waits for `near_from` and then grows.
static func gains(p_amount: float, p_cfg: Dictionary) -> Vector2:
	var a: float = clampf(p_amount, 0.0, 1.0)
	var from: float = clampf(float(p_cfg.get("near_from", 0.25)), 0.0, 0.95)
	return Vector2(sqrt(smoothstep(0.02, 1.0, a)), smoothstep(from, 1.0, a))


## The far layer: rain on open ground. Noise between about 900 Hz and 5 kHz with a slow, shallow
## swell (a shower is never perfectly even), levelled to -20 dBFS RMS, seamless.
static func far_pcm(rng: RandomNumberGenerator, seconds: float = LOOP_S) -> PackedFloat32Array:
	var b := Amb._buf(seconds + 0.5)
	var lp: float = 0.0
	var lp2: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.62
		lp2 += (lp - lp2) * 0.62
		# Whole cycles in the loop, so the swell has no seam.
		b[i] = lp2 * (1.0 + 0.1 * sin(TAU * 2.0 * t / seconds + 1.1) + 0.06 * sin(TAU * 5.0 * t / seconds))
	Amb.MusicSynth.highpass(b, 900.0, 2, RATE)
	return Amb._level(Amb._seam(b))


## The near layer: single drops. Each is a few milliseconds of a damped tone with a soft start
## (most of them high and light, a few lower and rounder, like a drop on a broad leaf or a
## panel), at random times and levels, wrapped round the loop's end so it has no seam.
static func near_pcm(rng: RandomNumberGenerator, per_s: float, seconds: float = LOOP_S) -> PackedFloat32Array:
	var b := Amb._buf(seconds)
	var n: int = b.size()
	for d: int in int(per_s * seconds):
		var at: int = rng.randi_range(0, n - 1)
		var low: bool = rng.randf() < 0.22
		var f: float = rng.randf_range(420.0, 900.0) if low else rng.randf_range(1700.0, 4200.0)
		var tau: float = rng.randf_range(0.012, 0.022) if low else rng.randf_range(0.004, 0.009)
		var amp: float = db_to_linear(rng.randf_range(-14.0, 0.0)) * (0.7 if low else 1.0)
		var bend: float = rng.randf_range(0.85, 1.0)  # the pitch sags a little as the drop spreads
		var len: int = int(tau * 6.0 * RATE)
		var rise: int = maxi(8, int(0.0012 * RATE))
		var ph: float = 0.0
		for i: int in len:
			var t: float = float(i) / RATE
			var env: float = exp(-t / tau) * (0.5 - 0.5 * cos(PI * minf(1.0, float(i) / rise)))
			ph += TAU * f * lerpf(1.0, bend, float(i) / len) / RATE
			b[(at + i) % n] += amp * env * sin(ph)
	Amb.MusicSynth.highpass(b, 300.0, 1, RATE)
	return Amb._level(b, -26.0)  # sparse: at -20 the loudest drops would hit the soft knee


static func build_pcm(p_cfg: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60317
	return {"far": far_pcm(rng), "near": near_pcm(rng, float(p_cfg.get("drops_per_s", 7.0)))}


# --- In the game --------------------------------------------------------------------------------

func setup(p_world: Node) -> void:
	name = "RainBed"
	world = p_world
	cfg = load_cfg()
	_far = _player("RainFar")
	_near = _player("RainNear")
	if DevHooks.has("rain-sound"):  # dev: holds the sound at an amount, with or without a Rainfall node
		_pinned = clampf(DevHooks.get_f("rain-sound", 1.0), 0.0, 1.0)
	if bool(cfg.get("enabled", true)) and (DisplayServer.get_name() != "headless" or DevHooks.has("life-sound")):
		_task = WorkerThreadPool.add_task(_build, false, "rain bed")


func _player(nm: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = nm
	p.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "SFX"
	p.volume_db = -80.0
	add_child(p)
	return p


func _build() -> void:
	_pcm = build_pcm(cfg)


func _exit_tree() -> void:
	if _task >= 0:  # never leave a worker running a freed script
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## How hard it rains where it can be heard, 0..1: the Rainfall node's amount while its drops fall.
func wanted() -> float:
	if _pinned >= 0.0:
		return _pinned
	var rf: Node = world.get_node_or_null("Rainfall") if world else null
	if rf == null or not bool(cfg.get("enabled", true)):
		return 0.0
	if rf is Rainfall and (rf as Rainfall).snowing:
		return 0.0  # Rime's wind and ice, without the hiss or patter of water
	var drops: Variant = rf.get("drops")
	if drops is Object and not bool((drops as Object).get("emitting")):
		return 0.0  # in space, on the map, or too thin to see
	return clampf(float(rf.get("amount")), 0.0, 1.0)


## Dev: --rain-shower=S (an orbit run): a real shower through the Rainfall node, to measure the
## sound's rise and fall. From 15 s on the sky's cloud cover is held thick and its air clear for
## S seconds, then the cover is thinned; the Rainfall node eases its own amount by its own rule
## and this bed follows it. Prints a [rain] line every 2 s (the node's amount, what is heard).
var _dev_t: float = 0.0
var _dev_print: float = 0.0
func _dev_shower(delta: float) -> void:
	_dev_t += delta
	var hold: float = DevHooks.get_f("rain-shower", 40.0)
	var sky: Object = world.get("sky_director") as Object if world else null
	var rf: Node = world.get_node_or_null("Rainfall") if world else null
	if sky == null or rf == null:
		return
	sky.set("weather_frozen", true)
	if _dev_t >= 15.0 and _dev_t < 15.0 + hold:
		sky.set("clouds", 0.95)
		sky.set("haze", minf(float(sky.get("haze")), 0.2))
	else:
		sky.set("clouds", 0.2)
	_dev_print += delta
	if _dev_print >= 2.0:
		_dev_print = 0.0
		var g: Vector2 = gains(amount, cfg)
		print("[rain] %5.1f s  node %.2f  heard %.2f  far %6.1f dB  near %6.1f dB" % [_dev_t, float(rf.get("amount")), amount,
			float(cfg.get("far_db", -27.0)) + linear_to_db(maxf(g.x, 0.0001)), float(cfg.get("near_db", -31.0)) + linear_to_db(maxf(g.y, 0.0001))])


func _process(delta: float) -> void:
	if DevHooks.has("rain-shower"):
		_dev_shower(delta)
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_far.stream = Amb.MusicSynth.to_wav(_pcm["far"], true)
		_near.stream = Amb.MusicSynth.to_wav(_pcm["near"], true)
		_pcm = {}
	step(minf(delta, 0.25), wanted())


## One step toward the rain amount `want` (tests call it directly).
func step(dt: float, want: float) -> void:
	amount = move_toward(amount, want, dt / maxf(0.2, float(cfg.get("fade_s", 3.0))))
	var g: Vector2 = gains(amount, cfg)
	_drive(_far, g.x, float(cfg.get("far_db", -27.0)))
	_drive(_near, g.y, float(cfg.get("near_db", -31.0)))


func _drive(p: AudioStreamPlayer, gain: float, db: float) -> void:
	if gain > 0.003:
		if p.stream != null and not p.playing and not Audio.holds(p):  # a paused bed stays paused
			p.play(randf() * (LOOP_S - 1.0))
		AudioVol.set_db(p, db + linear_to_db(gain))
	elif p.playing:
		p.stop()
