extends FunPart
## Life moves into a base once it is awake, a scene at a time as its land gets clean: washing on the
## line, a tub that trundles round, crew robots on their break. At every base one of them answers
## Lumi, and has moved on a little whenever he comes back. Nothing here is needed for anything.
## Which base gets what, and what is said: data/planets/anvil/fun/life.json. The scenes:
## life_scenes.gd (put together from life_props.gd), how one runs: life_scene.gd.
## Saved: visits {site: n}, used {site: n}, at (the last site), t (time played then), met [kinds].

const Scenes := preload("res://planet/planets/anvil/fun/life_scenes.gd")
const Scene := preload("res://planet/planets/anvil/fun/life_scene.gd")
const NEAR_M: float = 45.0    # scenes run within this
const SHOW_M: float = 130.0   # and are drawn within this
const MEET_M: float = 9.0
const POP_M: float = 30.0     # nothing appears before his eyes closer than this
const POP_WAIT_S: float = 25.0
## In the yard itself: this far from the pad, from its stations and doors, and from other small things.
const ROOM_M: float = 3.0  # empty ground round a scene
const LOW_M: float = 0.25  # what sticks up less is ground
const HEAD_M: float = 2.6
const YARD_NEAR_M: float = 18.0
const YARD_FAR_M: float = 47.0
const YARD_KEEP_M: float = 7.5
const YARD_GAP_M: float = 13.0
const WAY_M: float = 5.0      # the way from the pad to the landmark stays open
const AWAY_S: float = 900.0   # a stay this long counts as coming back, too
const RETRY_S: float = 20.0
const LOOK_S: float = 0.25    # how often it is asked which scenes are near

var _drawn: Dictionary = {}  # see _drawn_things
var _drawn_id: String = ""
var _checked: String = ""  # the stage of the base its standing scenes were last checked at
var scenes: Dictionary = {}  # index in the base's list -> Scene
var _site: int = -1
var _building: bool = false
var _back: bool = false      # he came back, and hasn't been told what moved on
var _retry: float = 0.0
var _look_t: float = 0.0


func _table(i: int) -> Array:
	return (AnvilFun.data("life").get("bases", {}) as Dictionary).get(str(i), [])


func _count(key: String, i: int) -> int:
	return int((_kept_in(key) as Dictionary).get(str(i), 0))


func _kept_in(key: String) -> Dictionary:
	var st: Dictionary = AnvilFun.state("life")
	if not st.get(key) is Dictionary:
		st[key] = {}
	return st[key]


func on_arrive(i: int) -> void:
	_site = i
	scenes.clear()
	_retry = 0.0
	var st: Dictionary = AnvilFun.state("life")
	var now: float = float(GameState.stats.get("time_played", 0.0))
	var n: int = _count("visits", i)
	_back = false
	# Only what he has met can have moved on: visits count from when the first scene stood.
	if int(st.get("at", -1)) != i or now - float(st.get("t", 0.0)) > AWAY_S:
		if n > 0:
			_kept_in("visits")[str(i)] = n + 1
			_back = true
	st["at"] = i
	st["t"] = now
	_fill()


func on_leave(_i: int) -> void:
	_site = -1
	for k: int in scenes:
		_crew_round(k)
	scenes.clear()
	_drawn = {}
	_drawn_id = ""
	_checked = ""


func on_woke(_i: int) -> void:
	_fill()


func on_share(_i: int, _share: float) -> void:
	_fill()


## The indexes of the base's scenes that should stand by now.
func due(i: int) -> Array[int]:
	var out: Array[int] = []
	if i < 0 or not fun.awake(i):
		return out
	var list: Array = _table(i)
	for k: int in list.size():
		if fun.share(i) >= float(list[k]["share"]):
			out.append(k)
	return out


## Builds what is due and not there yet, one at a time.
func _fill() -> void:
	if _building or _site < 0:
		return
	_building = true
	var i: int = _site
	for k: int in due(i):
		if scenes.has(k):
			continue
		if not await _place(i, k):
			_retry = RETRY_S
		if _site != i:
			break
	_building = false
	if _site != i:
		_fill()


