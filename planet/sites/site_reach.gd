class_name SiteReach
extends RefCounted
## [orbD] Narrow-gap audit for hub sites: can Lumi reach every interactable anchor?
## Flood-fills Lumi's collision box (Patch on a sphere: 1.1 x 0.95 x 1.0 m, its base 0.25 m over
## the ground) over a STEP grid in site-local metres, from the spot Lumi steps off the rocket
## (rocket_pad + (4.5, 0, 3)). Only the prefab's own colliders count (the audit is about the
## site's geometry; junk is scooped). A free cell has no overlap with any of them. Every anchor
## except rocket_pad must have a reachable cell within REACH_M (the interact reach).
## Run on a globe: --orbit --site-reach[=planet] (OrbitSites), prints a [reach] line per hub and
## exits 1 if any anchor is cut off. Results: {reachable: int, anchors: {name: bool}, cut: [names]}

const NEIGHBOURS := [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
const STEP: float = 0.5
const HALF_M: float = 62.0
const REACH_M: float = 2.0
const BOX := Vector3(1.1, 0.95, 1.0)
const BOX_Y: float = 0.25 + 0.475
const SKIP: Array[String] = ["rocket_pad"]
## A floor this far above the ground counts (decks, pads); higher hits are roofs and tops.
const FLOOR_UP_M: float = 1.6
## Largest step between neighbouring cells Lumi's hover takes (kerbs, deck edges, ramps).
const STEP_UP_M: float = 0.45
## Lumi reaches a machine from within this of its edge; edges searched out to MAX_EDGE_M.
const EDGE_M: float = 1.2
const MAX_EDGE_M: float = 6.0
## Anchors moved by fix_anchors keep this far apart (machines 3 m apart, minus a little).
const SPACING_M: float = 2.6
## Walking lane kept between moved machines' footprints.
const LANE_M: float = 1.2
## Footprint radius (m) of the model standing on each anchor (the start yard's machines).
const FOOT: Dictionary = {"nursery": 3.0, "stations": 1.4, "recycler": 2.2, "shack": 2.2, "telescope": 2.0, "fabricator": 2.5,
	"pod": 2.2, "depot": 2.2, "bench": 2.2, "signal_tower": 1.3, "composter": 1.3, "generator": 1.0, "radio": 0.9,
	"locker": 0.8, "bin": 0.8, "camera_bot": 0.5, "door": 0.5, "bot_bay": 1.9}


## With every machine standing as a disc of its footprint: does a walk from the landing spot over
## the reachable ground still get to every machine's edge (within EDGE_M of its rim)?
static func _no_worse(before: Array, after: Array) -> bool:
	if after.is_empty() or not bool(after[after.size() - 1]):
		return false  # the new machine itself must be reachable
	for i: int in before.size():
		if bool(before[i]) and not bool(after[i]):
			return false
	return true


## Per disc: is its edge reachable from the landing spot with every disc standing?
static func _reached(state: PackedByteArray, n: int, discs: Array, start: Vector3) -> Array:
	var to_i := func(x: float, z: float) -> int:
		var ix: int = int(round((x + HALF_M) / STEP))
		var iz: int = int(round((z + HALF_M) / STEP))
		return -1 if ix < 0 or iz < 0 or ix >= n or iz >= n else iz * n + ix
	# [orbE] The discs rasterised once into a mask (same test per cell as before: closer than the
	# disc's radius, the landing spot excepted). The flood fill checked every disc for every cell:
	# ~20 discs x 62k cells per fill, ~5 s for a start yard on Anvil.
	var mask := PackedByteArray()
	mask.resize(n * n)
	for d: Array in discs:
		var dp: Vector3 = d[0]
		if dp.distance_to(start) < 0.05:
			continue  # the landing spot is kept clear for spacing, it isn't an obstacle
		var rad: float = float(d[1])
		var ix0: int = maxi(0, int(floor((dp.x - rad + HALF_M) / STEP)) - 1)
		var ix1: int = mini(n - 1, int(ceil((dp.x + rad + HALF_M) / STEP)) + 1)
		var iz0: int = maxi(0, int(floor((dp.z - rad + HALF_M) / STEP)) - 1)
		var iz1: int = mini(n - 1, int(ceil((dp.z + rad + HALF_M) / STEP)) + 1)
		for iz: int in range(iz0, iz1 + 1):
			var z: float = iz * STEP - HALF_M
			for ix: int in range(ix0, ix1 + 1):
				var x: float = ix * STEP - HALF_M
				if Vector2(dp.x - x, dp.z - z).length() < rad:
					mask[iz * n + ix] = 1
	var out: Array = []
	var s0: int = to_i.call(start.x, start.z)
	if s0 < 0 or state[s0] != 3:
		for d: Array in discs:
			out.append(true)  # no landing information: don't block placement
		return out
	# [perf] Which discs each cell's reach counts for (a disc's edge is reached when a reached cell
	# lies within its radius + EDGE_M), so the fill stops as soon as every disc is reached: the
	# answer is the same (reached cells only grow), and a fill that reaches them all early skips the
	# rest of the site. A placement search ran one fill per candidate spot: 1.7-2.5 s of a far
	# planet's load in 100-300 ms pieces. Neighbours unrolled (the fill made an array per cell).
	var want := PackedInt64Array()
	want.resize(n * n)
	var left: int = 0
	var nd: int = mini(discs.size(), 62)
	for i: int in nd:
		var dp: Vector3 = discs[i][0]
		var lim: float = float(discs[i][1]) + EDGE_M
		var r: int = int(ceil(lim / STEP))
		var bit: int = 1 << i
		var any: bool = false
		for dz: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if Vector2(dx, dz).length() * STEP > lim:
					continue
				var j2: int = to_i.call(dp.x + dx * STEP, dp.z + dz * STEP)
				if j2 >= 0:
					want[j2] |= bit
					any = true
		if any:
			left |= bit
	var has: int = left
	var seen := PackedByteArray()
	seen.resize(n * n)
	var stack := PackedInt32Array([s0])
	seen[s0] = 1
	left &= ~want[s0]
	var nn: int = n * n
	while not stack.is_empty() and (left != 0 or discs.size() > nd):
		var c: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var cx: int = c % n
		for k: int in 4:
			var j: int
			if k == 0:
				if cx + 1 >= n:
					continue
				j = c + 1
			elif k == 1:
				if cx == 0:
					continue
				j = c - 1
			elif k == 2:
				j = c + n
				if j >= nn:
					continue
			else:
				j = c - n
				if j < 0:
					continue
			if seen[j] == 1 or state[j] != 3 or mask[j] == 1:
				continue
			seen[j] = 1
			left &= ~want[j]
			stack.append(j)
	for i: int in discs.size():
		if i < nd:
			var bit2: int = 1 << i
			out.append((has & bit2) != 0 and (left & bit2) == 0)  # a seen cell carried its bit (none in the grid: never)
			continue
		var dp: Vector3 = discs[i][0]
		var lim: float = float(discs[i][1]) + EDGE_M
		var ok: bool = false
		var r: int = int(ceil(lim / STEP))
		for dz: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if Vector2(dx, dz).length() * STEP > lim:
					continue
				var j3: int = to_i.call(dp.x + dx * STEP, dp.z + dz * STEP)
				if j3 >= 0 and seen[j3] == 1:
					ok = true
					break
			if ok:
				break
		out.append(ok)
	return out


static func foot(nm: String) -> float:
	return float(FOOT.get(nm, 0.4))


## True when the anchor's footprint (a circle of `rad`) sits on reachable ground: centre and rim.
static func _all_reach(reach_at: Callable, c: Vector3, rad: float) -> bool:
	if not reach_at.call(c):
		return false
	for k: int in 8:
		var a: float = TAU * k / 8.0
		if not reach_at.call(c + Vector3(cos(a), 0, sin(a)) * rad * 0.8):
			return false
	return true


## Empty means the site or the particular set of colliders went away.
## A proposed landing point lets fix_anchors test a move before publishing it.
static func audit(p: SitePrefab, terrain: SphereTerrain, only: Node = null, landing: Vector3 = Vector3.INF) -> Dictionary:
	if not _alive(p) or not _alive(p.content) or terrain == null:
		return {}
	var content := p.content
	var own: Node = only if only else p
	if not _alive(own):
		return {}
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = BOX - Vector3(0.06, 0.06, 0.06)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 0xFFFFFFFF
	q.collide_with_areas = false
	var n: int = int(HALF_M * 2.0 / STEP) + 1
	var xf: Transform3D = p.global_transform
	var state := PackedByteArray()  # 0 unknown, 1 free, 2 blocked
	state.resize(n * n)
	var floor_h := PackedFloat32Array()  # floor height above the terrain (site decks, pads, ice)
	floor_h.resize(n * n)
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 0xFFFFFFFF
	var to_idx := func(lx: float, lz: float) -> int:
		var ix: int = int(round((lx + HALF_M) / STEP))
		var iz: int = int(round((lz + HALF_M) / STEP))
		return -1 if ix < 0 or iz < 0 or ix >= n or iz >= n else iz * n + ix
	var free := func(idx: int) -> bool:
		if state[idx] != 0:
			return state[idx] == 1
		var lx: float = (idx % n) * STEP - HALF_M
		var lz: float = floori(float(idx) / n) * STEP - HALF_M
		var wp: Vector3 = xf * Vector3(lx, 0, lz)
		var up: Vector3 = wp.normalized()
		var g: Vector3 = terrain.ground(up)
		# Stand on the prefab's own floor where it has one (raft decks, plated pads, ice), like
		# SphereMotor's ground ray does: the highest prefab surface within FLOOR_UP_M over the ground.
		var fh: float = 0.0
		ray.from = g + up * FLOOR_UP_M
		ray.to = g - up * 0.5
		var ex: Array[RID] = []
		for k: int in 4:
			ray.exclude = ex
			var rh: Dictionary = space.intersect_ray(ray)
			if rh.is_empty():
				break
			var rc: Object = rh["collider"]
			if rc is Node and own.is_ancestor_of(rc as Node):
				fh = maxf(0.0, ((rh["position"] as Vector3) - g).dot(up))
				break
			ex.append(rh["rid"])
		floor_h[idx] = fh
		q.transform = Transform3D(SphereGrid.frame(up), g + up * (fh + BOX_Y))
		var ok: bool = true
		var hits: Array[Dictionary] = space.intersect_shape(q, 16)
		for hit: Dictionary in hits:
			var co: Object = hit.get("collider")
			if co is Node and own.is_ancestor_of(co as Node):
				ok = false
				break
		if _dbg != null:
			_dbg["cells"] = int(_dbg.get("cells", 0)) + 1
			_dbg["blocked"] = int(_dbg.get("blocked", 0)) + (0 if ok else 1)
			_dbg["full16"] = int(_dbg.get("full16", 0)) + (1 if hits.size() >= 16 else 0)
			_dbg["floor"] = int(_dbg.get("floor", 0)) + (1 if fh > 0.0 else 0)
			_dbg["g_sum"] = float(_dbg.get("g_sum", 0.0)) + g.length()
			if not ok:
				var c3: Node = hits[0].get("collider") as Node
				for hh: Dictionary in hits:
					if hh.get("collider") is Node and own.is_ancestor_of(hh.get("collider") as Node):
						c3 = hh.get("collider")
						break
				var rel: String = "/".join(str(own.get_path_to(c3)).split("/").slice(0, 4))
				_dbg["own:" + rel] = int(_dbg.get("own:" + rel, 0)) + 1
			for hit: Dictionary in hits:
				var c2: Object = hit.get("collider")
				if not (c2 is Node and own.is_ancestor_of(c2 as Node)):
					var nm2: String = str((c2 as Node).get_path()).right(60) if c2 is Node else "(no node)"
					_dbg["other:" + nm2] = int(_dbg.get("other:" + nm2, 0)) + 1
		state[idx] = 1 if ok else 2
		return ok
	var start_l: Vector3 = landing if landing.is_finite() else p.anchor_local("rocket_pad") * Vector3(4.5, 0, 3.0)
	var s0: int = to_idx.call(start_l.x, start_l.z)
	var reach: int = 0
	if s0 >= 0 and free.call(s0):
		var seen := PackedByteArray()
		seen.resize(n * n)
		var stack := PackedInt32Array([s0])
		seen[s0] = 1
		while not stack.is_empty():
			if (reach & 7) == 0 and _due():  # [orbE] hand frames back (loading screen or gameplay budget); [perf] every 8 cells: 64 were 80-130 ms (a cell is up to 5 physics queries)
				await _pause("site audit")
				if not _same_build(p, content) or not _alive(own):
					return {}
			var c: int = stack[stack.size() - 1]
			stack.resize(stack.size() - 1)
			reach += 1
			var cx: int = c % n
			var cz: int = floori(float(c) / n)
			for d: Vector2i in NEIGHBOURS:
				var nx: int = cx + d.x
				var nz: int = cz + d.y
				if nx < 0 or nz < 0 or nx >= n or nz >= n:
					continue
				var j: int = nz * n + nx
				if seen[j] == 1:
					continue
				if free.call(j) and absf(floor_h[j] - floor_h[c]) <= STEP_UP_M:
					seen[j] = 1
					stack.append(j)
		state = _mark_reached(state, seen)
	var anchors: Dictionary = {}
	var cut: Array[String] = []
	for nm: String in p.anchor_names():
		if nm in SKIP:
			continue
		var a: Vector3 = p.anchor_local(nm).origin
		# A machine's own body fills its anchor: Lumi needs to get to its edge. The edge is the
		# nearest free cell; a reachable cell must lie within that distance + EDGE_M (and REACH_M).
		var edge: float = -1.0
		var reach_ok: bool = false
		for e: Vector3 in _edge_offsets():
			var j2: int = to_idx.call(a.x + e.y, a.z + e.z)
			if j2 < 0:
				continue
			var d2: float = e.x
			if edge < 0.0 and free.call(j2):
				edge = d2
			var lim: float = maxf(REACH_M, (edge if edge >= 0.0 else 0.0) + EDGE_M)
			if edge >= 0.0 and d2 > lim:
				break
			if state[j2] == 3:
				reach_ok = true
				break
		anchors[nm] = reach_ok
		if not reach_ok:
			cut.append(nm)
	if DevHooks.has("reach-map") and only == null:  # dev: the walk map round the site, 1 char per metre
		var rows: PackedStringArray = []
		var hm: int = int(DevHooks.get_f("reach-map", 45.0))
		for z: int in range(-hm, hm + 1, 1):
			var line: String = ""
			for x: int in range(-hm, hm + 1, 1):
				var j3: int = to_idx.call(float(x), float(z))
				var ch: String = " "
				if j3 >= 0:
					if state[j3] == 0:
						free.call(j3)
					ch = [" ", ".", "#", "o"][state[j3]]
					if ch == "." and floor_h[j3] > 0.3:
						ch = ","  # free, on a deck or pad (raised floor) but not reached
				if x == int(round(start_l.x)) and z == int(round(start_l.z)):
					ch = "S"
				line += ch
			rows.append(line)
		print("[reach-map]\n" + "\n".join(rows))
		var prof: PackedStringArray = []
		for xx: int in range(0, 46):
			var j4: int = to_idx.call(float(xx), -0.6)
			if j4 >= 0:
				if state[j4] == 0:
					free.call(j4)
				prof.append("%d:%s%.2f" % [xx, ["?", "", "#", "o"][state[j4]], floor_h[j4]])
		print("[reach-prof] " + " ".join(prof))
	var why: String = ""
	if s0 >= 0 and state[s0] != 3:  # what blocks the landing spot (for the report)
		for hit: Dictionary in space.intersect_shape(q, 8):
			var co: Object = hit.get("collider")
			if co is Node and own.is_ancestor_of(co as Node):
				why += " %s" % String((co as Node).get_path()).get_slice("/Content/", 1)
		why = "floor %.2f m:%s" % [floor_h[s0], why]
	return {"reachable": reach, "anchors": anchors, "cut": cut, "start_free": s0 >= 0 and state[s0] == 3, "why": why,
		"state": state, "n": n}


# Every anchor uses the same circular search. Cache the sorted metric
# offsets once. Store (distance, east, south) together without per-cell arrays.
static var _edge_cache: Array[Vector3] = []


static func _edge_offsets() -> Array[Vector3]:
	if _edge_cache.is_empty():
		var extent := ceili(MAX_EDGE_M / STEP)
		for dz in range(-extent, extent + 1):
			for dx in range(-extent, extent + 1):
				var distance := Vector2(dx, dz).length() * STEP
				if distance <= MAX_EDGE_M:
					_edge_cache.append(Vector3(distance, dx * STEP, dz * STEP))
		_edge_cache.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.x < y.x)
		_edge_cache.make_read_only()
	return _edge_cache


