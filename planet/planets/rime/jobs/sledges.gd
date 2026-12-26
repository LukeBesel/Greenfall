extends "res://planet/planets/rime/jobs/rime_job.gd"
## Derrick Nine: four loads of ice stand frozen in out in the snow. Lumi takes the hook at the winch by the
## dock and walks out with it, the cable pays out behind him; he hooks it to a sledge, and the winch drags
## it home, from its lever or by two tugs on the cable. The second and the fourth need the cable laid round
## one of the old posts, the third round two; the fourth is a pair to couple first. Any way that keeps
## clear of the ridges will do (sledges_lead.gd). The sledge waits while Lumi is in its way.
## state(): yard [x, y, z of the dock, x, y, z out from it, -1 when mirrored], hook "rest" / "hand" /
## "lying" / "on", at [x, z] where it lies, lead [posts], coupled, tries, ways {round: lead it came home by}.

const Lead := preload("res://planet/planets/rime/jobs/sledges_lead.gd")
const Props := preload("res://planet/planets/rime/jobs/sledges_props.gd")

const CELL: float = 1.5  # the snow's heights over the yard, asked for once
const GRID_FROM := Vector2(-39.0, -13.0)
const GRID_N := Vector2i(53, 56)
const FAR_M: float = 75.0  # no work with Lumi further off than this from the middle of the yard
const LINK: float = 1.0  # of the loose cable
const LINKS: int = 95
const BARS: int = 190
const USE_M: float = 2.8
const POST_Y: float = 0.62
const TIGHT_S: float = 1.2
const SHAKE_S: float = 0.8
const AHEAD_M: float = 2.2  # the room a sledge keeps in front of it

enum Do { NOTHING, TIGHTEN, SHAKE, PULL, SLACKEN }

var _yard: Node3D
var _flip: float = 1.0
var _heights := PackedFloat32Array()
var _sledges: Array[Node3D] = []
var _trailer: Node3D
var _bar: Node3D
var _runners: Array = []  # by round: the two lines in the snow, or null
var _lamps: Array[MeshInstance3D] = []
var _light: OmniLight3D
var _drum: Node3D
var _arm: Node3D
var _hook: Node3D
var _cable: MultiMeshInstance3D
var _at_roller: Node3D
var _at_nose: Node3D
var _at_couple: Node3D
var _at_lever: Node3D
var _at_hook: Node3D

var _links := PackedVector2Array()  # the loose cable from the last post (or the roller) to the hook
var _pts := PackedVector3Array()
var _pn: int = 0
var _tight: float = 0.0
var _do: Do = Do.NOTHING
var _t: float = 0.0
var _hit: Dictionary = {}
var _way := PackedVector2Array()
var _passed := PackedFloat32Array()  # how far along the way each post of the lead lets go of the cable
var _s: float = 0.0
var _v: float = 0.0
var _held_up: bool = false
var _tick_m: float = 0.0
var _slide_t: float = 0.0
var _top: float = 0.0  # the height of the dock's beam
var _fly: float = -1.0  # 0..1: the hook goes over to the next roller
var _fly_from := Vector3.ZERO
var _last_hand := Vector2(1e6, 0)


# --- Where the yard stands --------------------------------------------------------------------------

## Beside the base's own snow, as near the derrick as there is room, looking away from it.
func plan() -> Array:
	var own: RimeHubSite = base()
	var middle: Vector3 = own.global_position
	var up: Vector3 = middle.normalized()
	var foot: Vector3 = landmark_foot()
	if foot == Vector3.ZERO:
		return []
	var to_derrick: Vector3 = (foot - middle).slide(up).normalized()
	var tries: Array = []
	for turn: int in range(-9, 10):
		for m: float in [50.0, 58.0]:
			for lean: float in [0.0, -0.4, 0.4]:
				for flip: float in [1.0, -1.0]:
					tries.append([absf(turn) * 1.0 + (m - 50.0) * 0.12 + absf(lean) * 1.5 + (0.1 if flip < 0.0 else 0.0), turn * PI / 9.0, m, lean, flip])
	tries.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var needs: PackedVector2Array = Lead.needs()
	var reach: TargetReach = null if on_stage() else TargetReach.for_field(world.get("field") as SphereField)
	var best: Array = []
	var best_bad: float = INF
	for i: int in tries.size():
		var t: Array = tries[i]
		var out: Vector3 = to_derrick.rotated(up, t[1])
		var at: Vector3 = ground(middle + out * float(t[2]))
		var xf: Transform3D = stand(at, at + out.rotated(up, t[3]) * 20.0)
		var bad: float = _room(xf, t[4], needs, best_bad - float(t[0]) * 0.3) + float(t[0]) * 0.3
		if bad < best_bad and (reach == null or reach.reach(ground(xf * Vector3(0, 0, 2))) == ""):
			best_bad = bad
			best = [xf, t[4]]
		if best_bad < 100.0 and float(tries[mini(i + 1, tries.size() - 1)][0]) * 0.3 > best_bad:
			break  # nothing further round can be better
		if i % 3 == 0:
			if not await _base_frame():
				return []
	if best.is_empty() or best_bad >= 100.0:
		push_warning("[rime-jobs] sledges: no open yard (%.0f)" % best_bad)
	if best.is_empty():
		var at: Vector3 = ground(middle + to_derrick * 50.0)
		best = [stand(at, at + to_derrick * 20.0), 1.0]
	var yard: Transform3D = best[0]
	state()["yard"] = [yard.origin.x, yard.origin.y, yard.origin.z, yard.basis.z.x, yard.basis.z.y, yard.basis.z.z, best[1]]
	print("[sledges] yard %.0f m from the pad, %.1f" % [yard.origin.distance_to(pad()), best_bad])
	var spots_: Array = []
	for p: Vector2 in Lead.SLEDGES:
		var g: Vector3 = ground(yard * Vector3(p.x * float(best[1]), 0, p.y))
		spots_.append([g.x, g.y, g.z, 0 if on_stage() else (world.get("field") as SphereField).hex_at(g)])
	return spots_


