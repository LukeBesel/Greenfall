extends Node
## [F188] The checks of tools/fable/f188/spawn_probe.gd on the loaded game.
## 1. Every cell that passes the beetle's cheap rules (id hash, dirty, off the
##    road, 220 m from each base) is sorted by the game's own ground rule
##    (no water or step over 1.2 m within 5 m) without physics.
## 2. For the nearest N of those that pass, Lumi walks in from 150 m at walking
##    speed. Recorded: whether and when the game shows a beetle, what its
##    open-ground box touches once the area has loaded, whether the toss is
##    offered from 9 m on any of four sides, and whether a teleport next to the
##    same cell shows it.

var done: bool = false
var rows: Array = []
var out: Dictionary = {}
var _w: Node
var _sites: OrbitSites
var _lumi: Patch
var _bugs: Node3D
var _cells: int = 12
var _speed: float = 6.0


func _ready() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _shown() -> int:
	return int(_bugs.get("cell"))


func _point(id: int, back_m: float, side: int) -> Vector3:
	var globe := _sites.so.globe
	var up := globe.grid.centers[id]
	var pt := globe.terrain.ground(up)
	var frame := SphereGrid.frame(up)
	var dir: Vector3 = [frame.z, -frame.z, frame.x, -frame.x][side % 4]
	return globe.terrain.ground((pt + dir * back_m).normalized())


func _stand(id: int, back_m: float, side: int = 0) -> void:
	var pt := _sites.so.globe.terrain.ground(_sites.so.globe.grid.centers[id])
	var at := _point(id, back_m, side)
	var face := (pt - at).slide(at.normalized()).normalized()
	_lumi.place_on_sphere(at, face)
	_sites.so.cam.reset_frame(face)


func _in_box(id: int) -> PackedStringArray:
	var globe := _sites.so.globe
	var up := globe.grid.centers[id]
	var pt := globe.terrain.ground(up)
	var box := BoxShape3D.new()
	box.size = Vector3(9, 2.4, 9)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = PhysLayers.SOLID
	q.transform = Transform3D(SphereGrid.frame(up), pt + up * 1.45)
	var kinds := {}
	for hit: Dictionary in _bugs.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var c := hit.get("collider") as Node
		if c:
			kinds[str(c.name)] = true
	var res := PackedStringArray(kinds.keys())
	res.sort()
	return res


## The game's ground rule without its physics box: "" or why not.
func _ground_fault(id: int) -> String:
	var globe := _sites.so.globe
	var up := globe.grid.centers[id]
	var pt := globe.terrain.ground(up)
	if globe.cells.state[id] == 5:
		return "water cell"
	var frame := SphereGrid.frame(up)
	for dir: Vector3 in [frame.x, -frame.x, frame.z, -frame.z]:
		var d := (pt + dir * 5.0).normalized()
		if globe.cells.state[globe.grid.cell_at(d)] == 5:
			return "water within 5 m"
		if absf(globe.terrain.ground(d).length() - pt.length()) > 1.2:
			return "step over 1.2 m"
	return ""


func _scan() -> Array[int]:
	var globe := _sites.so.globe
	var tally := {"hash and dirty": 0, "on a road": 0, "near a base": 0, "water cell": 0, "water within 5 m": 0, "step over 1.2 m": 0, "passes": 0}
	var pass_ids: Array[int] = []
	for id: int in globe.grid.cell_count():
		if hash(id) % 43 != 0 or not globe.cells.is_dirty(id):
			continue
		tally["hash and dirty"] += 1
		var pt := globe.terrain.ground(globe.grid.centers[id])
		if globe.terrain.on_service_road(pt):
			tally["on a road"] += 1
			continue
		var near := false
		for s: Dictionary in _sites.sm.sites:
			near = near or pt.distance_to((s["transform"] as Transform3D).origin) < 220.0
		if near:
			tally["near a base"] += 1
			continue
		var why := _ground_fault(id)
		if why != "":
			tally[why] += 1
			continue
		tally["passes"] += 1
		pass_ids.append(id)
	out["scan"] = tally
	print("[f188] scan of %d cells: %s" % [globe.grid.cell_count(), JSON.stringify(tally)])
	var here := _lumi.global_position.normalized()
	pass_ids.sort_custom(func(a: int, b: int) -> bool:
		return globe.grid.centers[a].distance_squared_to(here) < globe.grid.centers[b].distance_squared_to(here))
	return pass_ids


