extends FunPart
## The counting robot, who is never seen, met through what he leaves (data/planets/anvil/fun/counter.json).
## His tally sheets: once a base is awake and enough of its land is clean, a clipboard hangs on a
## post by the pad the next time Lumi comes, or behind his back while he works there. One new one at
## a time, and the 20 sheets come in the order Lumi reads them, whatever base they hang at.
## His traces: the swept steps and wandering broom at Furnace Row, the office window at Cinder Gate,
## the numbered pots at Slagback, the chairs at Lantern Court, and his wheel tracks up to each post.
## After the last sheet the office window, dark every time Lumi came near, is lit again with him there.
##
## Saved in state("counter"): up {site: play time it was hung}, read {site: sheet number},
## nums {site: its counted values}, visits {site: n}, landings, stops, said {key: true}, stays.

const Props := preload("res://planet/planets/anvil/fun/counter_props.gd")
const NAME: String = "counter"
const OFFICE_SITE: int = 0
const CANTEEN_SITE: int = 2
const POTS_SITE: int = 4
const CHAIRS_SITE: int = 19
const READ_M: float = 2.2
const NOTICE_M: float = 14.0
const TRACK_M: float = 15.0
const AWAY_M: float = 40.0  # he hangs one up only with Lumi this far off and looking elsewhere
const STILL_S: float = 20.0
## The window goes dark with Lumi this near its wall (metres along the ground), and is lit again
## from a little farther off.
const SHY_M: float = 10.5
const BOLD_M: float = 14.0
## The last time: from this near, with the window in view, and this long in the dark.
const LAST_SHY_M: float = 24.0
const LAST_BOLD_M: float = 32.0
const STAYS_AFTER_S: float = 5.0
## The post stands this far from the pad, clear of everything Lumi uses there.
const POST_NEAR_M: float = 14.0
const POST_FAR_M: float = 28.0
const CLEAR_M: float = 3.5

## Where things stand, in the base's own space (anvil_hubs.gd, anvil_sites.gd).
const OFFICE_AT := Vector3(-2.0, 9.4, -23.0)
const STEPS_AT := Vector3(21.5, 0.06, 2.0)  # the canteen's door, which looks along -X
## The broom's places, one after another: [where, which way it faces (degrees)].
const BROOM_AT: Array = [[Vector3(21.15, 0.06, 5.0), -90.0], [Vector3(21.15, 0.06, -2.6), -90.0],
	[Vector3(12.4, 0, -10.6), -45.0], [Vector3(16.35, 0.06, 15.6), -90.0]]
## The pots: [angle round the pit in degrees, metres from its middle], and the last one down by the way in.
const POT_AT: Array = [[-5.0, 13.4], [1.0, 13.3], [55.0, 13.4]]
const PIT := Vector3(0, 0, -22.0)
const LOW_POT := Vector3(-9.6, 0, -13.4)
const CHAIR_AT := Vector3(-14.7, 0, 10.4)
const CHAIR_BESIDE := Vector3(0.66, 0, 0.62)

var _post: Node3D
var _post_pos: Vector3
var _office: Node3D
var _light: float = 1.0
var _near_t: float = 0.0
var _hanging: bool = false
var _look_t: float = 0.0
var _after: Array = []
var _after_t: float = 0.0
var _after_key: String = ""
var _still_at: Vector3
var _still_t: float = 0.0


