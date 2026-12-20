extends GutTest
## O180 (docs/opus/O180.md): the parked-planet forecast cache (RemoteProgress._snaps) is keyed by
## the save file's whole-second modification time (FileAccess.get_modified_time). Two writes in
## the same second, or a recreated slot whose new file carries the cached second, must not serve
## the old snapshot. Real calls: SaveManager.save_game (gather off) / delete_save / write_dict,
## RemoteProgress.snapshot / pending / estimate_gain, Homeward.planet_clean. The shared second is
## made deterministic with `touch -d @T` on the fixture file (no host clock change); the test also
## reports whether the two real writes landed in one second by themselves.
##  - test_now_*: base 6762a034 serves the stale snapshot (pinned).
##  - test_contract_*: with the O180 diff (RemoteProgress.forget on save and delete) the new file
##    is read. Pending until the diff is in.

var _keep: Array = []


func before_each() -> void:
	_keep = [CradleMode.persist, CradleMode.profile.duplicate(true), SaveManager.slot, SaveManager.dev_dir, GameState.saved_unix,
		GameState.orbit.duplicate(true), GameState.flags.duplicate(true)]
	CradleMode.persist = false
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
	SaveManager.dev_dir = "o180_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.profile = CradleMode.from_dict({"current": 0, "worlds": [
		{"index": 0, "slot": 0, "name": "Verdance", "planet": "verdance"},
		{"index": 2, "slot": 12, "name": "Ochre", "planet": "ochre", "away_s": 900.0}]})
	DirAccess.make_dir_recursive_absolute(SaveManager.slot_path(0).get_base_dir())
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), {"saved_unix": 1.0}))


func after_each() -> void:
	SaveManager.finish_write()
	var dir := SaveManager.slot_path(0).get_base_dir()
	for nm: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(nm))
	DirAccess.remove_absolute(dir)
	CradleMode.persist = _keep[0]
	CradleMode.profile = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.dev_dir = _keep[3]
	GameState.saved_unix = _keep[4]
	GameState.orbit = _keep[5]
	GameState.flags = _keep[6]
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


func _patched() -> bool:
	for m: Dictionary in (load("res://systems/remote_progress.gd") as Script).get_script_method_list():
		if str(m["name"]) == "forget":
			return true
	return false


## An Ochre globe orbit dict: `units` of junk in a crew region of `dirty` counted cells.
func _orbit(units: float, dirty: int) -> Dictionary:
	return {"schema": 1, "planet_id": "ochre",
		"robots": {"v": 1, "robots": [
			{"name": "A", "type": "scoopie", "tier": 1, "hub": 500, "dir": [0, 1, 0]},
			{"name": "B", "type": "scoopie", "tier": 0, "hub": 500, "dir": [0, 1, 0]},
			{"name": "C", "type": "haulbug", "tier": 0, "hub": 500, "dir": [0, 1, 0]}]},
		"crew_regions": {"pct": [1200, 10000], "hubs": {"500": [units, 0.0, dirty, units]}},
		"hub_worlds": {"0": {"hub_level": 3}}}


func _ochre() -> Dictionary:
	return CradleMode.worlds()[1]


func _forecast() -> Dictionary:
	var w: Dictionary = _ochre()
	var p: Dictionary = RemoteProgress.pending(RemoteProgress.snapshot(w), w)
	return {"money": float(p["cubes"]) + float(p["waiting_value"]), "gain": float(p.get("gain", 0.0)),
		"estimate_gain": RemoteProgress.estimate_gain(w), "planet_clean": Homeward.planet_clean(Homeward.planet_index("ochre"))}


func _fresh() -> Dictionary:
	var keep_s: Dictionary = RemoteProgress._snaps.duplicate()
	var keep_g: Dictionary = RemoteProgress._gains.duplicate()
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
	var f: Dictionary = _forecast()
	RemoteProgress._snaps = keep_s
	RemoteProgress._gains = keep_g
	return f


func _mtime(p: String) -> int:
	return FileAccess.get_modified_time(p)


func _touch(p: String, unix: int) -> void:
	assert_eq(OS.execute("touch", ["-m", "-d", "@%d" % unix, ProjectSettings.globalize_path(p)]), 0)