func _place(i: int, k: int) -> bool:
	var entry: Dictionary = _table(i)[k]
	var kind: String = entry["kind"]
	var spot: Dictionary = await _find(i, "life_" + kind, entry)
	if spot.is_empty() or _site != i:
		return false
	var at: Vector3 = spot["pos"]
	var left: float = POP_WAIT_S
	while _seen_from_close(at) and left > 0.0:
		left -= 0.5
		await get_tree().create_timer(0.5).timeout
		if _site != i:
			return false
	fun.make_room(at, 4.5)
	if _count("visits", i) == 0:
		_kept_in("visits")[str(i)] = 1
	_put(i, k, _lie(at, fun.pad(i)))
	await get_tree().process_frame
	return _site == i


## Room for a whole scene, as near the pad as there is: a found point only promises that Lumi can stand
## there. The best of a few is kept under the scene's key, the others are given back.
func _find(i: int, key: String, entry: Dictionary) -> Dictionary:
	var spots: Dictionary = AnvilFun.state("spots")
	var id: String = "%d/%s" % [i, key]
	if spots.get(id) is Array:
		var had: Dictionary = await fun.find_spot(i, key)
		if had.is_empty() or _site != i or not _on_drawn(await _drawn_things(i), had["pos"]):
			return had
		spots.erase(id)  # the base has put a planter there since
	var yard: Vector3 = await _in_yard(i, key, 22.0 + 6.0 * _table(i).find(entry))
	if _site != i:
		return {}
	if yard != Vector3.ZERO:
		spots[id] = [yard.x, yard.y, yard.z, fun.field().hex_at(yard)]
		return await fun.find_spot(i, key)
	var landmark: Dictionary = fun.landmark(i)
	if landmark.is_empty():
		return {}  # _fill retries once the yard stands again
	var near: float = float(entry.get("near", 20.0))
	var tries: Array[Dictionary] = []
	for far: float in [38.0, 50.0, 50.0, 62.0, 62.0, 80.0, 80.0]:
		var want: Dictionary = {"near": near, "far": far, "clean": true}
		if entry.get("by", "") == "landmark" and tries.size() < 4:
			want["by"] = landmark["pos"]
			want["by_m"] = float(entry.get("by_m", 45.0))
		tries.append(want)
	var reach: TargetReach = TargetReach.for_world(world, true)
	var used: Array[String] = []
	var best: String = ""
	var best_shut: int = 99
	for k: int in tries.size():
		var spot: Dictionary = await fun.find_spot(i, "%s_%d" % [key, k], tries[k])
		if _site != i:
			break
		if spot.is_empty():
			continue
		used.append("%s_%d" % [id, k])
		var shut: int = _shut(reach, spot["pos"])
		if shut < best_shut:
			best_shut = shut
			best = used[-1]
		if shut == 0:
			break
	if best != "" and _site == i:
		spots[id] = spots[best]
	for one: String in used:
		spots.erase(one)
	return await fun.find_spot(i, key) if spots.has(id) else {}


