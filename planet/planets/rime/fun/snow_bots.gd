extends "res://planet/planets/rime/fun/piece.gd"
## The crews of Rime's woken bases build themselves in snow at the edge of the yard: the real robot kinds,
## each a bit wrong in its own way. A new one is there when Lumi comes back or turns round, never before his
## eyes; more of them as the ground round a base gets clean. Lumi can add three pieces of scrap to each, and
## now and then a robot with nothing to do drives up to one and pats it.
## The shapes are baked from the robots' own models: tools/rime_snow_bake.gd.
##
## state: {"bots": [{"s": site, "v": which one, "at": [x, y, z] (a direction), "yaw", "adds": [slot, ...]}],
##         "said": [which ones Juno has spoken about]}

const Bits := preload("res://planet/planets/rime/fun/scrap_bits.gd")
const Look := preload("res://planet/planets/rime/fun/snow_look.gd")
const Ground := preload("res://planet/planets/rime/fun/bot_ground.gd")
const Errand := preload("res://planet/planets/rime/fun/bot_errand.gd")
const SHAPE: String = "res://planet/planets/rime/fun/shapes/snow_%s.res"

## In the order they are built, as far as a base has the robot that would build itself ("": any crew does).
const KINDS: Array[Array] = [["pan", "scoopie"], ["juno", ""], ["upside", "frost_plow"], ["tall", ""], ["backwards", "haulbug"],
	["heads", ""], ["melted", "drip"], ["lean", "scoopie"], ["arms", "multibot"], ["bale", "haulbug"], ["big", ""], ["three", "scoopie"],
	["tiny", "frost_plow"], ["half", "scoopie"]]
const MOST: int = 14
const PER_BASE: int = 2
const CLEAN_FOR: Array[float] = [0.3, 0.7]  # how clean the ground round a base is for its first and its second
const STAND_M: float = 85.0
const GONE_M: float = 100.0
const SOLID_M: float = 18.0
const RING_M := Vector2(13.0, 31.0)  # from the middle of the yard
const LANE_FREE_M: float = 4.2       # the ploughed ways out stay open
const AWAY_M: float = 130.0          # Lumi has been away from a base past this
const NEXT_S: float = 420.0          # or stays this long: then the next one may be there
const PAT_WAIT_S := Vector2(25.0, 70.0)
const PAT_FROM_M: float = 18.0
const PAT_SEEN_M: float = 45.0
const ADDS: int = 3
const HATS: Array[String] = ["bucket", "cone", "funnel", "lid"]
const CAPS: Array[String] = ["cap_red", "cap_blue", "gear", "cap_tin"]

var _up: Dictionary = {}       # number in state.bots -> its node
var _built_at: Dictionary = {}  # site -> seconds of this session when its last one was built; away = erased
var _tries: float = 0.0
var _idle: Dictionary = {}     # a robot's slot -> seconds it has stood with nothing to do
var _pat_in: float = 12.0
var _visit: Errand             # a robot on its way to pat one, or null
var _obstacles: int = -1


func _bots() -> Array:
	return state.get("bots", [])


## A base that has one gets its next on another visit, also when the game was closed in between.
func _wake() -> void:
	for b: Dictionary in _bots():
		_built_at[int(b["s"])] = _now()


func _tend() -> void:
	var here: Vector3 = lumi().global_position
	var list: Array = _bots()
	var one: bool = false
	for i: int in list.size():
		var far: float = _place(list[i]).distance_to(here)
		if _up.has(i):
			if far > GONE_M:
				_take_down(i)
			else:
				_solid(_up[i], far < SOLID_M)
		elif far < STAND_M and not one:
			one = _stand(i)  # one a turn
	for site: int in _built_at.keys():
		if (hubs[site] * terrain.R).distance_to(here) > AWAY_M:
			_built_at.erase(site)
	_tell_crew()
	_tries -= POLL_S
	if _tries <= 0.0:
		_tries = 1.5
		_build_next()
	_speak()
	_look_for_pat()


func _place(b: Dictionary) -> Vector3:
	var a: Array = b["at"]
	return terrain.ground(Vector3(a[0], a[1], a[2]).normalized())


# --- A new one ----------------------------------------------------------------------------------------

func _build_next() -> void:
	var site: int = site_near(75.0)
	if site < 0 or not wants_one(site) or quiet():
		return
	var at: Variant = _find_place(site)
	if at != null:
		add_one(site, at)