## The real game's save of Ochre's slot: SaveManager.save_game on slot 12 with the given orbit.
func _save_ochre(orbit: Dictionary) -> void:
	SaveManager.slot = 12
	GameState.orbit = orbit
	assert_true(SaveManager.save_game(false))


## Ochre saved twice within one second (an autosave and the launch save), the telescope having
## read the first one in between. Returns [served, fresh, same_second_by_itself].
func _two_writes() -> Array:
	var p: String = SaveManager.slot_path(12)
	_save_ochre(_orbit(80000.0, 3000))
	var m0: int = _mtime(p)
	var first: Dictionary = _forecast()  # the telescope reads it; cached under m0
	_save_ochre(_orbit(100.0, 300))
	var natural: bool = _mtime(p) == m0
	_touch(p, m0)  # the second write in the same second
	var served: Dictionary = _forecast()
	var fresh: Dictionary = _fresh()
	gut.p("two writes: first %.4f / gain %.5f; after the second write served %.4f / %.5f, file says %.4f / %.5f (same second by itself: %s)" % [
		first["money"], first["gain"], served["money"], served["gain"], fresh["money"], fresh["gain"], natural])
	assert_ne(float(fresh["gain"]), float(first["gain"]), "the two saves differ")
	return [served, fresh, first]


## Title > New Game (CradleMode.reset_all deletes every slot): the next campaign's Ochre reuses
## slot 12 and its first save falls in the second of the old campaign's cached read.
func _recreated_slot() -> Array:
	var p: String = SaveManager.slot_path(12)
	assert_true(SaveManager.write_dict(p, {"saved_unix": 5.0, "orbit": _orbit(80000.0, 3000)}))
	var m0: int = _mtime(p)
	var old: Dictionary = _forecast()
	SaveManager.delete_save(12)
	assert_false(SaveManager.has_save(12))
	assert_eq(_forecast()["money"], 0.0, "no save: nothing shown")
	_save_ochre(_orbit(100.0, 300))
	_touch(p, m0)
	var served: Dictionary = _forecast()
	var fresh: Dictionary = _fresh()
	gut.p("recreated slot: old campaign %.4f / %.5f; new campaign's file %.4f / %.5f; served %.4f / %.5f" % [
		old["money"], old["gain"], fresh["money"], fresh["gain"], served["money"], served["gain"]])
	return [served, fresh, old]


func test_now_same_second_write_serves_the_old_forecast() -> void:
	if _patched():
		pending("base-only: the O180 diff is in")
		return
	var r: Array = _two_writes()
	assert_eq(float(r[0]["gain"]), float(r[2]["gain"]), "base: the first save's forecast is still served")
	assert_eq(float(r[0]["money"]), float(r[2]["money"]))
	assert_ne(float(r[0]["planet_clean"]), float(r[1]["planet_clean"]), "and the system map's planet % with it")


func test_now_recreated_slot_serves_the_old_campaign() -> void:
	if _patched():
		pending("base-only: the O180 diff is in")
		return
	var r: Array = _recreated_slot()
	assert_eq(float(r[0]["gain"]), float(r[2]["gain"]), "base: the erased campaign's crew is forecast for the new one")


func test_contract_same_second_write_is_read() -> void:
	if not _patched():
		pending("needs the O180 diff (RemoteProgress.forget)")
		return
	var r: Array = _two_writes()
	for k: String in r[1]:
		assert_almost_eq(float(r[0][k]), float(r[1][k]), 1e-9, k)


func test_contract_recreated_slot_is_read() -> void:
	if not _patched():
		pending("needs the O180 diff (RemoteProgress.forget)")
		return
	var r: Array = _recreated_slot()
	for k: String in r[1]:
		assert_almost_eq(float(r[0][k]), float(r[1][k]), 1e-9, k)


## Different seconds are always re-read (the cache compares !=): the existing guarantee, both sides.
func test_different_seconds_are_read() -> void:
	var p: String = SaveManager.slot_path(12)
	_save_ochre(_orbit(80000.0, 3000))
	var m0: int = _mtime(p)
	_forecast()
	_save_ochre(_orbit(100.0, 300))
	_touch(p, m0 - 1)
	var served: Dictionary = _forecast()
	var fresh: Dictionary = _fresh()
	assert_almost_eq(float(served["gain"]), float(fresh["gain"]), 1e-12)