static func looks() -> Dictionary:
	var out: Dictionary = {}
	var only: String = DevHooks.get_s("fun-only", "")
	if only.begins_with("yard"):  # yard<site>: his things in the real yard, that part of it in the middle
		var yard := Node3D.new()
		yard.add_child(AnvilEnv.kit())
		match only:
			"yard0":
				AnvilSites.build(yard, "foundry_yard", 3, 0.6)
				_dress(yard, Props.office(true), OFFICE_AT, 0.0)
				yard.position = -OFFICE_AT + Vector3(0, 3, 0)
			"yard2":
				AnvilSites.build(yard, "furnace_row", 3, 0.8)
				_dress(yard, Props.swept(), STEPS_AT, -90.0)
				for at: Array in BROOM_AT:
					_dress(yard, Props.broom(), at[0], at[1])
				yard.position = -Vector3(18.0, 0, 3.0)
				yard.rotation.y = PI * 0.5
				yard.position = yard.basis * yard.position
			"yard4":
				AnvilSites.build(yard, "slag_quarry", 3, 0.8)
				for k: int in POT_AT.size() + 1:
					var spot: Array = _pot_spot(k)
					_dress(yard, Props.pot(12 + k, k % 3), spot[0] + Vector3(0, 2.68 if k < POT_AT.size() else 0.0, 0), spot[1])
				yard.position = Vector3(0, 0, 27.0)
			"yard19":
				AnvilSites.build(yard, "lantern_court", 3, 0.8)
				_dress(yard, Props.chair(0), CHAIR_AT, 132.0)
				_dress(yard, Props.chair(1), CHAIR_AT + CHAIR_BESIDE, 140.0)
				yard.position = -CHAIR_AT
		var middle := Node3D.new()  # the preview moves what it is given
		middle.add_child(yard)
		return {only: middle}
	if only == "way":  # the post with his tracks up to it, on level ground
		var way := Node3D.new()
		way.add_child(Props.post())
		var far := Vector3(0, 100000.0, 0)
		var marks: Node3D = Props.tracks(way_in(far, Vector3.BACK, 0.6, false), true)
		marks.position = Vector3(0.45, 0.0, 0.55)
		way.add_child(marks)
		return {only: way}
	var post: Node3D = Props.post()
	out["post"] = post
	var read_post: Node3D = Props.post()
	Props.set_flag(read_post, false)
	out["post_read"] = read_post
	out["broom"] = Props.broom()
	out["pot_12"] = Props.pot(12, 0)
	out["pot_13"] = Props.pot(13, 1)
	out["pot_14"] = Props.pot(14, 2)
	out["chair"] = Props.chair(0)
	out["chair_2"] = Props.chair(1)
	out["swept"] = Props.swept()
	out["office"] = Props.office(true)
	var dark: Node3D = Props.office(false)
	Props.set_light(dark, 0.0)
	out["office_dark"] = dark
	return out


## The line he rolls along to a post that looks along front: in from behind it, past its side, to
## where he stands to write; onward: and away again in front.
static func way_in(post_at: Vector3, front: Vector3, bend: float, onward: bool) -> PackedVector3Array:
	var across: Vector3 = post_at.normalized().cross(front)
	var points := PackedVector3Array()
	var till: float = -TRACK_M if onward else 0.0
	var step: float = 0.14
	for k: int in int((TRACK_M - till) / step) + 1:
		var d: float = TRACK_M - k * step
		points.append(post_at + front * (0.55 - d) + across * bend * (1.15 + pow(absf(d) / TRACK_M, 2.0) * 6.0))
	return points


static func _dress(yard: Node3D, thing: Node3D, at: Vector3, yaw_deg: float) -> void:
	thing.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), at)
	yard.add_child(thing)


## Where pot k stands and which way its number faces.
static func _pot_spot(k: int) -> Array:
	if k >= POT_AT.size():
		return [LOW_POT, 20.0]
	var a: float = deg_to_rad(POT_AT[k][0])
	return [PIT + Vector3(sin(a), 0, -cos(a)) * float(POT_AT[k][1]), -float(POT_AT[k][0])]


static func cfg() -> Dictionary:
	return AnvilFun.data(NAME)


static func st() -> Dictionary:
	return AnvilFun.state(NAME)


static func _map(key: String) -> Dictionary:
	if not st().get(key) is Dictionary:
		st()[key] = {}
	return st()[key]


static func total() -> int:
	return (cfg()["sheets"] as Array).size()


static func read_count() -> int:
	return _map("read").size()


## The sheet that hangs at base i, once Lumi has read it (0 before).
static func sheet_at(i: int) -> int:
	return int(_map("read").get(str(i), 0))


## Whether he would put a sheet up at base i now.
static func due(i: int, is_awake: bool, share: float) -> bool:
	var s: Dictionary = st()
	if not is_awake or _map("up").has(str(i)) or _map("up").size() >= total():
		return false
	if share < float((cfg()["share"] as Dictionary).get(str(i), 1.0)):
		return false
	return not s.has("hung_t") or _clock() - float(s["hung_t"]) >= float(cfg()["gap_s"])


static func _clock() -> float:
	return float(GameState.stats.get("time_played", 0.0))


