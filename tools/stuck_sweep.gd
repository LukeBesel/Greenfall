extends RefCounted
## Dev: finds the places that hold Lumi fast. At each base he starts at random open spots, runs and hops
## with random keys for some seconds, and is then asked whether he can still get away: from where he
## ended, a search tries eight directions, on foot and with a hop, and goes on from every new place it
## reaches. No way to GOAL_M from there = held. Lumi's own movement does it all (Patch._move: walls, the
## shore, boost, his rescue), stepped by hand, so one try costs a fraction of a second.
##   godot --headless --path . -- --fresh --orbit --no-intro --planet-start=rime --orbit-planet=rime \
##       --save-dir=NAME --stuck-sweep [--stuck-sites=0,3,7] [--stuck-levels=1,5] [--stuck-tries=120]
##       [--stuck-seed=N] [--stuck-secs=600] [--stuck-sled] [--stuck-between=30]
##   --stuck-levels: the base levels, in this order. The spots he reached at one level are looked at
##     again at the next, as if the base had been rebuilt round him ("rebuilt" in the line; "let out":
##     the game itself put him outside, SiteManager._let_lumi_out).
##   --stuck-sled: he rides the hover-sled at random, gets off, and is asked then.
##   --stuck-between=N: also N places between the bases that have something solid.
##   --stuck-at="x,y,z;x,z": only these base-local spots (y left out: the ground), at each level.
##   --stuck-sheets[=N]: only the surfaces solid from one side: N level rays a base, both ways; one that
##     is stopped one way only met an open sheet (`[stuck] sheet` lines: a list to look at, not a fault).
##   --stuck-outposts=N: only the outposts of the base, N tries at each of their levels
##     (--stuck-which=0,2: only these of them).
##   --stuck-secs: stop after so many seconds of the clock (the line says where it stopped).
## Prints `[stuck] HELD ...` with the base, level, spot (globe and base-local), what he touches, and
## whether his rescue (Patch._pocket_watch) freed him; "on the run": the
## rescue had to act before the run was over; `[stuck] base ...` a count for each base; the
## last line PASS or FAIL (n). Exit 1 when anything held him.

const DT: float = 1.0 / 120.0
const GOAL_M: float = 12.0
const HIGH_M: float = 2.2       # over the globe's ground: on a roof or a deck
const HIGH_GOAL_M: float = 24.0 # up there he has to get down, or this far
const AREA_M: float = 62.0
const RUN_S: float = 7.0
const PUSH_S: float = 0.9
const MAX_NODES: int = 160
const CELL_M: float = 1.2

var so: SliceOrbit
var sm: SiteManager
var p: Patch
var tree: SceneTree
var keys := Keys.new()
var rng := RandomNumberGenerator.new()
var held: int = 0
var seen: Array[Vector3] = []
var t0: int = 0
var early: int = 0
var _shut_at: Dictionary = {}  # where the rescue found him on this run


class Keys extends InputSource:
	var world_space: bool = true
	var way := Vector3.ZERO
	var hop: bool = false
	var hold: bool = false
	var boost: bool = false

	func get_world_move(_y: float) -> Vector3:
		return way

	func jump_pressed() -> bool:
		var h: bool = hop
		hop = false
		return h

	func jump_held() -> bool:
		return hold

	func boost_held() -> bool:
		return boost


static func run_dev(p_so: SliceOrbit) -> void:
	var s: RefCounted = (load("res://tools/stuck_sweep.gd") as GDScript).new()
	s.set("so", p_so)
	s.set("tree", p_so.w.get_tree())
	p_so.set_meta("stuck_sweep", s)  # keeps it alive over the awaits
	await s.call("_run")


