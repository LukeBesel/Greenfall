extends Node
## [F186] The encounters of tools/fable/f186/beetle_probe.gd, on the loaded game.
## Finds real beetles (the game's own _find, after Lumi is put nearby), faces
## Lumi and the camera at each one and presses the real scoop action. A ledger
## row is taken every physics frame. Cases, one beetle each:
##   empty  chest empty, scoop held: scooping and tossing together
##   full   chest full: only the toss can happen
##   race   the beetle's cell comes clean while the second tin is in the air
##   cd     a neighbouring hex reports clean to the CD finder as the second tin lands
## Nothing is granted. The full chest is filled with "metal" by Compartment.add.

const CASES: Array[String] = ["empty", "full", "race", "cd"]

var done: bool = false
var rows: Array = []
var fails: PackedStringArray = []
var _w: Node
var _sites: OrbitSites
var _lumi: Patch
var _bugs: Node3D
var _used: Dictionary = {}
var _side: int = 0
var no_line: Array[int] = []


func _ready() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> bool:
	if not ok:
		fails.append(what)
		print("[f186] FAIL %s" % what)
	return ok


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame


func _snap() -> Dictionary:
	var earned: Variant = GameState.stats.get("cubes_earned_total", [0.0, 0])
	return {
		"fill": _lumi.compartment.fill,
		"cubes": GameState.get_currency("cubes").to_float(),
		"parts": GameState.get_currency("parts").to_float(),
		"earned": BigNum.from_serialized(earned).to_float(),
		"salvaged": float(GameState.stats.get("parts_salvaged", 0.0)),
		"carry": _lumi.get("carried").size() if _lumi.get("carried") is Array else 0,
		"hits": int(_bugs.get("hits")),
		"flight": float(_bugs.get("_flight")),
		"cell": int(_bugs.get("cell")),
	}


## Beetle cells by the game's cheap rules, nearest to Lumi first.
func _candidates() -> Array[int]:
	var globe := _sites.so.globe
	var out: Array[int] = []
	for id: int in globe.grid.cell_count():
		if hash(id) % 43 != 0 or not globe.cells.is_dirty(id) or _used.has(id) or GameState.flags.has("scrap_beetle_%d" % id):
			continue
		var pt := globe.terrain.ground(globe.grid.centers[id])
		if globe.terrain.on_service_road(pt):
			continue
		var near_yard := false
		for s: Dictionary in _sites.sm.sites:
			near_yard = near_yard or pt.distance_to((s["transform"] as Transform3D).origin) < 225.0
		if not near_yard:
			out.append(id)
	var here := _lumi.global_position
	out.sort_custom(func(a: int, b: int) -> bool:
		return globe.grid.centers[a].distance_squared_to(here.normalized()) < globe.grid.centers[b].distance_squared_to(here.normalized()))
	return out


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


## Walks the candidate list until the game shows a beetle. Returns its cell or -1.
func _next_beetle() -> int:
	var tried := 0
	for id: int in _candidates():
		if tried >= 14:
			break
		tried += 1
		_used[id] = true
		_stand_by(id, 11.0)
		await _frames(150)  # streaming and the beetle's 0.75 s scan
		var got := int(_bugs.get("cell"))
		if got >= 0:
			_used[got] = true
			# Stand on the first side from which the game offers the toss.
			for side: int in 4:
				_stand_by(got, 9.0, side)
				await _frames(40)
				if int(_bugs.get("cell")) == got and (_bugs.get("_tip") as Node3D).visible:
					_side = side
					return got
			no_line.append(got)
			print("[f186] beetle at cell %d: no toss offered from 9 m on any of four sides" % got)
	return -1