## A woken base with a crew, clean enough for one more than it has.
func wants_one(site: int) -> bool:
	if _bots().size() >= MOST or not woken(site) or _built_at.has(site) and _now() - float(_built_at[site]) < NEXT_S:
		return false
	var n: int = 0
	for b: Dictionary in _bots():
		n += int(int(b["s"]) == site)
	if n >= PER_BASE or Ground.crew_at(self, site).is_empty():
		return false
	return _clean_share(site) >= CLEAN_FOR[n]


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _clean_share(site: int) -> float:
	var sites: OrbitSites = Ground.sites(self)
	return sites.sm.region_clean(site) if sites != null else 1.0


## Which one this crew builds: itself, if nobody has yet.
func _next_kind(site: int) -> String:
	var used: Dictionary = {}
	for b: Dictionary in _bots():
		used[str(b["v"])] = true
	var have: Dictionary = {"": true}
	for u: Dictionary in Ground.crew_at(self, site):
		have[str(u["type"])] = true
	for own: bool in [true, false]:
		for k: Array in KINDS:
			if not used.has(k[0]) and (not own or have.has(k[1])):
				return k[0]
	return ""


## At the edge of the yard, on snow that is drawn there, out of everybody's way and out of Lumi's sight.
func _find_place(site: int) -> Variant:
	var sites: OrbitSites = Ground.sites(self)
	var xf := Transform3D(SphereGrid.frame(hubs[site]), terrain.ground(hubs[site]))
	var ice: RimeHubSite
	if sites != null:
		var p: SitePrefab = sites.sm.prefab(site)
		if p == null or not p.is_built:
			return null
		xf = p.global_transform
		for n: Node in p.find_children("RimeSite_*", "", true, false):
			ice = n as RimeHubSite
	for turn: int in 10:
		var a: float = randf() * TAU
		var m: float = lerpf(RING_M.x, RING_M.y, randf() * randf())  # nearer the yard rather than further
		var q := Vector2(sin(a), cos(a)) * m
		if RimeHubSite._off_lane(q.x, q.y) < LANE_FREE_M:
			continue
		if ice != null and ice.in_keep(Vector3(q.x, 0, q.y), 1.6):
			continue
		var at: Vector3 = xf * Vector3(q.x, 0, q.y)
		if fits(at, xf.origin):
			return at
	return null


func fits(at: Vector3, yard: Vector3) -> bool:
	if keep_out != null and keep_out.blocks(at.normalized()):
		return false
	var c: int = grid.cell_at(at.normalized())
	if c < 0 or cells.state[c] == 5 or cells.is_dirty(c):
		return false
	var up: Vector3 = up_at(at)
	var under: Dictionary = Ground.floor_at(self, at)
	if under.is_empty() or (under["normal"] as Vector3).dot(up) < 0.94:
		return false
	var on: Vector3 = under["pos"]
	if Ground.in_sight(self, on, 1.8, 14.0) or not Ground.open_air(self, on, 1.0) or not Ground.no_station(self, on, 4.5):
		return false
	# Level enough for its foot, and room for a robot before its face.
	var front: Vector3 = (yard - on).slide(up).normalized()
	for k: int in 5:
		var p: Vector3 = on + (front * 1.7 if k == 4 else front.rotated(up, TAU * k / 4.0) * 0.6)
		var f: Dictionary = Ground.floor_at(self, p)
		if f.is_empty() or absf(((f["pos"] as Vector3) - on).dot(up)) > (0.4 if k == 4 else 0.17):
			return false
	if not Ground.open_air(self, on + front * 1.7, 0.6):
		return false
	for b: Dictionary in _bots():
		if _place(b).distance_to(at) < 7.0:
			return false
	return land == null or not bool(land.call("line_near", up, 3.0))


## Puts the next one of base `site` at `at`, looking into the yard.
func add_one(site: int, at: Vector3) -> int:
	var v: String = _next_kind(site)
	if v == "":
		return -1
	var d: Vector3 = at.normalized()
	var f: Basis = SphereGrid.frame(d)
	var to: Vector3 = (hubs[site] * terrain.R - at).slide(d).normalized()
	var yaw: float = atan2(-to.dot(f.x), -to.dot(f.z)) + randf_range(-0.35, 0.35)
	var list: Array = state.get_or_add("bots", [])
	list.append({"s": site, "v": v, "at": [d.x, d.y, d.z], "yaw": yaw, "adds": []})
	_built_at[site] = _now()
	keep()
	return list.size() - 1


# --- Standing there -----------------------------------------------------------------------------------

