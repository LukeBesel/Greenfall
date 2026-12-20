extends GutTest
## O179 (docs/opus/O179.md): every estimate the game shows for a parked planet, before and after the
## system time "changes", without touching the host clock. The time sources a clock change reaches
## are injected into the fixture only: the save's saved_unix (GameState.to_dict stamps the system
## clock), the profile's saved_unix / last_unix / started_unix (CradleMode), GameState.saved_unix,
## and the save FILE's modification time (RemoteProgress.snapshot caches by it), moved with
## `touch -d @T` on the fixture file in an isolated user:// dir.
## Real production calls: RemoteProgress.snapshot / pending / estimate_gain / saved_pct,
## Homeward.planet_clean / clean_share / leave_ready / projected, TelescopeView._globe_info and
## ago_text, SaveManager.write_dict / read_world, CradleMode profile JSON round trip.
## Expected: every number is identical; only the "Last visit" text may change (it is a clock).

const NOW_SHIFTS: Array = [-400.0 * 86400.0, -7200.0, -1.0, 1.0, 3600.0, 7200.0, 400.0 * 86400.0]
const ABS_STAMPS: Array = [0.0, -1.0, 1.0, 2147483647.0, 2147483648.0, 4294967296.0, 1e15]

var _keep: Array = []


func before_each() -> void:
	_keep = [CradleMode.persist, CradleMode.profile.duplicate(true), SaveManager.slot, SaveManager.dev_dir, GameState.saved_unix,
		GameState.flags.duplicate(true)]
	CradleMode.persist = false
	RemoteProgress._acc = 0.0
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
	SaveManager.dev_dir = "o179_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.profile = CradleMode.from_dict({"current": 0, "worlds": [
		{"index": 0, "slot": 0, "name": "Verdance", "planet": "verdance"},
		{"index": 2, "slot": 12, "name": "Ochre", "planet": "ochre", "away_s": 900.0}]})
	DirAccess.make_dir_recursive_absolute(SaveManager.slot_path(0).get_base_dir())
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), {"saved_unix": 1.0}))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(12), _ochre_save(Time.get_unix_time_from_system() - 3600.0)))


func after_each() -> void:
	var dir := SaveManager.slot_path(0).get_base_dir()
	for s: int in [0, 12]:
		DirAccess.remove_absolute(SaveManager.slot_path(s))
		DirAccess.remove_absolute(SaveManager.slot_path(s) + ".bak")
	DirAccess.remove_absolute(dir)
	CradleMode.persist = _keep[0]
	CradleMode.profile = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.dev_dir = _keep[3]
	GameState.saved_unix = _keep[4]
	GameState.flags = _keep[5]
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false


func _ochre_save(stamp: float) -> Dictionary:
	return {"saved_unix": stamp, "current_hub": 0,
		"orbit": {"schema": 1, "planet_id": "ochre",
			"robots": {"v": 1, "robots": [
				{"name": "A", "type": "scoopie", "tier": 1, "hub": 500, "dir": [0, 1, 0]},
				{"name": "B", "type": "scoopie", "tier": 0, "hub": 500, "dir": [0, 1, 0]},
				{"name": "C", "type": "haulbug", "tier": 0, "hub": 500, "dir": [0, 1, 0]}]},
			"crew_regions": {"pct": [1200, 10000], "hubs": {"500": [80000.0, 0.0, 3000, 76000.0]}},
			"hub_worlds": {"0": {"hub_level": 3}}}}


func _ochre() -> Dictionary:
	return CradleMode.worlds()[1]


## Every estimate shown for Ochre, as one dictionary (the "Last visit" line kept apart).
func _estimates() -> Dictionary:
	var w: Dictionary = _ochre()
	var snap: Dictionary = RemoteProgress.snapshot(w)
	var p: Dictionary = RemoteProgress.pending(snap, w)
	var k: int = Homeward.planet_index("ochre")
	var info: String = TelescopeView._globe_info({"world": w, "id": "ochre", "name": "Ochre"}, snap, true)
	var lines: PackedStringArray = info.split("\n")
	var visit: String = ""
	var kept: Array = []
	for l: String in lines:
		if l.contains("Last visit"):
			visit = l
		else:
			kept.append(l)
	return {
		"money": float(p["cubes"]) + float(p["waiting_value"]), "units": float(p["units"]), "cells": int(p.get("cells", 0)),
		"gain": float(p.get("gain", 0.0)), "estimate_gain": RemoteProgress.estimate_gain(w), "saved_pct": RemoteProgress.saved_pct(w),
		"planet_clean": Homeward.planet_clean(k), "clean_share": Homeward.clean_share(k), "leave_ready": Homeward.leave_ready(k),
		"projected": Homeward.projected(k), "info": "\n".join(PackedStringArray(kept)), "visit": visit,
	}


