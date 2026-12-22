extends Node
## [F187] One step of tools/fable/f187/beetle_probe.gd on the loaded game.
## Real beetles, the real scoop action, the game's own save and Continue.

var done: bool = false
var fails: PackedStringArray = []
var out: Dictionary = {}
var _w: Node
var _sites: OrbitSites
var _lumi: Patch
var _bugs: Node3D
var _used: Dictionary = {}
var _state: Dictionary = {}
var _state_path: String = ""
var _step: String = "play"


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	if not ok:
		fails.append(what)
	print("[f187] %s %s" % ["ok  " if ok else "FAIL", what])
	return ok


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _key(id: int) -> String:
	return "scrap_beetle_%d" % id


func _claims() -> int:
	var n := 0
	for k: String in GameState.flags:
		if k.begins_with("scrap_beetle_"):
			n += 1
	return n


func _candidates() -> Array[int]:
	var globe := _sites.so.globe
	var res: Array[int] = []
	for id: int in globe.grid.cell_count():
		if hash(id) % 43 != 0 or not globe.cells.is_dirty(id) or _used.has(id) or GameState.flags.has(_key(id)):
			continue
		var pt := globe.terrain.ground(globe.grid.centers[id])
		if globe.terrain.on_service_road(pt):
			continue
		var near_yard := false
		for s: Dictionary in _sites.sm.sites:
			near_yard = near_yard or pt.distance_to((s["transform"] as Transform3D).origin) < 225.0
		if not near_yard:
			res.append(id)
	var here := _lumi.global_position.normalized()
	res.sort_custom(func(a: int, b: int) -> bool:
		return globe.grid.centers[a].distance_squared_to(here) < globe.grid.centers[b].distance_squared_to(here))
	return res


func _stand_by(id: int, back_m: float, side: int = 0) -> void:
	var globe := _sites.so.globe
	var up := globe.grid.centers[id]
	var pt := globe.terrain.ground(up)
	var frame := SphereGrid.frame(up)
	var dir: Vector3 = [frame.z, -frame.z, frame.x, -frame.x][side % 4]
	var at := globe.terrain.ground((pt + dir * back_m).normalized())
	var face := (pt - at).slide(at.normalized()).normalized()
	_lumi.place_on_sphere(at, face)
	_sites.so.cam.reset_frame(face)


## The first side (0-3) from which the game offers the toss at this cell, or -1.
func _offered_side(id: int) -> int:
	for side: int in 4:
		_stand_by(id, 9.0, side)
		await _frames(60)
		if int(_bugs.get("cell")) == id and (_bugs.get("_tip") as Node3D).visible:
			return side
	return -1


func _next_beetle() -> Array:
	var tried := 0
	for id: int in _candidates():
		if tried >= 14:
			break
		tried += 1
		_used[id] = true
		_stand_by(id, 11.0)
		await _frames(150)
		var got := int(_bugs.get("cell"))
		if got >= 0:
			_used[got] = true
			var side := await _offered_side(got)
			var touching := _in_box(got)
			if not touching.is_empty():
				# Shown before a nearby prop was streamed in: the game would
				# not show it on a later visit. Not a fair test subject.
				print("[f187] beetle at cell %d was shown although its box now touches %s" % [got, str(touching)])
				(_state.get_or_add("timing_cells", []) as Array).append(got)
				continue
			if side >= 0:
				return [got, side]
	return [-1, 0]


## Holds scoop until the beetle has `want` hits and no tin in the air, the
## encounter clears, or `limit` frames pass. Returns the hits seen last.
func _hold(want: int, limit: int = 420) -> int:
	_lumi.compartment.take_all()
	_lumi.compartment.add("metal", _lumi.capacity())  # a full chest: only the toss can happen
	var seen := 0
	Input.action_press("scoop")
	for f: int in limit:
		await get_tree().physics_frame
		if int(_bugs.get("cell")) < 0:
			seen = 2 if seen >= 1 else seen
			break
		seen = int(_bugs.get("hits"))
		if seen >= want and float(_bugs.get("_flight")) < 0.0:
			break
	Input.action_release("scoop")
	await _frames(40)
	return seen


