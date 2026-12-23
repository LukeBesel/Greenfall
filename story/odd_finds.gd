class_name OddFinds
extends Node
## Now and then the trash Lumi scoops himself holds something odd (data/odd_finds.json): it pops out of his
## chest, he holds it up for a few seconds with one thought about it, and it goes to the Lost and found crate
## by the workbench at Landing Yard, for good. The pickup itself is untouched. They come about every eight
## minutes of real scooping, each once, and only while play is free (Banter.hands_free). The left boots are a
## running joke: when the right one turns up at last, the pair waits on a mat beside the crate.
## Not the Museum: these are on no list, pay nothing and are asked for by nobody.
## GameState.flags.odd_finds {w, next, first, order, got, pair}. A find is kept the moment it pops out.
## Dev: --odd-find[=ID] skips the lesson and holds that one up again and again; --odd-shelf[=N] fills the crate
## with the first N, or all (then walk up to it for the pair; --odd-shelf=pair: it stands there already).

const FLAG: String = "odd_finds"
const CRATE: String = "OddCrate"
## On the start yard's south edge, four metres from the workbench, facing the yard (site metres).
const SPOT := Vector3(-3.7, 0.07, 9.95)
const MAT_AT := Vector3(0.36, 0.0, 0.42)
const PAIR: Array[String] = ["boot_right", "boot_12"]
const PAIR_NEAR_M: float = 5.0

static var _cfg: Dictionary = {}

var world: Node
var crate: Node3D
var held: Held
var rng := RandomNumberGenerator.new()
var _last: float = -1.0
var _made: Node3D        # the next one, built a few seconds ahead
var _made_id: String = ""
var _solo: Dictionary = {}  # id -> node, those that joined the crate since the game was loaded
var _body: StaticBody3D
var _tick: Timer


# --- Data and memory -----------------------------------------------------------------------------

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json("res://data/odd_finds.json")
	return _cfg


static func def(id: String) -> Dictionary:
	for d: Dictionary in cfg()["finds"]:
		if d["id"] == id:
			return d
	return {}


static func got() -> Array:
	var s: Variant = GameState.flags.get(FLAG)
	return (s as Dictionary).get("got", []) if s is Dictionary else []


func st() -> Dictionary:
	var s: Variant = GameState.flags.get(FLAG)
	if not s is Dictionary:
		var played: float = float(GameState.stats.get("time_played", 0.0))
		var old: bool = played > float(cfg()["first_s"][1])
		s = {"w": 0.0, "next": _between("old_save_s") if old else 0.0, "first": 0.0 if old else _between("first_s"),
			"order": shuffled(), "got": [], "pair": false}
		GameState.flags[FLAG] = s
	return s


func _between(key: String) -> float:
	return rng.randf_range(float(cfg()[key][0]), float(cfg()[key][1]))


## Every find's id once: the ones with a fixed place on it, the others in a new order each game.
func shuffled() -> Array:
	var loose: Array = []
	var fixed: Dictionary = {}
	for d: Dictionary in cfg()["finds"]:
		if d.has("at"):
			fixed[int(d["at"])] = d["id"]
		else:
			loose.append(d["id"])
	var out: Array = []
	for i: int in (cfg()["finds"] as Array).size():
		out.append(fixed[i] if fixed.has(i) else loose.pop_at(rng.randi() % loose.size()))
	return out


## The next one to turn up ("" when all have).
func next_id() -> String:
	var s := st()
	var order: Array = s["order"]
	for d: Dictionary in cfg()["finds"]:  # one added to the game later
		if not d["id"] in order:
			order.append(d["id"])
	for id: Variant in order:
		var d := def(str(id))
		if not id in (s["got"] as Array) and not d.is_empty() and (str(d.get("needs", "")) != "juno" or _juno()):
			return str(id)
	return ""


func _juno() -> bool:
	return Glim.is_found()


# --- In play ---------------------------------------------------------------------------------------