## How badly the yard would stand here: 100 and more when something is in the way.
func _room(xf: Transform3D, flip: float, needs: PackedVector2Array, enough: float) -> float:
	var field: SphereField = world.get("field") as SphereField
	var bad: float = 0.0
	var low: float = INF
	var high: float = -INF
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.UP, PhysLayers.SOLID)
	var posts: Outposts = null if field == null else world.get("outposts") as Outposts
	for i: int in needs.size():
		var g: Vector3 = ground(xf * Vector3(needs[i].x * flip, 0, needs[i].y))
		var up: Vector3 = g.normalized()
		var y: float = xf.affine_inverse().origin.y + (xf.basis.inverse() * g).y
		if i < 8:  # the dock stands level
			low = minf(low, y)
			high = maxf(high, y)
		else:
			bad += absf(y) * 0.02
		if field != null and field.is_water(field.hex_at(g)):
			bad += 300.0
		ray.from = g + up * 14.0
		ray.to = g + up * 0.6
		if not space.intersect_ray(ray).is_empty():
			bad += 300.0
		if posts != null and posts.hub_index == int(jobs.get("_site")):
			for s: Dictionary in posts.spots:
				if field.hex_center(int(s["hex"])).distance_to(g) < 9.0:
					bad += 200.0
		if bad > enough:
			return INF
	return bad + (high - low) * 3.0


# --- What stands there ------------------------------------------------------------------------------

func lay_out() -> void:
	var home: RimeHubSite = base()
	if not state().get("yard") is Array:  # an older save's
		var found: Array = await plan()
		if found.is_empty() or not _same_base(home):
			return
		state()["spots"] = found
	var y: Array = state()["yard"]
	var at := Vector3(y[0], y[1], y[2])
	_flip = float(y[6])
	var yard := Node3D.new()
	yard.name = "SledgeYard"
	add_child(yard)
	yard.global_transform = stand(at, at + Vector3(y[3], y[4], y[5]) * 20.0)
	_yard = yard
	await _measure()
	if not _same_base(home):
		return
	await _clear_ground()
	if not _same_base(home):
		return
	_build_yard()
	if not await _base_frame():
		return
	_build_loads()
	_build_uses()
	if _hook_is("hand"):
		state()["hook"] = "rest"
		state()["lead"] = []
	_reset_links()
	_dress()
	_draw_cable()


func _measure() -> void:
	_heights.resize(GRID_N.x * GRID_N.y)
	var own: RimeHubSite = base()
	var from_own: Transform3D = own.global_transform.affine_inverse() * _yard.global_transform
	var back: Transform3D = _yard.global_transform.affine_inverse()
	for j: int in GRID_N.y:
		for i: int in GRID_N.x:
			var p := Vector3((GRID_FROM.x + i * CELL) * _flip, 0, GRID_FROM.y + j * CELL)
			var h: float = (back * ground(_yard.global_transform * p)).y
			var q: Vector3 = from_own * p
			if Vector2(q.x, q.z).length() < own.radius:
				h = maxf(h, (back * base_point(q.x, q.z)).y)
			_heights[j * GRID_N.x + i] = h
		if j % 6 == 5:
			if not await _base_frame():
				return


## The snow's height at a point of the yard, in the yard's own space.
func _h(p: Vector2) -> float:
	var f: Vector2 = ((p - GRID_FROM) / CELL).clamp(Vector2.ZERO, Vector2(GRID_N) - Vector2(1.001, 1.001))
	var i := Vector2i(f)
	var u: Vector2 = f - Vector2(i)
	var k: int = i.y * GRID_N.x + i.x
	return lerpf(lerpf(_heights[k], _heights[k + 1], u.x), lerpf(_heights[k + GRID_N.x], _heights[k + GRID_N.x + 1], u.x), u.y)


func _snow(p: Vector2) -> Vector3:
	return Vector3(p.x * _flip, _h(p), p.y)


func _global(p: Vector2, over: float = 0.0) -> Vector3:
	return _yard.to_global(_snow(p) + Vector3(0, over, 0))


## A point of the world in the yard's plan.
func _plan_of(at: Vector3) -> Vector2:
	var q: Vector3 = _yard.to_local(at)
	return Vector2(q.x * _flip, q.z)


## No heaps on the roads, round the posts and at the dock.
func _clear_ground() -> void:
	if on_stage():
		return
	make_room(_global(Vector2(0, 1)), 12.0)
	make_room(_global(Lead.WINCH), 6.0)
	for p: Vector2 in Lead.POSTS:
		make_room(_global(p), 4.5)
	for r: Vector3 in Lead.RIDGES:
		make_room(_global(Vector2(r.x, r.y)), r.z + 1.8)
	for k: int in 4:
		if not await _base_frame():
			return
		var way: PackedVector2Array = Lead.path(k, Lead.ROADS[k])
		for i: int in range(0, way.size(), 9):
			make_room(_global(way[i]), 4.5)