func _same(a: Dictionary, b: Dictionary, what: String) -> void:
	for key: String in a:
		if key == "visit":
			continue
		if a[key] is float:
			assert_almost_eq(float(b[key]), float(a[key]), 1e-9 * maxf(1.0, absf(float(a[key]))), "%s: %s" % [what, key])
		else:
			assert_eq(b[key], a[key], "%s: %s" % [what, key])


func _touch(path: String, unix: int) -> int:
	return OS.execute("touch", ["-m", "-d", "@%d" % unix, ProjectSettings.globalize_path(path)])


func test_estimates_ignore_the_save_stamp() -> void:
	var base: Dictionary = _estimates()
	assert_gt(float(base["money"]), 0.0)
	assert_gt(float(base["estimate_gain"]), 0.0)
	gut.p("baseline: money %.4f units %.2f gain %.6f planet_clean %.6f '%s' | %s" % [base["money"], base["units"], base["gain"], base["planet_clean"], str(base["info"]).replace("\n", " / "), base["visit"]])
	var now: float = Time.get_unix_time_from_system()
	var stamps: Array = []
	for s: float in NOW_SHIFTS:
		stamps.append(now + s)
	stamps.append_array(ABS_STAMPS)
	for st: float in stamps:
		assert_true(SaveManager.write_dict(SaveManager.slot_path(12), _ochre_save(st)))
		RemoteProgress._snaps.clear()  # a new session reads the save again
		var e: Dictionary = _estimates()
		gut.p("saved_unix %.0f: visit '%s'" % [st, e["visit"]])
		_same(base, e, "saved_unix %.0f" % st)


func test_estimates_ignore_profile_and_game_stamps() -> void:
	var base: Dictionary = _estimates()
	var now: float = Time.get_unix_time_from_system()
	for s: float in NOW_SHIFTS + ABS_STAMPS:
		var st: float = s if absf(s) > 1e6 or s <= 1.0 else now + s
		var d: Dictionary = CradleMode.to_dict()
		d["saved_unix"] = st
		for w: Dictionary in d["worlds"]:
			w["last_unix"] = st
			w["started_unix"] = st
		CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(d)))
		GameState.saved_unix = st
		_same(base, _estimates(), "profile / game stamp %.0f" % st)


## The file's mtime is what a host-clock change really moves: a save written while the clock was
## set back carries an older mtime than the one cached. The cache must read it again.
func test_estimates_follow_the_file_not_its_mtime() -> void:
	var base: Dictionary = _estimates()
	var p: String = SaveManager.slot_path(12)
	var now: int = int(Time.get_unix_time_from_system())
	for t: int in [now - 400 * 86400, now - 7200, now + 7200, now + 400 * 86400, 1, 2147483648]:
		assert_eq(_touch(p, t), 0, "touch")
		_same(base, _estimates(), "mtime moved to %d (same content)" % t)
	# Content changes AND the clock went back: a smaller crew region, written with an older mtime.
	var smaller: Dictionary = _ochre_save(now - 3600.0)
	smaller["orbit"]["crew_regions"]["hubs"]["500"] = [100.0, 0.0, 300, 100.0]
	assert_true(SaveManager.write_dict(p, smaller))
	assert_eq(_touch(p, now - 400 * 86400), 0)
	var after: Dictionary = _estimates()
	gut.p("content changed, mtime set back 400 days: money %.4f -> %.4f, gain %.6f -> %.6f" % [base["money"], after["money"], base["gain"], after["gain"]])
	assert_ne(float(after["gain"]), float(base["gain"]), "the new content is read (mtime differs from the cached one)")
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
	_same(_estimates(), after, "a fresh read agrees with the cached one")


## Play time moves the estimate, the clock does not: 60 s of ticks, then the same 60 s with every
## stamp moved, give the same result.
func test_play_time_moves_the_estimate_and_the_clock_does_not() -> void:
	var step: float = 1.0 / GameState.SIM_HZ
	for i: int in 600:
		RemoteProgress.tick(step)
	RemoteProgress.credit_elapsed()
	var a: Dictionary = _estimates()
	assert_almost_eq(RemoteProgress.away_s(_ochre()), 960.0, 1e-9)
	_ochre()["away_s"] = 900.0
	RemoteProgress._gains.clear()
	assert_true(SaveManager.write_dict(SaveManager.slot_path(12), _ochre_save(Time.get_unix_time_from_system() + 400.0 * 86400.0)))
	GameState.saved_unix = 1.0
	for i: int in 600:
		RemoteProgress.tick(step)
	RemoteProgress.credit_elapsed()
	_same(a, _estimates(), "same play time, every stamp moved")
