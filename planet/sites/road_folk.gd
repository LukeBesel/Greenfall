extends Node3D
## Who Lumi meets on the walk from Landing Yard to Garden Row (data/road_folk.json): a gnome who
## wants a lift, a scarecrow and its crows, a telephone, a shopping trolley, three signs that don't
## agree and a wind-up robot going the other way. They stand on the clear strip beside the service
## road's asphalt, never on it, and none of them asks for anything. Only those within place_m of Lumi
## exist. No service road (an old save, another planet), no road folk.
## GameState.flags.road_folk: met (ids), gnome (0 waits, 1 along, 2 home), trolley ([metres from its
## spot, metres rolled]), robot (metres walked), robot_t (play clock when it was last seen).
## Dev: --road-folk=ID stands Lumi 16 m before that one; --road-folk-walk walks him past them
## (tools/road_folk_walk.gd).

const Props := preload("res://planet/sites/road_folk_props.gd")
const FLAG: String = "road_folk"
## What the gnome leaves behind.
const CRATE: String = "crate"
const KIN: Array[String] = ["gnome", "scarecrow", "phone", "trolley", "signs", "robot"]
## Put down hidden, shown a moment later: a new material stops no picture (see fauna/pet_friends.gd).
const READY_MS: int = 1200
const MEET_M: float = 13.0
const TALK_M: float = 30.0

static var _cfg: Dictionary = {}

var orbit: SliceOrbit
var registry: Interactables
var terrain: SphereTerrain
var home := Vector3.UP
var length: float = 0.0
## Whoever stands near: id -> {node, m, side, shown_from, ...}.
var live: Dictionary = {}
## A line waiting for a free moment: {beats, at (the node), left (s)}.
var line: Dictionary = {}
var _poll: float = 0.0
var _last_m: float = 0.0
var _speed: float = 0.0
var _dev_done: bool = false


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json("res://data/road_folk.json")
	return _cfg


static func def(id: String) -> Dictionary:
	return cfg()["folk"][id]


static func st() -> Dictionary:
	if not GameState.flags.get(FLAG) is Dictionary:
		GameState.flags[FLAG] = {"met": [], "gnome": 0, "trolley": [0.0, 0.0], "robot": 0.0, "robot_t": 0.0}
	return GameState.flags[FLAG]


static func met(id: String) -> bool:
	return id in (st()["met"] as Array)


static func attach(so: SliceOrbit) -> void:
	if not so.globe or not so.w or so.has_node("RoadFolk"):
		return
	var node := new()
	node.name = "RoadFolk"
	node.orbit = so
	node.registry = so.w.get("interactables")
	so.add_child(node)
	node.call_deferred("_plan")


## A node with a _process gets it switched on as it enters the tree. Worlds from before the road have none to
## stand on: nobody comes there (lay_out).
func _ready() -> void:
	set_process(false)


func _plan() -> void:
	var g := orbit.globe
	if g.terrain and not g.hubs.is_empty():
		lay_out(g.terrain, g.grid.centers[g.hubs[0]])


## The road's own arc: from `start`, twice as far as its middle.
func lay_out(t: SphereTerrain, start: Vector3) -> void:
	terrain = t
	if t.service_clear_m <= 0.0:
		return
	home = start.normalized()
	length = home.angle_to(t.service_mid) * 2.0 * t.R
	set_process(true)


# --- Places ---------------------------------------------------------------------------------------

## Ground direction m metres along the road and `side` metres off its middle.
func dir_at(m: float, side: float) -> Vector3:
	return (home.rotated(terrain.service_normal, m / terrain.R) * terrain.R + terrain.service_normal * side).normalized()


## Where a world point is by the road: x = metres along it, y = metres to the side.
func by_road(p: Vector3) -> Vector2:
	var axis := terrain.service_normal
	var q := p.normalized().slide(axis)
	return Vector2(atan2(axis.dot(home.cross(q)), home.dot(q)) * terrain.R, p.normalized().dot(axis) * terrain.R)


## Along the road at m, toward Garden Row.
func ahead(m: float) -> Vector3:
	return terrain.service_normal.cross(dir_at(m, 0.0)).normalized()