## Reached free cells become 3 (free but unreached stays 1).
static func _mark_reached(state: PackedByteArray, seen: PackedByteArray) -> PackedByteArray:
	for i: int in state.size():
		if seen[i] == 1 and state[i] == 1:
			state[i] = 3
	return state


## True when Lumi's box fits at a site-local point (standing on the prefab's floor, if any).
static func free_at(p: SitePrefab, terrain: SphereTerrain, local: Vector3, only: Node = null) -> bool:
	var owner_n: Node = only if only else p
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var wp: Vector3 = p.global_transform * Vector3(local.x, 0, local.z)
	var up: Vector3 = wp.normalized()
	var g: Vector3 = terrain.ground(up)
	var fh: float = 0.0
	var ray := PhysicsRayQueryParameters3D.create(g + up * FLOOR_UP_M, g - up * 0.5)
	var ex: Array[RID] = []
	for k: int in 4:
		ray.exclude = ex
		var rh: Dictionary = space.intersect_ray(ray)
		if rh.is_empty():
			break
		var rc: Object = rh["collider"]
		if rc is Node and p.is_ancestor_of(rc as Node):
			fh = maxf(0.0, ((rh["position"] as Vector3) - g).dot(up))
			break
		ex.append(rh["rid"])
	var shape := BoxShape3D.new()
	shape.size = BOX - Vector3(0.06, 0.06, 0.06)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(SphereGrid.frame(up), g + up * (fh + BOX_Y))
	for hit: Dictionary in space.intersect_shape(q, 16):
		var co: Object = hit.get("collider")
		if co is Node and owner_n.is_ancestor_of(co as Node):
			return false
	return true


