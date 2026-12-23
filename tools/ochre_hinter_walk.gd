extends RefCounted
## [ochre-land] Walk check for the land between Ochre's bases (planet/planets/ochre/ochre_hinter.gd),
## modelled on planet/sites/hinter_walk.gd. Stands Lumi in the camps, drill sites and conveyor
## runs nearest the home depot, lets the junk and the colliders stream in, then flood-fills Lumi's
## collision box over a 50 m disc on a 0.5 m grid against the land's colliders, lake hexes and
## steep ground, and reports per spot:
##   - the ground reached, and free ground walled in by the land's things (pockets),
##   - whether the walk leaves the disc in every compass direction that has free ground,
##   - junk pieces on blocked or unreachable ground (they could never be cleaned),
##   - big junk wrecks (the field's landmarks) that sit in or against one of the land's things,
## and, over the whole planet, the tightest gap between two solid things (Lumi is 1.1 m wide) and
## any solid thing that stands on a road, in water or on a base's pad.
## Run: godot --headless --path . -- --fresh --planet-start=ochre --orbit-planet=ochre --orbit --no-intro
##        --ochre-land-walk [--ochre-land-walk-spots=12]     (exit 1 on a failure)

const STEP: float = 0.5
const BOX := Vector3(1.1, 0.95, 1.0)
const BOX_Y: float = 0.25 + 0.475
const HALF_M: float = 50.0
const POCKET_M2: float = 6.0
const BIG_POCKET_M2: float = 25.0
const MAX_RISE: float = 0.62
const MIN_GAP_M: float = 1.6
const WRECK_GAP_M: float = 0.4  # a big junk wreck nearer than this to one of the land's things sits in or against it


static func run_dev(so: Node, h: OchreHinter) -> void:
	var tree: SceneTree = h.get_tree()
	var p: Node3D = so.get("w").get("patch")
	var g: Object = so.get("globe")
	var terrain: SphereTerrain = g.get("terrain")
	var field: SphereField = g.get("field")
	await tree.create_timer(8.0).timeout
	for k: int in 1200:
		if h.is_settled():
			break
		await tree.process_frame
	var fails: int = 0
	# The whole plan: gaps, roads, water, pads.
	var audit: Dictionary = audit_plan(h)
	print("[ochre-walk] plan: %d solid things, tightest gap %.2f m (%s), %d pairs under %.1f m, %d on a road, %d in water or on a shore, %d on a base's pad" % [
		int(audit["solids"]), float(audit["gap"]), str(audit["gap_what"]), int(audit["tight"]), MIN_GAP_M, int(audit["on_road"]), int(audit["wet"]), int(audit["on_pad"])])
	if int(audit["tight"]) + int(audit["on_road"]) + int(audit["wet"]) + int(audit["on_pad"]) > 0:
		fails += 1
	var spots: Array = []
	for what: String in ["camp", "drill", "conveyor", "camp", "machine", "camp", "curio", "culvert", "machine", "pylon", "camp", "machine", "drill", "camp", "conveyor", "machine"]:
		for pl: Array in h.places(what, h.hub_dirs[0]):
			var far: bool = true
			for s: Array in spots:
				if (s[0] as Vector3).angle_to(pl[0]) * terrain.R < 120.0:
					far = false
			if far:
				spots.append(pl)
				break
	spots = spots.slice(0, int(DevHooks.get_f("ochre-land-walk-spots", 12.0)))
	for s2: Array in spots:
		var d: Vector3 = s2[0]
		var tr_: TargetReach = TargetReach.for_field(field)
		var stand: Vector3 = tr_.open_spot(d * terrain.R) if tr_ else terrain.ground(d)
		p.call("place_on_sphere", stand + stand.normalized() * 0.3, p.call("forward"))
		p.set("velocity", Vector3.ZERO)
		await tree.create_timer(6.0).timeout
		for k2: int in 1200:
			if h.is_settled():
				break
			await tree.process_frame
		h.refresh_colliders(p.global_position)
		for k3: int in 3:
			await tree.physics_frame
		var t0: int = Time.get_ticks_msec()
		var r: Dictionary = run(h, terrain, field, stand)
		var loc: Vector2 = h.site_m(stand.normalized())
		var pk: PackedStringArray = []
		for e: Array in (r["pockets"] as Array).slice(0, 4):
			pk.append("%d m2@(%.0f,%.0f)" % [int(e[0]), (e[1] as Vector2).x, (e[1] as Vector2).y])
		print("[ochre-walk] %s (%.0f, %.0f): %d m2 free, %d m2 reached, %d m2 under things, shut %s, pockets %d%s, junk %d pieces / %d unreachable%s, wrecks %d / %d against things%s (%d ms) %s" % [
			str(s2[2]), loc.x, loc.y, int(r["free_m2"]), int(r["reached_m2"]), int(r["solid_m2"]), "none" if (r["shut"] as PackedStringArray).is_empty() else ",".join(r["shut"]),
			(r["pockets"] as Array).size(), "" if pk.is_empty() else " (" + ", ".join(pk) + ")", int(r["pieces"]), int(r["bad_pieces"]),
			"" if (r["bad_at"] as Array).is_empty() else " at " + str(r["bad_at"]), int(r["wrecks"]), (r["bad_wrecks"] as Array).size(),
			"" if (r["bad_wrecks"] as Array).is_empty() else " " + str((r["bad_wrecks"] as Array).slice(0, 4)), Time.get_ticks_msec() - t0, "ok" if r["pass"] else "FAIL"])
		fails += 0 if r["pass"] else 1
	if spots.is_empty():
		print("[ochre-walk] FAIL: no places")
		fails += 1
	print("[ochre-walk] %s" % ("PASS" if fails == 0 else "FAIL"))
	tree.quit(0 if fails == 0 else 1)