## Stands `n` at m / side with its face (+Z) toward the world direction `look`.
func stand(n: Node3D, m: float, side: float, look: Vector3) -> void:
	var up := dir_at(m, side)
	var z := look.slide(up).normalized()
	n.global_transform = Transform3D(Basis(up.cross(z), up, z) * Basis.from_scale(n.scale), terrain.ground(up))


func start_m(id: String) -> float:
	return float(def(id)["at"]) * length


## The robot walks home as far as the signs, and is still reading them after that.
func robot_room() -> float:
	return start_m("robot") - start_m("signs") - 3.6 * float(def("signs")["gap_m"])


# --- Coming and going -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	var lumi := _lumi()
	if lumi == null or orbit.w.get("building"):
		return
	var at := by_road(lumi.global_position)
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.25
		if DevHooks.has("road-folk") and not _dev_done and not Loader.active:
			_dev_done = true
			_dev(lumi)
			return
		_look_round(lumi)
		_talk()
	if delta > 0.0:
		_speed = lerpf(_speed, clampf((at.x - _last_m) / delta, -20.0, 20.0), 1.0 - exp(-10.0 * delta))
	_last_m = at.x
	var now := Time.get_ticks_msec()
	for id: String in live.keys():
		var e: Dictionary = live[id]
		var n: Node3D = e["node"]
		n.visible = now >= int(e["shown_from"]) and (orbit.cam == null or orbit.cam.view == "follow")
		if n.visible:
			step(id, e, lumi, at, delta)


func _lumi() -> Patch:
	return orbit.w.get("patch") as Patch if orbit and is_instance_valid(orbit.w) else null


## Puts down whoever comes within place_m and takes away whoever is well past it.
func _look_round(lumi: Patch) -> void:
	var near: float = float(cfg()["place_m"])
	var flying: bool = orbit.sites != null and orbit.sites.hop != null and orbit.sites.hop.flying
	for id: String in KIN + [CRATE]:
		if live.has(id):
			var n: Node3D = live[id]["node"]
			var d := lumi.global_position.distance_to(n.global_position)
			if d > near + 25.0 or (id == "gnome" and int(st()["gnome"]) == 1 and not live[id].has("leaving")):
				_free(id)
			elif not live[id].has("solid") and d > 2.6:
				live[id]["solid"] = true
				_make_solid(id, n)
		elif not flying and lumi.global_position.distance_to(_where(id)) < near:
			_place(id)


## Where `id` is or would be put down. The gnome on his way is nowhere until Garden Row.
func _where(id: String) -> Vector3:
	var s := st()
	if id == "gnome" and int(s["gnome"]) > 0:  # once the yard stands: he gets off when Lumi is on it
		var pad := _pad()
		var near: float = 24.0 if int(s["gnome"]) == 1 else 70.0
		return pad.origin if pad != Transform3D.IDENTITY and _lumi().global_position.distance_to(pad.origin) < near else Vector3.INF
	if id == CRATE:
		return terrain.ground(dir_at(start_m("gnome"), float(def("gnome")["side"]))) if int(s["gnome"]) > 0 else Vector3.INF
	var m := start_m(id)
	if id == "trolley":
		m += float(s["trolley"][0])
	elif id == "robot":
		m -= float(s["robot"])
	return terrain.ground(dir_at(m, float(def(id)["side"])))


func _place(id: String) -> void:
	var s := st()
	var spot: String = "gnome" if id == CRATE else id
	var d := def(spot)
	var e: Dictionary = {"m": start_m(spot), "side": float(d["side"]), "shown_from": Time.get_ticks_msec() + READY_MS}
	var n: Node3D
	var look: Vector3 = ahead(e["m"]) * -1.0  # toward whoever comes from home
	var road_ := terrain.service_normal * -signf(e["side"])  # across the road
	match id:
		"gnome":
			n = Props.gnome(int(s["gnome"]) == 0)
			look += road_ * 0.8
		CRATE:
			n = Props.crate()
			n.scale = Vector3.ONE * Props.BIG
			look += road_ * 0.8
		"scarecrow":
			n = Props.scarecrow()
			look += road_ * 0.9
		"phone":
			n = Props.phone()
			look += road_ * 1.4
			e["rang"] = met(id)
			StorySfx.ensure()
		"trolley":
			n = Props.trolley()
			e["m"] += float(s["trolley"][0])
			look = -look
		"signs":
			n = _signs(e["m"])
		"robot":
			n = Props.robot()
			if met(id) and float(s["robot_t"]) > 0.0:  # it went on while nobody looked
				var gone: float = (_clock() - float(s["robot_t"])) * float(d["away_speed"])
				s["robot"] = minf(robot_room(), float(s["robot"]) + clampf(gone, 0.0, float(d["away_max_m"])))
			e["m"] -= float(s["robot"])
	n.name = id.capitalize()
	n.visible = false
	add_child(n)
	e["node"] = n
	live[id] = e
	if id == "gnome" and int(s["gnome"]) > 0:
		_gnome_home(e)
	else:
		stand(n, e["m"], e["side"], look)
	if id == "gnome" and int(s["gnome"]) == 0 and registry:
		var entry := registry.register(n, 2.8, tr(str(d["prompt"])), take_gnome, func() -> bool: return n.visible and int(st()["gnome"]) == 0)
		entry["low"] = true


