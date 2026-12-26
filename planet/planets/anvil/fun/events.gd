extends FunPart
## Things that happen by themselves at Anvil's bases: a loose ore cart, a valve that whistles, three
## lost crates. One every 7 to 12 minutes of free play, never the same twice running. Each is a unit
## of its own (events_<id>.gd on events_unit.gd) that invites Lumi over, can be ignored, and ends by
## itself. Texts and numbers: data/planets/anvil/fun/events.json.
##
## Saved: {next_s, last, seen: {id: times}, active: {id, site, data}}. A quit in the middle starts the
## same event again at the same place; flying off drops it.
## Dev: --fun-event=ID[,ID]  that one at the first free moment (and the ones fun_play walks)
##      --fun-event-hold=1   fun_play only starts it, to save in the middle; the next run plays it out

const Unit := preload("res://planet/planets/anvil/fun/events_unit.gd")
const Props := preload("res://planet/planets/anvil/fun/events_props.gd")
const IDS: Array[String] = ["cart", "magnet", "valve", "ring", "balloon", "trolley", "drums", "vending", "slag", "crates"]
const PAD_M: float = 13.0      # clear of the rocket and its boarding ground
const ANCHOR_M: float = 5.0    # from anything E works on
const LAND_M: float = 95.0
const LANE_STEP_M: float = 1.0

var unit: Unit  # the one that is on, or null
var _old: Array[Unit] = []  # over, but still lying about
var _starting: bool = false
var _poll: float = 0.0
var _anchors: PackedVector3Array = []
var _dev_done: bool = false
var _probe: PhysicsShapeQueryParameters3D


static func looks() -> Dictionary:
	var out: Dictionary = {"cart": Props.cart(), "magnet": Props.crane(), "valve": Props.valve(), "flue": Props.flue(), "balloon": Props.balloon(),
		"trolley": Props.trolley(), "drum": Props.drum(), "bell": Props.bell_post(), "vending": Props.vending(), "scrap": Props.scrap()}
	(out["scrap"] as Node3D).get_child(0).position.y = 1.0
	Props.lit(out["vending"].get_node("Panel") as MeshInstance3D).set_shader_parameter("energy", 1.2)
	(out["vending"].get_node("Gift") as Node3D).visible = true
	(out["trolley"].get_node("Cover") as Node3D).position += Vector3(0.0, 0.3, 0)
	for k: int in 3:
		out["crate%d" % k] = Props.crate(k)
		out["slag%d" % k] = Props.slag(k, 0.3 + 0.1 * k)
	return out


func st() -> Dictionary:
	return AnvilFun.state("events")


# --- When (the one place to replace once the shared world events run on round planets) ------------

func tick(dt: float) -> void:
	_clear_old()
	if unit != null or _starting or not fun.awake(fun.site):
		return
	var s: Dictionary = st()
	s["next_s"] = float(s.get("next_s", _cfg("first_s", 360.0))) - dt
	if DevHooks.has("fun-event") and not DevHooks.has("fun-play") and not _dev_done and quiet():
		_dev_done = true
		begin(DevHooks.get_s("fun-event", "").get_slice(",", 0))
	elif float(s["next_s"]) <= 0.0 and quiet():
		_start_next()


func _start_next() -> void:
	var s: Dictionary = st()
	s["next_s"] = _cfg("retry_s", 45.0)  # unless one starts
	var open: Array[String] = []
	for id: String in IDS:
		if id == str(s.get("last", "")):
			continue
		var u: Unit = make(id)
		if u.can_start(fun.site):
			open.append(id)
		u.free()
	# The ones he has met least come first.
	open.shuffle()
	open.sort_custom(func(a: String, b: String) -> bool: return times(a) < times(b))
	for id: String in open.slice(0, 3):
		if await begin(id):
			return


func _cfg(key: String, fallback: float) -> float:
	return float(AnvilFun.data("events").get(key, fallback))


func times(id: String) -> int:
	return int((st().get("seen", {}) as Dictionary).get(id, 0))