## What the beetle's own open-ground box (9 x 2.4 x 9 m, SOLID) touches at a cell.
func _in_box(id: int) -> Array:
	var globe := _sites.so.globe
	var up := globe.grid.centers[id]
	var pt := globe.terrain.ground(up)
	var box := BoxShape3D.new()
	box.size = Vector3(9, 2.4, 9)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = PhysLayers.SOLID
	q.transform = Transform3D(SphereGrid.frame(up), pt + up * 1.45)
	var res: Array = []
	for hit: Dictionary in _bugs.get_world_3d().direct_space_state.intersect_shape(q, 8):
		var c := hit.get("collider") as Node
		if c:
			var at := (c as Node3D).global_position if c is Node3D else Vector3.ZERO
			res.append("%s (%s, layer %d, %.1f m from the cell, parent %s)" % [c.name, c.get_class(), int(c.get("collision_layer")), at.distance_to(pt), c.get_parent().name if c.get_parent() else "-"])
	return res


func _save_now() -> bool:
	var ok: bool = SaveManager.save_game()
	SaveManager.finish_write()
	return ok


func _play() -> void:
	var x: Array = await _next_beetle()
	if not _check(int(x[0]) >= 0, "found beetle X"):
		return
	var id := int(x[0])
	var p0 := _parts()
	await _hold(2)
	_check(GameState.flags.has(_key(id)) and _parts() - p0 == 5.0, "X (cell %d) cleared for exactly 5 Parts" % id)
	var paid := _parts()
	# Farming attempts on X: every side, near and far, the scoop held each time.
	var offers := 0
	for round: int in 8:
		_stand_by(id, 70.0 if round != 4 else 400.0, round + 2)  # past the 65 m forget distance; once far enough to unload
		await _frames(90 if round != 4 else 240)
		_stand_by(id, 9.0, round)
		await _frames(90)
		if int(_bugs.get("cell")) == id:
			offers += 1
		Input.action_press("scoop")
		await _frames(120)
		Input.action_release("scoop")
		if int(_bugs.get("cell")) >= 0 and int(_bugs.get("cell")) != id:
			_used[int(_bugs.get("cell"))] = true  # another beetle nearby: leave it for later
	_check(offers == 0, "X never came back in 8 returns (sides, 70 m, 400 m)")
	out["farm_gain"] = _parts() - paid
	_check(GameState.flags.has(_key(id)), "X is still marked paid")
	var extra := _claims() - 1
	_check(_parts() - paid == 5.0 * extra, "returns to X paid nothing (other beetles cleared on the way: %d)" % extra)
	# One hit on Y, then walk off and save.
	var y: Array = await _next_beetle()
	if _check(int(y[0]) >= 0, "found beetle Y"):
		var before := _parts()
		var hits := await _hold(1)
		_check(hits == 1 and not GameState.flags.has(_key(int(y[0]))) and _parts() == before, "Y (cell %d) has one hit and paid nothing" % int(y[0]))
		_state["y"] = int(y[0])
		_state["y_side"] = int(y[1])
	_state["x"] = id
	_state["x_side"] = int(x[1])
	_state["parts"] = _parts()
	_state["claims"] = _claims()
	_check(_save_now(), "the game saved")


