class_name MachineMoods
extends Node
## The yard's machines react to Lumi: small, wordless and rare (numbers in data/machine_moods.json).
## The trash bin burps after its very first load, later it hiccups, licks its rim or glows; the scale
## overshoots on the first bale, bows to a perfect one and prints a receipt; the workbench shows what
## it keeps in its drawer; the Bot Bay knocks and mutters while it builds; the CD player, the signal
## tower and the baler stir now and then as he passes.
##
## The machines tell() what happened, after they have paid. A reaction waits until no screen is open
## and Lumi can see the machine, moves only its looks (never a collider) and leaves it as it was.
## GameState.flags.machine_moods: {done: the firsts that were seen, and the counts}.
## Verdance only, at every base. With reduced motion only the sounds, the smoke and the glow are left.
## Dev: --machine-mood=ID [--machine-mood-every=S]  plays burp, hiccup, spit, lick, glow, too_far, bow, receipt,
## gnome, duck, spanner, knock, claw, radio, tower or baler at the machine nearest Lumi, again and again.

const FLAG: String = "machine_moods"
const TICK_S: float = 0.2
const BENCH_M: float = 3.8
const BIN_TURNS: Array[String] = ["spit", "lick", "hiccup"]
const DRAWER_TURNS: Array[String] = ["duck", "spanner", "gnome"]
## Reactions that play once a game, and wait for as long as it takes to be seen.
const FIRSTS: Array[String] = ["burp", "too_far", "drawer"]

static var live: MachineMoods
static var _cfg: Dictionary = {}
static var _props: Dictionary = {}

var world: Node
var rng := RandomNumberGenerator.new()
## Reactions still to be seen: {id, node, left}.
var waiting: Array[Dictionary] = []
var played: Array[String] = []  # this session, for tests and dev reports
var _busy: Dictionary = {}  # machine -> seconds until it may do something else
var _tick: float = 0.0
var _clock: float = 0.0
var _load_t: float = -99.0
var _bow_t: float = -INF
var _knock_t: float = 2.0
var _knocks: int = 0
var _pass_t: float = 0.0
var _was_open: bool = false
var _bless_t: float = 0.0  # seconds Lumi's thought about the burp may still come in
var _dev_t: float = 6.0


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json("res://data/machine_moods.json")
	return _cfg


static func num(key: String, fallback: float = 0.0) -> float:
	return float(cfg().get(key, fallback))


static func attach(p_world: Node) -> MachineMoods:
	var m := MachineMoods.new()
	m.name = "MachineMoods"
	m.world = p_world
	p_world.add_child(m)
	return m


func _enter_tree() -> void:
	live = self


func _exit_tree() -> void:
	if live == self:
		live = null


func _ready() -> void:
	rng.randomize()
	st()
	_pass_t = _between("pass_gap_s")
	YardArt.events.bench_lit.connect(_on_bench_lit)


## A machine reports something that has already happened (and was paid).
static func tell(what: String, machine: Node3D, how: Dictionary = {}) -> void:
	if live and is_instance_valid(machine) and PlanetCfg.current_or("verdance") == "verdance":
		live._told(what, machine, how)


# --- Memory -------------------------------------------------------------------------------------

## A save from before this has had its first load, sale and repair: they are not played late.
static func st() -> Dictionary:
	var s: Variant = GameState.flags.get(FLAG)
	if not s is Dictionary:
		var had: Array = []
		var taught: bool = int(GameState.flags.get("tutorial_step", 0)) >= Tutorial.STEPS.size()
		for row: Array in [["burp", "junk_dumps", taught], ["too_far", "cubes_cashed", false], ["drawer", "bench_repaired", taught]]:
			if row[2] or float(GameState.stats.get(row[1], 0)) > 0.0:
				had.append(row[0])
		s = {"done": had, "loads": 0, "load_at": 0, "sales": 0, "sale_at": 0, "visits": 0, "visit_at": 0, "glow_at": 3, "bin_turn": 0, "drawer_turn": 0}
		GameState.flags[FLAG] = s
	return s


static func is_done(first: String) -> bool:
	return first in (st()["done"] as Array)


func _between(key: String) -> float:
	var r: Array = cfg()[key]
	return rng.randf_range(float(r[0]), float(r[1]))