## The nearest free site-local point to `local` (rings of 0.75 m out to max_r), or `local`.
static func nearest_free(p: SitePrefab, terrain: SphereTerrain, local: Vector3, max_r: float = 18.0, only: Node = null) -> Vector3:
	if free_at(p, terrain, local, only):
		return local
	var r: float = 0.75
	while r <= max_r:
		var n: int = maxi(8, int(TAU * r / 0.75))
		for k: int in n:
			var a: float = TAU * k / n
			var c := local + Vector3(cos(a) * r, 0, sin(a) * r)
			if free_at(p, terrain, c, only):
				return c
		r += 0.75
	return local


## Moves a prefab's standard anchors out of its geometry (builders that don't know the anchor
## defaults: Ochre's yard, Tidewell's raft deck). The rocket pad moves so that the spot Lumi
## steps off to is free. Returns the anchors moved.
# --- [orbE] Frame budget ------------------------------------------------------------------
## Behind the loading screen the audit yields on the loader's BuildBudget. In play (a hub built
## as Lumi comes near) there is none: with play_budget(tree, us) set, it hands the frame back
## after `us` microseconds of work instead (SiteManager sets ~4 ms), so a new hub's reach audit
## is spread over a short "constructing" moment instead of a 0.5-0.7 s hitch. Unset (tools,
## tests) it runs straight through, as before.
static var _dbg: Variant = null  # --settle-log: what the flood's queries met (a Dictionary while on)
static var _tree: SceneTree
static var _play_us: int = 0
static var _since: int = 0
static var frames_yielded: int = 0