## Every solid thing of the plan against its neighbours, the roads, the water and the pads.
static func audit_plan(h: OchreHinter) -> Dictionary:
	var out: Dictionary = {"solids": 0, "gap": INF, "gap_what": "-", "tight": 0, "on_road": 0, "wet": 0, "on_pad": 0}
	var grid: SphereGrid = h.grid
	for c: int in h.solid_cells():
		var mine: Array = h.solids(c)
		out["solids"] = int(out["solids"]) + mine.size()
		for a: Array in mine:
			var axf: Transform3D = a[1]
			var dir: Vector3 = axf.origin.normalized()
			if str(a[0]) != "sign":
				if h._is_shore(grid.cell_at(dir)):
					out["wet"] = int(out["wet"]) + 1
				if h._pad_gap(dir) < 0.0:
					out["on_pad"] = int(out["on_pad"]) + 1
			var asz: Vector2 = a[2]
			for o: int in grid.cells_around(c, 2):
				var pts: Variant = h._pts_by_cell.get(o)
				if pts != null and str(a[0]) != "sign":
					for q: Vector3 in pts:
						var w: Vector3 = q * axf.origin.length() - axf.origin
						if absf(w.dot(axf.basis.x.normalized())) < asz.x * 0.5 + 1.8 and absf(w.dot(axf.basis.z.normalized())) < asz.y * 0.5 + 1.8:
							out["on_road"] = int(out["on_road"]) + 1
							break
				if o < c:
					continue
				for b: Array in h.solids(o):
					if o == c and (b[1] as Transform3D).origin.x <= axf.origin.x:
						continue  # each pair once
					var gap: float = Hinterland.rect_gap(axf, asz, b[1], b[2])
					if str(a[0]).begins_with("conveyor") and str(b[0]).begins_with("conveyor") and gap < 0.6:
						continue  # two lengths of one conveyor, end to end
					if gap < float(out["gap"]):
						out["gap"] = gap
						out["gap_what"] = "%s / %s" % [str(a[0]), str(b[0])]
					if gap < MIN_GAP_M:
						out["tight"] = int(out["tight"]) + 1
	return out