func _stand(i: int) -> bool:
	var b: Dictionary = _bots()[i]
	var under: Dictionary = Ground.floor_at(self, _place(b))
	if under.is_empty():
		return false  # the base's ground is not up yet
	var path: String = SHAPE % str(b["v"])
	if not ResourceLoader.exists(path):
		return false
	var mesh: ArrayMesh = load(path)
	var n := Node3D.new()
	n.name = "Snow_%s" % b["v"]
	add_child(n)
	var d: Vector3 = (under["pos"] as Vector3).normalized()
	n.global_transform = Transform3D(SphereGrid.frame(d) * Basis(Vector3.UP, float(b["yaw"])), (under["pos"] as Vector3) - d * 0.03)
	var points: Dictionary = mesh.get_meta("points")
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = mesh
	mi.set_surface_override_material(0, Look.snow())
	mi.set_surface_override_material(1, Bits.material())
	n.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = float(points["wide"]) * 0.85
	cyl.height = 1.2
	shape.shape = cyl
	shape.position.y = 0.6
	shape.disabled = true
	body.add_child(shape)
	n.add_child(body)
	_up[i] = n
	for k: int in (b["adds"] as Array).size():
		_put(i, k)
	usable(n, float(points["wide"]) + 1.25, func() -> String: return words(i), _use.bind(i), func() -> bool: return slot_for(i) != "" and not quiet())
	return true


func _solid(n: Node3D, on: bool) -> void:
	var shape: CollisionShape3D = n.get_node("Solid").get_child(0)
	if shape.disabled == on:
		shape.set_deferred("disabled", not on)


func _take_down(i: int) -> void:
	var n: Node3D = _up[i]
	_up.erase(i)
	unusable(n)
	n.queue_free()
	if _visit != null and _visit.to == n:
		_visit.let_go()


## The crew steers round them. Told once, and again when there is one more or the crew is a new one.
func _tell_crew() -> void:
	var c: SphereCrew = Ground.crew(self)
	if c == null or _bots().is_empty() or (_obstacles == _bots().size() and c._site_obs.has("snow_bots")):
		return
	_obstacles = _bots().size()
	var ring: Array = []
	for b: Dictionary in _bots():
		ring.append([_place(b).normalized(), 0.6])
	c.set_obstacles("snow_bots", ring, false)


# --- What Lumi adds -----------------------------------------------------------------------------------

## The next thing this one can get: hat, scarf or flag, button. "" when it has all three.
func slot_for(i: int) -> String:
	var b: Dictionary = _bots()[i]
	var n: int = (b["adds"] as Array).size()
	if n >= ADDS or not _up.has(i):
		return ""
	var points: Dictionary = (_up[i].get_node("Body") as MeshInstance3D).mesh.get_meta("points")
	return ["hat", "scarf" if points.has("neck") else "flag", "button"][n]


func words(i: int) -> String:
	match slot_for(i):
		"hat":
			return tr("give it a hat")
		"scarf":
			return tr("give it a scarf")
		"flag":
			return tr("give it a flag")
	return tr("give it a button")


func _use(i: int) -> void:
	var slot: String = slot_for(i)
	if slot == "":
		return
	var adds: Array = _bots()[i]["adds"]
	adds.append(slot)
	keep()
	var mi: MeshInstance3D = _put(i, adds.size() - 1)
	var rest: Vector3 = mi.position
	if not Settings.reduced_motion:
		var from: Vector3 = Vector3(0, 0.32, 0) if slot in ["hat", "flag"] else Vector3(0, 0.03, -0.22)
		mi.position = rest + from
		var tw: Tween = mi.create_tween()
		tw.tween_property(mi, "position", rest, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(_shake.bind(_up[i]))
	var model: Node = lumi().get("model") as Node
	if model != null and model.has_method("pet_reach"):
		model.call("pet_reach", 0.9)
	sound("ri_snow_pat", "thud", randf_range(1.25, 1.4), -20.0)


## Hangs addition number k of one on it.
func _put(i: int, k: int) -> MeshInstance3D:
	var b: Dictionary = _bots()[i]
	var n: Node3D = _up[i]
	var points: Dictionary = (n.get_node("Body") as MeshInstance3D).mesh.get_meta("points")
	var pick: int = absi(hash([str(b["v"]), k]))
	var parts: Array = []
	match str((b["adds"] as Array)[k]):
		"hat":
			Bits.hat(parts, HATS[pick % HATS.size()], points["hat"])
		"scarf":
			var neck: Array = points["neck"]
			Bits.scarf(parts, neck[0], neck[1], [Bits.RED, Bits.BLUE, Bits.GREEN][pick % 3], pick % 7)
		"flag":
			Bits.flag(parts, Transform3D(Basis(Vector3.BACK, -0.12), Vector3(float(points["wide"]) * 0.95, -0.05, -0.15)), [Bits.RED, Bits.BLUE, Bits.ORANGE][pick % 3])
		_:
			Bits.disc(parts, CAPS[pick % CAPS.size()], points["button"], 0.05)
	var mi := MeshInstance3D.new()
	mi.name = "Add%d" % k
	mi.mesh = ProcMesh.merge(parts)
	mi.material_override = Bits.material()
	n.add_child(mi)
	return mi


## A pat goes through it: snow gives a little.
func _shake(n: Node3D) -> void:
	if Settings.reduced_motion or not is_instance_valid(n):
		return
	var mi: Node3D = n.get_node("Body")
	var tw: Tween = mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.012, 0.975, 1.012), 0.07)
	tw.tween_property(mi, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_SINE)