func _build_yard() -> void:
	var own: RimeHubSite = base()
	_top = Props.beam_y(_h)
	var winch: Node3D = Props.winch()
	_yard.add_child(winch)
	winch.position = _snow(Lead.WINCH)
	winch.rotation.y = 0.0 if _flip > 0.0 else PI
	_drum = Props.drum()
	winch.add_child(_drum)
	_drum.position = Vector3(0.75, Props.DRUM_Y, 0)
	var lever: Node3D = Props.lever()
	_yard.add_child(lever)
	lever.position = _snow(Lead.LEVER)
	_arm = lever.get_node("Arm")
	_arm.rotation.x = -0.45
	_yard.add_child(Props.dock(_h, _flip))
	# The old roads, their flags, the posts and the ridges: one mesh each.
	var ways: Array = []
	for k: int in 4:
		ways.append(Lead.path(k, Lead.ROADS[k]))
	_yard.add_child(Props.ribbon(ways, _snow, 1.8, false))
	var b: KitMesh.Builder = Props.builder(902)
	for p: Vector2 in Lead.POSTS:
		Props.post(b, _snow(p))
		TideProps.solid_cyl(_yard, _snow(p), Basis(), Vector3.ZERO, Vector3(0, 1.2, 0), 0.4)
	var flags: Array[Vector2] = []
	for k: int in range(1, 4):
		var way: PackedVector2Array = ways[k]
		for i: int in range(24, way.size() - 24, 16):
			var side: float = 1.0 if (i / 16) % 2 else -1.0
			var p: Vector2 = way[i] + (way[i + 1] - way[i]).orthogonal().normalized() * 2.5 * side
			if _free_of_roads(p, ways) and flags.all(func(o: Vector2) -> bool: return o.distance_to(p) > 5.0):
				flags.append(p)
				Props.flag(b, _snow(p), k * 0.9 + i * 0.13)
	var shards: Array = []
	for k: int in Lead.RIDGES.size():
		var r: Vector3 = Lead.RIDGES[k]
		var at: Vector3 = _snow(Vector2(r.x, r.y))
		Props.ridge(b, shards, own, at, r.z, k)
		TideProps.solid_cyl(_yard, at, Basis(), Vector3(0, -1, 0), Vector3(0, 2.0, 0), r.z - 0.5)
	_yard.add_child(KitMesh.instance(b, "repaired"))
	_yard.add_child(Props.ice(shards, own._ice_mat("ice")))
	_hook = Props.hook()
	_yard.add_child(_hook)
	_cable = Props.cable(BARS)
	_yard.add_child(_cable)
	_pts.resize(BARS + 1)


func _free_of_roads(p: Vector2, ways: Array) -> bool:
	for way: PackedVector2Array in ways:
		for i: int in range(0, way.size(), 2):
			if way[i].distance_to(p) < 2.0:
				return false
	for r: Vector3 in Lead.RIDGES:
		if p.distance_to(Vector2(r.x, r.y)) < r.z + 0.3:
			return false
	return true


func _build_loads() -> void:
	for k: int in 4:
		var home: bool = done(k)
		var sledge: Node3D = Props.sledge(k + 1, base(), not home, false)
		_yard.add_child(sledge)
		_sledges.append(sledge)
		_runners.append(null)
		if k == 3:
			_trailer = Props.sledge(4, base(), not home, true)
			_yard.add_child(_trailer)
			_bar = Props.drawbar(Lead.COUPLED - Lead.HALF * 2.0)
			_yard.add_child(_bar)
		if home:
			_leave_runners(k)
		var way: PackedVector2Array = Lead.path(k, _way_home(k) if home else Lead.ROADS[k])
		_place(k, way, Lead.length(way) - Lead.HALF if home else Lead.start_s(k))
		var lamp := Node3D.new()
		_yard.add_child(lamp)
		lamp.position = Vector3(Lead.BAYS[k] * _flip, _top + 1.72, Lead.ROLLER_Z - 0.15)
		for lit: bool in [false, true]:
			lamp.add_child(Props.bay_lamp(lit))
		_lamps.append(lamp.get_child(1))


## The lead a sledge that is home came by; its old road in saves that do not say.
func _way_home(k: int) -> Array:
	var ways: Variant = state().get("ways")
	return (ways as Dictionary).get(str(k), Lead.ROADS[k]) if ways is Dictionary else Lead.ROADS[k]


func _leave_runners(k: int) -> void:
	if _runners[k] != null:
		(_runners[k] as Node3D).queue_free()
	_runners[k] = Props.ribbon([Lead.path(k, _way_home(k) if done(k) else _lead())], _snow, 1.2, true)
	_yard.add_child(_runners[k])


## Sledge k with its middle s metres along the way, nose and tail each on it.
func _place(k: int, way: PackedVector2Array, s: float) -> void:
	_stand_on(_sledges[k], way, s)
	if k == 3:
		_stand_on(_trailer, way, s - Lead.COUPLED)
		var a: Vector3 = _sledges[k].transform * Vector3(0, 0.42, -Lead.HALF + 0.1)
		var b: Vector3 = _trailer.transform * Vector3(0, 0.42, Lead.HALF - 0.1)
		var z: Vector3 = (a - b).normalized()
		var x: Vector3 = Vector3.UP.cross(z).normalized()
		_bar.transform = Transform3D(Basis(x, z.cross(x), z), a)


func _stand_on(sledge: Node3D, way: PackedVector2Array, s: float) -> void:
	var nose: Vector3 = _snow(Lead.at_s(way, s + 1.7))
	var tail: Vector3 = _snow(Lead.at_s(way, s - 1.7))
	var z: Vector3 = (nose - tail).normalized()
	var x: Vector3 = Vector3.UP.cross(z).normalized()
	sledge.transform = Transform3D(Basis(x, z.cross(x), z), (nose + tail) * 0.5)


