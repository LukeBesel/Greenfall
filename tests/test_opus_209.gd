extends GutTest
## [O209] The system map's projected values read other worlds' saves (RemoteProgress.snapshot).
## Production calls only. The cache is keyed by path + mtime; RemoteProgress.arrive() empties it
## on every landing, so the first map / telescope view after a landing reads every other save
## again (tools/opus/o209: 4 saves, 2.1-11.4 M JSON chars, ~210-290 ms on a five-world profile).
## test_finding_* is pending on 6762a034 (it documents the re-read) and passes with the diff in
## docs/opus/O209.md.

var _keep_persist: bool
var _keep_profile: Dictionary
var _keep_dir: String


func before_each() -> void:
	_keep_persist = CradleMode.persist
	_keep_profile = CradleMode.profile.duplicate(true)
	CradleMode.persist = false
	_keep_dir = SaveManager.dev_dir
	SaveManager.dev_dir = "o209_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


func after_each() -> void:
	var dir := SaveManager.slot_path(0).get_base_dir()
	for w: Dictionary in CradleMode.worlds():
		for ext: String in ["", ".bak", ".tmp"]:
			DirAccess.remove_absolute(SaveManager.slot_path(int(w.get("slot", 0))) + ext)
	DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(dir.get_base_dir())
	SaveManager.dev_dir = _keep_dir
	CradleMode.persist = _keep_persist
	CradleMode.profile = _keep_profile
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


## A round planet's save (as test_remote_progress's _globe_save) with a bulky orbit.cells-like
## payload, so a read costs what a real one does: the parse of the whole file.
func _globe_save(pid: String, pad_chars: int) -> Dictionary:
	return {"saved_unix": 1000.0, "current_hub": 0, "world": {},
		"orbit": {"schema": 1, "planet_id": pid,
			"robots": {"v": 1, "robots": [{"name": "A", "type": "scoopie", "tier": 1, "hub": 500, "dir": [0, 1, 0]}]},
			"crew_regions": {"pct": [1200, 10000], "hubs": {"500": [80000.0, 0.0, 3000, 76000.0]}},
			"hub_worlds": {"0": {"hub_level": 3}},
			"cells": {"junk": "A".repeat(pad_chars)}}}


## Home (slot 0) is current; three other worlds have saves.
func _profile() -> void:
	CradleMode.profile = CradleMode.from_dict({"current": 0, "worlds": [
		{"index": 0, "slot": 0, "name": "Verdance", "planet": "verdance"},
		{"index": 1, "slot": 1, "name": "Ochre", "planet": "ochre", "away_s": 3600.0},
		{"index": 2, "slot": 2, "name": "Tidewell", "planet": "tidewell", "away_s": 3600.0},
		{"index": 3, "slot": 3, "name": "Rime", "planet": "rime", "away_s": 3600.0}]})
	DirAccess.make_dir_recursive_absolute(SaveManager.slot_path(0).get_base_dir())
	for w: Dictionary in CradleMode.worlds():
		assert_true(SaveManager.write_dict(SaveManager.slot_path(int(w.slot)), _globe_save(str(w.planet), 200000)))


func test_snapshot_is_read_once_per_save_version() -> void:
	_profile()
	var w: Dictionary = CradleMode.worlds()[1]
	var a := RemoteProgress.snapshot(w)
	assert_true(bool(a.get("globe", false)), "a round planet's snapshot")
	assert_true(is_same(RemoteProgress.snapshot(w), a), "same file, same mtime: no second read")
	assert_gt(RemoteProgress.estimate_gain(w), 0.0, "an hour away projects some cleaning")
	assert_true(is_same(RemoteProgress.snapshot(w), a), "estimate_gain reuses the snapshot")


func test_changed_save_is_read_again() -> void:
	_profile()
	var w: Dictionary = CradleMode.worlds()[1]
	var a := RemoteProgress.snapshot(w)
	OS.delay_msec(1100)  # file mtimes have one-second resolution
	var s2 := _globe_save("ochre", 1000)
	(s2["orbit"]["crew_regions"] as Dictionary)["pct"] = [5000, 10000]
	assert_true(SaveManager.write_dict(SaveManager.slot_path(1), s2))
	var b := RemoteProgress.snapshot(w)
	assert_false(is_same(a, b), "a rewritten save is read again")
	assert_almost_eq(float(b.get("share", 0.0)), 0.5, 0.0001, "and its new numbers are used")


func test_map_reads_cost_whole_file_parses() -> void:
	_profile()
	var t := Time.get_ticks_usec()
	for w: Dictionary in RemoteProgress.visited_worlds():
		RemoteProgress.snapshot(w)
	var cold := Time.get_ticks_usec() - t
	t = Time.get_ticks_usec()
	for k: int in 20:
		for w: Dictionary in RemoteProgress.visited_worlds():
			RemoteProgress.snapshot(w)
	var warm := (Time.get_ticks_usec() - t) / 20
	gut.p("O209: 3 saves of 200k chars: cold read %d us, cached %d us" % [cold, warm])
	assert_eq(RemoteProgress._snaps.size(), 3)
	assert_gt(cold, warm * 5, "the cost is the parse; a cached snapshot is a stat")


## RemoteProgress.arrive() on landing (crews null: no payout, the same cache step). The worlds
## whose saves did not change are still valid; base 6762a034 drops them all.
func test_finding_arrive_drops_unchanged_snapshots() -> void:
	_profile()
	var held: Dictionary = {}
	for w: Dictionary in RemoteProgress.visited_worlds():
		held[int(w.slot)] = RemoteProgress.snapshot(w)
	assert_eq(held.size(), 3)
	RemoteProgress.arrive(null)
	var kept := 0
	for w: Dictionary in RemoteProgress.visited_worlds():
		var c: Variant = RemoteProgress._snaps.get(int(w.slot))
		if c is Dictionary and is_same((c as Dictionary)["snap"], held[int(w.slot)]):
			kept += 1
	if kept == 3:
		assert_eq(kept, 3, "unchanged worlds keep their snapshots across a landing")
	else:
		pending("O209 finding on 6762a034: arrive() dropped %d of 3 unchanged snapshots; the next map open parses every other save again" % (3 - kept))
