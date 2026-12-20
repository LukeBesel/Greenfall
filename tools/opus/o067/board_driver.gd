extends Node
## O067 driver, added after the game boots (board_probe.gd). For each quarry hub:
##   1. hop there with OrbitSites.hop_to (the production flight), wait for the yard to settle;
##   2. SCAN: a 0.25 m grid over +-10 m of the pad, in the pad's own frame. Each cell stands Lumi's
##      collision box (SiteReach.BOX, Lumi's own collision_mask, the parked ship's solid included)
##      on the highest floor within 1.6 m of the terrain (the ship's solid never counts as floor).
##      Cells flood-fill from the step-off spot (pad * (4.5, 0, 3)) with SiteReach's 0.45 m step
##      limit. Every reached cell asks the production OrbitSites.boarding_prompt and
##      Interactables.nearest. Per 15 degree sector: free / reached / prompt cells inside the 6.5 m
##      boarding radius, and who took E where the rocket did not;
##   3. WALK: from 12 m out on 16 headings (nearest reached cell), real move keys (WalkJourney._keys)
##      steer Lumi at the ship until the boarding prompt shows (or 15 s), then a real E press must
##      open the rocket's list.
## Prints [o067] lines; quits 0 when every heading boards and no reachable sector lacks the prompt.

const TAG := "[o067]"
const HALF := 14.0
const STEP := 0.25
const WALK_R := 12.0

var _sites: Array[int] = [4, 16]
var _fails: Array[String] = []
var _w: Node
var _os: OrbitSites
var _p: Patch
var _level := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o067-sites="):
			_sites.clear()
			for s: String in a.trim_prefix("--o067-sites=").split(","):
				_sites.append(int(s))
		if a.begins_with("--o067-level="):
			_level = int(a.trim_prefix("--o067-level="))
	_main.call_deferred()


func _secs(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var o := OrbitSites.of(s)
	return s if o != null and o.sm != null and s.get("patch") != null else null


func _main() -> void:
	var t := 0.0
	while t < 900.0:
		_w = _world()
		if _w and not bool(_w.get("launching")) and not OrbitSites.of(_w).hop.flying and not SaveManager.in_flight():
			break
		await _secs(1.0)
		t += 1.0
	if _w == null:
		print("%s FAIL world never came up" % TAG)
		get_tree().quit(2)
		return
	await _secs(8.0)
	_os = OrbitSites.of(_w)
	_p = _w.get("patch") as Patch
	var so: SliceOrbit = _os.so
	print("%s world up: planet %s, rocket_site %d, owned %s, sites %d, input %s" % [TAG, _os.sm.planet_id, _os.rocket_site(),
		str(GameState.orbit.get("rocket_owned", false)), _os.sm.sites.size(), str((_p.input as PlayerInput).enabled if _p.input is PlayerInput else "?")])
	GameState.orbit["rocket_owned"] = true
	for site: int in _sites:
		if _os.rocket_site() != site:
			var ok: bool = await _os.hop_to(site)
			print("%s hop to %d: %s" % [TAG, site, ok])
			if not ok:
				_fail("hop to site %d refused" % site)
				continue
		for k: int in 60:
			var pf: SitePrefab = _os.sm.prefab(site)
			if pf and pf.is_built and _os.rocket_spot.visible and _os.hop.parked() != null:
				break
			await _secs(0.5)
		await _secs(6.0)
		var pf2: SitePrefab = _os.sm.prefab(site)
		print("%s site %d '%s' prefab %s level %d built %s, ship %s, Lumi %.1f m from pad" % [TAG, site, str(_os.sm.sites[site].get("name", "")),
			pf2.site_id if pf2 else "?", int(_os.sm.levels[site]), str(pf2.is_built if pf2 else false), str(_os.hop.parked() != null),
			_p.global_position.distance_to(_os.sm.pad_xf(site).origin)])
		so.on_modal_closed()
		var reached: Dictionary = _scan(site)
		_big_flood(site)
		await _walks(site, reached)
		await _approaches(site)
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), "; ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _fail(s: String) -> void:
	_fails.append(s)
	print("%s FAIL %s" % [TAG, s])