func _build_uses() -> void:
	var made: Array[Node3D] = []
	for what: String in ["Roller", "Nose", "Couple", "Lever", "Fallen"]:
		var n := Node3D.new()
		n.name = what
		_yard.add_child(n)
		made.append(n)
	_at_roller = made[0]
	_at_nose = made[1]
	_at_couple = made[2]
	_at_lever = made[3]
	_at_hook = made[4]
	_at_lever.position = _snow(Lead.LEVER)
	usable(_at_roller, USE_M, _roller_words, _use_roller, _can_roller)
	usable(_at_nose, USE_M, func() -> String: return _word("prompt", 4 if _hook_is("hand") else 5), _use_nose, _can_nose)
	usable(_at_couple, USE_M, func() -> String: return _word("prompt", 9), _couple, _can_couple)
	usable(_at_lever, USE_M, func() -> String: return _word("prompt", 6), _pull, _can_pull)
	usable(_at_hook, USE_M, func() -> String: return _word("prompt", 3), _pick_up, _can_pick_up)
	for p: int in Lead.POSTS.size():
		var n := Node3D.new()
		n.name = "Post%d" % p
		_yard.add_child(n)
		n.position = _snow(Lead.POSTS[p])
		usable(n, USE_M, func() -> String: return _word("prompt", 8 if _lead().has(p) else 7), _use_post.bind(p), _can_post)


# --- What is so -------------------------------------------------------------------------------------

## The round: the sledge the winch is set for, -1 when all are home.
func _round() -> int:
	for k: int in 4:
		if not done(k):
			return k
	return -1


func _hook_is(what: String) -> bool:
	return str(state().get("hook", "rest")) == what


func _lead() -> Array:
	return Lead.in_order(state().get("lead", []))


func _tries() -> int:
	return int(state().get("tries", 0))


func _needs_coupling() -> bool:
	return _round() == 3 and not bool(state().get("coupled", false))


func _word(key: String, i: int) -> String:
	return tr(str((step[key] as Array)[i]))


## The use spots, the lamps and the drawbar as things stand.
func _dress() -> void:
	var k: int = _round()
	for i: int in 4:
		_lamps[i].visible = done(i)
		(_lamps[i].get_parent().get_child(0) as Node3D).visible = not done(i)
	if k < 0 and _light == null:
		_light = Props.dock_light()
		_yard.add_child(_light)
		_light.position = Vector3(0, _top + 2.0, Lead.ROLLER_Z + 1.4)
	_bar.visible = k != 3 or bool(state().get("coupled", false))
	var now: int = k if k >= 0 else 3
	_at_roller.position = _snow(Vector2(Lead.BAYS[now], -1.4))
	if k >= 0:
		_at_nose.position = _sledges[k].transform * Vector3(0, 0, Lead.HALF + 0.3)
	_at_couple.position = (_sledges[3].position + _trailer.position) * 0.5
	if _hook_is("lying"):
		_at_hook.position = _snow(_lies_at())


func _lies_at() -> Vector2:
	var at: Variant = state().get("at")
	return Vector2(at[0], at[1]) if at is Array else Vector2(Lead.BAYS[maxi(_round(), 0)], 4.0)


# --- E ----------------------------------------------------------------------------------------------

func _idle() -> bool:
	return due() and _do == Do.NOTHING and _fly < 0.0 and _round() >= 0


func _can_roller() -> bool:
	return _idle() and not _hook_is("on")


func _roller_words() -> String:
	return _word("prompt", {"rest": 0, "hand": 1}.get(str(state().get("hook", "rest")), 2))


func _use_roller() -> void:
	if not _can_roller():
		return
	var hang: bool = _hook_is("hand")
	state()["hook"] = "rest" if hang else "hand"
	state()["lead"] = []
	_say("hook", "clink", 0.8, _at_roller)
	_reset_links()
	_dress()
	_draw_cable()


func _can_pick_up() -> bool:
	return _idle() and _hook_is("lying")


func _pick_up() -> void:
	if not _can_pick_up():
		return
	state()["hook"] = "hand"
	_say("hook", "clink", 0.9, _at_hook)


func _drop(at: Vector2) -> void:
	state()["hook"] = "lying"
	state()["at"] = [at.x, at.y]
	_say("hook", "clunk", 1.2, _hook)
	_dress()
	_draw_cable()


func _can_nose() -> bool:
	return _idle() and (_hook_is("hand") or _can_pull())


func _use_nose() -> void:
	if not _can_nose():
		return
	if not _hook_is("hand"):
		_say("tug", "squeak", 0.6, _at_nose)
		_pull()
		return
	state()["hook"] = "on"
	_say("hook", "clunk", 1.3, _at_nose)
	for i: int in 14:  # let go, the cable eases
		_trail(_nose_at())
	_draw_cable()


func _can_couple() -> bool:
	return _idle() and _needs_coupling()


func _couple() -> void:
	if not _can_couple():
		return
	state()["coupled"] = true
	_say("couple", "clunk", 0.8, _at_couple)
	_dress()


func _can_post() -> bool:
	return _idle() and (_hook_is("hand") or _hook_is("on"))


## Lays the cable round a post, or takes it off again; loose cable can be lifted over with the hook on too.
func _use_post(p: int) -> void:
	if not _can_post():
		return
	var lead: Array = _lead()
	var last: int = lead[-1] if not lead.is_empty() else -1
	if lead.has(p):
		lead.erase(p)
	else:
		lead.append(p)
	state()["lead"] = Lead.in_order(lead)
	_say("post", "clunk", 0.9, _hook)
	var now: Array = _lead()
	if (now[-1] if not now.is_empty() else -1) != last:
		_reset_links()
	_draw_cable()


func _can_pull() -> bool:
	return _idle() and _hook_is("on")


func _pull() -> void:
	if not _can_pull():
		return
	var k: int = _round()
	_say("lever", "clunk", 0.65, _at_lever)
	if _needs_coupling():
		_tell(_word("hint", 3))
		return
	_hit = Lead.in_the_way(k, _lead(), [0, 1, 2, 3].filter(func(o: int) -> bool: return not done(o)))
	_do = Do.TIGHTEN
	_t = 0.0
	_say("tighten", "groan", 1.2, _drum)


