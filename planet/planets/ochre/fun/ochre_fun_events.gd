extends OchreFunPart
## The events that only Ochre has: about every ten minutes one small thing happens near Lumi, wherever
## he is on the ground. Each has a row "ochre_<id>" in data/events.json (how long, how near, how much free
## ground, daylight, robots) and a script of its own (ochre_fun_events_<id>.gd, see _base.gd for the shape).
## WorldEvents knows only its own four kinds and has no place for a planet's: the rows are "enabled": false for
## it, and here is when, which and where. The two never run together (Surprises), nor over a race.
##   shade    the second sun gives everybody a second shadow, and Lumi's has its own mind
##   siren    the blasting notice: a solemn countdown to a very small pop
##   wheel    a truck's wheel rolls past and stops for him
##   whistle  the shift clock blows and every near robot looks at it
##   kite     a painted sheet of plastic lies down in front of him
##   light    a patch of mirror light that keeps just out of reach
## Saved in state(): wait (s of play until the next), seen {id: n}, last [id, id], said {line: true}.
## A running one is not saved: after a load the next is simply on its way.

const KINDS: Array[String] = ["shade", "siren", "wheel", "whistle", "kite", "light"]
const FIRST_S: float = 260.0
const GAP_S := Vector2(480.0, 720.0)
const LOAD_S: float = 70.0      # never right after a load
const RETRY_S: float = 1.5      # no fitting place: look again, for the next kind
const LOST_M: float = 130.0     # Lumi went away
const PAD_M: float = 27.0       # the bases' machines stand within this
const DAY: float = 0.75

static var _scripts: Dictionary = {}

var running: Node3D
var _try: float = 0.0
var _tries: int = 0
var _left: Array[Node3D] = []   # what lies about after its event
var _warm: bool = true


static func script_of(kind: String) -> GDScript:
	if not _scripts.has(kind):
		_scripts[kind] = load("res://planet/planets/ochre/fun/ochre_fun_events_%s.gd" % kind)
	return _scripts[kind]


## What an event needs, from its row: {secs, near (m from Lumi, least and most), clear (m of free ground), day (needs
## both suns), robots (least number near)}. {} when it has none.
static func about(kind: String) -> Dictionary:
	var row: Dictionary = WorldEvents.def("ochre_" + kind)
	if row.is_empty():
		return {}
	var near: Array = row.get("near_m", [0.0, 0.0])
	return {"secs": float(row.get("duration_s", 48.0)), "near": Vector2(float(near[0]), float(near[1])), "clear": float(row.get("clear_m", 0.0)),
		"day": bool(row.get("daylight", false)), "robots": int((row.get("requires", {}) as Dictionary).get("robots", 0))}


func plan() -> void:
	var s: Dictionary = state()
	s["wait"] = maxf(float(s.get("wait", FIRST_S)), LOAD_S)
	for k: String in KINDS:
		script_of(k)


## A race has begun: the robots go on, what stood up is gone.
func cut() -> void:
	if is_instance_valid(running):
		running.call("finish")


func _exit_tree() -> void:
	if is_instance_valid(running):
		running.call("stop")
	(preload("res://planet/planets/ochre/fun/ochre_fun_events_props.gd") as GDScript).call("drop")


func tick(dt: float, lumi: Vector3, free: bool) -> void:
	_warm = _warm and bool((preload("res://planet/planets/ochre/fun/ochre_fun_events_props.gd") as GDScript).call("warm"))
	for n: Node3D in _left.duplicate():
		if n.global_position.distance_to(lumi) > LOST_M:
			_left.erase(n)
			n.queue_free()
	if is_instance_valid(running):
		if running.is_processing() != free:
			running.set_process(free)  # behind a screen or a film it waits
		if running.global_position.distance_to(lumi) > LOST_M or not fun.has_turn(id):
			running.call("finish")
		return
	if not free:
		return
	var s: Dictionary = state()
	s["wait"] = float(s.get("wait", FIRST_S)) - dt
	_try -= dt
	if float(s["wait"]) > 0.0 or _try > 0.0:
		return
	_try = RETRY_S
	if not fun.quiet():
		return
	var can: Array[String] = order(possible(lumi), s.get("seen", {}), s.get("last", []), randf())
	if can.is_empty():
		return
	_tries += 1  # one kind a try: looking for a place costs a few rays
	if begin(can[(_tries - 1) % can.size()]):
		_tries = 0