func _run() -> void:
	while Loader.busy() or OrbitSites.of(so.w) == null or OrbitSites.of(so.w).purpose == null:
		await tree.process_frame
	await tree.create_timer(4.0).timeout
	sm = so.globe.site_manager
	p = so.w.get("patch") as Patch
	p.set_physics_process(false)
	p.input = keys
	rng.seed = int(DevHooks.get_f("stuck-seed", 1.0))
	SiteManager.probe_at_once = true
	t0 = Time.get_ticks_msec()
	var levels: Array = Array(DevHooks.get_s("stuck-levels", "1,5").split(",", false))
	var only: PackedStringArray = DevHooks.get_s("stuck-sites", "").split(",", false)
	var tries: int = int(DevHooks.get_f("stuck-tries", 120.0))
	for i: int in sm.sites.size():
		if not only.is_empty() and not only.has(str(i)):
			continue
		if _late():
			print("[stuck] out of time before base %d" % i)
			break
		await _base(i, levels, tries)
	if DevHooks.has("stuck-between"):
		await _between(int(DevHooks.get_f("stuck-between", 30.0)))
	if early > 0:
		print("[stuck] %d early rescues: not counted" % early)
	print("[stuck] %s: %s" % [sm.planet_id, "PASS" if held == 0 else "FAIL (%d)" % held])
	tree.quit(mini(held, 1))


func _late() -> bool:
	return (Time.get_ticks_msec() - t0) / 1000.0 > DevHooks.get_f("stuck-secs", 100000.0)


## Lumi at the base, the base built at `level` with its machines, everything settled.
func _base(i: int, levels: Array, tries: int) -> void:
	p.place_on_sphere(sm.pad_xf(i).origin, sm.pad_xf(i).basis.z)
	var kept: Array[Dictionary] = []
	for lv: String in levels:
		var fresh: bool = sm.prefab(i) == null
		sm.set_level(i, int(lv))
		if int(lv) > 1:
			sm.set_built(i)
		if fresh:
			sm.build_hub(i)
		await tree.create_timer(1.2).timeout
		await TargetAudit.site_settled(sm, i, tree)
		var sp: SitePrefab = sm.prefab(i)
		while sp != null and (sp._busy or sp._again):
			await tree.process_frame
		if int(lv) > 1 and FarYard.of(so.w) != null and i > 0:
			for id: String in ["bin", "bench", "locker", "bot_bay"]:
				FarYard.of(so.w).build(i, id, true)
		await tree.create_timer(1.0).timeout
		var tag: String = "%s base %d L%s" % [sm.planet_id, i, lv]
		var n0: int = held
		var out: int = 0
		for s: Dictionary in kept:
			_put(s)
			await _frames(1)
			if p.has_method("step_out_of_buildings"):  # as SiteManager does after a rebuild
				p.call("step_out_of_buildings")
				if p.global_position.distance_to(s["at"]) > 0.6:
					out += 1
					s = _settle()
			if not _free(s):
				_report(tag + " rebuilt", i, s)
		kept.clear()
		if DevHooks.has("stuck-sheets"):
			_sheets(tag, i, int(DevHooks.get_f("stuck-sheets", 20000.0)))
			continue
		if DevHooks.has("stuck-outposts"):
			await _outposts(i, int(DevHooks.get_f("stuck-outposts", 40.0)))
			continue
		if DevHooks.has("stuck-at"):
			for w: String in DevHooks.get_s("stuck-at", "").split(";", false):
				var c: PackedFloat64Array = w.split_floats(",")
				if DevHooks.has("stuck-globe"):
					await _look_at(tag, i, Vector3(c[0], c[1], c[2]))
					continue
				await _look_at(tag, i, sm.prefab(i).global_transform * (Vector3(c[0], c[1], c[2]) if c.size() > 2 else Vector3(c[0], 0.0, c[1])))
			continue
		await _tries(tag, i, sm.pad_xf(i).origin, AREA_M, tries, kept)
		print("[stuck] base %s %s: %d places held him, %d tries, %d let out after the rebuild (%d s)" % [tag, HubPlan.entry(sm.planet_id, i).get("name", ""), held - n0, tries, out, (Time.get_ticks_msec() - t0) / 1000])