## A sheet as it is read: its numbers put in. nums: name -> whole number.
static func paper(n: int, nums: Dictionary) -> Dictionary:
	var sheet: Dictionary = cfg()["sheets"][n - 1]
	var shown: Dictionary = {}
	for key: String in nums:
		shown[key] = grouped(int(nums[key]))
	return {"kind": "receipt", "header": TranslationServer.translate(cfg()["header"]["text"]) % [n, total()],
		"title": sheet["title"], "body": str(TranslationServer.translate(sheet["body"])).format(shown)}


## 1234567 as 1,234,567: he would.
static func grouped(v: int) -> String:
	var s: String = str(absi(v))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if v < 0 else "") + s + out


## Everything he counts, as it stands now at base i.
func count_up(i: int) -> Dictionary:
	var s: Dictionary = GameState.stats
	var ground: Vector2i = fun.purpose.sm.live_counts()
	var fleet: SphereFleet = world.get("fleet") as SphereFleet
	var junk: int = int(s.get("junk_scooped", 0))
	var dist: int = int(s.get("distance_m", 0.0))
	var awake: int = 0
	for k: int in total():
		if fun.awake(k):
			awake += 1
	return {
		"junk": junk, "boots": ceili(junk * 0.013),
		"hexes": ground.x, "left": maxi(0, ground.y - ground.x),
		"bales": int(s.get("cubes_made", 0)), "perfect": int(s.get("perfect_cubes", 0)), "sold": int(s.get("cubes_cashed", 0)),
		"crew": fleet.robot_total() if fleet else 0,
		"dist": dist, "short": int(dist * 0.58), "stops": int(st().get("stops", 0)),
		"before": read_count(),
		"days": maxi(1, ceili(_clock() / float(cfg()["day_s"]))), "hours": int(_clock() / 3600.0),
		"landings": int(st().get("landings", 0)),
		"pct": int(fun.share(i) * 100.0), "bases": awake,
	}


# --- Coming and going ---------------------------------------------------------------------------

func on_arrive(i: int) -> void:
	var s: Dictionary = st()
	if int(s.get("at", -1)) != i:  # not a load where he stood
		s["at"] = i
		s["landings"] = int(s.get("landings", 0)) + 1
		_map("visits")[str(i)] = int(_map("visits").get(str(i), 0)) + 1
	_still_t = 0.0
	match i:
		OFFICE_SITE:
			_build_office()
		CANTEEN_SITE:
			_build_canteen()
		POTS_SITE:
			_build_pots()
		CHAIRS_SITE:
			_build_chairs()
	if _map("up").has(str(i)):
		_stand_post(i)
	elif due(i, fun.awake(i), fun.share(i)):
		_hang(i, false)


func on_leave(_i: int) -> void:
	_post = null
	_office = null
	_after = []
	_traces = []


## Puts a sheet up at base i. behind: only if Lumi can't see it happen.
func _hang(i: int, behind: bool) -> void:
	if _hanging and behind:
		return
	while _hanging:  # still looking for a place at the base he just left
		await get_tree().process_frame
		if fun.site != i:
			return
	_hanging = true
	var spot: Dictionary = await _find_place(i)
	_hanging = false
	if spot.is_empty() or fun.site != i or _map("up").has(str(i)) or not is_inside_tree():
		return
	if behind and _in_view(spot["pos"]):
		return
	_map("up")[str(i)] = _clock()
	st()["hung_t"] = _clock()
	_stand_post(i)