func _tell(text: String) -> void:
	EventBus.toast.emit(text, "info")


func _say(what: String, else_: String, pitch: float, from: Node3D, db: float = -5.0) -> void:
	var id: String = "ri_sledges_" + what
	Audio.play_machine(id if Audio.has_sound(id) else else_, from, pitch, db)


# --- The work ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _at_hook == null or (_do == Do.NOTHING and _fly < 0.0 and not _hook_is("hand")):
		return
	var who: Node3D = lumi()
	if who == null:
		return
	if _hook_is("hand") and _do == Do.NOTHING:
		_carry(_plan_of(who.global_position))
		return
	if _do != Do.PULL and (who.global_position - _yard.to_global(Vector3(0, 0, 25))).length() > FAR_M:
		return  # goes on when he is back
	delta = minf(delta, 0.1)
	_t += delta
	var arm_to: float = 0.5 if _do in [Do.TIGHTEN, Do.SHAKE, Do.PULL] else -0.45
	_arm.rotation.x = move_toward(_arm.rotation.x, arm_to, delta * 3.0)
	match _do:
		Do.TIGHTEN:
			_tight = smoothstep(0.0, TIGHT_S, _t)
			_draw_cable()
			if _t >= TIGHT_S:
				_do = Do.SHAKE
				_t = 0.0
				_say("strain", "groan", 0.8, _sledges[_round()])
		Do.SHAKE:
			_sledges[_round()].rotate_object_local(Vector3.UP, sin(_t * 46.0) * 0.0035 * minf(_t * 4.0, 1.0))
			if _t >= SHAKE_S:
				if _hit.is_empty():
					_break_free()
				else:
					_stuck()
		Do.PULL:
			_slide(delta, who)
		Do.SLACKEN:
			_tight = 1.0 - smoothstep(0.0, 0.9, _t)
			_draw_cable()
			if _t >= 0.9:
				_do = Do.NOTHING
				_arm.rotation.x = -0.45
	if _fly >= 0.0:
		_fly_over(delta)


## The hook in Lumi's hand and the cable behind it.
func _carry(at: Vector2) -> void:
	if absf(at.x) > 37.0 or at.y > 66.0 or at.y < -11.0:
		_drop(_links[-1])
		_tell(_word("hint", 4))
		return
	if at.distance_squared_to(_last_hand) < 0.0009:
		return
	_last_hand = at
	var before: Vector2 = _links[-2] if _links.size() > 1 else _anchor()
	var behind: Vector2 = (before - at).normalized() * 0.55
	_trail(at + behind)
	_draw_cable()


## The end of the cable goes to `end`; the rest is dragged after it, lies where it lay when it is loose,
## and keeps out of the ridges. More comes off the drum, or goes back on, at the other end.
func _trail(end: Vector2) -> void:
	var n: int = _links.size()
	_links[n - 1] = end
	for i: int in range(n - 2, 0, -1):
		var gap: Vector2 = _links[i] - _links[i + 1]
		if gap.length() > LINK:
			_links[i] = _links[i + 1] + gap.normalized() * LINK
		else:
			_links[i] = _links[i].lerp((_links[i - 1] + _links[i + 1]) * 0.5, 0.12)
		for r: Vector3 in Lead.RIDGES:
			var off := Vector2(_links[i].x - r.x, _links[i].y - r.y)
			if off.length_squared() < r.z * r.z:
				_links[i] = Vector2(r.x, r.y) + off.normalized() * r.z
	var from: Vector2 = _anchor()
	_links[0] = from
	while _links.size() > 1 and _links[1].distance_to(from) > LINK * 1.5 and _links.size() < LINKS:
		_links.insert(1, _links[1] + (from - _links[1]).normalized() * LINK)
		if _links[1].distance_to(from) < LINK:
			break
	# Loose turns are taken up again: a link that lies nearly on the next but one goes.
	for i: int in range(_links.size() - 2, 0, -1):
		if _links[i - 1].distance_to(_links[i + 1]) < LINK * 0.8:
			_links.remove_at(i)
			break


## Where the loose cable begins: the last post of the lead, or this round's roller.
func _anchor() -> Vector2:
	var lead: Array = _lead()
	return Lead.POSTS[lead[-1]] if not lead.is_empty() else Lead.roller(maxi(_round(), 0))


func _nose_at() -> Vector2:
	return _plan_of(_yard.to_global(_sledges[maxi(_round(), 0)].transform * Vector3(0, 0, Lead.HALF + 0.25)))


## The loose cable laid out anew, in one easy curve from where it begins to the hook.
func _reset_links() -> void:
	var from: Vector2 = _anchor()
	var end: Vector2 = from + Vector2(0, 0.3)
	if _hook_is("on"):
		end = _nose_at()
	elif _hook_is("lying"):
		end = _lies_at()
	elif _hook_is("hand") and lumi() != null:
		end = _plan_of(lumi().global_position)
	var n: int = clampi(ceili(from.distance_to(end) / (LINK * 0.92)) + 1, 2, LINKS)
	_links.resize(n)
	var side: Vector2 = (end - from).orthogonal().normalized()
	for i: int in n:
		var u: float = i / (n - 1.0)
		_links[i] = from.lerp(end, u) + side * sin(u * TAU) * minf(from.distance_to(end) * 0.03, 1.0)
	_last_hand = Vector2(1e6, 0)