func _free(id: String) -> void:
	var n: Node3D = live[id]["node"]
	if registry:
		registry.unregister(n)
	live.erase(id)
	n.queue_free()


## Thin solids, made only while Lumi is clear of them. The two that move have none: they step aside.
func _make_solid(id: String, n: Node3D) -> void:
	if id in ["trolley", "robot"]:
		return
	var body := PropColliders.body(n, "RoadFolkBody")
	for post: Node3D in (n.get_children().filter(func(c: Node) -> bool: return c.name.begins_with("Sign")) if id == "signs" else [n]):
		var size: Vector3 = {"gnome": Vector3(0.8, 1.6, 0.6), CRATE: Vector3(0.8, 0.44, 0.6), "phone": Vector3(0.6, 2.0, 0.4)}.get(id, Vector3(0.25, 1.9, 0.25))
		var xf := post.global_transform.orthonormalized()
		PropColliders.add_box(body, xf.translated_local(Vector3(0, size.y * 0.5, 0)), size)


func _signs(m: float) -> Node3D:
	var n := Node3D.new()
	var d := def("signs")
	var left: float = roundf((length - m) / 50.0) * 50.0
	var words := {"farther": Objectives.dist_text(left + 50.0)}
	var faces: Array = [[HubPlan.hub_name("verdance", Props.site_id()).to_upper() + "\n" + Objectives.dist_text(left),
		HubPlan.hub_name("verdance", 0).to_upper() + "\n" + Objectives.dist_text(m)]]
	for t: Dictionary in d["others"]:
		faces.append([tr(str(t["front"])).format(words), tr(str(t["back"]))])
	for i: int in 3:
		var s := Props.road_sign(faces[i][0], faces[i][1], i)
		s.name = "Sign%d" % i
		s.position = Vector3(float(d["step_m"]) * i, 0, -float(d["gap_m"]) * i)  # each nearer the road, none behind another
		n.add_child(s)
	return n


# --- What each one does ---------------------------------------------------------------------------

## One frame of whoever is near and shown. at: Lumi by the road (by_road).
func step(id: String, e: Dictionary, lumi: Node3D, at: Vector2, delta: float) -> void:
	if id == CRATE:
		return
	var n: Node3D = e["node"]
	var to := lumi.global_position - n.global_position
	var d: float = to.length()
	if d < MEET_M and not met(id):
		(st()["met"] as Array).append(id)
		if id != "phone":
			_say(def(id).get("say", []), n)
	match id:
		"gnome": _step_gnome(e, to, d, delta)
		"scarecrow": _step_scarecrow(n, to, d, delta)
		"phone": _step_phone(e, d, delta)
		"trolley": _step_trolley(e, to, at, delta)
		"signs": _step_signs(e, d)
		"robot": _step_robot(e, to, d, delta)


## Turns `n` about its own up toward `to`, no faster than `rate`.
static func turn(n: Node3D, to: Vector3, rate: float) -> void:
	var b := n.global_basis.orthonormalized()
	var flat := to.slide(b.y)
	if flat.length_squared() > 0.01:
		var a := b.z.signed_angle_to(flat, b.y)
		n.global_basis = b.rotated(b.y, clampf(a, -rate, rate)) * Basis.from_scale(n.global_basis.get_scale())


static func _yaw_to(n: Node3D, to: Vector3, most: float) -> float:
	var v := n.global_basis.inverse() * to
	return clampf(atan2(v.x, v.z), -most, most)