## What can happen here and now.
func possible(lumi: Vector3) -> Array[String]:
	var out: Array[String] = []
	var sky: SkyDirector = all.world.get("sky_director") as SkyDirector
	var clear: bool = sky != null and sky.daylight > DAY and maxf(sky.storm, sky.weather_storm) < 0.2 and sky.rain < 0.1 and suns_high(sky, lumi)
	var robots: int = bots_near(lumi, 45.0).size()
	for kind: String in KINDS:
		var a: Dictionary = about(kind)
		if not a.is_empty() and (clear or not bool(a["day"])) and robots >= int(a["robots"]):
			out.append(kind)
	return out


static func suns_high(sky: SkyDirector, at: Vector3) -> bool:
	return sky.companion == null or sky.companion.global_basis.z.dot(at.normalized()) > 0.22


## The ones to try, best first: those seen least, not one of the last two if there is another.
static func order(can: Array[String], seen: Dictionary, last: Array, r: float) -> Array[String]:
	var ranked: Array[Array] = []
	for i: int in can.size():
		var kind: String = can[i]
		var turn: float = fposmod(r + float(i) * 0.618, 1.0)
		ranked.append([int(seen.get(kind, 0)) * 10.0 + (1000.0 if last.has(kind) else 0.0) + turn, kind])
	ranked.sort()
	var out: Array[String] = []
	for e: Array in ranked:
		out.append(e[1])
	return out


## Seconds of play to the next one.
static func next_wait(r: float) -> float:
	return lerpf(GAP_S.x, GAP_S.y, clampf(r, 0.0, 1.0))


## Starts one if there is a place for it and nobody else has the player's eyes.
func begin(kind: String, soon: bool = false) -> bool:
	var a: Dictionary = about(kind)
	if is_instance_valid(running) or a.is_empty() or not fun.quiet():
		return false
	var near: Vector2 = a["near"]
	var xf: Variant = find_place(near, float(a["clear"]))
	if xf == null:
		return false
	var s: Dictionary = state()
	var seen: Dictionary = s.get("seen", {})
	var n: int = int(seen.get(kind, 0))
	if kind == "wheel" and ((script_of(kind)).call("find_way", all.land, xf, n, climb_at) as Array).is_empty():
		return false
	if not fun.take_turn(id, float(a["secs"]) + 14.0, soon):
		return false
	seen[kind] = n + 1
	s["seen"] = seen
	var last: Array = s.get("last", [])
	last.append(kind)
	s["last"] = last.slice(maxi(0, last.size() - 2))
	s["wait"] = next_wait(randf())
	tally("events")
	running = script_of(kind).new()
	running.name = "Event" + kind.capitalize()
	running.set("id", kind)
	running.set("turn", n)
	add_child(running)
	running.connect("finished", _done.bind(running), CONNECT_ONE_SHOT)
	print("[ochre-fun] event %s (%d)" % [kind, n])
	running.call("start", xf, self)
	return true


func _done(which: Node3D) -> void:
	fun.end_turn(id)
	if bool(which.get("leftover")):
		_left.append(which)
	else:
		which.queue_free()
	if running == which:
		running = null


# --- Where ----------------------------------------------------------------------------------------