func _break_free() -> void:
	var k: int = _round()
	_do = Do.PULL
	_t = 0.0
	_v = 0.0
	_way = Lead.path(k, _lead())
	_s = Lead.start_s(k)
	_passed.clear()
	for p: int in _lead():
		var near: float = INF
		var where: float = 0.0
		for i: int in _way.size():
			var d: float = _way[i].distance_to(Lead.POSTS[p])
			if d < near:
				near = d
				where = i * Lead.STEP
		_passed.append(where - 1.0)
	_leave_runners(k)
	_say("crack", "crunch", 0.75, _sledges[k], -2.0)
	for sledge: Node3D in ([_sledges[k], _trailer] if k == 3 else [_sledges[k]]):
		sledge.get_node("Crust").queue_free()
		for sd: float in [-1.0, 1.0]:
			Vfx.burst("dust", sledge.to_global(Vector3(sd, 0.4, 0.6 * sd)), Color(0.86, 0.92, 1.0, 0.7), 1.0)


func _stuck() -> void:
	state()["tries"] = _tries() + 1
	_do = Do.SLACKEN
	_t = 0.0
	_say("stuck", "thud", 0.7, _sledges[_round()])
	Vfx.burst("dust", _global(_hit["at"], 0.8), Color(0.86, 0.92, 1.0, 0.7), 1.0)
	_tell(_word("hint", 1 if not _hit["ridge"] else (2 if _tries() == 2 else 0)))