func _step_gnome(e: Dictionary, to: Vector3, d: float, delta: float) -> void:
	if e.has("leaving"):
		return
	var n: Node3D = e["node"]
	if d < 14.0 and int(st()["gnome"]) != 0:
		turn(n, to, delta * 2.0)
	elif d < 14.0:  # on his crate only he turns, not the crate
		turn(n.get_node("Gnome"), to, delta * 2.0)
	if d < 12.0 and not e.has("hopped"):
		e["hopped"] = true
		_hop(n.get_node("Gnome") as Node3D, 2)
	elif d > 20.0:
		e.erase("hopped")


func _hop(body: Node3D, times: int) -> void:
	var low: float = body.position.y
	if Settings.reduced_motion:
		return
	var t := body.create_tween()
	for i: int in times:
		t.tween_property(body, "position:y", low + 0.2, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(body, "position:y", low, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	Audio.play_at("hop", body.global_position, 1.5, -12.0)


## E beside the gnome: he hops into Lumi's chest and rides along to Garden Row.
func take_gnome() -> void:
	var s := st()
	if int(s["gnome"]) != 0 or not live.has("gnome"):
		return
	s["gnome"] = 1
	var e: Dictionary = live["gnome"]
	var n: Node3D = e["node"]
	var lumi := _lumi()
	e["leaving"] = true
	var box: Node3D = n.get_node("Crate")  # it stays where it is
	box.reparent(self)
	live[CRATE] = {"node": box, "m": e["m"], "side": e["side"], "shown_from": 0}
	Audio.play_at("pop", n.global_position, 1.1, -5.0)
	_say(def("gnome")["take"], lumi if lumi else n)
	if lumi == null or not n.is_inside_tree():
		_free("gnome")
		return
	_into_chest("gnome", n, lumi)


## Off his place and into Lumi's chest, card and all.
func _into_chest(id: String, n: Node3D, lumi: Node3D) -> void:
	(n.get_node("Card") as Node3D).hide()
	var from := n.global_position
	var up := from.normalized()
	var big := n.scale.x
	var t := n.create_tween()
	t.tween_method(func(k: float) -> void:
		if is_instance_valid(lumi):
			n.global_position = from.lerp(lumi.global_position + up * 0.7, k) + up * sin(k * PI) * 0.7
			n.scale = Vector3.ONE * big * lerpf(1.0, 0.15, k * k), 0.0, 1.0, 0.45)
	t.tween_callback(func() -> void:
		if live.has(id) and live[id]["node"] == n:
			_free(id))


func _pad() -> Transform3D:
	var sm: SiteManager = orbit.globe.site_manager if orbit and orbit.globe else null
	var i := Props.site_id()
	var town: SitePrefab = sm.prefab(i) if sm and i > 0 else null
	return sm.pad_xf(i) if town and town.is_built and town.is_inside_tree() else Transform3D.IDENTITY


## His place at Garden Row: the edge of the yard toward the road, clear of every machine's spot.
func _gnome_home(e: Dictionary) -> void:
	var n: Node3D = e["node"]
	var pad := _pad()
	var up := pad.origin.normalized()
	var reach := TargetReach.for_world(orbit.w, true, n)
	var spot := home_spot(pad, home * terrain.R, _taken(pad), func(p: Vector3) -> bool: return reach == null or reach.is_free(p.normalized()))
	n.global_transform = Transform3D(Basis.IDENTITY, spot)
	var z := (home * terrain.R - spot).slide(spot.normalized()).normalized()  # he watches the road
	n.global_basis = Basis(spot.normalized().cross(z), spot.normalized(), z) * Basis.from_scale(Vector3.ONE * Props.BIG)
	# On the yard's slab, not in it.
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + up * 1.2, spot - up * 0.8, PhysLayers.SOLID))
	if not hit.is_empty():
		n.global_position = hit["position"]
	if int(st()["gnome"]) == 1:
		st()["gnome"] = 2
		_say(def("gnome")["home"], n, 90.0)
		Audio.play_at("pop", n.global_position, 0.9, -5.0)