func _visit(id: int) -> Dictionary:
	var globe := _sites.so.globe
	var pt := globe.terrain.ground(globe.grid.centers[id])
	var row := {"cell": id}
	# Walk in from 150 m at walking speed.
	_stand(id, 150.0)
	await _frames(120)
	var d := 150.0
	row["walk_shown_at_m"] = -1.0
	row["walk_shown_cell"] = -1
	while d > 10.0:
		d -= _speed / 60.0
		_stand(id, d)
		await get_tree().physics_frame
		if int(row["walk_shown_cell"]) < 0 and _shown() >= 0:
			row["walk_shown_cell"] = _shown()
			row["walk_shown_at_m"] = snappedf(_lumi.global_position.distance_to(globe.terrain.ground(globe.grid.centers[_shown()])), 0.1)
	await _frames(120)
	row["walk_shows_this_cell"] = _shown() == id
	row["box_after_loading"] = _in_box(id)
	row["open_ground_now"] = bool(_bugs.call("_open_ground", pt, globe.grid.centers[id]))
	# If a beetle stands here: can it be hit, and what is it standing in?
	if _shown() == id:
		var sides := 0
		for side: int in 4:
			_stand(id, 9.0, side)
			await _frames(45)
			if _shown() == id and (_bugs.get("_tip") as Node3D).visible:
				sides += 1
		row["toss_offered_sides"] = sides
	# The same cell after a teleport next to it (the area is loaded now).
	_stand(id, 80.0, 1)
	await _frames(90)
	_stand(id, 11.0)
	await _frames(150)
	row["teleport_shows_this_cell"] = _shown() == id
	print("[f188] %s" % JSON.stringify(row))
	return row


func _run() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f188-cells="):
			_cells = int(a.get_slice("=", 1))
		elif a.begins_with("--f188-speed="):
			_speed = float(a.get_slice("=", 1))
	_w = get_tree().current_scene
	_sites = OrbitSites.of(_w)
	_lumi = _w.get("patch") as Patch
	_bugs = _sites.get_node_or_null("ScrapBeetles") as Node3D if _sites else null
	if _sites == null or _lumi == null or _bugs == null:
		print("[f188] FAIL the loaded scene has Lumi and the beetles")
		done = true
		return
	var ids := _scan()
	var globe := _sites.so.globe
	var picked: Array[int] = []
	for id: int in ids:
		var apart := true
		for other: int in picked:
			apart = apart and globe.grid.centers[id].angle_to(globe.grid.centers[other]) * globe.terrain.R > 120.0
		if apart:
			picked.append(id)
		if picked.size() >= _cells:
			break
	for id: int in picked:
		rows.append(await _visit(id))
	var walk := 0
	var tele := 0
	var blocked := 0
	for r: Dictionary in rows:
		walk += 1 if r["walk_shows_this_cell"] else 0
		tele += 1 if r["teleport_shows_this_cell"] else 0
		blocked += 1 if not (r["box_after_loading"] as PackedStringArray).is_empty() else 0
	out["summary"] = {"visited": rows.size(), "shown_on_walk_in": walk, "shown_after_teleport": tele, "box_touches_something_once_loaded": blocked, "speed_m_s": _speed}
	print("[f188] summary %s" % JSON.stringify(out["summary"]))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f188-json="):
			var fa := FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
			if fa != null:
				out["rows"] = rows
				fa.store_string(JSON.stringify(out, "\t"))
	SaveManager.finish_write()
	done = true