static func play_budget(tree: SceneTree, us: int) -> void:
	_tree = tree
	_play_us = us
	_since = Time.get_ticks_usec()


static func _due() -> bool:
	if BuildBudget.active():
		return BuildBudget.due()
	return _play_us > 0 and _tree != null and Time.get_ticks_usec() - _since >= _play_us


static func _alive(p: Variant) -> bool:  # Variant: a freed site can't be passed as a Node
	return is_instance_valid(p) and (p as Node).is_inside_tree() and not (p as Node).is_queued_for_deletion()


## A stage change can replace Content while the same SitePrefab and
## its marker nodes remain in the tree. A previous flood no longer applies.
static func _same_build(p: Variant, content: Variant) -> bool:
	return _alive(p) and _alive(content) and p.content == content


static func _pause(at: String) -> void:
	if BuildBudget.active():
		await BuildBudget.pause(at)
		return
	await _tree.process_frame
	frames_yielded += 1
	_since = Time.get_ticks_usec()


## Normally synchronous. Continue snapshots colliders for delayed consumption.
## The yard normally queries the whole prefab. The anchor probe queries
## Content only, so even one separate collider requires a fresh pass.
class LandingWalk:
	var content: Node3D
	var terrain: SphereTerrain
	var pose: Transform3D
	var pad: Transform3D
	var grid: Dictionary
	var _bodies: Array = []
	var _recorded := false

	func _geometry(p: SitePrefab) -> Array:
		var snapshot := []
		for body: PhysicsBody3D in p.find_children("*", "PhysicsBody3D", true, false):
			snapshot.append([body.get_instance_id(), body.global_transform, body.collision_layer])
			for owner: int in body.get_shape_owners():
				snapshot.append([body.shape_owner_get_transform(owner), body.is_shape_owner_disabled(owner)])
				for k in body.shape_owner_get_shape_count(owner):
					var shape := body.shape_owner_get_shape(owner, k)
					snapshot.append(shape.get_instance_id())
					if not _recorded and not shape.changed.is_connected(_invalidate):
						shape.changed.connect(_invalidate, CONNECT_ONE_SHOT)
		return snapshot

	func _invalidate() -> void:
		grid = {}

	func capture_bodies(p: SitePrefab) -> void:
		_bodies = _geometry(p)
		_recorded = true

	func grid_for(p: SitePrefab, ground: SphereTerrain) -> Dictionary:
		if grid.is_empty() or ground != terrain or not SiteReach._same_build(p, content):
			return {}
		if _recorded and _bodies != _geometry(p):
			return {}
		if p.global_transform != pose or p.anchor_local("rocket_pad") != pad:
			return {}
		for body: Node in p.find_children("*", "PhysicsBody3D", true, false):
			if not content.is_ancestor_of(body):
				return {}
		return grid