## Open ground between the base's own buildings, or ZERO. The director's spots are whole hexes of land
## to clean, and those only start outside the yard. The place goes with its spots all the same, so
## that the other surprises keep clear of it.
func _in_yard(i: int, key: String, wish_m: float) -> Vector3:
	var landmark: Dictionary = fun.landmark(i)
	if landmark.is_empty():
		return Vector3.ZERO
	var p: SitePrefab = fun.purpose.sm.prefab(i)
	var pad: Vector3 = fun.pad(i)
	var mark: Vector3 = landmark["pos"]
	var land: SphereField = fun.field()
	var reach: TargetReach = TargetReach.for_world(world, true)
	var taken: Array[Vector3] = fun._taken(i)
	var keep_off: Array[Vector3] = [mark]
	for nm: String in p.anchor_names():
		if nm != "rocket_pad":
			keep_off.append(p.anchor_xf(nm).origin)
	var f: Basis = AnvilFun.stand(pad, mark).basis
	var drawn: Dictionary = await _drawn_things(i)
	if _site != i:
		return Vector3.ZERO
	var open: Array = []
	for ring: int in 11:
		var r: float = YARD_NEAR_M + ring * (YARD_FAR_M - YARD_NEAR_M) / 10.0
		var n: int = roundi(TAU * r / 5.0)
		for q: int in n:
			var a: float = TAU * q / n
			var at: Vector3 = land.terrain.ground((pad + (f.x * cos(a) + f.z * sin(a)) * r).normalized())
			var to: Vector3 = (at - pad).slide(f.y)
			var on_way: float = clampf(to.dot(f.z), 0.0, (mark - pad).length())
			if (to - f.z * on_way).length() < WAY_M:
				continue
			if keep_off.any(func(k: Vector3) -> bool: return k.distance_to(at) < YARD_KEEP_M) or taken.any(func(k: Vector3) -> bool: return k.distance_to(at) < YARD_GAP_M):
				continue
			var hex: int = land.hex_at(at)
			if hex < 0 or land.is_water(hex) or (land.hex_hub[hex] == 0 and not land.is_clean(hex)):
				continue
			open.append([absf(r - wish_m) + float(hash("%s%d%d" % [key, ring, q]) % 100) * 0.09, at])
	open.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var tried: int = 0
	for one: Array in open:
		tried += 1
		if tried % 5 == 0:
			await get_tree().process_frame
			if _site != i:
				return Vector3.ZERO
		var at: Vector3 = one[1]
		if _shut(reach, at) == 0 and reach.is_free(at.normalized()) and reach.reach(at) == "" and _level(at) and not _on_drawn(drawn, at):
			return at
	return Vector3.ZERO


func _stage_id(i: int) -> String:
	return "%d/%d" % [i, fun.purpose.sm.prefab(i).stage]


## A base builds itself further while he is there, sometimes where a scene stands: that one moves.
func _move_crowded() -> void:
	_building = true
	var i: int = _site
	var id: String = _stage_id(i)
	var drawn: Dictionary = await _drawn_things(i)
	for k: int in scenes.keys():
		if _site != i:
			break
		var scene: Scene = scenes[k]
		if not _on_drawn(drawn, scene.global_position):
			continue
		var left: float = POP_WAIT_S
		while _site == i and left > 0.0 and _seen_from_close(scene.global_position):
			left -= 0.5
			await get_tree().create_timer(0.5).timeout
		if _site != i:
			break
		if scene.answer_at:
			(world.get("interactables") as Interactables).unregister(scene.answer_at)
		_crew_round(k)
		scenes.erase(k)
		scene.queue_free()
	_checked = id
	_building = false
	if _site >= 0:
		_fill()


## What the base draws, as a grid of half-metre cells with a point each. Physics can't be asked: low
## things (planters, rails) and the merged prop meshes have no collider. One mesh a frame, read on a worker.
func _drawn_things(i: int) -> Dictionary:
	var p: SitePrefab = fun.purpose.sm.prefab(i)
	while not p.is_built:
		await get_tree().create_timer(0.5).timeout
		if _site != i or not is_instance_valid(p):
			return {}
	var id: String = _stage_id(i)
	if _drawn_id == id or p.content == null:
		return _drawn if _drawn_id == id else {}
	var cells: Dictionary = {}
	var pad: Vector3 = fun.pad(i)
	var all: Array[Node] = p.content.find_children("*", "MeshInstance3D", true, false)
	for k: int in all.size():
		if not is_instance_valid(all[k]):  # the base is being rebuilt a step further: once more when it stands
			await get_tree().create_timer(1.0).timeout
			return await _drawn_things(i) if _site == i and is_instance_valid(p) else {}
		var mi: MeshInstance3D = all[k] as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.mesh.get_aabb().size.y < LOW_M:
			continue
		var job: int = WorkerThreadPool.add_task(_grid.bind(cells, mi.mesh.get_faces(), mi.global_transform, pad))
		while not WorkerThreadPool.is_task_completed(job):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(job)
		if _site != i or not is_instance_valid(p):
			return {}
	_drawn = cells
	_drawn_id = id
	return _drawn