## --stuck-outposts: round every outpost of the base, as a ruin and at each level it can have. The
## places he reached are looked at again when the next level has gone up round him.
func _outposts(i: int, n: int) -> void:
	var hf: HubFrame = so.globe.get("hub_frame") as HubFrame if so.globe.get("hub_frame") is HubFrame else p.get_tree().root.find_children("HubFrame", "", true, false)[0]
	if hf.hub != i:
		hf._set_hub(i)
		await _frames(4)
	while bool(hf.get("_switching")) or hf.node("Outposts") == null or bool(hf.node("Outposts").get("building")):
		await tree.process_frame
	var only: PackedStringArray = DevHooks.get_s("stuck-which", "").split(",", false)
	for o: Outpost in (hf.node("Outposts") as Outposts).items:
		if not only.is_empty() and not only.has(str(o.index)):
			continue
		var kept: Array[Dictionary] = []
		for lv: int in [o.level, 1, 3, 5]:
			if lv != o.level:
				o.set_level(lv, false)
				await tree.create_timer(0.6).timeout
			if _late():
				print("[stuck] out of time before outpost %d of base %d, level %d" % [o.index, i, lv])
				return
			var tag: String = "%s base %d outpost %d L%d" % [sm.planet_id, i, o.index, lv]
			var n0: int = held
			for s: Dictionary in kept:
				if not _free(s):
					_report(tag + " rebuilt", i, s)
			kept.clear()
			await _tries(tag, i, o.global_position, 9.0, n, kept)
			print("[stuck] %s: %d places held him, %d tries (%d s)" % [tag, held - n0, n, (Time.get_ticks_msec() - t0) / 1000])


## --stuck-at: one spot, as given (a line of an earlier run) and not put on the ground first.
func _look_at(tag: String, i: int, at: Vector3) -> void:
	p.place_on_sphere(at, sm.pad_xf(i).basis.z)
	p.global_position = at
	await _frames(40)
	var s: Dictionary = _settle()
	if _free(s):
		print("[stuck] free %s at %s (asked for %s)" % [tag, str((s["at"] as Vector3).snapped(Vector3.ONE * 0.01)), str(at.snapped(Vector3.ONE * 0.01))])
	else:
		_report(tag, i, s)


func _between(n: int) -> void:
	var made: int = 0
	var asked: int = 0
	while made < n and asked < n * 40 and not _late():
		asked += 1
		var a: Vector3 = (sm.sites[rng.randi() % sm.sites.size()]["dir"] as Vector3).normalized()
		var f: Basis = SphereGrid.frame(a)
		var turn: float = rng.randf() * TAU
		var d: Vector3 = (a * sm.terrain.R + (f.x * cos(turn) + f.z * sin(turn)) * rng.randf_range(110.0, 700.0)).normalized()
		if p._water_at(sm.terrain.ground(d)):
			continue
		p.place_on_sphere(sm.terrain.ground(d), f.x)
		await tree.create_timer(0.8).timeout
		var near: Vector3 = _solid_near(p.global_position, 30.0)
		if near == Vector3.INF:
			continue
		made += 1
		await _tries("%s between" % sm.planet_id, -1, near, 9.0, 12, [])
	print("[stuck] %s between the bases: %d places with something solid of %d looked at" % [sm.planet_id, made, asked])