## What stands or will be built on that yard: [world point, room].
func _taken(pad: Transform3D) -> Array:
	var out: Array = [[pad.origin, 5.0], [pad * Vector3(4.5, 0, 3.0), 3.0]]  # the rocket, and where he lands
	for id: String in FarYard.SPOTS:
		out.append([pad * ((FarYard.SPOTS[id] as Array)[0] as Vector3), 3.6])
		var yard := FarYard.of(orbit.w)
		var p: Variant = yard.spot_point(Props.site_id(), id) if yard else null
		if p is Vector3:
			out.append([p, 3.6])
	for at: Vector3 in [FarYard.DEPOT_AT, FarYard.BIN_AT]:
		out.append([pad * at, 3.6])
	return out


## The first clear point round the pad, beginning on the side Lumi walks in from. Pure (tested).
static func home_spot(pad: Transform3D, from: Vector3, taken: Array, free: Callable) -> Vector3:
	var up := pad.origin.normalized()
	var x := (from - pad.origin).slide(up).normalized()
	for r: float in [9.0, 11.0, 7.5, 13.0]:
		for k: int in 16:
			var a: float = TAU / 16.0 * ceilf(k * 0.5) * (1.0 if k % 2 == 0 else -1.0)
			var p := pad.origin + x.rotated(up, a) * r
			if taken.all(func(t: Array) -> bool: return p.distance_to(t[0]) > float(t[1])) and free.call(p):
				return p
	return pad.origin + x * 9.0


func _step_scarecrow(n: Node3D, to: Vector3, d: float, delta: float) -> void:
	var up: Node3D = n.get_node("Anim")
	var ease_: float = 1.0 - exp(-4.0 * delta)
	var yaw: float = _yaw_to(up, to, 2.6) if d < 45.0 else 0.0
	var head: Node3D = up.get_node("Head")
	head.rotation.y = lerpf(head.rotation.y, yaw, ease_)
	for i: int in 2:  # the crows look where it looks, each a little later
		var crow: Node3D = up.get_node("Crow%d" % i)
		var body_yaw: float = yaw * 0.45 + (0.5 if i == 0 else -0.5)
		crow.rotation.y = lerpf(crow.rotation.y, body_yaw, 1.0 - exp(-(2.0 - i) * delta))
		var chead: Node3D = crow.get_node("Head")
		chead.rotation.y = lerpf(chead.rotation.y, clampf(yaw - crow.rotation.y, -1.5, 1.5), 1.0 - exp(-(7.0 - 2.0 * i) * delta))
		chead.rotation.z = lerpf(chead.rotation.z, 0.45 * (1 - 2 * i) if d < 7.0 else 0.0, ease_)


## It rings as he comes, and stops when he is there. Once he has walked on it rings one last time.
func _step_phone(e: Dictionary, d: float, delta: float) -> void:
	var c := def("phone")
	var n: Node3D = e["node"]
	e["ring"] = float(e.get("ring", 0.0)) - delta
	(n.get_node("LampOn") as Node3D).visible = float(e["ring"]) > float(c["ring_s"]) - 1.3
	if d < float(c["hush_m"]):
		e["there"] = true
		e["ring"] = 0.0
	elif e.has("there"):
		if d > float(c["again_m"]):
			e.erase("there")
			if not e["rang"]:
				_say(c["say"], n)
			e["rang"] = true
			_ring(e)
	elif not e["rang"] and d < float(c["ring_m"]) and float(e["ring"]) <= 0.0:
		_ring(e)


func _ring(e: Dictionary) -> void:
	var n: Node3D = e["node"]
	e["ring"] = float(def("phone")["ring_s"])
	Audio.play_at("phone_ring", n.global_position, 1.0, -9.0, 0.0, "", 9.0, 60.0)
	if Settings.reduced_motion:
		return
	var set_: Node3D = n.get_node("Anim")
	var t := set_.create_tween()
	for i: int in 14:
		t.tween_property(set_, "rotation:z", 0.035 if i % 2 == 0 else -0.035, 0.05)
	t.tween_property(set_, "rotation:z", 0.0, 0.05)