static func attach(so: SliceOrbit) -> void:
	if so.sites == null or so.sites.sm == null or so.sites.sm.planet_id != "verdance":
		return
	var f := OddFinds.new()
	f.name = "OddFinds"
	f.world = so.w
	so.w.add_child(f)
	if DevHooks.has("odd-shelf"):
		var s := f.st()
		var how := DevHooks.get_s("odd-shelf", "")
		s["got"] = (s["order"] as Array).slice(0, int(how) if int(how) > 1 else 24)
		s["pair"] = how == "pair"
	if not got().is_empty():
		await f._stand_crate(so, false)


func _ready() -> void:
	rng.randomize()
	EventBus.junk_scooped.connect(_on_scooped)
	_tick = Timer.new()
	_tick.timeout.connect(_look)
	add_child(_tick)
	if DevHooks.has("odd-find"):
		_tick.start(1.0)


func _exit_tree() -> void:
	if is_instance_valid(_made):
		_made.free()


func _on_scooped(_type: String, _at: Vector3) -> void:
	var s := st()
	var now: float = float(GameState.stats.get("time_played", 0.0))
	if _last >= 0.0:
		s["w"] = float(s["w"]) + clampf(now - _last, 0.0, float(cfg()["work_gap_s"]))
	_last = now
	if held or now < float(s["first"]) or float(s["w"]) < float(s["next"]) - 5.0:
		return
	var id := next_id()
	if id == "":
		return
	if _made_id != id:  # built on a piece before the one it comes with
		if is_instance_valid(_made):
			_made.free()
		_made = OddProps.build(id)
		_made_id = id
		return
	if float(s["w"]) >= float(s["next"]) and free_now():
		find(id)


## Play is free and nobody has the message bar.
func free_now() -> bool:
	var talk := world.get_node_or_null("Banter") as Banter if world else null
	var bar := Subtitles.current
	return talk != null and talk.hands_free() and talk.playing.is_empty() and is_instance_valid(bar) and bar.story_toast_ready()


## `id` turns up: Lumi's from this moment on.
func find(id: String) -> void:
	keep(id)
	print("[odd] find: %s at %.1f min" % [id, float(GameState.stats.get("time_played", 0.0)) / 60.0])
	_show(id)


func keep(id: String) -> void:
	var s := st()
	if not id in (s["got"] as Array):
		(s["got"] as Array).append(id)
	s["next"] = float(s["w"]) + _between("gap_s")
	if def(id).has("hushes"):
		Banter.mark_seen(str(def(id)["hushes"]))


func _show(id: String) -> void:
	var lumi := world.get("patch") as Patch if world else null
	if lumi == null:
		return
	held = Held.new()
	held.id = id
	held.finds = self
	held.thing = _made if _made_id == id and is_instance_valid(_made) else OddProps.build(id)
	_made = null
	_made_id = ""
	held.line = str(def(id)["line"])
	lumi.add_child(held)


## Lumi let go of it: it stands in the crate now.
func _shown(id: String, thing: Node3D) -> void:
	held = null
	if not is_inside_tree():
		return
	if crate == null:
		await _stand_crate(world.get("orbit") as SliceOrbit, true)
	if crate == null or _solo.has(id):
		thing.queue_free()
		return
	_put(id, thing)
	if id == "boot_right":
		_watch()


# --- The crate ----------------------------------------------------------------------------------------

func place_of(id: String) -> int:
	return got().find(id)


func crate_xf(so: SliceOrbit) -> Transform3D:
	return (so.yard_slot("bench", Vector3.ZERO)[0] as Node3D).global_transform * Transform3D(Basis(Vector3.UP, PI), SPOT)