## Where the post of base i stands: in the yard, in sight of the pad, clear of the landmark and of
## every machine and build spot. Out on the clean land where the yard has no room. Kept with the
## director's spots, so nothing else is put there.
func _find_place(i: int) -> Dictionary:
	var id: String = "%d/%s" % [i, NAME]
	if AnvilFun.state("spots").has(id):
		return await fun.find_spot(i, NAME)
	var far_yard: FarYard = FarYard.of(world)
	for k: int in 40:  # the build spots are marked a moment after he lands
		if i == 0 or far_yard == null or far_yard.layouts.has(i) or fun.site != i:
			break
		await get_tree().create_timer(0.5).timeout
	if fun.site != i:
		return {}
	var pad: Vector3 = fun.pad(i)
	var up: Vector3 = pad.normalized()
	var frame: Basis = SphereGrid.frame(up)
	var tries: Array[Vector3] = []
	for ring: int in 5:
		for k: int in 24:
			var a: float = TAU * (k + 0.5 * (ring % 2)) / 24.0
			var away: float = lerpf(POST_NEAR_M, POST_FAR_M, ring / 4.0)
			tries.append(fun.field().terrain.ground((pad + (frame.x * cos(a) + frame.z * sin(a)) * away).normalized()))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var order: Dictionary = {}
	for at: Vector3 in tries:
		order[at] = at.distance_to(pad) + rng.randf() * 9.0
	tries.sort_custom(func(p: Vector3, q: Vector3) -> bool: return order[p] < order[q])
	var busy: Array = _busy(i)
	var reach: TargetReach = TargetReach.for_world(world, true)
	for in_sight: bool in [true, false]:
		for at: Vector3 in tries:
			if busy.any(func(b: Array) -> bool: return at.distance_to(b[0]) < float(b[1])):
				continue
			if not reach.is_free(at.normalized()) or (in_sight and not _sees(pad + up * 2.0, at + up * 1.3)) or _narrow(reach, at) \
					or _floor(i, PackedVector3Array([at]))[0].distance_to(at) > 0.3:
				continue
			await get_tree().process_frame  # the next test floods the ground round it: one a frame
			if fun.site != i:
				return {}
			if reach.reach(at) == "":
				AnvilFun.state("spots")[id] = [at.x, at.y, at.z, fun.field().grid.cell_at(at.normalized())]
				return {"pos": at}
	return await fun.find_spot(i, NAME, {"near": POST_NEAR_M, "far": 80.0})


## [[point, metres to keep off it]]: what Lumi uses at base i, and his other traces.
func _busy(i: int) -> Array:
	var out: Array = [[fun.landmark(i)["pos"], 12.5]]
	for e: Dictionary in (world.get("interactables") as Interactables)._items:
		if is_instance_valid(e["node"]) and (e["node"] as Node3D).is_inside_tree():
			out.append([(e["node"] as Node3D).global_position, minf(float(e["r"]), 8.0) + CLEAR_M])
	for spot: String in AnvilFun.state("spots"):
		if spot.begins_with("%d/" % i):
			var v: Array = AnvilFun.state("spots")[spot]
			out.append([Vector3(v[0], v[1], v[2]), 6.0])
	for t: Vector3 in _traces:
		out.append([t, 5.0])
	return out


func _sees(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, PhysLayers.SOLID)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Whether the post would stand in a gap: something solid within a metre and a half on any side.
func _narrow(reach: TargetReach, at: Vector3) -> bool:
	var f: Basis = SphereGrid.frame(at.normalized())
	for k: int in 8:
		if not reach.is_free((at + (f.x * cos(TAU * k / 8.0) + f.z * sin(TAU * k / 8.0)) * 1.6).normalized()):
			return true
	return false


func _in_view(at: Vector3) -> bool:
	if fun.lumi().global_position.distance_to(at) < AWAY_M:
		return true
	return _on_screen(at + at.normalized())


func _stand_post(i: int) -> void:
	var spot: Dictionary = await fun.find_spot(i, NAME)
	if spot.is_empty() or fun.site != i or is_instance_valid(_post):
		return
	_post_pos = _floor(i, PackedVector3Array([spot["pos"]]))[0]
	fun.make_room(_post_pos)
	_post = keep(Props.post(), AnvilFun.stand(_post_pos, fun.pad(i)))
	Props.set_flag(_post, sheet_at(i) == 0)
	on_use(_post, READ_M, _prompt.bind(i), _read.bind(i))
	# With the last sheet his tracks don't stop at the post: they go on, out over the clean land.
	var last: bool = sheet_at(i) == total() or (sheet_at(i) == 0 and read_count() == total() - 1)
	keep(Props.tracks(_track(i, last), not last), Transform3D(Basis(), _track_end))


var _track_end: Vector3

## Ground points of his way to the post, in from the far side in a slow bend, a hand short of it.
func _track(i: int, onward: bool) -> PackedVector3Array:
	var out: Vector3 = (_post_pos - fun.pad(i)).slide(_post_pos.normalized()).normalized()
	var points: PackedVector3Array = way_in(_post_pos, -out, 0.6 if hash(i) % 2 == 0 else -0.6, onward)
	for k: int in points.size():
		points[k] = fun.field().terrain.ground(points[k].normalized())
	points = _floor(i, points)
	_track_end = points[points.size() - 1]
	return points


# --- Reading ------------------------------------------------------------------------------------