## One more of `n`; true when its turn has come round. The next turn is drawn then.
func _due(n: String, at: String, gap: String) -> bool:
	var s := st()
	s[n] = int(s[n]) + 1
	if int(s[at]) <= 0:
		s[at] = int(s[n]) + roundi(_between(gap))
	if int(s[n]) < int(s[at]):
		return false
	s[at] = int(s[n]) + roundi(_between(gap))
	return true


func _turn(key: String, of: Array[String]) -> String:
	var i: int = int(st()[key])
	st()[key] = i + 1
	return of[i % of.size()]


# --- What happened ------------------------------------------------------------------------------

func _told(what: String, machine: Node3D, how: Dictionary) -> void:
	match what:
		"load":
			_loaded(machine, float(how.get("full", 0.0)))
		"bale":
			if bool(how.get("crew", false)):
				return
			_sold(machine, bool(how.get("perfect", false)))
			if machine is Depot and not (machine as Depot).bare and _clock - _load_t > 3.0:  # an armful is one load
				_loaded(machine, 0.0)
			_load_t = _clock


func _loaded(bin: Node3D, full: float) -> void:
	if not is_done("burp"):
		want("burp", bin)
		return
	var s := st()
	if _due("loads", "load_at", "loads_gap"):
		want(_turn("bin_turn", BIN_TURNS), bin)
	elif full >= num("glow_full", 0.97) and int(s["loads"]) >= int(s["glow_at"]):
		s["glow_at"] = int(s["loads"]) + int(num("glow_gap", 5))
		want("glow", bin)


func _sold(scale: Node3D, perfect: bool) -> void:
	if not is_done("too_far"):
		want("too_far", scale)
		return
	var due: bool = _due("sales", "sale_at", "sales_gap")
	if perfect and _clock - _bow_t > num("bow_gap_s", 90.0):
		_bow_t = _clock
		want("bow", scale)
	elif due:
		want("receipt", scale)


## The bench has just been mended: once its lamp burns steadily the drawer opens.
func _on_bench_lit(bench: Node3D) -> void:
	if not is_done("drawer") and PlanetCfg.current_or("verdance") == "verdance":
		want("drawer", bench, 3.2)


func _bench_left() -> void:
	var bench := _nearest("yard_bench", BENCH_M)
	if bench and not is_done("drawer"):  # he had turned away, or the game was closed, when it was mended
		want("drawer", bench, 0.5)
	elif bench and _due("visits", "visit_at", "visits_gap"):
		want(_turn("drawer_turn", DRAWER_TURNS), bench, 0.5)


func want(id: String, machine: Node3D, delay: float = 0.0) -> void:
	for w: Dictionary in waiting:
		if w["node"] == machine and w["id"] == id:
			return
	waiting.append({"id": id, "node": machine, "left": num("wait_s", 20.0) + delay, "delay": delay})


# --- When ---------------------------------------------------------------------------------------

## Nothing covers the world: no screen, film, flight or loading.
func in_view() -> bool:
	if world == null or Loader.active:
		return false
	var lumi := _lumi()
	if lumi == null or lumi.cine_hold or not lumi.is_visible_in_tree():
		return false
	if (world.has_method("any_screen_open") and world.any_screen_open()) or world.get("launching") == true:
		return false
	var sites := OrbitSites.of(world)
	return not (sites and sites.hop and sites.hop.flying) and not Subtitles.scene_up()


func sees(machine: Node3D, within: float = -1.0) -> bool:
	var lumi := _lumi()
	if lumi == null or not machine.is_visible_in_tree():
		return false
	if lumi.global_position.distance_to(machine.global_position) > (within if within > 0.0 else num("see_m", 16.0)):
		return false
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(machine.global_position + machine.global_basis.y.normalized())


## A bin that has just been built is still lighting its fire.
func _kindling(m: Node3D) -> bool:
	return m is Depot and (m as Depot)._fire != null and (m as Depot)._fire.is_kindling()


func _lumi() -> Patch:
	return world.get("patch") as Patch if world else null