## A spot in Lumi's view on free, even ground, +Z towards him (null: none now).
func find_place(near: Vector2, clear: float) -> Variant:
	var me: Vector3 = all.land.focus.global_position
	var up: Vector3 = me.normalized()
	if near.y < 1.0:
		return ground_xf(up, _view(up) * -1.0)
	var ahead: Vector3 = _view(up)
	for deg: float in [0.0, 14.0, -14.0, 27.0, -27.0, 42.0, -42.0, 60.0, -60.0]:
		for k: float in [0.35, 0.75, 0.0, 1.0]:
			var way: Vector3 = ahead.rotated(up, deg_to_rad(deg))
			var dir: Vector3 = (me + way * lerpf(near.x, near.y, k)).normalized()
			if place_ok(dir, clear):
				return ground_xf(dir, me - dir * me.length())
	return null


func _view(up: Vector3) -> Vector3:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var v: Vector3 = (-cam.global_basis.z).slide(up) if cam != null else -all.land.focus.global_basis.z.slide(up)
	return v.normalized() if v.length() > 0.05 else up.cross(Vector3.RIGHT).normalized()


## Dry, level, off the bases' yards, no trash within `clear` metres, nothing solid there or in the way.
func place_ok(dir: Vector3, clear: float) -> bool:
	if not _land_ok(dir, 0.975):
		return false
	var g: Vector3 = all.land.mesh_ground(dir)
	var field: SphereField = all.world.get("field") as SphereField
	if clear > 0.0 and field != null and not field.pieces_within(g, clear + 0.4).is_empty():
		return false
	if _hits(g + dir * (maxf(clear, 0.6) + 0.45), maxf(clear, 0.6)):
		return false
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return true
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, g + dir * 1.3, PhysLayers.WORLD | PhysLayers.PROP)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _land_ok(dir: Vector3, level: float) -> bool:
	var land: OchreHinter = all.land
	var field: SphereField = all.world.get("field") as SphereField
	if field != null and field.is_water(field.hex_at(dir * land.terrain.R)):
		return false
	for h: Vector3 in land.hub_dirs:
		if h.angle_to(dir) * land.terrain.R < PAD_M:
			return false
	return land.terrain.ground_normal(dir).dot(dir) > level


func _hits(at: Vector3, r: float) -> bool:
	if not is_inside_tree():
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = r
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, at)
	q.collision_mask = PhysLayers.WORLD | PhysLayers.PROP
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## For things that roll: metres they climb over the trash there, below 0 when they cannot pass.
func climb_at(dir: Vector3) -> float:
	if not _land_ok(dir, 0.94):
		return -1.0
	var g: Vector3 = all.land.mesh_ground(dir)
	if _hits(g + dir * 2.3, 1.0):
		return -1.0
	var field: SphereField = all.world.get("field") as SphereField
	return 0.35 if field != null and not field.pieces_within(g, 1.1).is_empty() else 0.0


# --- Dev ------------------------------------------------------------------------------------------

static func bench(what: String) -> Array[Node3D]:
	var props: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_events_props.gd")
	var out: Array[Node3D] = []
	for n: String in (props.call("names") as PackedStringArray if what == "all" else what.split("+")):
		var holder := Node3D.new()
		var mi: Node3D = props.call("make", n)
		holder.add_child(mi)
		match n:
			"wheel": mi.position.y = 1.5
			"wheel_small": mi.position.y = 0.62
			"drum": mi.position.y = 0.95
			"siren":
				var horn: Node3D = props.call("make", "horn")
				mi.add_child(horn)
				horn.position = Vector3(0, 2.1, -0.03)
				props.call("label", mi, "7", KitMesh.xf(Vector3(0, 1.55, 0.146)), 0.56, Color(0.93, 0.87, 0.7))
			"clock":
				for h: String in ["hand", "hand_small"]:
					var hand: Node3D = props.call("make", h)
					mi.add_child(hand)
					hand.position = Vector3(0, 2.35, 0.14)
					hand.rotation.z = 0.0 if h == "hand" else -2.0
				props.call("label", mi, "LUNCH", KitMesh.xf(Vector3(0, 1.5, 0.166)), 0.2, Color(0.93, 0.87, 0.7))
			"charge":
				var handle: Node3D = props.call("make", "plunger")
				mi.add_child(handle)
				handle.position.y = 0.36
		out.append(holder)
	return out