func _prompt(i: int) -> String:
	var n: int = sheet_at(i)
	return tr(cfg()["read"]["prompt"]) if n == 0 else tr(cfg()["again"]["prompt"]) % n


func _read(i: int) -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null or viewer.is_open:
		return
	var n: int = sheet_at(i)
	if n == 0:
		n = read_count() + 1
		_map("nums")[str(i)] = count_up(i)
		_map("read")[str(i)] = n
		if is_instance_valid(_post):
			create_tween().tween_method(func(k: float) -> void:
				if is_instance_valid(_post):
					(_post.get_node("Flag") as Node3D).rotation.x = PI * 0.93 * k, 0.0, 1.0, 0.5)
		var after: Array = (cfg()["sheets"][n - 1] as Dictionary).get("after", [])
		if not after.is_empty():
			viewer.closed.connect(_remark.bind("sheet%d" % n, after, 60.0), CONNECT_ONE_SHOT)
	fun.read(paper(n, _map("nums")[str(i)]))


## They say it once, when they next have a quiet moment here (not at all if it takes too long).
func _remark(key: String, beats: Array, wait_s: float = 25.0) -> void:
	if _map("said").has(key) or (not _after.is_empty() and wait_s <= _after_t):
		return
	_after = beats
	_after_key = key
	_after_t = wait_s


func tick(dt: float) -> void:
	var i: int = fun.site
	if i < 0:
		return
	var him: Vector3 = fun.lumi().global_position
	_count_stops(him, dt)
	if not _after.is_empty():
		_after_t -= dt
		if fun.chat(_after):
			_map("said")[_after_key] = true
			_after = []
		elif _after_t <= 0.0:
			_after = []
	if is_instance_valid(_post) and sheet_at(i) == 0 and read_count() == 0 and him.distance_to(_post_pos) < NOTICE_M:
		_remark("post", cfg()["new_post"])
	if is_instance_valid(_office):
		_mind_window(him, dt)
	_notice_traces(i, him)
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 5.0
		if due(i, fun.awake(i), fun.share(i)):
			_hang(i, true)


## Lumi standing still a while, with nothing open: "stops for no reason".
func _count_stops(him: Vector3, dt: float) -> void:
	if him.distance_to(_still_at) > 0.6:
		_still_at = him
		_still_t = 0.0
		return
	var was: float = _still_t
	_still_t += dt
	if was < STILL_S and _still_t >= STILL_S:
		st()["stops"] = int(st().get("stops", 0)) + 1


# --- His other traces ---------------------------------------------------------------------------

## The base's own space, as its builder saw it ({} while it isn't built).
func _yard(i: int) -> Node3D:
	var p: SitePrefab = fun.purpose.sm.prefab(i)
	if p == null or p.content == null:
		return null
	for c: Node in p.content.find_children("*", "Node3D", true, false):
		if c.has_meta("site") and c.has_meta("restoration"):
			return c as Node3D
	return null


## Points moved up onto what is seen under them: the yard's own bumpy ground, which has no collider,
## or a floor or terrace that has one, no higher than drop_m above.
func _floor(i: int, points: PackedVector3Array, drop_m: float = 1.0) -> PackedVector3Array:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var out: PackedVector3Array = points.duplicate()
	for k: int in out.size():
		var up: Vector3 = out[k].normalized()
		var ray := PhysicsRayQueryParameters3D.create(out[k] + up * drop_m, out[k] - up * 1.5, PhysLayers.WORLD)
		var hit: Dictionary = space.intersect_ray(ray)
		if not hit.is_empty():
			out[k] = hit["position"]
	var yard: Node3D = _yard(i)
	var ground: MeshInstance3D = yard.find_child("Ground", false, false) as MeshInstance3D if yard else null
	if ground == null or ground.mesh == null:
		return out
	var into: Transform3D = ground.global_transform.affine_inverse()
	var flat := PackedVector3Array()
	var box := Rect2(Vector2((into * out[0]).x, (into * out[0]).z), Vector2.ZERO)
	for p: Vector3 in out:
		flat.append(into * p)
		box = box.expand(Vector2(flat[-1].x, flat[-1].z))
	var faces: PackedVector3Array = ground.mesh.get_faces()
	for f: int in range(0, faces.size(), 3):
		var a := Vector2(faces[f].x, faces[f].z)
		var b := Vector2(faces[f + 1].x, faces[f + 1].z)
		var c := Vector2(faces[f + 2].x, faces[f + 2].z)
		var tri := Rect2(a, Vector2.ZERO).expand(b).expand(c)
		if not box.intersects(tri, true):
			continue
		for k: int in flat.size():
			var p := Vector2(flat[k].x, flat[k].z)
			if tri.has_point(p) and Geometry2D.point_is_inside_triangle(p, a, b, c):
				var n: Vector3 = (faces[f + 1] - faces[f]).cross(faces[f + 2] - faces[f])
				var y: float = faces[f].y - (n.x * (p.x - a.x) + n.z * (p.y - a.y)) / n.y
				if y > flat[k].y:
					out[k] = ground.global_transform * Vector3(p.x, y, p.y)
	return out