## [orbE] A coroutine: behind the globe's loading screen it yields between candidate spots (the
## yard's 16 machines took ~5 s of flood fills in one frame on Anvil); without a BuildBudget it
## runs straight through, exactly as before.
static func fix_anchors(p: SitePrefab, terrain: SphereTerrain, walk: LandingWalk = null) -> PackedStringArray:
	# A freshly re-dressed site may still be waiting for its initial probe.
	# Give its replacement a fresh pass, with a bound for repeated rebuilds.
	for attempt: int in 2:
		if not _alive(p) or not _alive(p.content) or terrain == null:
			break
		var content := p.content
		var moved := await _fix_build(p, terrain, content, walk)
		if _same_build(p, content):
			return moved
		if attempt == 0 and _alive(p):
			# As in the first footprint probe, let the new bodies reach physics.
			await p.get_tree().physics_frame
	return PackedStringArray()


## The rocket's half-width at the pad, and how much of a machine's circle its plan spot has to clear.
const PAD_FOOT: float = 3.3
const PLAN_FOOT: float = 0.8


static func _on_plan(p: SitePrefab, nm: String) -> bool:
	return not p.planet_id in VerdanceSite.CAMP_YARDS and VerdanceSite.START_YARD_ANCHORS.has(nm) and p.anchor(nm).position.distance_to(VerdanceSite.START_YARD_ANCHORS[nm][0]) < 0.05