func _continue() -> void:
	var id := int(_state.get("x", -1))
	_check(GameState.flags.has(_key(id)), "after Continue X (cell %d) is still marked paid" % id)
	_check(_parts() == float(_state.get("parts", -1.0)), "after Continue Parts are the saved %.0f (now %.0f)" % [float(_state.get("parts", -1.0)), _parts()])
	_check(_claims() == int(_state.get("claims", -1)), "the same %d beetles are marked paid" % int(_state.get("claims", -1)))
	var offers := 0
	var p0 := _parts()
	for side: int in 4:
		_stand_by(id, 9.0, (int(_state.get("x_side", 0)) + 2 + side) % 4)  # the opposite side first
		await _frames(120)
		if int(_bugs.get("cell")) == id:
			offers += 1
		Input.action_press("scoop")
		await _frames(90)
		Input.action_release("scoop")
	_check(offers == 0 and _parts() - p0 == 5.0 * (_claims() - int(_state.get("claims", 0))), "X does not come back after Continue, from any side")
	if _state.has("y"):
		var y := int(_state["y"])
		_check(not GameState.flags.has(_key(y)), "Y (cell %d) is not marked paid" % y)
		_stand_by(y, 9.0, int(_state.get("y_side", 0)))
		await _frames(300)
		var globe := _sites.so.globe
		var pt := globe.terrain.ground(globe.grid.centers[y])
		print("[f187] in Y's 9 m box now: %s" % str(_in_box(y)))
		_check(int(_bugs.get("cell")) == y and int(_bugs.get("hits")) == 0, "Y is back with 0 hits: the hit before the save is not kept (showing cell %d, hits %d; Y dirty %s, open ground now %s)" % [
			int(_bugs.get("cell")), int(_bugs.get("hits")), globe.cells.is_dirty(y), _bugs.call("_open_ground", pt, globe.grid.centers[y])])
		var before := _parts()
		var claims := _claims()
		await _hold(2)
		_check(GameState.flags.has(_key(y)) and _parts() - before == 5.0 * (_claims() - claims) and _claims() - claims >= 1, "Y pays 5 Parts once after two new hits")
	_state["parts"] = _parts()
	_state["claims"] = _claims()
	_check(_save_now(), "the game saved")


func _nosave() -> void:
	SaveManager.enabled = false  # as a crash before the next save: nothing below reaches the disk
	var z: Array = await _next_beetle()
	if not _check(int(z[0]) >= 0, "found beetle Z"):
		return
	var before := _parts()
	await _hold(2)
	_check(GameState.flags.has(_key(int(z[0]))) and _parts() - before >= 5.0, "Z (cell %d) cleared in memory" % int(z[0]))
	_state["z"] = int(z[0])
	_state["z_side"] = int(z[1])


func _after() -> void:
	var z := int(_state.get("z", -1))
	_check(not GameState.flags.has(_key(z)), "after the unsaved quit Z (cell %d) is not marked paid" % z)
	_check(_parts() == float(_state.get("parts", -1.0)), "and its Parts are gone too: %.0f, as last saved" % _parts())
	_check(_claims() == int(_state.get("claims", -1)), "paid beetles are the saved %d" % int(_state.get("claims", -1)))
	_stand_by(z, 9.0, int(_state.get("z_side", 0)))
	await _frames(150)
	var before := _parts()
	var claims := _claims()
	_check(int(_bugs.get("cell")) == z, "Z is offered again")
	await _hold(2)
	_check(_parts() - before == 5.0 * (_claims() - claims) and GameState.flags.has(_key(z)), "and pays its 5 Parts once")


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f187-step="):
			_step = a.get_slice("=", 1)
		elif a.begins_with("--f187-state="):
			_state_path = a.get_slice("=", 1)
	if _state_path != "" and FileAccess.file_exists(_state_path):
		_state = JSON.parse_string(FileAccess.get_file_as_string(_state_path))
	_w = get_tree().current_scene
	_sites = OrbitSites.of(_w)
	_lumi = _w.get("patch") as Patch
	_bugs = _sites.get_node_or_null("ScrapBeetles") as Node3D if _sites else null
	print("[f187] step %s, Parts %.0f, beetles marked paid %d" % [_step, _parts(), _claims()])
	if _check(_sites != null and _lumi != null and _bugs != null, "the loaded scene has Lumi and the beetles"):
		match _step:
			"play":
				await _play()
			"continue":
				await _continue()
			"nosave":
				await _nosave()
			"after":
				await _after()
	Input.action_release("scoop")
	print("[f187] step %s: %d failed checks, Parts %.0f, beetles marked paid %d" % [_step, fails.size(), _parts(), _claims()])
	if _state_path != "":
		var fa := FileAccess.open(_state_path, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(_state))
	SaveManager.finish_write()
	done = true