## Puts a thing at a point of the base's own space, facing yaw_deg, down on what is under it.
func _place(yard: Node3D, thing: Node3D, at: Vector3, yaw_deg: float, drop_m: float = 1.0) -> Node3D:
	var xf: Transform3D = yard.global_transform.orthonormalized() * Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), at)
	if drop_m > 0.0:
		xf.origin = _floor(fun.site, PackedVector3Array([xf.origin]), drop_m)[0]
	return keep(thing, xf)


var _traces: Array[Vector3] = []


func _build_canteen() -> void:
	var yard: Node3D = _yard(CANTEEN_SITE)
	if yard == null:
		return
	_place(yard, Props.swept(), STEPS_AT, -90.0, 0.0)
	var spot: Array = BROOM_AT[int(_map("visits").get(str(CANTEEN_SITE), 1)) % BROOM_AT.size()]
	_traces = [_place(yard, Props.broom(), spot[0], spot[1]).global_position]


func _build_pots() -> void:
	var yard: Node3D = _yard(POTS_SITE)
	if yard == null:
		return
	_traces = []
	# He waters them on his round: the more of his sheets are out, the further they have come.
	var grown: int = clampi(floori(read_count() / 5.0), 0, 2)
	for k: int in POT_AT.size() + 1:
		var spot: Array = _pot_spot(k)
		_traces.append(_place(yard, Props.pot(12 + k, clampi(grown + (k % 2), 0, 2)), spot[0], spot[1], 12.0).global_position)


func _build_chairs() -> void:
	var yard: Node3D = _yard(CHAIRS_SITE)
	if yard == null:
		return
	_traces = []
	var s: Dictionary = st()
	var two: bool = bool(s.get("chair", false)) or (fun.awake(CHAIRS_SITE) and int(_map("visits").get(str(CHAIRS_SITE), 0)) >= 2)
	# Both look at the great lantern across the court.
	_traces.append(_place(yard, Props.chair(0), CHAIR_AT, 132.0).global_position)
	if two:
		s["chair"] = true
		_place(yard, Props.chair(1), CHAIR_AT + CHAIR_BESIDE, 140.0)


func _notice_traces(i: int, him: Vector3) -> void:
	var visits: int = int(_map("visits").get(str(i), 0))
	var key: String = ""
	match i:
		CANTEEN_SITE:
			key = "broom" if visits >= 2 else ""
		POTS_SITE:
			key = "pots"
		CHAIRS_SITE:
			key = "chair" if bool(st().get("chair", false)) else ""
	if key != "" and _traces.any(func(t: Vector3) -> bool: return t.distance_to(him) < 7.0):
		_remark(key, cfg()[key])


# --- The office window --------------------------------------------------------------------------

func _build_office() -> void:
	var yard: Node3D = _yard(OFFICE_SITE)
	if yard == null:
		return
	_office = _place(yard, Props.office(bool(st().get("stays", false))), OFFICE_AT, 0.0, 0.0)
	_near_t = 0.0
	_light = 0.0 if _is_near(fun.lumi().global_position, SHY_M) and read_count() < total() else 1.0
	Props.set_light(_office, _light)


func _is_near(him: Vector3, within: float) -> bool:
	var up: Vector3 = _office.global_basis.y
	return (him - _office.global_position).slide(up).length() < within