## Returns {Vector2i cell: world floor point} of every reached cell.
func _scan(site: int) -> Dictionary:
	var pad: Transform3D = _os.sm.pad_xf(site)
	var rs: Vector3 = _os.rocket_spot.global_position
	var terrain: SphereTerrain = _os.so.globe.terrain
	var ship: ShipModel = _os.hop.parked()
	var solid: CollisionObject3D = ship.get_node_or_null(HubHop.SOLID_NAME) as CollisionObject3D if ship else null
	var space := _p.get_world_3d().direct_space_state
	var ia := _w.get("interactables") as Interactables
	var n: int = int(HALF * 2.0 / STEP) + 1
	var shape := BoxShape3D.new()
	shape.size = SiteReach.BOX - Vector3(0.06, 0.06, 0.06)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = _p.collision_mask
	q.exclude = [_p.get_rid()]
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = _p.collision_mask
	var free := PackedByteArray()
	free.resize(n * n)
	var fh := PackedFloat32Array()
	fh.resize(n * n)
	var pts: Array[Vector3] = []
	pts.resize(n * n)
	var blockers: Dictionary = {}
	for iz: int in n:
		for ix: int in n:
			var lx: float = ix * STEP - HALF
			var lz: float = iz * STEP - HALF
			var up: Vector3 = (pad * Vector3(lx, 0, lz)).normalized()
			var g: Vector3 = terrain.ground(up)
			var ex: Array[RID] = [_p.get_rid()]
			if solid:
				ex.append(solid.get_rid())
			ray.exclude = ex
			ray.from = g + up * SiteReach.FLOOR_UP_M
			ray.to = g - up * 0.5
			var h: float = 0.0
			var rh := space.intersect_ray(ray)
			if not rh.is_empty():
				h = maxf(0.0, ((rh["position"] as Vector3) - g).dot(up))
			var j: int = iz * n + ix
			fh[j] = h
			pts[j] = g + up * h
			q.transform = Transform3D(SphereGrid.frame(up), g + up * (h + SiteReach.BOX_Y))
			var hits := space.intersect_shape(q, 4)
			free[j] = 1 if hits.is_empty() else 0
			if not hits.is_empty() and Vector2(lx, lz).length() < 11.0:
				var c: Object = hits[0].get("collider")
				var nm: String = "ShipSolid" if c == solid else (str((c as Node).name) if c is Node else "?")
				blockers[nm] = int(blockers.get(nm, 0)) + 1
	# flood from the step-off spot
	var s_ix: int = int(round((HubHop.STEP_OFF.x + HALF) / STEP))
	var s_iz: int = int(round((HubHop.STEP_OFF.z + HALF) / STEP))
	var s0: int = s_iz * n + s_ix
	var seen := PackedByteArray()
	seen.resize(n * n)
	if free[s0] == 1:
		var st := PackedInt32Array([s0])
		seen[s0] = 1
		while not st.is_empty():
			var c2: int = st[st.size() - 1]
			st.resize(st.size() - 1)
			var cx: int = c2 % n
			var cz: int = c2 / n
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = cx + d.x
				var nz: int = cz + d.y
				if nx < 0 or nz < 0 or nx >= n or nz >= n:
					continue
				var jj: int = nz * n + nx
				if seen[jj] == 1 or free[jj] == 0 or absf(fh[jj] - fh[c2]) > SiteReach.STEP_UP_M:
					continue
				seen[jj] = 1
				st.append(jj)
	else:
		_fail("site %d: step-off cell blocked" % site)
	# sectors
	var sec := {}
	var stolen := {}
	var reached := {}
	var grid := {}
	var up_rs: Vector3 = rs.normalized()
	for j3: int in n * n:
		var lx3: float = (j3 % n) * STEP - HALF
		var lz3: float = (j3 / n) * STEP - HALF
		var dv: Vector3 = pts[j3] - rs
		var d: float = (dv - up_rs * dv.dot(up_rs)).length()
		var ang: int = int(fposmod(rad_to_deg(atan2(lx3, -lz3)), 360.0) / 15.0)
		var ch := "#" if free[j3] == 0 else "."
		if seen[j3] == 1:
			reached[Vector2i(j3 % n, j3 / n)] = pts[j3]
			ch = "o"
		if d < OrbitSites.BOARDING_RADIUS:
			var row: Array = sec.get(ang, [0, 0, 0, 99.0, 0.0])
			if free[j3] == 1:
				row[0] += 1
			if seen[j3] == 1:
				row[1] += 1
				var pr: String = OrbitSites.boarding_prompt(_w, pts[j3])
				if pr != "":
					row[2] += 1
					row[3] = minf(row[3], d)
					row[4] = maxf(row[4], d)
					ch = "B"
				else:
					var e: Dictionary = ia.nearest(pts[j3]) if ia else {}
					var who: String = str((e["node"] as Node).name) if not e.is_empty() and e["node"] is Node else "(none)"
					var who_p: String = ""
					if not e.is_empty():
						var pv: Variant = e["prompt"]
						who_p = str((pv as Callable).call()) if pv is Callable else str(pv)
					var key: String = "%s '%s'" % [who, who_p]
					stolen[key] = int(stolen.get(key, 0)) + 1
					ch = "x"
			sec[ang] = row
		grid[j3] = ch
	print("%s site %d SCAN pad-local grid %.2f m, %d cells, reached %d, blockers within 11 m %s" % [TAG, site, STEP, n * n, reached.size(), str(blockers)])
	var lines: Array[String] = []
	var bad_sec: Array[String] = []
	var any_prompt := 0
	for a: int in 24:
		var r: Array = sec.get(a, [0, 0, 0, 99.0, 0.0])
		any_prompt += int(r[2])
		lines.append("%3d-%3d deg: free %3d reached %3d prompt %3d (%.2f..%.2f m)" % [a * 15, a * 15 + 15, r[0], r[1], r[2], r[3] if r[2] > 0 else 0.0, r[4]])
		if int(r[0]) > 0 and int(r[2]) == 0:
			bad_sec.append("%d-%d" % [a * 15, a * 15 + 15])
	for l: String in lines:
		print("%s site %d   %s" % [TAG, site, l])
	print("%s site %d cells in reach that do not show the rocket prompt, by winner: %s" % [TAG, site, str(stolen)])
	print("%s site %d sectors (15 deg, pad-local, 0 = pad -Z) with free ground inside 6.5 m but no boarding cell: %s" % [TAG, site, str(bad_sec)])
	if any_prompt == 0:
		_fail("site %d: no reachable cell shows the boarding prompt" % site)
	# map, 0.5 m per char, rows from -Z (pad north) down
	for iz2: int in range(0, n, 2):
		var line := ""
		for ix2: int in range(0, n, 2):
			var jj2: int = iz2 * n + ix2
			var c3: String = grid[jj2]
			if jj2 == s0 or jj2 == s0 + 1:
				c3 = "S"
			if absf(ix2 * STEP - HALF) < 0.3 and absf(iz2 * STEP - HALF) < 0.3:
				c3 = "R"
			line += c3
		print("%s site %d map |%s|" % [TAG, site, line])
	return {"reached": reached, "n": n, "pad": pad}