## Nobody is telling a story, carrying a job's things or cooling down, and the base is not closing.
func quiet() -> bool:
	if not fun.free_to_play() or not fun.may_talk() or fun.lumi().thermal.needs_gauge() or world.get("building") == true:
		return false
	var wren: Wren = world.get("wren") as Wren
	if wren != null and wren.queued() > 0:
		return false
	var closing: Node = fun.parts.get("spotless")
	if closing != null and closing.call("busy"):
		return false
	for step: Dictionary in HubPlan.chain("anvil", fun.site):
		if step["do"] == "job" and not (HubPlan.job_peek(fun.site, str(step["id"])).get("load", []) as Array).is_empty():
			return false
	return true


# --- One event, from start to end ----------------------------------------------------------------

func make(id: String) -> Unit:
	var u: Unit = (load("res://planet/planets/anvil/fun/events_%s.gd" % id) as GDScript).new()
	u.id = id
	u.name = id.to_pascal_case()
	u.part = self
	u.fun = fun
	u.world = world
	u.site = fun.site
	u.cfg = AnvilFun.data("events").get(id, {})
	return u


func begin(id: String, kept: Dictionary = {}) -> bool:
	if _starting or unit != null:
		return false
	_starting = true
	var u: Unit = make(id)
	var here: int = fun.site
	_anchors = _anchor_points()
	var xf: Variant = await u.place(kept)
	_starting = false
	if xf == null or fun.site != here:
		u.free()
		return false
	unit = u
	u.resumed = not kept.is_empty()
	keep(u, xf)
	u.finished.connect(_on_finished.bind(u), CONNECT_ONE_SHOT)
	var s: Dictionary = st()
	s["last"] = id
	s["active"] = {"id": id, "site": here, "data": u.resume_data()}
	u.start()
	return true


func _on_finished(_took_part: bool, u: Unit) -> void:
	var s: Dictionary = st()
	s.erase("active")
	if not s.get("seen") is Dictionary:
		s["seen"] = {}
	s["seen"][u.id] = times(u.id) + 1
	s["next_s"] = randf_range(_cfg("gap_from_s", 420.0), _cfg("gap_to_s", 720.0))
	_old.append(u)
	unit = null


## What the two say about it. An answer to something Lumi did waits until the bar is free; anything
## else is said now or not at all.
func speak(beats: Array, answer: bool) -> void:
	var here: int = fun.site
	for k: int in 24:
		if beats.is_empty() or fun.site != here:
			return
		if answer:
			fun.set("_talk_t", 0.0)
		if fun.chat(beats) or not answer:
			return
		await get_tree().create_timer(0.5, false).timeout


## What is left of an event goes when nobody is looking, or from far off.
func _clear_old() -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	for k: int in range(_old.size() - 1, -1, -1):
		var u: Unit = _old[k]
		if not is_instance_valid(u):
			_old.remove_at(k)
			continue
		var gone: bool = true
		for at: Vector3 in u.leftovers():
			var away: float = u.lumi_m(at)
			var seen: bool = cam != null and cam.is_position_in_frustum(at + u.up())
			gone = gone and (away > 75.0 or (away > 14.0 and not seen))
		if gone:
			u.queue_free()
			_old.remove_at(k)


func on_arrive(i: int) -> void:
	var s: Dictionary = st()
	s["next_s"] = maxf(float(s.get("next_s", _cfg("first_s", 360.0))), _cfg("settle_s", 60.0))
	var was: Variant = s.get("active")
	if not was is Dictionary:
		return
	s.erase("active")
	if int(was["site"]) == i and str(was["id"]) in IDS:
		begin(str(was["id"]), was["data"])


func on_leave(_i: int) -> void:
	st().erase("active")
	unit = null
	_old.clear()


## An event stands still while a screen, a film or a flight has the player.
func _process(delta: float) -> void:
	if unit == null:
		return
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.3
	unit.process_mode = Node.PROCESS_MODE_INHERIT if fun.free_to_play() else Node.PROCESS_MODE_DISABLED