## Lit from far off, dark once Lumi comes close. When every sheet has been read it goes dark like
## always, waits, and comes on again with Lumi standing there; from then on it stays on.
func _mind_window(him: Vector3, dt: float) -> void:
	if bool(st().get("stays", false)):
		return
	var lit: bool = _light > 0.5
	if read_count() < total():
		var near: bool = _is_near(him, SHY_M if lit else BOLD_M)
		if near and lit:
			_turn_light(0.0, 0.25)
			_remark("window", cfg()["window"])
		elif not near and not lit:
			_turn_light(1.0, 0.6)
		return
	# The last time he only does it where Lumi can see it.
	if not _is_near(him, LAST_SHY_M if lit else LAST_BOLD_M):
		_near_t = 0.0
		if not lit:
			_turn_light(1.0, 0.6)
		return
	if not _on_screen(_office.to_global(Props.PANE_AT)):
		return
	_near_t += dt
	if lit and _near_t >= 1.5:
		_near_t = 0.0
		_turn_light(0.0, 0.25)
	elif not lit and _near_t >= STAYS_AFTER_S:
		st()["stays"] = true
		# In the dark he has put his plant on the sill.
		var at: Transform3D = _office.global_transform
		_office.queue_free()
		_office = keep(Props.office(true), at)
		Props.set_light(_office, 0.0)
		_turn_light(1.0, 2.6)
		_remark("stays", cfg()["stays"], 120.0)