static func _clear_of(at: Vector3, rad: float, others: Array) -> bool:
	for o: Array in others:
		if Vector2(at.x - (o[0] as Vector3).x, at.z - (o[0] as Vector3).z).length() < rad + float(o[1]):
			return false
	return true


static func _fix_build(p: SitePrefab, terrain: SphereTerrain, content: Node3D, walk: LandingWalk) -> PackedStringArray:
	# Keep all proposals local until the same build has passed both searches.
	var changes: Array[Dictionary] = []
	# 1. The rocket pad: the spot Lumi steps off to must be free of the prefab's geometry.
	var pad: Marker3D = p.anchor("rocket_pad")
	var pad_xf := p.anchor_local("rocket_pad")
	# Match HubHop._step_off even when a mooring turns with its pier.
	var offset := pad_xf.basis * Vector3(4.5, 0, 3.0)
	var has_pad := pad != null
	if pad:
		var step := pad.position + offset
		var to := nearest_free(p, terrain, step, 18.0, content)
		if to.distance_to(step) > 0.01:
			pad_xf.origin = to - offset
			changes.append({"name": "rocket_pad", "marker": pad, "pos": pad_xf.origin})
	# 2. Every other anchor: on ground Lumi can reach from there (a raft's deck, not the sea), clear
	# of the prefab's geometry and of the other machines' footprints with a walking lane between.
	var pose := p.global_transform
	var landing := pad_xf.origin + offset
	# Generated SiteBody is a sibling of Content. With no physics bodies
	# below Content, the anchor-only flood finds a flat, empty grid (floor
	# offsets all zero). Skip its queries, never the yard's full-body pass.
	var empty_scope := walk != null and is_instance_valid(p.body) and content.find_children(
		"*", "PhysicsBody3D", true, false).is_empty()
	var r: Dictionary
	if empty_scope:
		r = _empty_anchor_grid(landing)
	else:
		r = await audit(p, terrain, content, landing)
	if r.is_empty() or not _same_build(p, content):
		return PackedStringArray()
	var state: PackedByteArray = r["state"]
	var n: int = r["n"]
	var reach_at := func(l: Vector3) -> bool:
		var ix: int = int(round((l.x + HALF_M) / STEP))
		var iz: int = int(round((l.z + HALF_M) / STEP))
		return ix >= 0 and iz >= 0 and ix < n and iz < n and state[iz * n + ix] == 3
	var placed: Array = []  # [pos, radius]
	var land := pad_xf.origin + offset if has_pad else Vector3.ZERO
	if has_pad:
		placed.append([land, 1.2])  # Lumi's landing spot
	var spaced := func(l: Vector3, rad: float) -> bool:
		for q: Array in placed:
			var qp: Vector3 = q[0]
			if Vector2(qp.x - l.x, qp.z - l.z).length() < rad + float(q[1]) + LANE_M:
				return false
		return true
	# The start yard's machines stand to one plan (VerdanceSite.START_YARD_ANCHORS): each on ground of
	# its own, closer than these circles allow. Where this site leaves a machine of the plan its spot,
	# it stays; only what the site's own spots or its ground push out looks for another place.
	var planned: Array[String] = []
	if p.start_yard:
		var own: Array = []
		for nm: String in p.anchor_names():
			if not _on_plan(p, nm) and nm != "door":  # the way in: the pod stands behind it
				own.append([(pad_xf.origin if nm == "rocket_pad" else p.anchor(nm).position), PAD_FOOT if nm == "rocket_pad" else foot(nm)])
		if has_pad:
			own.append([land, 1.2])
		for nm: String in p.anchor_names():
			if _on_plan(p, nm) and nm != "shack" and reach_at.call(p.anchor(nm).position) and _clear_of(p.anchor(nm).position, PLAN_FOOT * foot(nm), own):
				planned.append(nm)
	var todo: Array[String] = []
	for nm: String in p.anchor_names():  # pass 1: designed anchors, and reachable depot/bench/door, stay
		if nm == "rocket_pad" or nm == "shack":
			continue  # the lean-to stands over the bench (YardSite): the bench's footprint covers it
		var keep: bool = nm in p.designed or nm in planned or (nm in ["depot", "bench", "door"] and reach_at.call(p.anchor(nm).position))
		if keep:
			placed.append([p.anchor(nm).position, foot(nm)])
		else:
			todo.append(nm)
	todo.sort_custom(func(x: String, y: String) -> bool: return foot(x) > foot(y))  # big machines first
	for nm: String in todo:  # pass 2: the rest go to the nearest reachable spot with room
		var m: Marker3D = p.anchor(nm)
		if not _alive(m):
			return PackedStringArray()
		var at: Vector3 = m.position
		var rad: float = foot(nm)
		var rr: float = STEP
		var found: bool = false
		var chosen := at
		var before: Array = []  # [orbE] what's reached with the anchors placed so far: fixed during this search, flood-filled once (was per candidate)
		while rr <= HALF_M and not found:
			var k_n: int = maxi(8, int(TAU * rr / STEP))
			for k: int in k_n:
				if _due():  # [orbE]
					await _pause("site reach")
					if not _same_build(p, content) or not _alive(m):
						return PackedStringArray()
				var a: float = TAU * k / k_n
				var c := at + Vector3(cos(a) * rr, 0, sin(a) * rr)
				if _all_reach(reach_at, c, rad) and spaced.call(c, rad):
					var trial: Array = placed.duplicate()
					trial.append([c, rad])
					if before.is_empty():
						before = _reached(state, n, placed, land)
					if _no_worse(before, _reached(state, n, trial, land)):
						chosen = c
						found = true
						break
			rr += STEP
		if found:
			changes.append({"name": nm, "marker": m, "pos": chosen})
		if DevHooks.has("reach-debug"):
			print("[reach-fix] %s r=%.1f %s at (%.1f, %.1f)" % [nm, rad, "placed" if found else "NO ROOM", chosen.x, chosen.z])
		placed.append([chosen, rad])
	for change: Dictionary in changes:
		if not _alive(change.marker) or p.anchor(change.name) != change.marker:
			return PackedStringArray()
	var moved := PackedStringArray()
	for change: Dictionary in changes:
		change.marker.position = change.pos
		moved.append(change.name)
	if not moved.is_empty():
		p.anchors_moved.emit(moved)
	if walk and has_pad and not empty_scope and _same_build(p, content):
		walk.content = content
		walk.terrain = terrain
		walk.pose = pose
		walk.pad = pad_xf
		walk.grid = {"state": state, "n": n}
	return moved


static func _empty_anchor_grid(landing: Vector3) -> Dictionary:
	var n := int(HALF_M * 2.0 / STEP) + 1
	var state := PackedByteArray()
	state.resize(n * n)
	var x := roundi((landing.x + HALF_M) / STEP)
	var z := roundi((landing.z + HALF_M) / STEP)
	if x >= 0 and z >= 0 and x < n and z < n:
		state.fill(3)
	return {"state": state, "n": n}