static func _grid(cells: Dictionary, f: PackedVector3Array, t: Transform3D, pad: Vector3) -> void:
	var up: Vector3 = pad.normalized()
	for k: int in f.size():
		var a: Vector3 = t * f[k]
		if a.distance_squared_to(pad) > 3600.0:
			continue
		var b: Vector3 = t * f[k - 2 if k % 3 == 2 else k + 1]
		var n: int = maxi(1, ceili(a.distance_to(b) / 0.5))
		for q: int in n:
			var at: Vector3 = a.lerp(b, float(q) / n)
			var key: Vector3i = Vector3i((at * 2.0).round())
			if not cells.has(key) or (at - (cells[key] as Vector3)).dot(up) > 0.0:
				cells[key] = at


## Whether something drawn stands up out of the ground within a scene's room (wires overhead are fine).
static func _on_drawn(cells: Dictionary, at: Vector3) -> bool:
	var up: Vector3 = at.normalized()
	var mid: Vector3i = Vector3i((at * 2.0).round())
	var n: int = ceili(ROOM_M * 2.0) + 1
	for x: int in range(-n, n + 1):
		for y: int in range(-n, n + 1):
			for z: int in range(-n, n + 1):
				var one: Variant = cells.get(mid + Vector3i(x, y, z))
				if one == null:
					continue
				var d: Vector3 = (one as Vector3) - at
				var high: float = d.dot(up)
				if high > LOW_M and high < HEAD_M and d.slide(up).length() < ROOM_M:
					return true
	return false


## Whether what is drawn there is flat: no roof, wagon or slag bank with only a low edge near.
func _level(at: Vector3) -> bool:
	var up: Vector3 = at.normalized()
	var f: Basis = AnvilFun.stand(at, at + Vector3(3, 1, 2)).basis
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for q: int in 9:
		var p: Vector3 = at + (Vector3.ZERO if q == 8 else (f.x * cos(TAU * q / 8.0) + f.z * sin(TAU * q / 8.0)) * 2.8)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + up * 6.0, p - up * 1.0, PhysLayers.SOLID))
		if not hit.is_empty() and ((hit["position"] as Vector3) - at).dot(up) > 0.35:
			return false
	# narrow things (a planter, a kerb rail) slip between the rays: the whole room has to be empty
	var room := CylinderShape3D.new()
	room.radius = ROOM_M
	room.height = 1.6
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = room
	ask.transform = AnvilFun.stand(at + up * 1.1, at + up * 1.1 + Vector3(3, 1, 2))
	ask.collision_mask = PhysLayers.SOLID
	return space.intersect_shape(ask, 1).is_empty()


## How many points round a scene's place are walls, water or a steep bank.
static func _shut(reach: TargetReach, at: Vector3) -> int:
	var out: int = 0
	var f: Basis = AnvilFun.stand(at, at + Vector3(3, 1, 2)).basis
	for q: int in 16:
		var a: float = TAU * q / 16.0
		var r: float = 1.8 if q % 2 else 3.4
		if not reach.is_free((at + (f.x * cos(a) + f.z * sin(a)) * r).normalized()):
			out += 1
	return out


func _put(i: int, k: int, at: Transform3D) -> void:
	var entry: Dictionary = _table(i)[k]
	var opts: Dictionary = entry.duplicate()
	opts["visits"] = maxi(1, _count("visits", i))
	opts["used"] = _count("used", i)
	opts["step"] = due(i).size()
	opts["robots"] = _crew(k)
	if entry["kind"] == "chess":
		opts["moves"] = AnvilFun.data("life")["chess"]
	var scene: Scene = Scenes.build(str(entry["kind"]), opts)
	keep(scene, at)
	scenes[k] = scene
	_crew_round(k, at.origin)
	if scene.answer.is_valid():
		on_use(scene.answer_at, scene.reach_m, func() -> String: return tr(str(_words(scene.kind)["prompt"])), _use.bind(i, scene), func() -> bool: return scene.busy <= 0.0)
	# The bunting hangs further with every step.
	for other: int in scenes.keys():
		var old: Scene = scenes[other]
		if other != k and old.kind == "bunting" and int(old.opts["step"]) != due(i).size():
			var where: Transform3D = old.global_transform
			_kept.erase(old)
			old.queue_free()
			_put(i, other, where)
			break


## The working crew drives round a scene, not through it. Without a place: the way is free again.
func _crew_round(k: int, at: Vector3 = Vector3.ZERO) -> void:
	var crew: SphereCrew = fun.crew()
	if crew:
		crew.set_obstacles("anvil_life_%d" % k, [] if at == Vector3.ZERO else [[at.normalized(), 2.8]], false)