func _encounter(kind: String) -> void:
	var id := await _next_beetle()
	var row := {"case": kind, "cell": id}
	if not _check(id >= 0, "%s: found a beetle" % kind):
		rows.append(row)
		return
	var globe := _sites.so.globe
	_lumi.compartment.take_all()
	if kind == "full":
		_lumi.compartment.add("metal", _lumi.capacity())
	await _frames(5)
	var key := "scrap_beetle_%d" % id
	var before := _snap()
	var prev := before
	var log := {"tosses": 0, "impacts": 0, "fill_drops": 0, "cube_gain": 0.0, "resolve_parts": 0.0, "resolve_salvage": 0.0,
		"claimed_frame": -1, "cleared_frame": -1, "frames": 0, "tip_seen": false, "poked": false}
	Input.action_press("scoop")
	for f: int in 600:
		await get_tree().physics_frame
		var now := _snap()
		log["frames"] = f + 1
		log["tip_seen"] = log["tip_seen"] or (_bugs.get("_tip") as Node3D).visible
		if float(now.flight) >= 0.0 and float(prev.flight) < 0.0:
			log["tosses"] += 1
		if int(now.hits) > int(prev.hits) or (int(prev.hits) == 1 and int(now.cell) < 0 and GameState.flags.has(key)):
			log["impacts"] += 1
		if float(now.fill) < float(prev.fill) - 0.0001:
			log["fill_drops"] += 1
		log["cube_gain"] += maxf(0.0, float(now.cubes) - float(prev.cubes))
		if int(log["claimed_frame"]) < 0 and GameState.flags.has(key):
			log["claimed_frame"] = f
			log["resolve_parts"] = float(now.parts) - float(prev.parts)
			log["resolve_salvage"] = float(now.salvaged) - float(prev.salvaged)
		# The second tin is in the air: let the other event land with it.
		if not bool(log["poked"]) and int(now.hits) == 1 and float(now.flight) > 0.55:
			if kind == "race":
				log["poked"] = true
				globe.cells.set_junk(id, 0.0)
			elif kind == "cd" and float(now.flight) > 0.9:
				log["poked"] = true
				var cds: Node = null
				for n: Node in get_tree().root.find_children("*", "Node", true, false):
					if n is CdFinds:
						cds = n
				log["cd_node"] = cds != null
				if cds:
					var near: PackedInt32Array = globe.grid.cells_around(id, 1)
					(cds as CdFinds).on_hex_cleaned(near[near.size() - 1])
		prev = now
		if int(now.cell) < 0:
			log["cleared_frame"] = f
			break
	Input.action_release("scoop")
	await _frames(30)
	var after := _snap()
	row.merge(log)
	row["claimed"] = GameState.flags.has(key)
	row["fill_before"] = snappedf(float(before.fill), 0.001)
	row["fill_after"] = snappedf(float(after.fill), 0.001)
	row["capacity"] = _lumi.capacity()
	row["parts_gain"] = snappedf(float(after.parts) - float(before.parts), 0.001)
	row["salvage_gain"] = snappedf(float(after.salvaged) - float(before.salvaged), 0.001)
	row["cubes_gain"] = snappedf(float(after.cubes) - float(before.cubes), 0.001)
	row["earned_gain"] = snappedf(float(after.earned) - float(before.earned), 0.001)
	row["cell_dirty_after"] = globe.cells.is_dirty(id)
	_check(bool(log["tip_seen"]) and int(log["tosses"]) >= 1, "%s: the toss was offered and thrown" % kind)
	_check(int(log["fill_drops"]) == 0, "%s: the chest never lost cargo (%d drops)" % [kind, log["fill_drops"]])
	_check(float(row["cubes_gain"]) == 0.0 and float(row["earned_gain"]) == 0.0, "%s: no cubes were paid (%.2f)" % [kind, row["cubes_gain"]])
	if kind == "race":
		_check(not row["claimed"] and int(log["impacts"]) == 1, "race: a beetle whose cell came clean is not claimed and its second tin never lands")
	else:
		_check(row["claimed"], "%s: the beetle was resolved" % kind)
		_check(absf(float(log["resolve_parts"]) - 5.0) < 0.001, "%s: the resolving frame paid exactly 5 Parts (%.2f)" % [kind, float(log["resolve_parts"])])
	if kind == "full":
		_check(absf(float(row["fill_after"]) - float(row["fill_before"])) < 0.001, "full: the chest is unchanged")
		_check(absf(float(row["parts_gain"]) - 5.0) < 0.001, "full: the whole encounter paid exactly 5 Parts")
	# A second visit: the same cell must not offer or pay again.
	if row["claimed"]:
		_stand_by(id, 40.0)
		await _frames(60)
		_stand_by(id, 9.0, _side)
		await _frames(120)
		row["respawned"] = int(_bugs.get("cell")) == id
		_check(not row["respawned"], "%s: a cleared beetle does not come back" % kind)
	print("[f186] %s" % JSON.stringify(row))
	rows.append(row)


func _run() -> void:
	_w = get_tree().current_scene
	_sites = OrbitSites.of(_w)
	_lumi = _w.get("patch") as Patch
	_bugs = _sites.get_node_or_null("ScrapBeetles") as Node3D if _sites else null
	if not _check(_sites != null and _lumi != null and _bugs != null, "the loaded scene has Lumi and the beetles"):
		_end()
		return
	print("[f186] %d candidate cells on the globe" % _candidates().size())
	for kind: String in CASES:
		await _encounter(kind)
	_end()


func _end() -> void:
	Input.action_release("scoop")
	print("[f186] %d encounters, %d failed checks, beetles with no clear throw: %s" % [rows.size(), fails.size(), str(no_line)])
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f186-json="):
			var fa := FileAccess.open(a.get_slice("=", 1), FileAccess.WRITE)
			if fa != null:
				fa.store_string(JSON.stringify({"rows": rows, "fails": fails, "no_line": no_line}, "\t"))
	SaveManager.finish_write()
	done = true