## `what`: ids joined by "+", or nothing for all. Each is played from start to end and photographed.
func demo(p: Node, what: String) -> void:
	RenderingServer.render_loop_enabled = DisplayServer.get_name() == "headless"
	p.call("noon")
	var kinds: PackedStringArray = what.split("+") if what != "" else PackedStringArray(KINDS)
	await _demo_ground(p)
	for kind: String in kinds:
		for i: int in 80:  # the first minute has things of its own to say
			if fun.quiet():
				break
			await p.call("wait", 0.5)
		var ok: bool = begin(kind, true)
		for i: int in 20:
			if ok:
				break
			await _demo_ground(p, 30.0 + 25.0 * i)
			ok = begin(kind, true)
		p.call("check", "%s finds a place and starts" % kind, ok)
		if not ok:
			continue
		var ev: Node3D = running
		var shots: Array = {"shade": [6.0, 14.5, 22.0], "siren": [6.0, 16.0, 20.0], "wheel": [4.0, 8.0, 14.0, 26.0],
			"whistle": [7.0, 9.0], "kite": [5.0, 13.0, 24.0], "light": [7.0, 14.0, 19.0]}[kind]
		var t: float = 0.0
		var pressed: bool = false
		for s: float in shots:
			while is_instance_valid(running) and float(ev.get("t")) < s and t < 90.0:
				await p.call("wait", 0.25)
				t += 0.25
				if not pressed and is_instance_valid(ev.get("_use")) and float(ev.get("t")) > 12.0:
					pressed = true
					await p.call("go", (ev.get("_use") as Node3D).global_position, 1.6)
					await p.call("press")
			await _pic(p)
			var c: Vector3 = ev.global_position
			if kind == "wheel" and not (ev.get("_wheels") as Array).is_empty():
				c = ((ev.get("_wheels") as Array)[0]["node"] as Node3D).global_position
			elif kind in ["shade", "light", "kite"]:
				c = ev.get("_pos")
			var u: Vector3 = c.normalized()
			var side: Vector3 = (all.land.focus.global_position - c).slide(u)
			side = side.normalized() if side.length() > 0.3 else ev.global_basis.z
			await _pic(p, c + side.rotated(u, 0.5) * 6.5 + u * 2.9, c + u * 0.7)
		while is_instance_valid(running) and t < 110.0:
			await p.call("wait", 0.5)
			t += 0.5
		p.call("check", "%s ends by itself (%.0f s)" % [kind, t], not is_instance_valid(running) and fun.holder == "")
		await p.call("wait", 1.0)
	p.call("check", "no robot is left standing", bots_near(all.land.focus.global_position, 400.0).all(func(u: Dictionary) -> bool: return (u["bot"] as Node).is_processing()))


## Swept ground some way out of the base, facing away from it.
func _demo_ground(p: Node, out_m: float = 46.0) -> void:
	var hub: Vector3 = all.land.hub_dirs[maxi(0, base_near(all.land.focus.global_position, 400.0))]
	var way: Vector3 = hub.cross(Vector3.UP).normalized().rotated(hub, out_m * 0.4)
	var dir: Vector3 = (hub * all.land.terrain.R + way * (30.0 + out_m)).normalized()
	var field: SphereField = all.world.get("field") as SphereField
	for h: int in field.hexes_near(dir * all.land.terrain.R, 1):
		field.force_clean(h)
	(p.get("lumi") as Patch).place_on_sphere(all.land.terrain.ground(dir) + dir * 0.6, way)
	await p.call("wait", 2.0)

## A picture with everything held still. Between pictures nothing is drawn: on a machine without a
## graphics card the game would otherwise crawl.
func _pic(p: Node, eye: Variant = null, look: Variant = null) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_tree().paused = true
	RenderingServer.render_loop_enabled = true
	await p.call("picture", eye, look)
	RenderingServer.render_loop_enabled = false
	get_tree().paused = false