func _slide(delta: float, who: Node3D) -> void:
	var k: int = _round()
	var end: float = Lead.length(_way) - Lead.HALF
	var left: float = end - _s
	_held_up = _is_before(_sledges[k], who) or (k == 3 and _is_before(_trailer, who))
	var full: float = clampf(end / 7.4, 4.2, 8.0)
	var want: float = 0.0 if _held_up else full * clampf(left / 5.0, 0.24, 1.0)
	_v = 0.0 if _held_up else move_toward(_v, want, delta * (2.8 if want > _v else 5.0))
	_s = minf(_s + _v * delta, end)
	_place(k, _way, _s)
	((_runners[k] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("upto", _s + Lead.HALF - 0.6)
	_draw_cable()
	_tick_m += _v * delta
	if _tick_m > 1.5:  # the pawl of the drum
		_tick_m = 0.0
		_say("pawl", "tick", 0.55, _drum, -9.0)
	_slide_t -= delta * _v / full
	if _slide_t <= 0.0:
		_slide_t = 1.15
		_say("slide", "sweep", 0.45, _sledges[k], -9.0)
		if _v > 2.0:
			Vfx.burst("dust", _sledges[k].to_global(Vector3(0, 0.15, 1.9)), Color(0.86, 0.92, 1.0, 0.45), 0.5)
	if left < 0.02:
		_home(k)


## Whether Lumi is in the way of a sledge that slides along its own z.
func _is_before(sledge: Node3D, who: Node3D) -> bool:
	var q: Vector3 = sledge.to_local(who.global_position)
	return absf(q.x) < 1.7 and q.z > -Lead.HALF - 0.4 and q.z < Lead.HALF + AHEAD_M and absf(q.y) < 4.0


func _home(k: int) -> void:
	var ways: Dictionary = state().get("ways", {}) if state().get("ways") is Dictionary else {}
	ways[str(k)] = _lead()
	state()["ways"] = ways
	state()["hook"] = "rest"
	state()["lead"] = []
	state()["tries"] = 0
	_do = Do.NOTHING
	_held_up = false
	_tight = 0.0
	((_runners[k] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("upto", 9999.0)
	_say("home", "thud", 0.8, _sledges[k], -2.0)
	Vfx.burst("dust", _sledges[k].to_global(Vector3(0, 0.3, Lead.HALF)), Color(0.86, 0.92, 1.0, 0.6), 0.8)
	_fly = 0.0
	_fly_from = _hook.position
	finish(k)
	if k < 3:
		EventBus.toast.emit(_word("lines", k), "story")
	_reset_links()
	_dress()


## The hook goes over to the next place's roller along the beam.
func _fly_over(delta: float) -> void:
	_fly += delta / 1.1
	_draw_cable()
	if _fly >= 1.0:
		_fly = -1.0
		_arm.rotation.x = -0.45
		_draw_cable()
	else:
		_hook.position = _fly_from.lerp(_hook.position, smoothstep(0.0, 1.0, _fly))


# --- The cable --------------------------------------------------------------------------------------

func _add(p: Vector3) -> void:
	if _pn < _pts.size():
		_pts[_pn] = p
		_pn += 1


func _roller_point(k: int) -> Vector3:
	return Vector3(Lead.BAYS[k] * _flip, _top, Lead.ROLLER_Z + 0.32)


## A leg that hangs free between two points as far as its tension and the snow let it.
func _leg(a: Vector3, b: Vector3) -> void:
	var n: int = clampi(ceili(a.distance_to(b) / 2.2), 1, 24)
	var sag: float = lerpf(3.5, 0.12, _tight)
	for i: int in range(1, n + 1):
		var u: float = float(i) / n
		var p: Vector3 = a.lerp(b, u)
		p.y = p.y - sag * 4.0 * u * (1.0 - u) if i < n else p.y
		p.y = maxf(p.y, _h(Vector2(p.x * _flip, p.z)) + 0.05)
		_add(p)


## A post the cable is laid round: where it touches, on the outside of the bend.
func _post_point(from: Vector2, p: Vector2, to: Vector2) -> Vector3:
	var out: Vector2 = ((p - from).normalized() - (to - p).normalized()).normalized() * 0.29
	return _snow(p + out) + Vector3(0, POST_Y, 0)


func _draw_cable() -> void:
	var k: int = maxi(_round(), 0) if _round() >= 0 else 3
	_pn = 0
	var top: float = _top
	var drum := Vector3((Lead.WINCH.x + 0.75) * _flip, _h(Lead.WINCH) + Props.DRUM_Y + Props.DRUM_R - 0.05, Lead.WINCH.y)
	_add(drum)
	_add(Vector3((Lead.WINCH.x + 2.7) * _flip, top, Lead.ROLLER_Z + 0.06))
	_add(Vector3((Lead.BAYS[k] - 0.15) * _flip, top, Lead.ROLLER_Z + 0.06))
	var from: Vector3 = _roller_point(k)
	_add(from)
	var rest: bool = _hook_is("rest") or _round() < 0
	if rest:
		_hook.transform = Transform3D(Basis(), from + Vector3(0, -0.12, 0.05))
		_add(from + Vector3(0, -0.1, 0.05))
	else:
		_out_to_hook(k, from)
	var mm: MultiMesh = _cable.multimesh
	var length: float = 0.0
	for i: int in _pn - 1:
		var a: Vector3 = _pts[i]
		var d: Vector3 = _pts[i + 1] - a
		var ln: float = maxf(d.length(), 0.001)
		length += ln
		var y: Vector3 = d / ln
		var x: Vector3 = (Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).cross(y).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(x, y * (ln + 0.03), x.cross(y)), a + d * 0.5))
	mm.visible_instance_count = maxi(_pn - 1, 0)
	_drum.rotation.z = -length / Props.DRUM_R


## From the roller round the posts of the lead to the hook: the legs, then the loose end.
func _out_to_hook(k: int, from: Vector3) -> void:
	var lead: Array = _lead()
	var pulling: bool = _do == Do.PULL
	var end2: Vector2 = _nose_at() if _hook_is("on") else _links[-1]
	if pulling:
		var still: Array = []
		for i: int in lead.size():
			if _s + Lead.HALF < _passed[i]:
				still.append(lead[i])
		lead = still
	var a: Vector3 = from
	var a2: Vector2 = Lead.roller(k)
	for i: int in lead.size():
		var next: Vector2 = Lead.POSTS[lead[i + 1]] if i + 1 < lead.size() else (end2 if pulling or _links.size() < 3 else _links[2].lerp(end2, _tight))
		var b: Vector3 = _post_point(a2, Lead.POSTS[lead[i]], next)
		_leg(a, b)
		a = b
		a2 = Lead.POSTS[lead[i]]
	var end: Vector3 = _snow(end2) + Vector3(0, 0.12, 0)
	if _hook_is("hand"):
		end.y += 0.42
		var who: Node3D = lumi()
		if who != null:
			end.y = maxf(end.y, _yard.to_local(who.global_position).y + 0.25)
	elif _hook_is("on"):
		end = _sledges[k].transform * Vector3(0, Props.NOSE_Y + 0.02, Lead.HALF + 0.4)
	if pulling:
		_leg(a, end)
	else:
		var n: int = _links.size()
		for i: int in range(1, n):
			var u: float = i / (n - 1.0)
			var straight: Vector3 = a.lerp(end, u)
			var q: Vector2 = _links[i].lerp(Vector2(straight.x * _flip, straight.z), _tight)
			var p: Vector3 = _snow(q)
			var low: float = p.y + 0.05
			var up_a: float = maxf(0.0, 1.0 - (n - 1.0) * u * LINK / 3.0)
			var up_b: float = maxf(0.0, 1.0 - (n - 1.0) * (1.0 - u) * LINK / 2.4)
			var loose: float = low + maxf(0.0, a.y - low) * up_a * up_a
			loose = maxf(loose, low + maxf(0.0, end.y - low) * up_b * up_b)
			p.y = maxf(low, lerpf(loose, straight.y, _tight)) if i < n - 1 else end.y
			_add(p)
	# The hook turns the way the cable comes.
	var back: Vector3 = _pts[_pn - 2] - _pts[_pn - 1]
	var y: Vector3 = back.normalized() if back.length() > 0.01 else Vector3.UP
	var x: Vector3 = (Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).cross(y).normalized()
	_hook.transform = Transform3D(Basis(x.cross(y), y, -x), _pts[_pn - 1])


# --- The card and the test player -------------------------------------------------------------------

func focus() -> Dictionary:
	var k: int = _round()
	if k < 0 or _at_hook == null:
		return {}
	if _do != Do.NOTHING or _fly >= 0.0:
		var by: Vector2 = Vector2(Lead.BAYS[k + 1], -1.2) if k < 3 else Lead.LEVER + Vector2(0, 1.4)
		return _spot(_global(by), 5 if _held_up else 4)
	if _hook_is("rest"):
		return _spot(_at_roller.global_position, 0)
	if _hook_is("lying"):
		return _spot(_at_hook.global_position, 6)
	if _tries() >= 2:
		var tip: Array = Lead.next_post(k, _lead())
		if not tip.is_empty():
			return _spot(_global(Lead.POSTS[tip[0]]), 7 if tip[1] else 8)
	if _needs_coupling():
		return _spot(_at_couple.global_position, 9)
	if _hook_is("hand"):
		return _spot(_at_nose.global_position, 1)
	if k == 0:
		return _spot(_at_lever.global_position, 2)
	return _spot(_at_nose.global_position, 3)


func _spot(at: Vector3, line: int) -> Dictionary:
	var words: String = _word("caption", line)
	return {"pos": at, "text": says(str(step["text"])) + " " + (words % (_round() + 1) if words.contains("%d") else words)}


func use_focus() -> void:
	var k: int = _round()
	if k < 0 or not _idle():
		return
	if _hook_is("rest"):
		_use_roller()
	elif _hook_is("lying"):
		_pick_up()
	elif _needs_coupling():
		_couple()
	elif _hook_is("hand"):
		_use_nose()
	else:
		# The first time without the posts, as many a player will: it must hold, and tell.
		var tip: Array = Lead.next_post(k, _lead())
		if not tip.is_empty() and _tries() > 0:
			_use_post(tip[0])
		else:
			_pull()


# --- Pictures ---------------------------------------------------------------------------------------

func stage_shots() -> Array:
	var eye := func(x: float, y: float, z: float) -> Vector3: return _global(Vector2(x, z), y)
	return [
		{"name": "yard", "eye": eye.call(-15, 9, 20), "look": eye.call(0, 0.5, 2)},
		{"name": "dock", "eye": eye.call(-6, 3.4, 7), "look": eye.call(-7, 0.9, -3)},
		{"name": "carry", "set": _shot_carry, "eye": eye.call(-1, 4.2, 26), "look": eye.call(-4.5, 0.8, 16)},
		{"name": "sledge", "set": _shot_hooked, "eye": eye.call(-8.5, 3.2, 22), "look": eye.call(-4.4, 0.7, 29)},
		{"name": "pull", "set": _shot_pull, "eye": eye.call(8, 4.5, 23), "look": eye.call(-3, 0.5, 15), "wait": 0.1},
		{"name": "stopped", "set": _shot_stopped, "eye": eye.call(3, 3.6, 19), "look": eye.call(-4, 0.7, 11), "wait": 0.1},
		{"name": "strain", "set": _shot_strain, "eye": eye.call(27, 5.5, 30), "look": eye.call(13, 0.5, 26), "wait": 0.1},
		{"name": "bend", "set": _shot_bend, "eye": eye.call(28, 5, 13), "look": eye.call(19, 0.6, 22), "wait": 0.05},
		{"name": "field", "set": _shot_round.bind(1), "eye": eye.call(3, 26, -20), "look": eye.call(0, 0, 24)},
		{"name": "post", "set": _shot_post, "eye": eye.call(28, 4.5, 14), "look": eye.call(17, 0.8, 23)},
		{"name": "home", "set": _shot_round.bind(4), "eye": eye.call(9, 5, 17), "look": eye.call(-1, 0.6, 0)},
		{"name": "night", "eye": eye.call(-10, 4.5, 15), "look": eye.call(-2, 1.0, 0), "night": true},
	]


func _walk_to(p: Vector2) -> void:
	var who: Node3D = lumi()
	var from: Vector2 = _plan_of(who.global_position)
	var n: int = maxi(int(from.distance_to(p) / 0.25), 1)
	for i: int in n:
		var at: Vector2 = from.lerp(p, (i + 1.0) / n)
		if _hook_is("hand"):
			_carry(at)
	who.global_transform = stand(_global(p, 0.45), _global(p + (p - from) * 3.0))
	_last_hand = Vector2(1e6, 0)


func _shot_carry() -> void:
	_walk_to(Vector2(-1.9, 0))
	_use_roller()
	_walk_to(Vector2(3, 6))
	_walk_to(Vector2(-1, 13))
	_walk_to(Vector2(-6, 20))


func _shot_hooked() -> void:
	if _hook_is("rest"):
		_shot_carry()
	_walk_to(Vector2(-6.5, 26))
	_use_nose()
	_walk_to(Vector2(-7, 25.5))


func _shot_pull() -> void:
	if not _hook_is("on"):
		_shot_hooked()
	_walk_to(Vector2(0.5, 20))
	_pull()
	while _do != Do.PULL or _s < 17.0:
		await get_tree().process_frame


## Lumi steps in front of the sledge: it must stand still, and go on when he leaves.
func _shot_stopped() -> void:
	if _do != Do.PULL:
		await _shot_pull()
	var before: Vector2 = Lead.at_s(_way, _s + Lead.HALF + 1.8)
	lumi().global_transform = stand(_global(before, 0.45), _global(before + Vector2(0, 5)))
	await get_tree().create_timer(0.3).timeout
	var s0: float = _s
	await get_tree().create_timer(1.5).timeout
	print("[stage] with Lumi in the way it moved %.2f m, the card: %s" % [_s - s0, focus()["text"]])


## Everything as if `n` sledges were home.
func _shot_round(n: int) -> void:
	_do = Do.NOTHING
	_tight = 0.0
	for k: int in n:
		if not done(k):
			finish(k)
	state()["hook"] = "rest"
	state()["lead"] = []
	for c: Node in _yard.get_children():
		c.free()
	_sledges.clear()
	_light = null
	_lamps.clear()
	_runners.clear()
	_build_yard()
	_build_loads()
	_build_uses()
	_reset_links()
	_dress()
	_draw_cable()


## The cable tight across the ridge: no way through.
func _shot_strain() -> void:
	_shot_round(1)
	_walk_to(Vector2(5.7, 0))
	_use_roller()
	_walk_to(Vector2(20, 30))
	_walk_to(Vector2(18, 38))
	_use_nose()
	_walk_to(Vector2(21, 36))
	_pull()
	while _do != Do.SHAKE:
		await get_tree().process_frame


## The pair on its way round the post.
func _shot_bend() -> void:
	_shot_round(3)
	_walk_to(Vector2(1.9, 0))
	_use_roller()
	_walk_to(Vector2(19, 17.5))
	_use_post(1)
	_walk_to(Vector2(7, 44))
	_use_nose()
	_couple()
	_walk_to(Vector2(23.5, 27))
	_pull()
	while _do != Do.PULL or _s < 42.0:
		await get_tree().process_frame


func _shot_post() -> void:
	_shot_round(1)
	_walk_to(Vector2(5.7, 0))
	_use_roller()
	_walk_to(Vector2(19, 17.5))
	_use_post(1)
	_walk_to(Vector2(23, 25))
	_walk_to(Vector2(18, 33))