## Rolls along beside Lumi like a dog, the way he is going, roll_m in all. Then it looks after him.
func _step_trolley(e: Dictionary, to: Vector3, at: Vector2, delta: float) -> void:
	var c := def("trolley")
	var n: Node3D = e["node"]
	var kept: Array = st()["trolley"]
	var room: float = float(c["roll_m"]) - float(kept[1])
	var gap: float = at.x - float(e["m"])
	var v: float = float(e.get("v", 0.0))
	if room > 0.05 and not e.has("way") and absf(gap) < 5.0 and absf(at.y) < 7.0 and absf(_speed) > 1.0:
		e["way"] = signf(_speed)
		Audio.play_at("squeak", n.global_position, 0.8, -8.0)
	var want: float = 0.0
	if e.has("way"):
		var way: float = e["way"]
		if room <= 0.05 or absf(gap) > 25.0 or absf(at.y) > 14.0:
			e.erase("way")
		else:
			# Level with him, slowing down for the end of its lead.
			want = clampf((gap * way + 0.4) * 2.2 + maxf(_speed * way, 0.0), 0.0, minf(float(c["speed"]), sqrt(2.0 * 3.0 * room) + 0.15))
			turn(n, ahead(e["m"]) * way, delta * 5.0)
	v = move_toward(v, want, delta * 7.0)
	e["v"] = v
	if v > 0.01:
		var go: float = minf(v * delta, room)
		e["m"] = float(e["m"]) + go * float(e.get("way", 0.0))
		if e.has("way"):
			kept[0] = float(kept[0]) + go * float(e["way"])
			kept[1] = float(kept[1]) + go
		e["squeak"] = float(e.get("squeak", 0.0)) + go
		if float(e["squeak"]) > 7.0:
			e["squeak"] = 0.0
			Audio.play_at("squeak", n.global_position, 1.15, -17.0)
	elif not e.has("way") and to.length() < 40.0 and met("trolley"):
		turn(n, to, delta * 1.4)
	_aside(e, at, delta)
	stand(n, e["m"], e["side"], n.global_basis.z)
	var glad: float = 1.0 - smoothstep(7.0, 12.0, to.length())  # the pennant wags while he is near
	e["wag"] = fmod(float(e.get("wag", 0.0)) + delta * 15.0, TAU)
	(n.get_node("Flag") as Node3D).rotation.z = 0.0 if Settings.reduced_motion else 0.30 * glad * sin(float(e["wag"]))
	var cart: Node3D = n.get_node("Cart")
	cart.position.y = 0.0 if Settings.reduced_motion or v < 0.5 else absf(sin(float(e["m"]) * 2.3)) * 0.012


## The two that move make room when Lumi walks their verge.
func _aside(e: Dictionary, at: Vector2, delta: float) -> void:
	var home_side: float = def("trolley" if e.has("v") else "robot")["side"]
	var want: float = home_side
	if absf(at.x - float(e["m"])) < 1.8 and absf(at.y - float(e["side"])) < 1.5:
		want = home_side + signf(home_side) * 1.5 if absf(at.y) < absf(home_side) + 0.5 else home_side - signf(home_side) * 0.6
	e["side"] = move_toward(float(e["side"]), want, delta * 2.6)


## The second sign leans in on the first, which leans away; the new one shrinks a little.
func _step_signs(e: Dictionary, d: float) -> void:
	if d > 25.0:
		e.erase("argued")
	if d > 13.0 or e.has("argued") or Settings.reduced_motion:
		return
	e["argued"] = true
	var n: Node3D = e["node"]
	Audio.play_at("squeak", n.global_position, 0.6, -10.0)
	for i: int in 3:
		var s: Node3D = n.get_node("Sign%d" % i)
		var t := s.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval([0.35, 0.0, 0.7][i])
		if i == 2:
			t.tween_property(s, "position:y", -0.22, 0.35)
			t.tween_interval(3.0)
			t.tween_property(s, "position:y", 0.0, 1.2)
		else:
			t.tween_property(s, "rotation", Vector3([0.10, 0.17][i], [-0.12, 0.3][i], 0.0), 0.4)
			t.tween_interval(3.2)
			t.tween_property(s, "rotation", Vector3.ZERO, 0.9)