## Level with the ground round it, a finger deep, its front to the pad.
func _lie(at: Vector3, toward: Vector3) -> Transform3D:
	var t: Transform3D = AnvilFun.stand(at, toward)
	var land: SphereField = fun.field()
	var ring: Array[Vector3] = []
	var mid := Vector3.ZERO
	for q: int in 8:
		var a: float = TAU * q / 8.0
		var p: Vector3 = land.terrain.ground((at + t.basis.x * cos(a) * 2.2 + t.basis.z * sin(a) * 2.2).normalized())
		ring.append(p)
		mid += p / 8.0
	var up := Vector3.ZERO
	for q: int in 8:
		up += (ring[q] - mid).cross(ring[(q + 1) % 8] - mid)
	up = up.normalized() if up.dot(at) > 0.0 else -up.normalized()
	if up.dot(t.basis.y) < 0.9:  # never lies on a slope Lumi couldn't stand on
		up = t.basis.y
	var x: Vector3 = up.cross(t.basis.z).normalized()
	var place: Vector3 = mid.lerp(at, 0.5) - up * 0.02
	return Transform3D(Basis(x, up, x.cross(up)), _on_floor(place, up))


## A yard's slabs and streets lie a little over the globe's own ground.
func _on_floor(at: Vector3, up: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + up * 1.2, at - up * 0.3, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return hit["position"] if not hit.is_empty() else at


func _seen_from_close(at: Vector3) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	return cam != null and fun.free_to_play() and cam.global_position.distance_to(at) < POP_M and cam.is_position_in_frustum(at)


## Two robots of the kinds and levels the player has.
func _crew(turn: int) -> Array:
	var fleet: Fleet = world.get("fleet") as Fleet
	var out: Array = []
	for type_id: String in ["scoopie", "haulbug"]:
		var tier: int = clampi(fleet.tier_of(type_id) if fleet else 0, 0, Economy.robot_tiers.size() - 1)
		out.append([type_id, str(Economy.robot_tiers[tier].get("look", "salvage"))])
	return out if turn % 2 == 0 or out.size() < 2 else [out[1], out[0]]


func _words(kind: String) -> Dictionary:
	return (AnvilFun.data("life")["scenes"] as Dictionary).get(kind, {})


func _use(i: int, scene: Scene) -> void:
	if not scene.use():
		return
	var n: int = _count("used", i)
	if scene.kind != "chess" or scene.mem.get("moved", false) and not scene.mem.get("counted", false):
		scene.mem["counted"] = true
		_kept_in("used")[str(i)] = n + 1
	# A word now and then, not every time.
	var said: Array = _words(scene.kind).get("answers", [])
	if not said.is_empty() and n % 3 == 0:
		@warning_ignore("integer_division")
		fun.chat(said[(n / 3) % said.size()])



func tick(dt: float) -> void:
	if _site < 0:
		return
	_retry = maxf(0.0, _retry - dt)
	if _retry <= 0.0 and scenes.size() < due(_site).size():
		_fill()
	elif not _building and not scenes.is_empty() and _checked != _stage_id(_site) and fun.purpose.sm.prefab(_site).is_built:
		_move_crowded()
	var him: Patch = fun.lumi()
	for k: int in scenes:
		var scene: Scene = scenes[k]
		if him and scene.awake and _head(him).distance_to(scene.global_position) < MEET_M:
			_remark(scene)


static func _head(him: Patch) -> Vector3:
	return him.global_position + him.global_position.normalized() * 0.8


## Not in tick(): that rests during story moments and world events, and the base goes on living then.
func _process(delta: float) -> void:
	_look_t -= delta
	if _look_t > 0.0 or _site < 0 or scenes.is_empty():
		return
	_look_t = LOOK_S
	var him: Patch = fun.lumi()
	if him == null:
		return
	var head: Vector3 = _head(him)
	for k: int in scenes:
		var scene: Scene = scenes[k]
		var away: float = head.distance_to(scene.global_position)
		scene.visible = away < SHOW_M
		scene.set_awake(away < NEAR_M)
		if scene.awake:
			scene.meet(head)


## The first time a scene of its kind is met, and once each time he is back at one that moved on.
func _remark(scene: Scene) -> void:
	var words: Dictionary = _words(scene.kind)
	var st: Dictionary = AnvilFun.state("life")
	if not st.get("met") is Array:
		st["met"] = []
	var met: Array = st["met"]
	if not scene.kind in met:
		if not words.has("meet") or fun.chat(words["meet"]):
			met.append(scene.kind)
			_back = _back and not scene.answer.is_valid()
	elif _back and scene.answer.is_valid() and words.has("back"):
		var lines: Array = words["back"]
		if fun.chat(lines[posmod(_count("visits", _site), lines.size())]):
			_back = false


# --- Dev ----------------------------------------------------------------------------------------

static func looks() -> Dictionary:
	var out: Dictionary = {}
	var visits: int = int(DevHooks.get_f("life-visits", 3.0))
	for kind: String in (AnvilFun.data("life")["scenes"] as Dictionary):
		var s: Scene = Scenes.build(kind, {"visits": visits, "step": 3, "robots": [["scoopie", "restored"], ["haulbug", "restored"]], "moves": AnvilFun.data("life")["chess"], "sill": "kettle"})
		out[kind] = s
		s.ready.connect(s.set_awake.bind(true))
	return out


func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var want: Array[int] = due(i)
	for w: int in 240:
		if scenes.size() >= want.size() and not _building and _checked == _stage_id(i):
			break
		await get_tree().create_timer(0.5).timeout
	print("[fun] life at %d: share %.2f, visits %d, used %d, %d of %d scenes" % [i, fun.share(i), _count("visits", i), _count("used", i), scenes.size(), want.size()])
	if scenes.size() < want.size():
		bad.append("%d scenes of %d" % [scenes.size(), want.size()])
	var things: Interactables = world.get("interactables") as Interactables
	var him: Patch = fun.lumi()
	for k: int in scenes:
		var s: Scene = scenes[k]
		var floor_: Vector3 = fun.field().terrain.ground(s.global_position.normalized())
		var high: float = (s.global_position - floor_).dot(s.global_position.normalized())
		print("[fun]   %s  %.0f m from the pad, %.2f m over the ground, robots %d, shut in %d, crowded %s" % [s.kind, s.global_position.distance_to(fun.pad(i)), high, s.robots.size(), _shut(TargetReach.for_world(world), s.global_position), _on_drawn(await _drawn_things(i), s.global_position)])
		if _on_drawn(await _drawn_things(i), s.global_position):
			bad.append(s.kind + " stands in something")
		if absf(high) > 0.6:
			bad.append("%s stands %.2f m off the ground" % [s.kind, high])
		var stand: Vector3 = s.answer_at.global_position if s.answer.is_valid() else s.to_global(Vector3(0, 0, 3.0))
		_stand_him(him, stand + s.global_position.normalized() * 0.6)
		await get_tree().create_timer(2.0).timeout
		if not s.awake:
			bad.append("%s doesn't run with Lumi %.0f m from it (put at %.1f m)" % [s.kind, him.global_position.distance_to(s.global_position), stand.distance_to(s.global_position)])
		if s.answer.is_valid():
			var before: int = _count("used", i)
			if things.nearest(him.global_position).get("node") != s.answer_at:
				bad.append(s.kind + ": something else has E")
			things.try_use(him.global_position)
			if _count("used", i) != before + 1:
				bad.append(s.kind + " doesn't answer")
			await get_tree().create_timer(1.3).timeout
		if DisplayServer.get_name() != "headless":
			var cam := Camera3D.new()
			world.add_child(cam)
			var up: Vector3 = s.global_position.normalized()
			cam.fov = 45.0
			cam.look_at_from_position(s.to_global(Vector3(2.6, 0, 6.0)) + up * 2.6, s.global_position + up * 0.75, up)
			cam.make_current()
			await snap.call(s.kind)
			cam.queue_free()
			await get_tree().process_frame
	return bad


func _stand_him(him: Patch, at: Vector3) -> void:
	him.global_position = at
	him.velocity = Vector3.ZERO