func _nearest(group: String, within: float) -> Node3D:
	var lumi := _lumi()
	var best: Node3D = null
	for n: Node in get_tree().get_nodes_in_group(group) if lumi else []:
		var m := n as Node3D
		if m and m.is_visible_in_tree() and m.global_position.distance_to(lumi.global_position) < within:
			best = m
			within = m.global_position.distance_to(lumi.global_position)
	return best


func _process(delta: float) -> void:
	_tick += delta
	if _tick < TICK_S:
		return
	step(_tick)
	_tick = 0.0


func step(dt: float) -> void:
	_clock += dt
	for m: Variant in _busy.keys():
		_busy[m] -= dt
		if not is_instance_valid(m) or _busy[m] <= 0.0:
			_busy.erase(m)
	var open: bool = world != null and world.has_method("any_screen_open") and bool(world.any_screen_open())
	if _was_open and not open:
		_bench_left()
	_was_open = open
	if _bless_t > 0.0:
		_bless_t -= dt
		var b := world.get_node_or_null("Banter") as Banter if world else null
		if b and b.at_once("bin_burp"):
			_bless_t = 0.0
	if not in_view():
		return
	for w: Dictionary in waiting.duplicate():
		w["left"] = float(w["left"]) - dt
		w["delay"] = float(w["delay"]) - dt
		var m: Variant = w["node"]
		if not is_instance_valid(m) or (float(w["left"]) <= 0.0 and str(w["id"]) not in FIRSTS):
			waiting.erase(w)
		elif float(w["delay"]) <= 0.0 and not _busy.has(m) and sees(m) and not _kindling(m):
			waiting.erase(w)
			react(w["id"], m)
	if PlanetCfg.current_or("verdance") == "verdance":
		_listen_to_bays(dt)
		_pass_by(dt)
	if DevHooks.has("machine-mood"):
		_dev(dt)


func _listen_to_bays(dt: float) -> void:
	_knock_t -= dt
	if _knock_t > 0.0:
		return
	_knock_t = 1.0
	var bay := _nearest("bot_bay", num("see_m", 16.0)) as BotBay
	if bay and bay.is_building() and not _busy.has(bay) and sees(bay):
		_knock_t = _between("knock_gap_s")
		_knocks += 1
		react("claw" if _knocks % maxi(1, int(num("claw_every", 3))) == 0 else "knock", bay)


## The machines that only stand there: one of them stirs now and then as Lumi goes by.
func _pass_by(dt: float) -> void:
	_pass_t -= dt
	if _pass_t > 0.0:
		return
	_pass_t = 2.0
	var tut := world.get("tutorial") as Tutorial
	if tut and not tut.done():
		return
	for id: String in ["radio", "tower", "baler"]:
		var m := _stander(id)
		if m and sees(m, num("pass_m", 5.0)):
			_pass_t = _between("pass_gap_s")
			react(id, m)
			return


func _stander(id: String) -> Node3D:
	match id:
		"radio":
			var ex := ExtrasDirector.of(world)
			return ex.radio if ex and ex.radio and ex.radio.is_tidy() else null
		"tower":
			var t := world.get_node_or_null("SignalTower") as SignalTower
			return t if t and SignalTower.tier() > 0 else null
	return _nearest("baler_station", num("pass_m", 5.0))


func _dev(dt: float) -> void:
	_dev_t -= dt
	if _dev_t > 0.0:
		return
	_dev_t = DevHooks.get_f("machine-mood-every", 6.0)
	var id: String = DevHooks.get_s("machine-mood", "burp")
	var group: String = "depot"
	if id in ["gnome", "duck", "spanner"]:
		group = "yard_bench"
	elif id in ["knock", "claw"]:
		group = "bot_bay"
	var m: Node3D = _stander(id) if id in ["radio", "tower", "baler"] else _nearest(group, 40.0)
	if m == null:
		print("[moods] nothing here for %s" % id)
	if m:
		react(id, m)


# --- The reactions ------------------------------------------------------------------------------