static func run(h: Node3D, terrain: SphereTerrain, field: SphereField, centre: Vector3, half_m: float = HALF_M) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = h.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = BOX - Vector3(0.06, 0.06, 0.06)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = PhysLayers.SOLID
	var n: int = int(half_m * 2.0 / STEP) + 1
	var c_dir: Vector3 = centre.normalized()
	var fr: Basis = SphereGrid.frame(c_dir)
	var R: float = terrain.R
	var state := PackedByteArray()  # 0 outside the disc or water, 1 free, 2 blocked (solid), 3 steep
	state.resize(n * n)
	var hgt := PackedFloat32Array()
	hgt.resize(n * n)
	var solid_n: int = 0
	for iz: int in n:
		for ix: int in n:
			var lx: float = ix * STEP - half_m
			var lz: float = iz * STEP - half_m
			if lx * lx + lz * lz > half_m * half_m:
				continue
			var up: Vector3 = (c_dir * R + fr.x * lx + fr.z * lz).normalized()
			var cell: int = field.grid.cell_at(up)
			if cell < 0 or field.is_water(cell):
				continue
			hgt[iz * n + ix] = terrain.height(up)
			q.transform = Transform3D(SphereGrid.frame(up), terrain.ground(up) + up * BOX_Y)
			var ok: bool = true
			for hit: Dictionary in space.intersect_shape(q, 8):
				var co: Object = hit.get("collider")
				if co is Node and h.is_ancestor_of(co as Node):
					ok = false
					break
			state[iz * n + ix] = 1 if ok else 2
			solid_n += 0 if ok else 1
	var m: int = int(1.0 / STEP)
	for iz2: int in n:
		for ix2: int in n:
			var i: int = iz2 * n + ix2
			if state[i] != 1:
				continue
			for d: Vector2i in [Vector2i(m, 0), Vector2i(-m, 0), Vector2i(0, m), Vector2i(0, -m)]:
				var nx: int = ix2 + d.x
				var nz: int = iz2 + d.y
				if nx < 0 or nz < 0 or nx >= n or nz >= n or state[nz * n + nx] == 0:
					continue
				if absf(hgt[nz * n + nx] - hgt[i]) > MAX_RISE:
					state[i] = 3
					break
	var free_n: int = 0
	var s0: int = -1
	var best: float = INF
	for i3: int in n * n:
		if state[i3] != 1:
			continue
		free_n += 1
		var v := Vector2((i3 % n) * STEP - half_m, floori(float(i3) / n) * STEP - half_m)
		if v.length_squared() < best:
			best = v.length_squared()
			s0 = i3
	var out: Dictionary = {"start_free": s0 >= 0, "solid_m2": solid_n * STEP * STEP}
	var seen := PackedByteArray()
	seen.resize(n * n)
	var reached: int = 0
	if s0 >= 0:
		reached = _flood(state, seen, n, s0, Vector2.ZERO)[0]
	var pockets: Array = []
	var mark := seen.duplicate()
	var ok_map := seen.duplicate()
	for i4: int in n * n:
		if state[i4] != 1 or mark[i4] == 1:
			continue
		var res: Array = _flood(state, mark, n, i4, Vector2(-half_m, -half_m))
		var area: float = int(res[0]) * STEP * STEP
		if bool(res[2]):
			_flood(state, ok_map, n, i4, Vector2.ZERO)
		if area >= POCKET_M2 and not bool(res[2]):
			pockets.append([area, res[1]])
	pockets.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	# The same ground with every solid thing taken away: a side that stays out of reach even then lies
	# across a lake or behind a slope, which is the land's doing and not a prop in the way.
	var bare := state.duplicate()
	for i6: int in n * n:
		if bare[i6] == 2:
			bare[i6] = 1
	var bare_seen := PackedByteArray()
	bare_seen.resize(n * n)
	if s0 >= 0:
		_flood(bare, bare_seen, n, s0, Vector2.ZERO)
	var has_rim: Array[bool] = []
	var got_rim: Array[bool] = []
	has_rim.resize(8)
	got_rim.resize(8)
	for i5: int in n * n:
		if state[i5] != 1:
			continue
		var lx2: float = (i5 % n) * STEP - half_m
		var lz2: float = floori(float(i5) / n) * STEP - half_m
		if Vector2(lx2, lz2).length() < half_m - 8.0:
			continue
		var sec: int = posmod(roundi(atan2(lz2, lx2) / (TAU / 8.0)), 8)
		if bare_seen[i5] == 1:
			has_rim[sec] = true
		if seen[i5] == 1:
			got_rim[sec] = true
	var shut: PackedStringArray = []
	var names: PackedStringArray = ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
	for k: int in 8:
		if has_rim[k] and not got_rim[k]:
			shut.append(names[k])
	var pieces: int = 0
	var bad_pieces: int = 0
	var bad_at: Array = []
	for c: int in field.grid.cells_within(c_dir, half_m):
		if field.materialized[c] == 0:
			continue
		for pid: int in field.pieces_in(c):
			var rel: Vector3 = field.piece_xf[pid].origin - c_dir * R
			var lp := Vector2(rel.dot(fr.x), rel.dot(fr.z))
			var ix3: int = int(round((lp.x + half_m) / STEP))
			var iz3: int = int(round((lp.y + half_m) / STEP))
			if ix3 < 0 or iz3 < 0 or ix3 >= n or iz3 >= n or state[iz3 * n + ix3] == 0 or lp.length() > half_m - 2.0:
				continue
			pieces += 1
			var ok3: bool = false
			for dz: int in range(-2, 3):
				for dx: int in range(-2, 3):
					var jx: int = ix3 + dx
					var jz: int = iz3 + dz
					if jx >= 0 and jz >= 0 and jx < n and jz < n and ok_map[jz * n + jx] == 1:
						ok3 = true
			if not ok3:
				bad_pieces += 1
				if bad_at.size() < 6:
					bad_at.append(lp.snappedf(0.1))
	# Big junk wrecks (the field's landmarks: cars, barriers, tanks) against the land's solid things.
	var wrecks: int = 0
	var bad_wrecks: Array = []
	if h is OchreHinter:
		var land: OchreHinter = h
		for lm: Dictionary in field.landmarks:
			if bool(lm.get("gone", false)) or (lm["pos"] as Vector3).normalized().angle_to(c_dir) * R > half_m:
				continue
			wrecks += 1
			var model: String = str(lm["model"])
			var bb: AABB = AssetLib.model_aabb(model) if AssetLib.has_model(model) else AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
			var lxf: Transform3D = lm.get("stand", Transform3D(lm["basis"], lm["pos"]))
			lxf.origin = lxf * Vector3(bb.get_center().x, 0.0, bb.get_center().z)
			for c2: int in field.grid.cells_around(int(lm["hex"]), 2):
				for sol: Array in land.solids(c2):
					var gap: float = Hinterland.rect_gap(lxf, Vector2(bb.size.x, bb.size.z), sol[1], sol[2])
					if gap < WRECK_GAP_M:
						bad_wrecks.append("%s %.1f m from %s" % [model, gap, str(sol[0])])
	out["wrecks"] = wrecks
	out["bad_wrecks"] = bad_wrecks
	out["free_m2"] = free_n * STEP * STEP
	out["reached_m2"] = reached * STEP * STEP
	out["pockets"] = pockets
	out["shut"] = shut
	out["pieces"] = pieces
	out["bad_pieces"] = bad_pieces
	out["bad_at"] = bad_at
	var big: Array = pockets.filter(func(pk: Array) -> bool: return float(pk[0]) >= BIG_POCKET_M2)
	out["pass"] = bool(out["start_free"]) and shut.is_empty() and big.is_empty() and bad_pieces == 0 and bad_wrecks.is_empty()
	return out


## Flood from cell s over free cells, marking `seen`. Returns [cells, mean local point (plus
## `origin`), whether it touched the disc's rim or water].
static func _flood(state: PackedByteArray, seen: PackedByteArray, n: int, s: int, origin: Vector2) -> Array:
	var stack := PackedInt32Array([s])
	seen[s] = 1
	var cnt: int = 0
	var sum := Vector2.ZERO
	var rim: bool = false
	while not stack.is_empty():
		var c: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		cnt += 1
		var cx: int = c % n
		var cz: int = floori(float(c) / n)
		sum += Vector2(cx * STEP, cz * STEP)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + d.x
			var nz: int = cz + d.y
			if nx < 0 or nz < 0 or nx >= n or nz >= n:
				rim = true
				continue
			var j: int = nz * n + nx
			if state[j] == 0:
				rim = true
			elif seen[j] == 0 and state[j] == 1:
				seen[j] = 1
				stack.append(j)
	return [cnt, sum / maxi(cnt, 1) + origin, rim]