func _stand_crate(so: SliceOrbit, now: bool) -> void:
	if crate or so == null or so.globe == null or so.globe.site_manager == null or so.globe.site_manager.prefab(0) == null:
		return
	crate = OddProps.build("crate")
	crate.name = CRATE
	world.add_child(crate)
	crate.global_transform = crate_xf(so)
	_body = StaticBody3D.new()
	_body.collision_layer = 0
	_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = PropColliders.box_shape(Vector3(OddProps.PLACE_W * OddProps.ROW + 0.12, 1.9, OddProps.DEEP + 0.06))
	cs.position.y = 0.95
	_body.add_child(cs)
	crate.add_child(_body)
	_watch()
	if now:
		if not Settings.reduced_motion:
			crate.scale = Vector3(1, 0.05, 1)
			crate.create_tween().tween_property(crate, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Audio.play_at("thunk", crate.global_position, 0.9, -8.0, 0.04, "", 8.0, 40.0)
	else:
		# What stands there already is one mesh a board, but for the two boots of the pair.
		var all := got()
		for tier: int in 4:
			var row: Dictionary = {}
			for i: int in range(tier * OddProps.ROW, mini((tier + 1) * OddProps.ROW, all.size())):
				if not str(all[i]) in PAIR and not def(str(all[i])).is_empty():
					row[i] = str(all[i])
			if not row.is_empty():
				await BuildBudget.check("odd finds")
				if is_instance_valid(crate):
					crate.add_child(OddProps.shelf(row))
		if st()["pair"]:
			_stand_pair(false)
		else:
			for id: String in PAIR:
				if id in all:
					_put(id, OddProps.build(id))
	_far_off(crate)
	print("[odd] crate: %d in it%s" % [got().size(), ", the pair by it" if st()["pair"] else ""])


## Nothing of it is drawn from across the town.
func _far_off(n: Node) -> void:
	for g: Node in n.find_children("*", "MeshInstance3D", true, false):
		(g as MeshInstance3D).visibility_range_end = 60.0


func _put(id: String, thing: Node3D) -> void:
	if thing.get_parent():
		thing.reparent(crate, false)
	else:
		crate.add_child(thing)
	var i: int = maxi(place_of(id), 0)
	thing.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float((i * 37) % 17) - 8.0)).scaled(Vector3.ONE * OddProps.shelf_scale(OddProps.kit(id))), OddProps.place(i))
	var a := thing.get_node_or_null("Anim") as Node3D
	if a:
		a.transform = Transform3D(Basis.from_scale(OddProps.kit(id).anim_rest), OddProps.kit(id).anim_at)
		(a as MeshInstance3D).material_override = EggProps.vc()
	_solo[id] = thing
	_far_off(thing)


func _watch() -> void:
	if _tick.is_stopped():
		_tick.start(1.0)


## Once a second, only while something waits for Lumi: the crate turns solid when he does not stand in it, and
## the pair is put together when he comes by.
func _look() -> void:
	var lumi := world.get("patch") as Patch
	if lumi == null or Loader.active:
		return
	if DevHooks.has("odd-find"):
		_dev()
		return
	var off: float = lumi.global_position.distance_to(crate.global_position) if crate else INF
	var solid: bool = crate == null or _body.collision_layer != 0
	if not solid and off > 1.9:
		_body.collision_layer = PhysLayers.PROP
		(world.get("orbit") as SliceOrbit)._queue_home_obstacles()
		solid = true
	var waits: bool = _solo.has("boot_right") and _solo.has("boot_12") and not st()["pair"]
	if waits and held == null and off < PAIR_NEAR_M and off > 1.2 and free_now():
		st()["pair"] = true
		_stand_pair(true)
		waits = false
	if solid and not waits:
		_tick.stop()


## The right boot beside a left one, on a mat, for whoever needs them.
func _stand_pair(now: bool) -> void:
	var mat := OddProps.build("mat")
	crate.add_child(mat)
	mat.position = MAT_AT
	_far_off(mat)
	for k: int in 2:
		var id: String = PAIR[k]
		var b: Node3D = _solo.get(id)
		if b == null:
			b = OddProps.build(id)
			crate.add_child(b)
			_solo[id] = b
			_far_off(b)
		var to := MAT_AT + Vector3(-0.085 + 0.17 * k, 0.02, -0.03)
		if not now or Settings.reduced_motion:
			b.transform = Transform3D(Basis(), to)
			continue
		var from := b.position
		var tw := b.create_tween()
		tw.tween_interval(0.4 + 0.55 * k)
		tw.tween_method(func(t: float) -> void:
			b.position = from.lerp(to, t) + Vector3(0, sin(PI * t) * 0.3, 0.35 * sin(PI * t))
			, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(b, "scale", Vector3.ONE, 0.55)
		tw.parallel().tween_property(b, "rotation", Vector3.ZERO, 0.55)
		tw.tween_callback(func() -> void: Audio.play_at("thud", b.global_position, 1.5 + 0.2 * k, -12.0, 0.02, "", 8.0, 40.0))
	if now:
		print("[odd] the pair")
		var talk := world.get_node_or_null("Banter") as Banter
		if talk:
			talk.say(str(cfg()["pair"]["line"]))
		var lumi := world.get("patch") as Patch
		if lumi and lumi.model:
			lumi.model.set_happy(1.0)
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				if is_instance_valid(lumi):
					lumi.model.set_happy(0.5))


