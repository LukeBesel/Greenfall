class_name WalkIslet
extends RefCounted
## [bughunt] Getting off the hover-sled over a lake and wading onto an islet, played with real keys.
## The sled stays parked over the water where Lumi got off. From the islet the lake rule stops him
## at the shore, so he could not walk back to it: no save was needed to be stuck there.
## --walk-islet[=S] (headless, `-- --fresh --orbit --no-intro --orbit-sled=1`): finds the nearest
## islet, rides to the water OFF_M from its shore, presses E, wades ashore, then holds W toward the
## sled. He must be able to ride away ([walk-islet] lines, exit 1 on a failure).
## --walk-islet-main: the same from the mainland's lake shore (the sled must not be lost out there).

const TAG: String = "[walk-islet]"
const OFF_M: float = 9.0

static var _fails: Array[String] = []
static var _tree: SceneTree
static var _so: SliceOrbit
static var _p: Patch


static func run_dev(so: SliceOrbit) -> void:
	_so = so
	_tree = so.w.get_tree()
	await _secs(DevHooks.get_f("walk-islet", 8.0))
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("patch") != null and so.hub_frame != null:
			break
		await _secs(0.5)
	_p = w.get("patch") as Patch
	for k: int in 240:
		if _p != null and _p.input is PlayerInput and (_p.input as PlayerInput).enabled:
			break
		await _secs(0.5)
	var sled: HoverSled = so.sites.sled if so.sites else null
	if _p == null or sled == null or HoverSled.owned_tier() <= 0:
		print("%s FAIL: no Lumi or no sled (run with --orbit-sled=1)" % TAG)
		_tree.quit(1)
		return
	var main: bool = DevHooks.has("walk-islet-main")  # the same on the mainland's lake shore
	var islet: Array = _find_shore() if main else _find_islet()
	if islet.is_empty():
		print("%s FAIL: no islet (or lake shore) found near home" % TAG)
		_tree.quit(1)
		return
	var grid: SphereGrid = so.globe.field.grid
	var land: Vector3 = grid.center(int(islet[0]))
	var wet: Vector3 = grid.center(int(islet[1]))
	var R: float = so.globe.terrain.R
	# The shore between the two cells, then OFF_M out over the water.
	var out: Vector3 = (wet - land).normalized()
	var shore: Vector3 = ((land + wet) * 0.5).normalized()
	var off: Vector3 = (shore * R + out * OFF_M).normalized()
	print("%s %s, %.0f m from home" % [TAG, "the mainland's shore" if main else "islet of %d cells" % int(islet[2]), _p.global_position.normalized().angle_to(land) * R])
	if not sled.mounted:
		sled.mount()
	WalkGoals._stand(so, _p, so.globe.terrain.ground(off), so.globe.terrain.ground(land))
	await _secs(6.0)  # the ground loads round him
	_check(sled.mounted and _p._water_at(_p.global_position), "riding over the lake, %.1f m off the islet" % OFF_M)
	await WalkGoals._tap(_tree, "interact")
	await _secs(0.5)
	_check(not sled.mounted, "E: Lumi gets off over the water")
	var parked: Vector3 = sled.global_position
	# Wade ashore.
	_face(so.globe.terrain.ground(land))
	WalkGoals._send("move_forward", true)
	for k: int in 80:
		await _secs(0.25)
		if not _p._water_at(_p.global_position) and _p.global_position.distance_to(parked) > OFF_M + 3.0:
			break
	WalkGoals._send("move_forward", false)
	await _secs(0.5)
	_check(not _p._water_at(_p.global_position), "he wades onto the islet (%.1f m from the sled)" % _p.global_position.distance_to(sled.global_position))
	_check((so.sites.stranded_land(_p.global_position) > 0) != main, "the mainland: not cut off" if main else "the islet is cut off by water")
	# Back to the sled: W held toward it, as a player would.
	var best: float = INF
	var got_on: bool = false
	for k: int in 60:
		_face(sled.global_position)
		WalkGoals._send("move_forward", true)
		await _secs(0.5)
		best = minf(best, _p.global_position.distance_to(sled.global_position))
		if so.sites.interact_prompt() != "":
			WalkGoals._send("move_forward", false)
			await WalkGoals._tap(_tree, "interact")
			await _secs(0.4)
			got_on = sled.mounted
			break
	WalkGoals._send("move_forward", false)
	_check(got_on, "30 s of walking at the sled: he reaches it and rides (closest %.1f m, reach %.1f m, sled moved %.1f m, in water %s)" % [
		best, HoverSled.REACH, sled.global_position.distance_to(parked) if not sled.mounted else 0.0, str(_p._water_at(_p.global_position))])
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), "; ".join(_fails)]])
	_tree.quit(0 if _fails.is_empty() else 1)


## [islet cell, a water cell beside it, cells of the islet]: the closed dry land nearest to Lumi.
static func _find_islet() -> Array:
	var field: SphereField = _so.globe.field
	var grid: SphereGrid = field.grid
	var here: Vector3 = _p.global_position.normalized()
	var best: Array = []
	var best_d: float = INF
	var seen_all: Dictionary = {}
	for c: int in grid.cells_within(here, 2500.0):
		if seen_all.has(c) or field.is_water(c):
			continue
		var comp: PackedInt32Array = [c]
		var seen: Dictionary = {c: true}
		var qi: int = 0
		var wet: int = -1
		while qi < comp.size() and comp.size() <= 40:
			for nb: int in grid.neighbors(comp[qi]):
				if seen.has(nb):
					continue
				if field.is_water(nb):
					if wet < 0:
						wet = nb
					continue
				seen[nb] = true
				comp.append(nb)
			qi += 1
		if comp.size() > 40:
			continue
		for k: int in comp:
			seen_all[k] = true
		if wet < 0 or _so.sites.stranded_land(_so.globe.terrain.ground(grid.center(c))) <= 0:
			continue
		var d: float = here.angle_to(grid.center(c))
		if d < best_d:
			best_d = d
			# The islet cell that touches `wet`.
			var edge: int = c
			for k: int in comp:
				if wet in grid.neighbors(k):
					edge = k
					break
			best = [edge, wet, comp.size()]
	return best


## [mainland cell, a lake cell beside it with open water behind, 0]: nearest to Lumi, 150 m out or more.
static func _find_shore() -> Array:
	var field: SphereField = _so.globe.field
	var grid: SphereGrid = field.grid
	var here: Vector3 = _p.global_position.normalized()
	var R: float = _so.globe.terrain.R
	var best: Array = []
	var best_d: float = INF
	for c: int in grid.cells_within(here, 900.0):
		var d: float = here.angle_to(grid.center(c))
		if field.is_water(c) or d * R < 150.0 or d >= best_d:
			continue
		for nb: int in grid.neighbors(c):
			if not field.is_water(nb):
				continue
			var wet_all: bool = true
			for n2: int in grid.neighbors(nb):
				wet_all = wet_all and (n2 == c or field.is_water(n2))
			if wet_all and _so.sites.stranded_land(_so.globe.terrain.ground(grid.center(c))) == 0:
				best = [c, nb, 0]
				best_d = d
				break
	return best


static func _face(at: Vector3) -> void:
	var up: Vector3 = _p.up()
	var fwd: Vector3 = at - _p.global_position
	fwd = (fwd - up * fwd.dot(up)).normalized()
	_so.cam.reset_frame(fwd)
	_so.cam.snap()


static func _secs(s: float) -> void:
	await _tree.create_timer(s).timeout


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)