func react(id: String, m: Node3D) -> void:
	if id in FIRSTS and not is_done(id):
		(st()["done"] as Array).append(id)
	played.append(id)
	print("[moods] %s at %.0f s" % [id, float(GameState.stats.get("time_played", 0.0))])
	var still: bool = Settings.reduced_motion
	var length: float = 0.0
	match id:
		"burp", "hiccup", "spit", "lick", "glow":
			length = _bin(id, m as Depot, still)
		"too_far", "bow", "receipt":
			length = 0.0 if still else _scale(id, m as Depot)
		"drawer", "gnome", "duck", "spanner":
			length = 0.0 if still else _drawer(m, "gnome" if id == "drawer" else id)
		"knock", "claw":
			length = _bay(id, m as BotBay, still)
		_:
			length = 0.0 if still else _stir(id, m)
	if length > 0.0:
		_busy[m] = length


func _sound(s: String, from: Node3D, pitch: float, db: float = 0.0) -> void:
	Audio.play_machine(s, from, pitch, num("volume_db", -9.0) + db)


func _remark(tag: String) -> void:
	var b := world.get_node_or_null("Banter") as Banter if world else null
	if b:
		b.note(tag)


## A hop on the spot: down, up, down, and a wobble back to exactly as it stood.
static func hop(tw: Tween, n: Node3D, high: float, rest: Vector3 = Vector3.ZERO) -> void:
	var full: Vector3 = n.scale
	tw.tween_property(n, "scale", full * Vector3(1.04, 0.93, 1.04), 0.1).set_trans(Tween.TRANS_SINE)
	tw.tween_property(n, "position", rest + Vector3(0, high, 0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(n, "scale", full * Vector3(0.96, 1.07, 0.96), 0.13)
	tw.tween_property(n, "position", rest, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(n, "scale", full * Vector3(1.05, 0.9, 1.05), 0.05)
	tw.tween_property(n, "scale", full, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Trembles for `secs`, more and more.
static func rumble(tw: Tween, n: Node3D, secs: float, much: float, rest: Vector3 = Vector3.ZERO) -> void:
	tw.tween_method(func(t: float) -> void:
		n.position = rest + Vector3(sin(t * 61.0), 0, cos(t * 47.0)) * 0.012 * much * t
		n.rotation.z = sin(t * 53.0) * 0.012 * much * t, 0.0, 1.0, secs)
	tw.tween_callback(func() -> void:
		n.position = rest
		n.rotation.z = 0.0)


# The trash bin. `body`: everything drawn of it; its solid is a node of its own and stays put.

func _bin(id: String, dep: Depot, still: bool) -> float:
	var body: Node3D = dep.bin_art() if dep else null
	if body == null:
		return 0.0
	var mouth := Vector3(0, dep._mouth_y - 0.1, 0)
	if id == "glow" or still:
		if dep._fire:
			dep._fire.purr()
		if id == "burp":
			_burp(body, mouth)
			_bless()
		return 2.4
	var tw := body.create_tween()
	match id:
		"burp":  # it swallows, thinks about it, and then
			tw.tween_interval(0.95)
			tw.tween_callback(_sound.bind("groan", dep, 0.75, 2.0))
			rumble(tw, body, 0.75, 2.6)
			tw.tween_interval(0.12)
			tw.tween_callback(_burp.bind(body, mouth))
			hop(tw, body, 0.32)
			tw.tween_callback(func() -> void:
				if dep._fire:
					dep._fire.purr())
			tw.tween_interval(0.3)
			tw.tween_callback(_bless)
			return 4.0
		"hiccup", "spit":
			for i: int in 3:
				tw.tween_interval(0.35 + 0.3 * i)
				tw.tween_callback(_sound.bind("thunk", dep, 1.9 + 0.15 * i, -1.0))
				if i == 2 and id == "spit":
					tw.tween_callback(_spit.bind(dep, body, mouth))
				hop(tw, body, 0.05 + 0.04 * i)
			return 5.0
		_:
			tw.tween_interval(0.6)
			tw.tween_callback(_lick.bind(dep, body))
			return 2.6
	return 0.0


func _burp(body: Node3D, mouth: Vector3) -> void:
	_sound("rubber_duck", body, 0.4, -1.0)
	_sound("steam", body, 0.7, -8.0)
	Vfx.burst("steam", body.to_global(mouth), Color(0.8, 0.77, 0.74, 0.8), 1.2)
	if Settings.reduced_motion:
		return
	# One round puff, big and pale enough to be seen over Lumi's head from the play camera.
	var puff := _prop("puff")
	body.get_parent().add_child(puff)
	puff.position = mouth
	puff.scale = Vector3.ONE * 0.2
	var tw := puff.create_tween()
	tw.tween_property(puff, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(puff, "position", mouth + Vector3(0, 1.15, 0), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(puff, "position", mouth + Vector3(0.15, 1.9, 0), 1.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(puff, "rotation:y", 0.8, 1.0)
	tw.parallel().tween_property(puff, "scale", Vector3.ONE * 0.05, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(puff.queue_free)


func _bless() -> void:
	_bless_t = 6.0


## One bottle comes back up, turns over in the air and goes in again.
func _spit(dep: Depot, body: Node3D, mouth: Vector3) -> void:
	var b := _prop("bottle")
	body.get_parent().add_child(b)
	b.position = mouth
	Vfx.burst("dust", body.to_global(mouth), Color(0.2, 0.18, 0.17, 0.4), 0.4)
	var tw := b.create_tween()
	tw.tween_method(func(t: float) -> void:
		b.position = mouth + Vector3(lerpf(-0.12, 0.12, t), 5.6 * t * (1.0 - t), 1.1 * t * (1.0 - t))
		b.rotation = Vector3(t * 9.0, 0.4, t * 4.0), 0.0, 1.0, 1.05)
	tw.tween_callback(func() -> void:
		_sound("clunk", dep, 1.8, -4.0)
		if dep._fire:
			dep._fire.burn()
		_remark("bin_spit"))
	tw.tween_callback(b.queue_free)


## A tongue of the fire comes over the rim on Lumi's side and wipes it from one end to the other.
func _lick(dep: Depot, body: Node3D) -> void:
	var inside: Array = BinFire._inside(dep._body_level)
	var half: Vector2 = inside[0]
	var lumi := _lumi()
	var to: Vector3 = body.to_local(lumi.global_position) if lumi else Vector3.BACK
	var side := Node3D.new()  # its +Z looks over the rim nearest him
	if absf(to.x) / half.x > absf(to.z) / half.y:
		side.rotation.y = PI * 0.5 * signf(to.x)
		half = Vector2(half.y, half.x)
	elif to.z < 0.0 and dep._ram == null:  # the press stands over the back rim
		side.rotation.y = PI
	body.add_child(side)
	var tongue := _prop("tongue")
	side.add_child(tongue)
	var at := Vector3(-half.x * 0.75, float(inside[2]) + 0.05, half.y + 0.07)
	tongue.position = at
	tongue.scale = Vector3.ONE * 0.05
	_sound("servo", dep, 0.6, 2.0)
	var tw := tongue.create_tween()
	tw.tween_property(tongue, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(t: float) -> void:
		tongue.position = at + Vector3(half.x * 1.5 * t, sin(t * PI * 3.0) * 0.02, 0)
		tongue.rotation.z = sin(t * TAU) * 0.35, 0.0, 1.0, 0.85).set_trans(Tween.TRANS_SINE)
	tw.tween_property(tongue, "scale", Vector3.ONE * 0.05, 0.16)
	tw.tween_callback(func() -> void:
		_sound("ding", dep, 1.5, -5.0)
		_remark("bin_lick"))
	tw.tween_callback(side.queue_free)


# The scale. Its head (the post, the dial and its hand) leans about the post's foot.

func _scale(id: String, dep: Depot) -> float:
	if dep == null:
		return 0.0
	var tw := dep.create_tween()
	match id:
		"too_far":  # past the end of the dial, a wobble, and back as if nothing had happened
			tw.tween_method(dep.hold_needle, 0.0, -5.7, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_method(dep.lean_head, Vector3.ZERO, Vector3(-0.26, 0, -0.14), 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(t: float) -> void: dep.hold_needle(-5.7 + sin(t * 70.0) * 0.2), 0.0, 1.0, 0.7)
			tw.tween_callback(_sound.bind("servo", dep, 1.3, 3.0))
			tw.tween_method(dep.hold_needle, -5.7, 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_method(dep.lean_head, Vector3(-0.26, 0, -0.14), Vector3.ZERO, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_interval(0.45)
			tw.tween_method(func(t: float) -> void: dep.lean_head(Vector3(0, sin(t * TAU) * 0.35, 0)), 0.0, 1.0, 1.1)  # did anyone see?
			tw.tween_callback(dep.free_needle)
			return 3.6
		"bow":
			if not dep.has_head():
				tw.kill()
				return 0.0
			tw.tween_interval(0.5)
			tw.tween_method(dep.lean_head, Vector3.ZERO, Vector3(0.42, 0, 0), 0.45).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(_sound.bind("ding", dep, 1.2, -4.0))
			tw.tween_interval(0.35)
			tw.tween_method(dep.lean_head, Vector3(0.42, 0, 0), Vector3.ZERO, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			return 2.2
	if not dep.has_head():
		tw.kill()
		return 0.0
	# A receipt nobody asked for: it creeps out under the dial, comes off and the wind has it.
	var slip := _prop("receipt")
	dep.add_child(slip)
	var from: Vector3 = dep._scale_post.position + Vector3(0, 1.12, 0.16)
	slip.position = from
	slip.scale = Vector3(1, 0.05, 1)
	for i: int in 4:
		tw.tween_callback(_sound.bind("tick", dep, 1.5, 2.0))
		tw.tween_property(slip, "scale:y", 0.25 * (i + 1), 0.09)
		tw.tween_interval(0.1)
	tw.tween_interval(0.35)
	tw.tween_method(func(t: float) -> void:
		slip.position = from + Vector3(sin(t * 9.0) * 0.3 + t * 0.5, sin(t * PI) * 0.35 - t * 1.0, t * 1.7)
		slip.rotation = Vector3(sin(t * 11.0) * 0.9 + t, t * 5.0, cos(t * 8.0) * 0.5), 0.0, 1.0, 2.8)
	tw.tween_property(slip, "scale", Vector3.ONE * 0.02, 0.25)
	tw.tween_callback(func() -> void:
		slip.queue_free()
		_remark("receipt"))
	return 4.6


# The workbench: its middle drawer slides out on its own, with somebody in it.

func _drawer(bench: Node3D, thing: String) -> float:
	var body: Node3D = bench if bench.is_in_group("yard_bench") else bench.get_child(0) as Node3D
	var drawer := body.get_node_or_null("Drawer") as Node3D if body else null
	if drawer == null:
		return 0.0
	var rest: Vector3 = YardModels.DRAWER_FIXED.origin
	drawer.transform = YardModels.DRAWER_FIXED
	var tray := _prop("tray")
	drawer.add_child(tray)
	var who := _prop(thing)
	tray.add_child(who)
	who.position = Vector3(0.0, -0.03, 0.26)
	var full: Vector3 = who.scale
	who.scale = full * Vector3(1, 0.05, 1)
	who.visible = false
	YardArt.flicker_on(body, body.get_node_or_null("Lantern"), 0.0, true)
	var tw := drawer.create_tween()
	tw.tween_interval(0.5)
	tw.tween_callback(_sound.bind("servo", body, 0.7, 4.0))
	tw.tween_property(drawer, "position", rest + Vector3(0, 0, 0.27), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(who.show)
	tw.tween_property(who, "scale", full, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if thing == "duck":
		tw.tween_callback(_sound.bind("rubber_duck", body, 1.15, -4.0))
	tw.tween_interval(0.35)
	tw.tween_method(func(t: float) -> void: who.rotation.y = sin(t * TAU) * 0.7, 0.0, 1.0, 1.5)
	tw.tween_interval(0.25)
	tw.tween_property(who, "scale", full * Vector3(1, 0.05, 1), 0.16)
	tw.tween_callback(who.hide)
	tw.tween_property(drawer, "position", rest, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		tray.queue_free()
		_sound("clunk", body, 1.5, -3.0)
		if thing == "duck":
			_remark("drawer_duck"))
	return 4.6


# The Bot Bay, while a robot is being put together inside.

func _bay(id: String, bay: BotBay, still: bool) -> float:
	if bay == null:
		return 0.0
	if id == "knock" or still:
		var tw := bay.create_tween()
		for i: int in rng.randi_range(2, 3):
			tw.tween_callback(func() -> void:
				_sound("thunk", bay, 0.8 + 0.12 * i, 2.0)
				bay.knock(1.0))
			tw.tween_interval(0.24)
		tw.tween_interval(0.35)
		for p: float in [0.9, 0.7, 1.1]:  # muttering
			tw.tween_callback(_sound.bind("servo", bay, p, 3.0))
			tw.tween_interval(0.2)
		return 2.0
	var claw := _prop("claw")
	bay.add_child(claw)
	const BIG := 1.55
	claw.position = Vector3(-0.6, 2.5, 1.0)
	claw.scale = Vector3(BIG, 0.05, BIG)
	_sound("servo", bay, 0.8, 4.0)
	var out := claw.create_tween()
	out.tween_property(claw, "scale", Vector3.ONE * BIG, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	out.tween_property(claw, "rotation:x", -0.45, 0.35).set_trans(Tween.TRANS_SINE)
	out.tween_method(func(t: float) -> void: claw.rotation.z = sin(t * TAU * 1.5) * 0.3, 0.0, 1.0, 1.4)
	out.tween_interval(0.25)
	out.tween_callback(_sound.bind("servo", bay, 1.3, 4.0))
	out.tween_property(claw, "rotation:x", 0.0, 0.14)
	out.tween_property(claw, "scale", Vector3(BIG, 0.05, BIG), 0.2)
	out.tween_callback(func() -> void:
		_sound("clunk", bay, 1.4, -5.0)
		_remark("bay_claw"))
	out.tween_callback(claw.queue_free)
	return 3.6


func _stir(id: String, m: Node3D) -> float:
	match id:
		"radio":
			var set_: Node3D = (m as Radio)._set
			var tw := set_.create_tween()
			for i: int in 2:
				tw.tween_callback(_sound.bind("thunk", m, 1.6, -4.0))
				hop(tw, set_, 0.06, set_.position)
		"tower":
			var mast: Node3D = (m as SignalTower)._model
			_sound("groan", m, 1.1, 0.0)
			mast.create_tween().tween_method(func(t: float) -> void:
				mast.rotation.z = sin(t * TAU * 2.0) * 0.022 * (1.0 - t), 0.0, 1.0, 2.6)
		"baler":
			var gate: Node3D = (m as AutoBaler)._gate
			if not (m as AutoBaler).idle():
				return 0.0
			_sound("clunk", m, 1.5, -4.0)
			_sound("steam", m, 1.4, -6.0)
			Vfx.burst("steam", m.to_global(Vector3(0.75, 2.75, -0.2)), Color(0.95, 0.95, 0.97, 0.5), 0.4)
			gate.create_tween().tween_method(func(t: float) -> void:
				gate.position.x = sin(t * 60.0) * 0.02 * (1.0 - t), 0.0, 1.0, 0.6)
	return 3.0


# --- Things -------------------------------------------------------------------------------------

## Each is one or two small meshes, built once and shared.
static func _prop(id: String) -> Node3D:
	if id == "gnome":
		var g: Node3D = EggProps.gnome(0)
		g.scale = Vector3.ONE * 0.62
		return g
	var n := Node3D.new()
	if id == "duck":
		n.add_child(EggProps.model("rubber_duck_toy", Vector3.ZERO, 0.0, 1.5))
		return n
	if not _props.has(id):
		_props[id] = _prop_mesh(id)
	n.add_child(EggProps.mesh(_props[id], EggProps.vc(0.45)))
	return n


static func _prop_mesh(id: String) -> Mesh:
	var steel := Color(0.6, 0.62, 0.65)
	var cream := Color(0.9, 0.87, 0.8)
	var p: Array = []
	match id:
		"bottle":
			var green := Color(0.13, 0.42, 0.22)
			p = [[ProcMesh.cyl(0.075, 0.08, 0.26, 12), Vector3.ZERO, Vector3.ZERO, green], [ProcMesh.cyl(0.028, 0.075, 0.09, 12), Vector3(0, 0.175, 0), Vector3.ZERO, green],
				[ProcMesh.cyl(0.03, 0.03, 0.07, 10), Vector3(0, 0.25, 0), Vector3.ZERO, green], [ProcMesh.cyl(0.082, 0.082, 0.11, 12), Vector3(0, -0.01, 0), Vector3.ZERO, Color(0.9, 0.86, 0.74)]]
		"puff":
			var smoke := Color(0.72, 0.69, 0.66)
			p = [[ProcMesh.sphere(0.27, 14, 8), Vector3.ZERO, Vector3.ZERO, smoke]]
			for r: Array in [[0.19, Vector3(0.24, 0.02, 0.06)], [0.2, Vector3(-0.23, -0.03, 0.05)], [0.18, Vector3(0.06, 0.2, 0.02)], [0.17, Vector3(-0.05, 0.02, 0.23)], [0.16, Vector3(0.04, 0.0, -0.22)]]:
				p.append([ProcMesh.sphere(r[0], 12, 7), r[1], Vector3.ZERO, smoke])
		"tongue":
			p = [[ProcMesh.capsule(0.085, 0.36), Vector3(0, -0.07, 0.02), Vector3(-12, 0, 0), Color(0.86, 0.2, 0.16)], [ProcMesh.capsule(0.02, 0.26), Vector3(0, -0.06, 0.095), Vector3(-12, 0, 0), Color(0.62, 0.1, 0.1)]]
		"receipt":
			p = [[ProcMesh.box(Vector3(0.15, 0.34, 0.004)), Vector3(0, -0.17, 0), Vector3.ZERO, Color(0.95, 0.93, 0.86)]]
			for i: int in 5:
				p.append([ProcMesh.box(Vector3(0.1 if i % 2 == 0 else 0.07, 0.014, 0.006)), Vector3(0, -0.07 - 0.05 * i, 0), Vector3.ZERO, Color(0.25, 0.25, 0.28)])
		"tray":
			for r: Array in [[Vector3(0.6, 0.012, 0.32), Vector3(0, -0.035, 0.2)], [Vector3(0.012, 0.09, 0.32), Vector3(-0.3, 0.005, 0.2)], [Vector3(0.012, 0.09, 0.32), Vector3(0.3, 0.005, 0.2)], [Vector3(0.6, 0.09, 0.012), Vector3(0, 0.005, 0.04)]]:
				p.append([ProcMesh.box(r[0]), r[1], Vector3.ZERO, Color(0.36, 0.27, 0.19)])
		"spanner":  # it stands up, as if it had been waiting for its turn
			p = [[ProcMesh.box(Vector3(0.045, 0.22, 0.02)), Vector3(0, 0.14, 0), Vector3.ZERO, steel], [ProcMesh.cyl(0.045, 0.045, 0.024, 12), Vector3(0, 0.03, 0), Vector3(90, 0, 0), steel],
				[ProcMesh.box(Vector3(0.1, 0.045, 0.024)), Vector3(0, 0.255, 0), Vector3.ZERO, steel], [ProcMesh.box(Vector3(0.03, 0.06, 0.024)), Vector3(-0.036, 0.3, 0), Vector3(0, 0, 8), steel],
				[ProcMesh.box(Vector3(0.03, 0.06, 0.024)), Vector3(0.036, 0.3, 0), Vector3(0, 0, -8), steel]]
		"claw":  # hangs from its top end
			p = [[ProcMesh.cyl(0.035, 0.035, 0.42, 10), Vector3(0, -0.21, 0), Vector3.ZERO, steel], [ProcMesh.cyl(0.075, 0.055, 0.12, 12), Vector3(0, -0.46, 0), Vector3.ZERO, Color(0.85, 0.47, 0.17)],
				[ProcMesh.sphere(0.03, 10, 6), Vector3(0, -0.46, 0.065), Vector3.ZERO, Color(1.0, 0.8, 0.45)]]
			for s: float in [-1.0, 1.0]:
				p.append([ProcMesh.box(Vector3(0.028, 0.15, 0.05)), Vector3(s * 0.075, -0.57, 0), Vector3(0, 0, s * 32), cream])
				p.append([ProcMesh.box(Vector3(0.026, 0.12, 0.045)), Vector3(s * 0.082, -0.685, 0), Vector3(0, 0, s * -28), cream])
	return ProcMesh.merge(p.map(func(r: Array) -> Dictionary: return ProcMesh.part(r[0], ProcMesh.xf(r[1], r[2]), (r[3] as Color).srgb_to_linear())))