## Walks home one small step at a time, stops to nod to Lumi, and goes on.
func _step_robot(e: Dictionary, to: Vector3, d: float, delta: float) -> void:
	var c := def("robot")
	var s := st()
	var n: Node3D = e["node"]
	var body: Node3D = n.get_node("Body")
	var head: Node3D = body.get_node("Head")
	var there: bool = float(s["robot"]) >= robot_room() - 0.01
	if d < float(c["greet_m"]) and not e.has("greet"):
		e["greet"] = 0.0  # still ahead of him, where the camera sees it
		Audio.play_at("tick", n.global_position, 0.8, -8.0)
	elif d > 18.0:
		e.erase("greet")
	var g: float = float(e.get("greet", 9.0))
	if e.has("greet"):
		e["greet"] = g + delta
	var pause: bool = g < 2.6
	head.rotation.y = lerpf(head.rotation.y, _yaw_to(body, to, 1.3) if d < 16.0 else 0.0, 1.0 - exp(-6.0 * delta))
	# Two nods, then the hat down and on.
	head.rotation.x = 0.42 * maxf(0.0, sin((g - 0.7) * TAU / 0.8)) if g > 0.7 and g < 2.3 else lerpf(head.rotation.x, 0.0, 1.0 - exp(-8.0 * delta))
	var go: float = 0.0
	if not pause and not there:
		go = minf(float(c["speed"]) * delta, robot_room() - float(s["robot"]))
		s["robot"] = float(s["robot"]) + go
		e["m"] = float(e["m"]) - go
	s["robot_t"] = _clock()
	_aside(e, by_road(n.global_position + to), delta)
	turn(n, to if pause else -ahead(e["m"]), delta * 2.4)
	stand(n, e["m"], e["side"], n.global_basis.z)
	e["step"] = float(e.get("step", 0.0)) + go
	var a: float = sin(float(e["step"]) * TAU / 0.34)
	var still: bool = go <= 0.0
	for i: int in 2:
		(n.get_node("Leg%d" % i) as Node3D).rotation.x = lerpf((n.get_node("Leg%d" % i) as Node3D).rotation.x, 0.0 if still else a * (0.5 if i == 0 else -0.5), 1.0 - exp(-14.0 * delta))
	body.rotation.z = 0.0 if still or Settings.reduced_motion else a * 0.055
	(body.get_node("Key") as Node3D).rotation.z = wrapf((body.get_node("Key") as Node3D).rotation.z + go * 6.0, -PI, PI)


# --- Lines ----------------------------------------------------------------------------------------

func _say(beats: Array, by: Node3D, secs: float = 12.0) -> void:
	if not beats.is_empty():
		line = {"beats": beats, "at": by, "left": secs}


## One bubble when play is free and the bar is idle; not said in time, it is let go.
func _talk() -> void:
	if line.is_empty():
		return
	line["left"] = float(line["left"]) - 0.25
	var by: Variant = line["at"]
	var lumi := _lumi()
	if float(line["left"]) <= 0.0 or not is_instance_valid(by) or lumi.global_position.distance_to((by as Node3D).global_position) > TALK_M:
		line = {}
		return
	var banter := orbit.w.get_node_or_null("Banter") as Banter
	var bar := Subtitles.current
	if banter == null or not banter.playing.is_empty() or not is_instance_valid(bar) or not bar.story_toast_ready() or not banter.play_free():
		return
	if (line["beats"] as Array).any(func(b: Dictionary) -> bool: return b.has("juno")) and not banter.tag("juno"):
		return
	banter.play({"id": "road_" + str((by as Node).name).to_lower(), "beats": line["beats"]})
	line = {}


static func _clock() -> float:
	return float(GameState.stats.get("time_played", 0.0))


# --- Dev ------------------------------------------------------------------------------------------

func _dev(lumi: Patch) -> void:
	var tut := orbit.w.get("tutorial") as Tutorial
	if tut and not tut.done():
		tut.skip()
	if DevHooks.has("road-folk-walk"):
		DevHooks.tool("road_folk_walk").run(self)
		return
	var id := DevHooks.get_s("road-folk", "gnome")
	if not id in KIN:
		id = "gnome"
	var m: float = by_road(_where(id)).x - 16.0
	if id == "gnome" and int(st()["gnome"]) > 0:
		m = length - 12.0
	var up := dir_at(m, 0.0)
	var f := ahead(m)
	lumi.velocity = Vector3.ZERO
	lumi.global_transform = Transform3D(Basis(f.cross(up), up, -f), terrain.ground(up) + up * 0.3)
	print("[road-folk] Lumi stands %.0f m along the road, by the %s; %s" % [m, id, str(st())])