func _on_screen(at: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam != null and cam.is_position_in_frustum(at)


func _turn_light(to: float, seconds: float) -> void:
	var from: float = _light
	_light = to
	Audio.play_at("click", _office.global_position, 0.8 + 0.2 * to, -8.0)
	var office: Node3D = _office
	create_tween().tween_method(func(k: float) -> void:
		if is_instance_valid(office):
			Props.set_light(office, k), from, to, seconds)


# --- Dev ----------------------------------------------------------------------------------------

## As a player: walks up to the sheet, reads it with E, closes it, reads it again; then the base's
## traces. --counter-end=1 at site 0: as if the other 19 had been read, so this one is the last.
func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var kept_from_before: bool = _map("read").has(str(i))
	if DevHooks.has("counter-end") and i == OFFICE_SITE and not kept_from_before:
		for k: int in range(1, total()):
			_map("up")[str(k)] = 0.0
			_map("read")[str(k)] = k
	print("[counter] site %d: %d up, %d read, visit %d, share %.2f, wants %.2f" % [i, _map("up").size(), read_count(),
		int(_map("visits").get(str(i), 0)), fun.share(i), float(cfg()["share"][str(i)])])
	var up_before: int = _map("up").size()
	if not _map("up").has(str(i)):
		if fun.share(i) < float(cfg()["share"][str(i)]) or not fun.awake(i):
			await _wait_s(3.0)
			if is_instance_valid(_post):
				bad.append("a sheet hangs here too early")
			return bad
		st().erase("hung_t")  # the pause between two new ones is counted in play time
		# Lumi goes off to work, looking the other way: that is when it is hung up.
		var ground: Vector3 = fun.field().terrain.ground((fun.pad(i) + SphereGrid.frame(fun.pad(i).normalized()).x * 75.0).normalized())
		fun.lumi().place_on_sphere(ground + ground.normalized() * 0.4, (ground - fun.pad(i)).slide(ground.normalized()).normalized())
	for k: int in 90:
		if is_instance_valid(_post):
			break
		await _wait_s(0.5)
	if not is_instance_valid(_post):
		return ["no sheet was put up"]
	if _map("up").size() > up_before + 1:
		bad.append("more than one new sheet at once")
	var pad: Vector3 = fun.pad(i)
	print("[counter] post %.1f m from the pad, %.2f m off the ground" % [_post_pos.distance_to(pad), fun.field().terrain.altitude(_post.global_position)])
	_walk_to(_post_pos + (pad - _post_pos).normalized() * 1.3)
	await _wait_s(0.6)
	await _picture(snap, "post", _post.global_position, _post.global_basis, Vector3(1.5, 1.7, 3.6), 0.9)
	await _picture(snap, "tracks", _post.global_position, _post.global_basis, Vector3(5.0, 5.5, 9.0), 0.3)
	var things: Interactables = world.get("interactables") as Interactables
	var line: String = things.prompt(fun.lumi().global_position)
	print("[counter] prompt: %s" % line)
	if line != "E   " + _prompt(i):
		bad.append("the prompt at the post is '%s'" % line)
	var want: int = sheet_at(i) if kept_from_before else read_count() + 1
	things.try_use(fun.lumi().global_position)
	await get_tree().process_frame
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if not viewer.is_open or sheet_at(i) != want:
		bad.append("reading opened sheet %d, not %d" % [sheet_at(i), want])
	await snap.call("sheet")
	var first: String = viewer._body.text
	print("[counter] %s | %s\n%s" % [viewer._kind.text, viewer._title.text, first])
	if first.contains("{") or first.contains("}"):
		bad.append("a number is missing from the sheet")
	viewer.close_doc()
	await _wait_s(1.0)
	GameState.inc_stat("junk_scooped", 500.0)
	things.try_use(fun.lumi().global_position)
	await get_tree().process_frame
	if viewer._body.text != first:
		bad.append("the sheet reads differently the second time")
	viewer.close_doc()
	GameState.inc_stat("junk_scooped", -500.0)
	await _wait_s(1.0)
	if is_instance_valid(_office):
		bad.append_array(await _play_window(snap))
	for k: int in _traces.size():
		if i in [CANTEEN_SITE, POTS_SITE, CHAIRS_SITE]:
			var yard: Node3D = _yard(i)
			var at: Vector3 = yard.global_transform.affine_inverse() * _traces[k]
			print("[counter] trace %d stands at %s" % [k, at.snapped(Vector3.ONE * 0.01)])
			var off := Vector3(-5.5, 3.0, -2.5) if i == CANTEEN_SITE else Vector3(1.5, 2.6, 6.0)
			await _picture(snap, "trace%d" % k, _traces[k], yard.global_basis.orthonormalized(), off, 0.6)
	if i == CANTEEN_SITE:
		var yard: Node3D = _yard(i)
		await _picture(snap, "steps", yard.to_global(STEPS_AT), yard.global_basis.orthonormalized(), Vector3(-9.0, 4.0, 4.0), 0.6)
	return bad


func _play_window(snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var foot: Vector3 = _yard(OFFICE_SITE).to_global(Vector3(-2.0, 0.0, -14.5))
	var far: Vector3 = _yard(OFFICE_SITE).to_global(Vector3(-2.0, 0.0, 8.0))
	print("[counter] pad is %.1f m from the office wall" % (fun.pad(OFFICE_SITE) - _office.global_position).slide(_office.global_basis.y).length())
	if read_count() < total() or bool(st().get("stays", false)):
		var stays: bool = bool(st().get("stays", false))
		_walk_to(far)
		await _wait_s(2.0)
		if _light < 0.5:
			bad.append("the window is dark from far off")
		await _picture(snap, "lit", _office.global_position, _office.global_basis, Vector3(4.0, -6.0, 27.0), 1.0)
		_walk_to(foot)
		await _wait_s(2.0)
		if (_light > 0.5) != stays:
			bad.append("the window is %s with Lumi near" % ("lit" if _light > 0.5 else "dark"))
		await _picture(snap, "near", _office.global_position, _office.global_basis, Vector3(2.0, -5.0, 14.0), 1.0)
		_walk_to(far)
		await _wait_s(2.0)
		if _light < 0.5:
			bad.append("the window stays dark when he leaves")
		return bad
	_walk_to(foot)
	var cam := Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(_office.to_global(Vector3(2.0, -5.0, 14.0)), _office.to_global(Vector3(0.0, 1.0, 0.0)), _office.global_basis.y)
	cam.make_current()
	var was_dark: bool = false
	for k: int in 80:
		was_dark = was_dark or _light < 0.5
		if bool(st().get("stays", false)):
			break
		await _wait_s(0.25)
	await _wait_s(4.0)
	if not was_dark or _light < 0.5:
		bad.append("the window did not go dark and come on again")
	cam.queue_free()
	await _picture(snap, "stays", _office.global_position, _office.global_basis, Vector3(2.0, -5.0, 14.0), 1.0)
	return bad


func _walk_to(at: Vector3) -> void:
	var ground: Vector3 = fun.field().terrain.ground(at.normalized())
	var to: Vector3 = _post.global_position if is_instance_valid(_post) else fun.pad(fun.site)
	fun.lumi().place_on_sphere(ground + ground.normalized() * 0.4, (to - ground).slide(ground.normalized()).normalized())


func _wait_s(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _picture(snap: Callable, name_: String, at: Vector3, frame: Basis, off: Vector3, look_h: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var was: Camera3D = get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50.0
	cam.look_at_from_position(at + frame * off, at + frame.y * look_h, frame.y)
	cam.make_current()
	await snap.call(name_)
	if is_instance_valid(was):
		was.make_current()
	cam.queue_free()