func _dev() -> void:
	var lesson := world.get("tutorial") as Tutorial
	if lesson and not lesson.done():
		lesson.skip()
	if held == null and free_now():
		var id := DevHooks.get_s("odd-find", "")
		find(id if not def(id).is_empty() else (next_id() if next_id() != "" else "trophy"))


# --- In his hands ------------------------------------------------------------------------------------

## The thing over Lumi's head: out of the chest, a turn, still while it is read, then off to the crate.
class Held:
	extends Node3D

	const RISE_S: float = 0.55
	const ACT_S: float = 1.1
	const GO_S: float = 0.8
	const SIZE: float = 1.7

	var id: String
	var line: String
	var thing: Node3D
	var finds: OddFinds
	var t: float = 0.0
	var hold: float = 3.0
	var _said: bool = false
	var _acted: bool = false
	var _going: bool = false
	var _from := Vector3.ZERO
	var _to := Vector3.ZERO
	var _done: bool = false

	func _ready() -> void:
		name = "OddFind"
		top_level = true
		add_child(thing)
		hold = maxf(float(OddFinds.cfg()["hold_s"]), Banter.read_s(tr(line)) - 0.3)
		Audio.play("pop", 0.9, -12.0)
		_process(0.0)

	func _exit_tree() -> void:
		_let_go()

	func _let_go() -> void:
		if _done:
			return
		_done = true
		if is_instance_valid(finds) and finds.is_inside_tree() and is_instance_valid(thing) and not is_queued_for_deletion() and is_inside_tree():
			remove_child(thing)
			thing.transform = Transform3D.IDENTITY
			finds._shown(id, thing)
		elif is_instance_valid(finds):
			finds.held = null

	func _process(delta: float) -> void:
		var lumi := get_parent() as Patch
		if lumi == null or _done:
			return
		t += delta
		var up: Vector3 = lumi.up()
		var side: float = 0.0 if lumi.carried.is_empty() else 0.62  # beside the bales on his back
		var over: Vector3 = lumi.global_position + up * 1.42 + lumi.global_basis.x * side
		var cam := get_viewport().get_camera_3d()
		var to_cam: Vector3 = (cam.global_position - over) if cam else lumi.global_basis.z
		to_cam = (to_cam - up * to_cam.dot(up)).normalized()
		if to_cam.length() < 0.5:
			to_cam = lumi.global_basis.z
		var facing := Basis(up.cross(to_cam).normalized(), up, to_cam)
		var calm: bool = Settings.reduced_motion
		var rise: float = clampf(t / RISE_S, 0.0, 1.0)
		var ease_: float = 1.0 - pow(1.0 - rise, 3.0)
		var turn: float = 0.0 if calm else -TAU * pow(1.0 - clampf(t / 1.0, 0.0, 1.0), 2.0) + sin(maxf(t - 1.0, 0.0) * 1.5) * 0.4
		var at: Vector3 = lumi.model.chest_world().lerp(over, ease_) + up * (0.0 if calm else sin(t * 2.2) * 0.02 * rise)
		var s: float = SIZE * lerpf(0.15, 1.0, ease_)
		if not _said and t > RISE_S:
			_said = true
			var talk := finds.world.get_node_or_null("Banter") as Banter
			if talk:
				talk.say(line)
		if not _acted and t > ACT_S:
			_acted = true
			_act(lumi, calm)
		if t > RISE_S + hold and not _going:
			_going = true
			_from = at
			Audio.play("whoosh", 1.4, -20.0)
		if _going:
			var k: float = clampf((t - RISE_S - hold) / GO_S, 0.0, 1.0)
			var near: bool = finds.crate != null and finds.crate.global_position.distance_to(_from) < 14.0
			if near:
				_to = finds.crate.to_global(OddProps.place(maxi(finds.place_of(id), 0)))
			else:  # away over the roofs, towards the yard
				var so := finds.world.get("orbit") as SliceOrbit
				var home: Vector3 = finds.crate_xf(so).origin - _from if so else up
				_to = _from + (home - up * home.dot(up)).normalized() * 7.0 + up * 3.5
			at = _from.lerp(_to, k * k) + up * sin(PI * k) * 0.7
			s = lerpf(SIZE, 0.8 if near else 0.04, k * k)
			if k >= 1.0:
				_let_go()
				queue_free()
				return
		global_transform = Transform3D(facing * Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * s), at)
		# A film, a screen or a flight has the player: it is in the crate already.
		if lumi.cine_hold or Loader.active or not lumi.is_visible_in_tree():
			_let_go()
			queue_free()

	## What some of them do, once.
	func _act(lumi: Patch, calm: bool) -> void:
		var a := thing.get_node_or_null("Anim") as MeshInstance3D
		var tw := thing.create_tween()
		tw.tween_interval(0.01)
		match id:
			"umbrella":
				Audio.play("whoosh", 1.5, -14.0)
				tw.tween_property(a, "scale", Vector3.ONE, 0.01 if calm else 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_interval(hold - 1.6)
				tw.tween_property(a, "scale", OddProps.kit(id).anim_rest, 0.3)
			"clock":
				Audio.play("phone_ring", 1.7, -15.0, 0.0)
				if not calm:
					for i: int in 14:
						tw.tween_property(thing, "rotation:z", 0.09 if i % 2 else -0.09, 0.045)
					tw.tween_property(thing, "rotation:z", 0.0, 0.05)
			"chicken":
				for i: int in 2:
					tw.tween_callback(func() -> void: Audio.play("quack", 1.75 + 0.15 * i, -10.0))
					if not calm:
						tw.tween_property(a, "scale", Vector3(1.22, 0.72, 1.22), 0.09)
						tw.tween_property(a, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					tw.tween_interval(0.35)
			"card":
				OddBales.sing(tw, self, 1.6, -13.0)
			"bell":
				Audio.play("ding", 1.6, -9.0)
				if not calm:
					tw.tween_property(a, "position:y", 0.085, 0.05)
					tw.tween_property(a, "position:y", 0.1, 0.12)
			"toy":
				for i: int in 6:
					tw.tween_callback(func() -> void: Audio.play("tick", 1.2 if i % 2 else 1.05, -14.0))
					if not calm:
						tw.tween_property(a, "rotation:z", 0.14 if i % 2 else -0.14, 0.2)
					tw.tween_interval(0.08)
				tw.tween_property(a, "rotation:z", 0.0, 0.1)
			"bulb":
				Audio.play("click", 1.3, -14.0)
				a.material_override = Mats.lamp(Color(1.0, 0.82, 0.5), 1.6)
			"door":
				for i: int in 3:
					tw.tween_callback(func() -> void: Audio.play("thunk", 1.9, -13.0, 0.01))
					tw.tween_interval(0.16)
			"remote":
				Audio.play("click", 1.0, -10.0)
				_street_lamp(lumi, calm)
			"boot_right":
				Audio.play("chime", 1.0, -13.0)
				lumi.model.set_happy(1.0)
				tw.tween_interval(3.0)
				tw.tween_callback(func() -> void:
					if is_instance_valid(lumi):
						lumi.model.set_happy(0.5))

	## The nearest lamp that is on goes off, on, off and on again.
	func _street_lamp(lumi: Patch, calm: bool) -> void:
		var best: Light3D = null
		var d: float = 60.0
		for n: Node in get_tree().get_nodes_in_group(YardArt.NIGHT_GROUP):
			var l := n as Light3D
			if l and l.is_visible_in_tree() and l.global_position.distance_to(lumi.global_position) < d:
				d = l.global_position.distance_to(lumi.global_position)
				best = l
		if best == null or calm:
			return
		var tw := best.create_tween()
		for on: bool in [false, true, false, true]:
			tw.tween_callback(func() -> void: best.visible = on)
			tw.tween_interval(0.55)