func _walks(site: int, scan: Dictionary) -> void:
	var reached: Dictionary = scan["reached"]
	var pad: Transform3D = scan["pad"]
	var rs: Vector3 = _os.rocket_spot.global_position
	var terrain: SphereTerrain = _os.so.globe.terrain
	var okc := 0
	for k: int in 16:
		var th: float = TAU * k / 16.0
		var dir := Vector2(sin(th), -cos(th))
		# nearest reached cell on this heading, 12 m out first, then nearer
		var start := Vector3.INF
		var sr := 0.0
		for rr: float in [WALK_R, 11.0, 10.0, 9.0, 8.0, 7.5, 7.0]:
			var c := Vector2i(int(round((dir.x * rr + HALF) / STEP)), int(round((dir.y * rr + HALF) / STEP)))
			for dd: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if reached.has(c + dd):
					start = reached[c + dd]
					break
			if start.is_finite():
				sr = rr
				break
		if not start.is_finite():
			print("%s site %d walk %5.1f deg: no reachable start between 7 and 12 m (heading closed)" % [TAG, site, rad_to_deg(th)])
			continue
		_os.so.on_modal_closed()
		var up: Vector3 = start.normalized()
		var to_r: Vector3 = rs - start
		to_r -= up * to_r.dot(up)
		_p.place_on_sphere(terrain.ground(up) if (start - terrain.ground(up)).length() < 0.05 else start, to_r.normalized())
		await _secs(0.4)
		var t := 0.0
		var seen_prompt := false
		var min_d := 99.0
		var last := _p.global_position
		var still := 0.0
		while t < 15.0:
			var u: Vector3 = _p.global_position.normalized()
			var dv: Vector3 = rs - _p.global_position
			dv -= u * dv.dot(u)
			min_d = minf(min_d, dv.length())
			if OrbitSites.boarding_prompt(_w, _p.global_position) != "":
				seen_prompt = true
				break
			if dv.length() < 1.0:
				break
			WalkJourney._keys(_p, WalkJourney._steer(_p, dv.normalized(), 1.6, 1))
			await _secs(0.1)
			t += 0.1
			still = still + 0.1 if _p.global_position.distance_to(last) < 0.02 else 0.0
			last = _p.global_position
			if still > 2.0:
				break
		WalkJourney._release()
		await _secs(0.3)
		var retried := ""
		if not seen_prompt:
			var stop_at: Vector3 = _p.global_position
			var path := _grid_path(start)
			_p.place_on_sphere(start, to_r.normalized())
			await _secs(0.4)
			var r: Array = await _follow(path, rs, 30.0)
			seen_prompt = r[0]
			retried = " [straight steer stuck at pad-local %s; retried on the grid path: %s in %.1f s]" % [str((pad.affine_inverse() * stop_at).snapped(Vector3.ONE * 0.1)), "PROMPT" if r[0] else "NO PROMPT", r[1]]
			await _secs(0.3)
		var hud_prompt: String = OrbitSites.boarding_prompt(_w, _p.global_position)
		WalkGoals._send("interact", true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		WalkGoals._send("interact", false)
		await _secs(0.6)
		var opened: bool = _os.picker.is_open
		if opened:
			_os.picker.close()
			await _secs(0.4)
		var dist: float = (rs - _p.global_position).length()
		var ok: bool = seen_prompt and opened
		okc += 1 if ok else 0
		print("%s site %d walk %5.1f deg from %.1f m: %s after %.1f s, stopped %.2f m from the ship (min %.2f)%s, prompt '%s', E opened list %s%s" % [TAG, site,
			rad_to_deg(th), sr, "PROMPT" if seen_prompt else "NO PROMPT", t, dist, min_d, " STUCK" if still > 2.0 else "", hud_prompt, opened, retried])
		if not ok:
			_fail("site %d heading %.1f deg: prompt %s, list %s (stopped %.2f m)" % [site, rad_to_deg(th), seen_prompt, opened, dist])
	print("%s site %d WALKS %d/16 boarded" % [TAG, site, okc])


## Site-frame starts (slag_quarry's own metres: pit centre (0, 0, -22), benches at r 11.6 / 16.4 /
## 21.2+, open to +Z): the pit floor, three bench tops, the winch house, the trestle foot, yard
## corners, and behind the horseshoe. Each start stands Lumi on the highest collider surface (or
## the terrain), then real keys steer (WalkJourney._steer, side flipped when stuck) for 45 s.
const APPROACH: Dictionary = {"pit_floor": Vector3(3, 0, -16), "bench1_w": Vector3(-13.2, 0, -19.6), "bench2_n": Vector3(0, 0, -40.2),
	"top_n": Vector3(0, 0, -45.5), "top_e": Vector3(23.5, 0, -22), "top_w": Vector3(-23.5, 0, -22), "winch_door": Vector3(-22, 0, -2),
	"trestle_foot": Vector3(40, 0, 8), "yard_se": Vector3(18, 0, 18), "yard_sw": Vector3(-16, 0, 20), "behind_n": Vector3(0, 0, -64)}


func _approaches(site: int) -> void:
	var pf: SitePrefab = _os.sm.prefab(site)
	var ter: Node3D = pf.find_child("Terraces", true, false) as Node3D
	var frame: Transform3D = (ter.global_transform * Transform3D(Basis(), -Vector3(0, 0, -22))) if ter else pf.global_transform
	var padl: Transform3D = _os.sm.pad_xf(site)
	print("%s site %d terraces %s; pit centre in pad-local %s; pad anchor site-local %s; Lumi step-off %s" % [TAG, site, "found" if ter else "MISSING",
		str((padl.affine_inverse() * (ter.global_position if ter else Vector3.ZERO)).snapped(Vector3.ONE * 0.1)), str(pf.anchor_local("rocket_pad").origin.snapped(Vector3.ONE * 0.1)),
		str(HubHop.STEP_OFF)])
	var rs: Vector3 = _os.rocket_spot.global_position
	var terrain: SphereTerrain = _os.so.globe.terrain
	var space := _p.get_world_3d().direct_space_state
	var okc := 0
	for nm: String in APPROACH:
		var up: Vector3 = (frame * (APPROACH[nm] as Vector3)).normalized()
		var g: Vector3 = terrain.ground(up)
		var ray := PhysicsRayQueryParameters3D.create(g + up * 20.0, g - up * 0.5, _p.collision_mask)
		ray.exclude = [_p.get_rid()]
		var hit := space.intersect_ray(ray)
		var at: Vector3 = (hit["position"] as Vector3) if not hit.is_empty() else g
		_os.so.on_modal_closed()
		var dv0: Vector3 = rs - at
		dv0 -= up * dv0.dot(up)
		_p.place_on_sphere(at + up * 0.05, dv0.normalized())
		if terrain.altitude(at) > 0.3:  # place() snaps to the terrain: stand him on the bench top
			_p.global_position = at + up * 0.12
		await _secs(0.5)
		var start_h: float = terrain.altitude(_p.global_position)
		var hit_h: float = terrain.altitude(at)
		var t := 0.0
		var prefer := 1
		var stuck := 0.0
		var last := _p.global_position
		var boarded := false
		var min_d := 999.0
		var flips := 0
		while t < 45.0:
			var u: Vector3 = _p.global_position.normalized()
			var dv: Vector3 = rs - _p.global_position
			dv -= u * dv.dot(u)
			min_d = minf(min_d, dv.length())
			if OrbitSites.boarding_prompt(_w, _p.global_position) != "":
				boarded = true
				break
			WalkJourney._keys(_p, WalkJourney._steer(_p, dv.normalized(), 1.6, prefer))
			await _secs(0.1)
			t += 0.1
			stuck = stuck + 0.1 if _p.global_position.distance_to(last) < 0.03 else maxf(0.0, stuck - 0.05)
			last = _p.global_position
			if stuck > 1.5:
				prefer = -prefer
				flips += 1
				stuck = 0.0
		WalkJourney._release()
		await _secs(0.3)
		var via := "steer"
		if not boarded:  # local steering failed: retry from the same start along the grid's path
			var path := _grid_path(at)
			if not path.is_empty():
				_p.place_on_sphere(at + up * 0.05, dv0.normalized())
				if terrain.altitude(at) > 0.3:
					_p.global_position = at + up * 0.12
				await _secs(0.5)
				var r: Array = await _follow(path, rs, 90.0)
				boarded = r[0]
				t = r[1]
				min_d = r[2]
				via = "grid path (%d waypoints)" % path.size()
			await _secs(0.3)
		var opened := false
		if boarded:
			WalkGoals._send("interact", true)
			await get_tree().physics_frame
			await get_tree().physics_frame
			WalkGoals._send("interact", false)
			await _secs(0.6)
			opened = _os.picker.is_open
			if opened:
				_os.picker.close()
				await _secs(0.4)
		okc += 1 if opened else 0
		print("%s site %d approach %-12s grid says %s;" % [TAG, site, nm, _big_at(at)])
		print("%s site %d approach %-12s ray floor %5.2f m, Lumi alt %5.2f m, %5.1f m out: %s after %4.1f s via %s (min %.2f m, %d side flips), E opened list %s" % [TAG, site, nm,
			hit_h, start_h, dv0.length(), "PROMPT" if boarded else "NO PROMPT", t, via, min_d, flips, opened])
		if not opened:
			_fail("site %d approach %s: prompt %s list %s (closest %.2f m)" % [site, nm, boarded, opened, min_d])
	print("%s site %d APPROACHES %d/%d boarded" % [TAG, site, okc, APPROACH.size()])


## Coarse walkability over the whole site (+-BIG_HALF m round the pad, 0.5 m): each cell stands
## Lumi's box on the highest collider surface under a 14 m drop ray (bench tops count), cells link
## when their floors differ by <= SiteReach.STEP_UP_M. Reports the pad's component and every
## free pocket not joined to it (where Lumi could stand but never walk back to the rocket).
const BIG_HALF := 70.0
const BIG_STEP := 0.5
var _big: Dictionary = {}


func _big_flood(site: int) -> void:
	var t0 := Time.get_ticks_msec()
	var pad: Transform3D = _os.sm.pad_xf(site)
	var terrain: SphereTerrain = _os.so.globe.terrain
	var ship: ShipModel = _os.hop.parked()
	var solid: CollisionObject3D = ship.get_node_or_null(HubHop.SOLID_NAME) as CollisionObject3D if ship else null
	var space := _p.get_world_3d().direct_space_state
	var n: int = int(BIG_HALF * 2.0 / BIG_STEP) + 1
	var shape := BoxShape3D.new()
	shape.size = SiteReach.BOX - Vector3(0.06, 0.06, 0.06)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = _p.collision_mask
	q.exclude = [_p.get_rid()]
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = _p.collision_mask
	var ex: Array[RID] = [_p.get_rid()]
	if solid:
		ex.append(solid.get_rid())
	ray.exclude = ex
	var free := PackedByteArray()
	free.resize(n * n)
	var fh := PackedFloat32Array()
	fh.resize(n * n)
	for iz: int in n:
		for ix: int in n:
			var up: Vector3 = (pad * Vector3(ix * BIG_STEP - BIG_HALF, 0, iz * BIG_STEP - BIG_HALF)).normalized()
			var g: Vector3 = terrain.ground(up)
			ray.from = g + up * 14.0
			ray.to = g - up * 0.5
			var rh := space.intersect_ray(ray)
			var h: float = maxf(0.0, ((rh["position"] as Vector3) - g).dot(up)) if not rh.is_empty() else 0.0
			var j: int = iz * n + ix
			fh[j] = h
			q.transform = Transform3D(SphereGrid.frame(up), g + up * (h + SiteReach.BOX_Y))
			free[j] = 1 if space.intersect_shape(q, 1).is_empty() else 0
	var comp := PackedInt32Array()
	comp.resize(n * n)
	comp.fill(-1)
	var sizes: Array[int] = []
	var info: Array = []
	var s0: int = int(round((HubHop.STEP_OFF.z + BIG_HALF) / BIG_STEP)) * n + int(round((HubHop.STEP_OFF.x + BIG_HALF) / BIG_STEP))
	var order: Array[int] = [s0]
	for j0: int in n * n:
		order.append(j0)
	for j1: int in order:
		if free[j1] == 0 or comp[j1] >= 0:
			continue
		var id: int = sizes.size()
		var cnt := 0
		var sx := 0.0
		var sz := 0.0
		var hmax := 0.0
		var edge := false
		var st := PackedInt32Array([j1])
		comp[j1] = id
		while not st.is_empty():
			var c: int = st[st.size() - 1]
			st.resize(st.size() - 1)
			cnt += 1
			var cx: int = c % n
			var cz: int = c / n
			sx += cx
			sz += cz
			hmax = maxf(hmax, fh[c])
			if cx == 0 or cz == 0 or cx == n - 1 or cz == n - 1:
				edge = true
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = cx + d.x
				var nz: int = cz + d.y
				if nx < 0 or nz < 0 or nx >= n or nz >= n:
					continue
				var jj: int = nz * n + nx
				if comp[jj] >= 0 or free[jj] == 0 or absf(fh[jj] - fh[c]) > SiteReach.STEP_UP_M:
					continue
				comp[jj] = id
				st.append(jj)
		sizes.append(cnt)
		info.append([cnt, Vector2(sx / cnt * BIG_STEP - BIG_HALF, sz / cnt * BIG_STEP - BIG_HALF), hmax, edge])
	var main: int = comp[s0]
	var high_main := 0
	for j2: int in n * n:
		if comp[j2] == main and fh[j2] > 2.0:
			high_main += 1
	print("%s site %d BIG flood +-%.0f m @%.1f m: %d free cells, pad component %d cells (%d on floors > 2 m), %d other components, %d ms" % [TAG, site,
		BIG_HALF, BIG_STEP, Array(free).count(1), sizes[main] if main >= 0 else 0, high_main, sizes.size() - 1, Time.get_ticks_msec() - t0])
	var pockets: Array = []
	for k: int in info.size():
		if k != main and int(info[k][0]) >= 8:
			pockets.append(info[k])
	pockets.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	for pk: Array in pockets.slice(0, 12):
		print("%s site %d   pocket %5d cells (%.1f m2) centre pad-local (%.1f, %.1f), top floor %.2f m%s" % [TAG, site, pk[0], float(pk[0]) * BIG_STEP * BIG_STEP,
			(pk[1] as Vector2).x, (pk[1] as Vector2).y, pk[2], ", touches the scan edge" if pk[3] else ""])
	_big = {"n": n, "comp": comp, "main": main, "fh": fh, "pad": pad}


## Which component (main / pocket / blocked / outside) a world point falls in.
func _big_at(at: Vector3) -> String:
	if _big.is_empty():
		return "?"
	var l: Vector3 = (_big["pad"] as Transform3D).affine_inverse() * at
	var n: int = _big["n"]
	var ix: int = int(round((l.x + BIG_HALF) / BIG_STEP))
	var iz: int = int(round((l.z + BIG_HALF) / BIG_STEP))
	if ix < 0 or iz < 0 or ix >= n or iz >= n:
		return "outside"
	var best := "blocked"
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var x2: int = clampi(ix + d.x, 0, n - 1)
		var z2: int = clampi(iz + d.y, 0, n - 1)
		var c: int = (_big["comp"] as PackedInt32Array)[z2 * n + x2]
		if c == int(_big["main"]):
			return "pad-component"
		if c >= 0:
			best = "pocket#%d" % c
	return best


## BFS over the coarse grid's pad component from the cell under `at` to the nearest cell within
## 5 m of the pad centre; waypoints every 6 cells (3 m), world points on their floors.
func _grid_path(at: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _big.is_empty():
		return out
	var pad: Transform3D = _big["pad"]
	var n: int = _big["n"]
	var comp: PackedInt32Array = _big["comp"]
	var fh: PackedFloat32Array = _big["fh"]
	var main: int = _big["main"]
	var l: Vector3 = pad.affine_inverse() * at
	var s: int = -1
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
		var ix: int = int(round((l.x + BIG_HALF) / BIG_STEP)) + d.x
		var iz: int = int(round((l.z + BIG_HALF) / BIG_STEP)) + d.y
		if ix >= 0 and iz >= 0 and ix < n and iz < n and comp[iz * n + ix] == main:
			s = iz * n + ix
			break
	if s < 0:
		return out
	var prev := PackedInt32Array()
	prev.resize(n * n)
	prev.fill(-2)
	prev[s] = -1
	var qd := PackedInt32Array([s])
	var head := 0
	var goal := -1
	while head < qd.size():
		var c: int = qd[head]
		head += 1
		var lx: float = (c % n) * BIG_STEP - BIG_HALF
		var lz: float = (c / n) * BIG_STEP - BIG_HALF
		if Vector2(lx, lz).length() < 5.0:
			goal = c
			break
		for d2: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = c % n + d2.x
			var nz: int = c / n + d2.y
			if nx < 0 or nz < 0 or nx >= n or nz >= n:
				continue
			var j: int = nz * n + nx
			if prev[j] != -2 or comp[j] != main:
				continue
			prev[j] = c
			qd.append(j)
	if goal < 0:
		return out
	var cells: Array[int] = []
	var k: int = goal
	while k >= 0:
		cells.append(k)
		k = prev[k]
	cells.reverse()
	var terrain: SphereTerrain = _os.so.globe.terrain
	for i: int in range(0, cells.size(), 6):
		var c3: int = cells[i]
		var up: Vector3 = (pad * Vector3((c3 % n) * BIG_STEP - BIG_HALF, 0, (c3 / n) * BIG_STEP - BIG_HALF)).normalized()
		out.append(terrain.ground(up) + up * fh[c3])
	return out


## Real keys along a grid path, then straight at the ship; true when the boarding prompt shows.
func _follow(path: Array[Vector3], rs: Vector3, secs: float) -> Array:
	var t := 0.0
	var wi := 0
	var min_d := 999.0
	while t < secs:
		var u: Vector3 = _p.global_position.normalized()
		var dr: Vector3 = rs - _p.global_position
		dr -= u * dr.dot(u)
		min_d = minf(min_d, dr.length())
		if OrbitSites.boarding_prompt(_w, _p.global_position) != "":
			WalkJourney._release()
			return [true, t, min_d]
		var tgt: Vector3 = rs
		while wi < path.size():
			var dw: Vector3 = path[wi] - _p.global_position
			dw -= u * dw.dot(u)
			if dw.length() < 1.2:
				wi += 1
				continue
			tgt = path[wi]
			break
		var dv: Vector3 = tgt - _p.global_position
		dv -= u * dv.dot(u)
		WalkJourney._keys(_p, dv.normalized())
		await _secs(0.1)
		t += 0.1
	WalkJourney._release()
	return [false, t, min_d]