## Level rays at two heights, each cast both ways. Closed things stop both; an open sheet stops one.
func _sheets(tag: String, i: int, n: int) -> void:
	var pad: Vector3 = sm.pad_xf(i).origin
	var f: Basis = SphereGrid.frame(pad.normalized())
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var by: Dictionary = {}
	for k: int in n:
		var a: float = rng.randf() * TAU
		var g: Vector3 = sm.terrain.ground((pad + (f.x * cos(a) + f.z * sin(a)) * AREA_M * sqrt(rng.randf())).normalized())
		var u: Vector3 = g.normalized()
		var b: float = rng.randf() * TAU
		var from: Vector3 = g + u * (0.6 if k % 2 == 0 else 1.1)
		var to: Vector3 = from + (f.x * cos(b) + f.z * sin(b)).slide(u).normalized() * 4.0
		var there: Dictionary = space.intersect_ray(_front(from, to))
		var back: Dictionary = space.intersect_ray(_front(to, from))
		if there.is_empty() == back.is_empty():
			continue
		var hit: Dictionary = back if there.is_empty() else there
		var co: CollisionObject3D = hit["collider"] as CollisionObject3D
		var cs: CollisionShape3D = co.shape_owner_get_owner(co.shape_find_owner(int(hit["shape"]))) as CollisionShape3D
		if co.is_in_group("ground") or cs == null or not (cs.shape is ConcavePolygonShape3D) or _within(space, from) or _within(space, to):
			continue
		var nm: String = _shape_name(co, cs)
		if not by.has(nm):
			by[nm] = [0, hit["position"]]
		by[nm][0] += 1
	for nm: String in by:
		var at: Vector3 = by[nm][1]
		print("[stuck] sheet %s: %d rays, first base-local %s: %s" % [tag, by[nm][0], str((sm.prefab(i).global_transform.affine_inverse() * at).snapped(Vector3.ONE * 0.01)), nm])


## As a body meets it: a face stops from its front only (a ray's own rule is both sides).
func _front(from: Vector3, to: Vector3) -> PhysicsRayQueryParameters3D:
	var q := PhysicsRayQueryParameters3D.create(from, to, PhysLayers.SOLID, [p.get_rid()])
	q.hit_back_faces = false
	return q