# --- Ground --------------------------------------------------------------------------------------

## The ground one sees: a base lies on a floor of its own, a little over the planet's.
func ground_at(p: Vector3) -> Vector3:
	var g: Vector3 = fun.field().terrain.ground(p.normalized())
	var u: Vector3 = g.normalized()
	var ray := PhysicsRayQueryParameters3D.create(g + u * 1.4, g - u * 0.3, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return hit["position"] if not hit.is_empty() else g


func _anchor_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for e: Dictionary in (world.get("interactables") as Interactables).get("_items"):
		var n: Variant = e["node"]
		if is_instance_valid(n) and (n as Node3D).is_inside_tree():
			out.append((n as Node3D).global_position)
	for v: Vector3 in fun.call("_taken", fun.site):
		out.append(v)
	var build: Variant = fun.purpose.build_target()
	if build is Vector3:
		out.append(build)
	return out


## Dry, level and free of walls, props and heaps, r metres round.
func is_open(p: Vector3, r: float, reach: TargetReach) -> bool:
	if reach.why_ground(p.normalized()) != "":
		return false
	if _probe == null:
		_probe = PhysicsShapeQueryParameters3D.new()
		_probe.shape = BoxShape3D.new()
		_probe.collision_mask = PhysLayers.SOLID | PhysLayers.MOUND | PhysLayers.CUBE
	(_probe.shape as BoxShape3D).size = Vector3(r * 2.0, 1.1, r * 2.0)
	var g: Vector3 = ground_at(p)
	_probe.transform = Transform3D(SphereGrid.frame(g), g + g.normalized() * 0.9)
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(_probe, 8):
		if not (hit["collider"] as Node).is_in_group("ground"):
			return false
	return true


func _allowed(p: Vector3, gap_m: float) -> bool:
	if p.distance_to(fun.pad(fun.site)) < PAD_M or p.distance_to(fun.pad(fun.site)) > LAND_M:
		return false
	for a: Vector3 in _anchors:
		if a.distance_to(p) < gap_m:
			return false
	return true


## Which way the player looks, along the ground.
func _ahead() -> Vector3:
	var him: Patch = fun.lumi()
	var cam: Camera3D = get_viewport().get_camera_3d()
	var way: Vector3 = (-cam.global_basis.z if cam else him.forward()).slide(him.up())
	return way.normalized() if way.length() > 0.1 else him.forward()


## An open point between near and far metres of Lumi that he can walk to, ahead of him when there is
## one (Vector3.ZERO: none). One reach test a frame. Await it.
func open_spot(near: float, far: float, room_m: float) -> Vector3:
	var from: Vector3 = fun.lumi().global_position
	var here: int = fun.site
	var reach: TargetReach = TargetReach.for_world(world, true)
	for k: int in 72:
		@warning_ignore("integer_division")
		var turn: float = (k / 2) * 0.26 * (1.0 if k % 2 else -1.0) + randf_range(-0.1, 0.1)
		var p: Vector3 = ground_at(from + _ahead().rotated(from.normalized(), turn) * randf_range(near, far))
		if not _allowed(p, ANCHOR_M) or not is_open(p, room_m, reach):
			continue
		await get_tree().process_frame
		if fun.site != here:
			return Vector3.ZERO
		if reach.reach(p) == "":
			return p
	return Vector3.ZERO


## A straight way over open ground past Lumi, most_m long at best: ground points a step apart (empty
## when nothing of least_m is free). Await it.
func lane(least_m: float, most_m: float, half_m: float) -> PackedVector3Array:
	var from: Vector3 = fun.lumi().global_position
	var here: int = fun.site
	var reach: TargetReach = TargetReach.for_world(world, true)
	var best := PackedVector3Array()
	for k: int in 40:
		await get_tree().process_frame
		if fun.site != here:
			return PackedVector3Array()
		@warning_ignore("integer_division")
		var turn: float = (k / 2) * 0.3 * (1.0 if k % 2 else -1.0)
		var mid: Vector3 = from + _ahead().rotated(from.normalized(), turn) * randf_range(5.0, 11.0)
		if not _allowed(mid, 3.0) or not is_open(mid, half_m, reach):
			continue
		var way: Vector3 = _ahead().rotated(from.normalized(), turn + PI * 0.5 + randf_range(-0.7, 0.7)) * (1.0 if randf() < 0.5 else -1.0)
		var line := PackedVector3Array([ground_at(mid)])
		for side: float in [-1.0, 1.0]:
			for step: int in range(1, int(most_m * 0.5 / LANE_STEP_M) + 1):
				var p: Vector3 = mid + way * side * step * LANE_STEP_M
				if not _allowed(p, 3.0) or not is_open(p, half_m, reach):
					break
				if side > 0.0:
					line.append(ground_at(p))
				else:
					line.insert(0, ground_at(p))
		if line.size() > best.size():
			best = line
		if best.size() > int(most_m * 0.85):
			break
	return best if best.size() > int(least_m) and reach.reach(best[0]) == "" else PackedVector3Array()


## The same way again from its two ends (a load).
func lane_between(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n: int = maxi(1, int(a.distance_to(b) / LANE_STEP_M))
	for k: int in n + 1:
		out.append(ground_at(a.lerp(b, k / float(n))))
	return out


## A point m metres along a lane.
static func along(line: PackedVector3Array, m: float) -> Vector3:
	var f: float = clampf(m / LANE_STEP_M, 0.0, line.size() - 1.001)
	return line[int(f)].lerp(line[int(f) + 1], f - int(f))


# --- Dev -----------------------------------------------------------------------------------------

## Dev: a few robots at this base, when it has none.
func dev_crew() -> void:
	var crew: SphereCrew = fun.crew()
	for u: Dictionary in crew.near_units():
		if OrbitUp.ground_dist((u["bot"] as Node3D).global_position, fun.pad(fun.site)) < 40.0:
			return
	var land: SphereField = fun.field()
	var hub: int = land.grid.cell_at(fun.pad(fun.site))
	var yard: PackedInt32Array = land.grid.neighbors(hub)
	for k: int in 4:
		crew.spawn(["scoopie", "haulbug", "scoopie", "scoopie"][k], 1, yard[k], hub)


func play_through(_i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	dev_crew()
	if DisplayServer.get_name() != "headless":  # drawn without a graphics card: a frame takes seconds
		Engine.max_physics_steps_per_frame = 24
	var hold: bool = DevHooks.get_f("fun-event-hold", 0.0) > 0.0
	if unit != null and unit.resumed:
		print("[fun] ok    %s is back after the load, %.1f m from Lumi" % [unit.id, unit.lumi_m(unit.global_position)])
		return await _walk(unit, snap)
	for id: String in DevHooks.get_s("fun-event", ",".join(IDS)).split(",", false):
		for tries: int in 3:
			if await begin(id):
				break
		if unit == null:
			bad.append("%s found no ground" % id)
			continue
		if hold:
			print("[fun] ok    %s left in the middle: %s" % [id, st()["active"]])
			return bad
		bad.append_array(await _walk(unit, snap))
	return bad


func _walk(u: Unit, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var had: float = GameState.get_currency("parts").to_float()
	var said: Array[String] = await u.demo(snap)
	for k: int in 80:
		if u.over:
			break
		await get_tree().create_timer(0.5).timeout
	if not u.over or not u.handled:
		said.append("not finished by Lumi")
	if st().has("active"):
		said.append("still marked as on")
	var got: float = GameState.get_currency("parts").to_float() - had
	if got < float(u.cfg.get("parts", 0)):
		said.append("paid %.0f" % got)
	for what: String in said:
		bad.append("%s: %s" % [u.id, what])
	print("[fun] %s  event %s, %.0f Parts" % ["ok  " if said.is_empty() else "FAIL", u.id, got])
	return bad