## Juno knows who two of them are meant to be.
func _speak() -> void:
	if _up.is_empty() or not Glim.is_found():
		return
	for i: int in _up:
		var v: String = str(_bots()[i]["v"])
		if v not in ["juno", "tall", "big"] or v in (state.get("said", []) as Array):
			continue
		if (_up[i] as Node3D).global_position.distance_to(lumi().global_position) > 5.0 or quiet():
			continue
		(state.get_or_add("said", []) as Array).append(v)
		keep()
		say({"juno": tr("Juno: Somebody put me on a stick."), "tall": tr("Juno: That one is you, Lumi. They were generous."),
			"big": tr("Juno: I hope that one is not me.")}[v], "hint")
		return


# --- A robot comes by and pats it ---------------------------------------------------------------------
## Only a robot with nothing to do, and with the crew's own means: bot_errand.gd.

func _look_for_pat() -> void:
	var c: SphereCrew = Ground.crew(self)
	if c == null or _visit != null or _up.is_empty():
		return
	for u: Dictionary in c.near_units():
		_idle[u["slot"]] = float(_idle.get(u["slot"], 0.0)) + POLL_S if Errand.is_free(c, u) else 0.0
	_pat_in -= POLL_S
	if _pat_in > 0.0:
		return
	for i: int in _up:
		var n: Node3D = _up[i]
		if n.global_position.distance_to(lumi().global_position) > PAT_SEEN_M:
			continue
		for u: Dictionary in c.near_units():
			var bot: SphereBot = u["bot"]
			if float(_idle.get(u["slot"], 0.0)) < 4.0 or bot.global_position.distance_to(n.global_position) > PAT_FROM_M:
				continue
			var to: Vector3 = before(i)
			if not Errand.can_reach(c, u, to):
				continue
			_visit = Errand.new()
			_visit.send(c, u, to, n, _patted.bind(n))
			_pat_in = randf_range(PAT_WAIT_S.x, PAT_WAIT_S.y)
			_idle[u["slot"]] = 0.0
			return
	_pat_in = 3.0


## Where a robot stands to pat it: right before its face.
func before(i: int) -> Vector3:
	var n: Node3D = _up[i]
	var points: Dictionary = (n.get_node("Body") as MeshInstance3D).mesh.get_meta("points")
	return n.global_position - n.global_basis.z * (float(points["wide"]) + 0.95)


func _live(delta: float) -> void:
	if _visit != null and not _visit.tick(delta):
		_visit = null


func _patted(n: Node3D) -> void:
	_shake(n)
	var far: float = n.global_position.distance_to(lumi().global_position)
	if far < 25.0:
		sound("ri_snow_pat", "", randf_range(0.9, 1.1), -14.0 - far * 0.5)


func _exit_tree() -> void:
	if _visit != null:
		_visit.let_go()


# --- Dev ----------------------------------------------------------------------------------------------

## --rime-fun=snow_bots: two of them right before Lumi, whatever stands there.
func dev_show() -> void:
	var here: Vector3 = lumi().global_position
	var up: Vector3 = up_at(here)
	var fwd: Vector3 = (-lumi().global_basis.z).slide(up).normalized()
	var site: int = maxi(site_near(INF), 0)
	for k: int in 2:
		var i: int = add_one(site, here + fwd * 4.5 + fwd.cross(up) * (1.6 if k == 0 else -1.6))
		if i >= 0:
			var b: Dictionary = _bots()[i]
			var f: Basis = SphereGrid.frame(here.normalized())
			b["yaw"] = atan2(fwd.dot(f.x), fwd.dot(f.z)) + (0.3 if k == 0 else -0.3)
			if k == 1:
				b["adds"] = ["hat", "scarf" if str(b["v"]) in ["pan", "tall", "three", "arms", "heads"] else "flag"]