## Something lies over `at`: maybe the inside of a closed thing, which stops nothing going out.
func _within(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	return not space.intersect_ray(_front(at + at.normalized() * 40.0, at)).is_empty()


## Where something other than the ground stands within r of `at`, else INF.
func _solid_near(at: Vector3, r: float) -> Vector3:
	var u: Vector3 = at.normalized()
	var f: Basis = SphereGrid.frame(u)
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for k: int in 60:
		var a: float = rng.randf() * TAU
		var g: Vector3 = sm.terrain.ground((at + (f.x * cos(a) + f.z * sin(a)) * r * sqrt(rng.randf())).normalized())
		var q := PhysicsRayQueryParameters3D.create(g + u * 6.0, g + u * 0.6, PhysLayers.SOLID, [p.get_rid()])
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty() and not (hit["collider"] as Node).is_in_group("ground") and (hit["collider"] as CollisionObject3D).collision_layer & PhysLayers.MOUND == 0:
			return g
	return Vector3.INF


func _tries(tag: String, i: int, around: Vector3, r: float, n: int, kept: Array[Dictionary]) -> void:
	var u: Vector3 = around.normalized()
	var f: Basis = SphereGrid.frame(u)
	var sled: HoverSled = so.sites.sled if DevHooks.has("stuck-sled") else null
	var last: Dictionary = {}
	for k: int in n:
		if _late():
			return
		# From a random open spot he can walk away from, or on from where the last try ended.
		if last.is_empty() or k % 3 == 0:
			last = {}
			for t: int in 40:
				var a: float = rng.randf() * TAU
				var d: Vector3 = (around + (f.x * cos(a) + f.z * sin(a)) * r * sqrt(rng.randf())).normalized()
				if p._water_at(sm.terrain.ground(d)) and not p.can_hover_water():
					continue
				p.place_on_sphere(sm.terrain.ground(d), f.x)
				if _inside() or (t < 30 and k % 2 == 0 and not _by_something()):
					continue
				await _frames(1)
				var s0: Dictionary = _settle()
				if _free(s0):
					last = s0
					break
			if last.is_empty():
				continue
		_put(last)
		if sled != null and not sled.mounted:
			sled.mount()
		_shut_at = {}
		await _run_about()
		if not _shut_at.is_empty():
			var here: Dictionary = _state()
			if _free(_shut_at):
				early += 1
				print("[stuck] early rescue %s at %s: he was lifted out, and could have got away by himself" % [tag, str((_shut_at["at"] as Vector3).snapped(Vector3.ONE * 0.1))])
			else:
				_report(tag + " on the run", i, _shut_at)
			_put(here)
		if sled != null and sled.mounted:
			sled.dismount()
		var s: Dictionary = _settle()
		var low: float = p.sphere.altitude(s["at"])
		if low < -0.5:
			held += 1
			print("[stuck] SUNK %s: %.1f m under the ground at %s" % [tag, -low, str((s["at"] as Vector3).snapped(Vector3.ONE * 0.1))])
		if _free(s):
			last = s
			kept.append(s)
		else:
			last = {}
			_report(tag, i, s)


## Random keys for RUN_S: a new direction every half second or so, hops, some boost.
func _run_about() -> void:
	var left: float = RUN_S
	var steps: int = 0
	p.boost_charge.refill()
	while left > 0.0:
		var spell: float = rng.randf_range(0.25, 1.3)
		left -= spell
		var f: Basis = SphereGrid.frame(p.global_position.normalized())
		var a: float = rng.randf() * TAU
		keys.way = f.x * cos(a) + f.z * sin(a)
		keys.boost = rng.randf() < 0.25
		var hops: float = 0.7 if rng.randf() < 0.6 else 0.0
		keys.hold = hops > 0.0
		for k: int in int(spell / DT):
			keys.hop = hops > 0.0 and k % 40 == 0 and rng.randf() < hops
			var n0: int = p.rescues
			var was: Dictionary = _state() if p._shut or p._stalled_for > 5.0 or p._hung_for > 5.0 else {}
			p._move(DT)
			if p.rescues > n0 and _shut_at.is_empty():
				_shut_at = was
			steps += 1
			if steps % 60 == 0:
				await _frames(1)  # the solid pieces of trash and the props round him keep up
	keys.boost = false


## No keys for a moment, then where and how he stands.
func _settle() -> Dictionary:
	keys.way = Vector3.ZERO
	keys.hop = false
	keys.hold = false
	keys.boost = false
	for k: int in 90:
		p._move(DT)
	return _state()


func _state() -> Dictionary:
	var m: SphereMotor = p.sphere_motor
	return {"at": p.global_position, "basis": p.global_basis, "grounded": m.grounded, "perch": m._perch, "junk": m.on_junk, "alt": m.altitude, "climb": m._climb, "fwd": m.fwd}


func _put(s: Dictionary) -> void:
	var m: SphereMotor = p.sphere_motor
	p.global_transform = Transform3D(s["basis"], s["at"])
	m.hv = Vector3.ZERO
	m.vv = 0.0
	m.grounded = s["grounded"]
	m.hopping = false
	m._perch = s["perch"]
	m.on_junk = s["junk"]
	m.altitude = s["alt"]
	m._climb = s["climb"]
	m._climb_t = 0.0
	m._jump_lock = 0.0
	m._junk_t = 0.0
	m._retry_floor = false
	m.fwd = s["fwd"]
	m._last_up = (s["at"] as Vector3).normalized()
	m.boost_t = 0.0
	m.clear_jump()
	p._shore.clear()
	_no_rescue()


func _no_rescue() -> void:
	p._shut = false
	p._shut_check = 0.0
	p._stalled_for = 0.0
	p._stalled_at = Vector3.INF
	p._hung_for = 0.0
	p._hung_at = Vector3.INF


## Whether he gets away from `s`: the nearest-to-the-goal place first, on from each new one.
func _free(s: Dictionary) -> bool:
	var from: Vector3 = s["at"]
	var f0: Basis = SphereGrid.frame(from.normalized())
	for k: int in 8:  # straight away from it: in the open the first one will do
		_put(s)
		keys.way = f0.x * cos(k * PI / 4.0 + 0.2) + f0.z * sin(k * PI / 4.0 + 0.2)
		keys.hold = k % 2 == 1
		var was: Vector3 = from
		for j: int in int(6.0 / DT):
			keys.hop = keys.hold and j % 50 == 0
			p._move(DT)
			if j % 36 == 35:
				if _away(from):
					keys.way = Vector3.ZERO
					return true
				if p.global_position.distance_to(was) < 0.35:
					break
				was = p.global_position
	var open: Array[Dictionary] = [s]
	var been: Dictionary = {}
	var n: int = 0
	while not open.is_empty() and n < MAX_NODES:
		n += 1
		var best: int = 0
		for k: int in open.size():
			if (open[k]["at"] as Vector3).distance_squared_to(from) > (open[best]["at"] as Vector3).distance_squared_to(from):
				best = k
		var at: Dictionary = open.pop_at(best)
		var f: Basis = SphereGrid.frame(from.normalized())
		for hop: int in 2:
			for k: int in 8:
				_put(at)
				keys.way = f.x * cos(k * PI / 4.0) + f.z * sin(k * PI / 4.0)
				keys.hold = hop > 0
				for j: int in int(PUSH_S / DT):
					keys.hop = hop > 0 and j % 50 == 0
					p._move(DT)
				_no_rescue()
				var to: Dictionary = _state()
				if _away(from):
					keys.way = Vector3.ZERO
					return true
				var cell := Vector3i(((to["at"] as Vector3) / CELL_M).round())
				if not been.has(cell):
					been[cell] = true
					open.append(to)
	keys.way = Vector3.ZERO
	s["been"] = been.keys()
	s["nodes"] = n
	s["reach"] = been.size()
	return false


func _away(from: Vector3) -> bool:
	var gone: float = p.global_position.distance_to(from)
	return gone > GOAL_M and (p.sphere.altitude(p.global_position) < HIGH_M or gone > HIGH_GOAL_M)


## His body overlaps something solid.
func _inside() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = p._shape.shape
	q.transform = p._shape.global_transform
	q.collision_mask = PhysLayers.SOLID
	q.exclude = [p.get_rid()]
	for h: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if not (h["collider"] as Node).is_in_group("ground"):
			return true
	return false


## Something solid stands within a few steps: half the tries start there.
func _by_something() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 2.5
	q.shape = ball
	q.transform.origin = p.global_position + p.up() * 2.8  # over the ground, so its own ripples do not count
	q.collision_mask = PhysLayers.SOLID
	q.exclude = [p.get_rid()]
	for h: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if not (h["collider"] as Node).is_in_group("ground") and (h["collider"] as CollisionObject3D).collision_layer & PhysLayers.MOUND == 0:
			return true
	return false


func _report(tag: String, i: int, s: Dictionary) -> void:
	var at: Vector3 = s["at"]
	for o: Vector3 in seen:
		if o.distance_to(at) < 1.0:
			return
	seen.append(at)
	held += 1
	# What he meets in each direction.
	var by: Dictionary = {}
	var f: Basis = SphereGrid.frame(at.normalized())
	var shut: int = 0
	for k: int in 8:
		_put(s)
		keys.way = f.x * cos(k * PI / 4.0) + f.z * sin(k * PI / 4.0)
		for j: int in 60:
			p._move(DT)
			for c: KinematicCollision3D in p.sphere_motor.hits:
				var nm: String = _name_of(c)
				by[nm] = int(by.get(nm, 0)) + 1
		shut += 1 if p.global_position.distance_to(at) < 0.5 else 0
	# Then as a player: pushing one way and another, hopping. Does his rescue free him?
	_put(s)
	var r0: int = p.rescues
	var freed: float = -1.0
	for k: int in 40:
		var a: float = rng.randf() * TAU
		keys.way = f.x * cos(a) + f.z * sin(a)
		keys.hold = k % 2 == 1
		for j: int in int(0.75 / DT):
			keys.hop = keys.hold and j % 45 == 0
			p._move(DT)
		if p.rescues > r0 or p.global_position.distance_to(at) > GOAL_M:
			freed = (k + 1) * 0.75
			break
	if freed < 0.0:  # and leaning on one wall for a while
		keys.hold = false
		for j: int in int(14.0 / DT):
			keys.way = SphereMath.tangent(f.x, p.up()).normalized()
			p._move(DT)
			if p.rescues > r0:
				freed = 30.0 + j * DT
				break
	keys.way = Vector3.ZERO
	var local: String = "-"
	if i >= 0 and sm.prefab(i) != null:
		var inv: Transform3D = sm.prefab(i).global_transform.affine_inverse()
		local = str((inv * at).snapped(Vector3.ONE * 0.01))
		var room := AABB(inv * at, Vector3.ZERO)
		for c: Vector3i in s.get("been", []):
			room = room.expand(inv * (Vector3(c) * CELL_M))
		local += " (he can get about in %s to %s)" % [str(room.position.snapped(Vector3.ONE * 0.1)), str(room.end.snapped(Vector3.ONE * 0.1))]
	print("[stuck] HELD %s at %s, base-local %s, %.1f m over the ground, %s, %d of 8 ways shut at once, reached %d places in %d%s; %s; touches %s" % [
		tag, str(at.snapped(Vector3.ONE * 0.01)), local, p.sphere.altitude(at), "standing" if s["grounded"] else "IN THE AIR", shut,
		int(s.get("reach", 0)), int(s.get("nodes", 0)), " (gave up)" if int(s.get("nodes", 0)) >= MAX_NODES else "",
		("rescued after %.1f s" % freed if p.rescues > r0 else "got out by himself after %.1f s" % freed) if freed > 0.0 else ("NOT RESCUED in 44 s%s" % (", indoors" if p.has_method("is_indoors") and bool(p.call("is_indoors")) else "")), str(by)])


func _name_of(c: KinematicCollision3D) -> String:
	var co: CollisionObject3D = c.get_collider() as CollisionObject3D
	return _shape_name(co, c.get_collider_shape() as CollisionShape3D) if co != null else "?"


## A collider as a person finds it: its body, its shape, and the mesh the shape was made of.
func _shape_name(co: CollisionObject3D, cs: CollisionShape3D) -> String:
	var kind: String = ""
	if cs != null and cs.shape is BoxShape3D:
		kind = "Box" + str((cs.shape as BoxShape3D).size.snapped(Vector3.ONE * 0.01))
	elif cs != null and cs.shape != null:
		kind = cs.shape.get_class().replace("Shape3D", "")
		if not cs.shape is CylinderShape3D:
			if not _made_of.has(cs):
				_made_of[cs] = _mesh_of(co, cs)
			kind += " " + str(_made_of[cs])
	return "%s/%s %s" % [co.get_parent().name if co.get_parent() else "", co.name, kind]


var _made_of: Dictionary = {}


## The mesh standing where the shape does, with as many triangles, under the body's own prefab.
func _mesh_of(co: Node, cs: CollisionShape3D) -> String:
	if not cs.shape is ConcavePolygonShape3D:
		return ""
	var n: int = (cs.shape as ConcavePolygonShape3D).get_faces().size()
	var top: Node = co
	while top.get_parent() != null and not top is SitePrefab and top.get_parent() != so.w:
		top = top.get_parent()
	for m: Node in top.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m
		if mi.mesh != null and mi.global_position.distance_to(cs.global_position) < 0.05 and mi.mesh.get_faces().size() == n:
			return "%s (%d triangles)" % [top.get_path_to(mi), n / 3]
	return "(%d triangles)" % [n / 3]


func _frames(n: int) -> void:
	for k: int in n:
		await tree.physics_frame
