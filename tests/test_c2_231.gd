extends GutTest
## C231-C235 Save schema differential (docs/claude2/C231.md). Harness: tools/claude2/c231/schema_diff.gd.
## Everything here is a forced state (dictionaries built or cut by the test, loaded with production
## calls) except the optional real file, which a production autoplay run wrote.
## Run: godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_c2_231.gd -gexit
## Optional: C231_REAL=/abs/slot_0.save (a save a production run wrote), C231_VERBOSE=1 (tables).

const H := preload("res://tools/claude2/c231/schema_diff.gd")
const CORPUS := "res://tools/claude2/c231/corpus.json"

var _keep: Array
var _before: Dictionary
var _verbose: bool = OS.get_environment("C231_VERBOSE") != ""


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "c2_231_test"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.profile = CradleMode.default_profile()
	ProfileSlots.dev_summaries = {}


func after_each() -> void:
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.from_dict(_before)
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _say(line: String) -> void:
	if _verbose:
		print("[c231] ", line)


## Script and push errors since the last call (they are marked handled: the caller asserts on the count).
func _errors() -> int:
	var n: int = 0
	for e: Variant in get_errors():
		if not e.handled:
			n += 1
			e.handled = true
	return n


func _real() -> Dictionary:
	var path: String = OS.get_environment("C231_REAL")
	if path == "" or not FileAccess.file_exists(path):
		return {}
	return SaveManager.read_dict(path)


## What load_game does with a dict once it has picked it: {ok (shape accepted), errors, fp, p}.
func _load(d: Dictionary) -> Dictionary:
	var copy: Dictionary = H.js(d)
	if copy.is_empty() or not SaveManager.well_formed(copy):
		return {"ok": false, "errors": 0}
	_errors()
	GameState.from_dict(SaveManager.migrate(copy))
	Pace.sync_flags()
	return {"ok": true, "errors": _errors(), "fp": H.fingerprint(), "p": H.snapshot()}


func _path(p: Array) -> String:
	return "/".join(PackedStringArray(p.map(func(x: Variant) -> String: return str(x))))


# --- C231 ---------------------------------------------------------------------------------------

## A save that this build wrote loads to the same save: nothing is lost, changed or added.
func test_c231_write_projection_is_a_fixed_point() -> void:
	var cases: Dictionary = {"rich": H.rich_save()}
	var real: Dictionary = _real()
	if not real.is_empty():
		cases["real"] = real
	for name: String in cases:
		var d: Dictionary = cases[name]
		var want: Dictionary = d.duplicate(true)
		want.erase("saved_unix")
		var r: Dictionary = _load(d)
		assert_true(r["ok"], name)
		assert_eq(r["errors"], 0, "%s: no script stopped" % name)
		var df: Array = H.diff(want, r["p"])
		var leaves: Dictionary = {}
		H.flatten(want, "", leaves)
		gut.p("[c231] projection %s: %d leaves, lost %d, changed %d, gained %d" % [name, leaves.size(), df[0].size(), df[1].size(), df[2].size()])
		for i: int in 3:
			for k: String in (df[i] as Array).slice(0, 12):
				gut.p("[c231]   %s %s" % [["lost", "changed", "gained"][i], k])
		assert_eq(df[0].size() + df[1].size(), 0, "%s: a load loses and changes nothing" % name)
		for k: String in df[2]:  # Pace.sync_flags and Research add derived flags to a hand-built save
			assert_true(k.begins_with("/flags/"), "%s: gained only derived flags (%s)" % [name, k])
		var again: Dictionary = _load(r["p"])["p"]
		assert_eq(H.canon(again), H.canon(r["p"]), "%s: the loaded save loads to itself" % name)


## Which top-level keys does a load need? Each is erased in turn from a mid-game save.
## Pins the inferred table: the key, and which progress measures go down without it.
func test_c231_required_fields() -> void:
	var d: Dictionary = H.rich_save()
	var base: Dictionary = _load(d)["fp"]
	var got: Dictionary = {}
	for k: String in d.keys():
		var cut: Dictionary = d.duplicate(true)
		cut.erase(k)
		var r: Dictionary = _load(cut)
		assert_true(r["ok"], "%s missing: the shape check accepts it" % k)
		assert_eq(r["errors"], 0, "%s missing: no script stopped" % k)
		var delta: Array = H.fp_delta(base, r["fp"])
		got[k] = ",".join(PackedStringArray(delta[0])) + ("|up:" + ",".join(PackedStringArray(delta[1])) if not (delta[1] as Array).is_empty() else "")
		_say("required %-16s -> down[%s] up[%s]" % [k, ",".join(PackedStringArray(delta[0])), ",".join(PackedStringArray(delta[1]))])
	var want: Dictionary = {
		"version": "|up:upgrade_levels,flags", "created_unix": "", "saved_unix": "", "currencies": "cubes,parts", "income_ticks": "", "crew_sale_ticks": "",
		"upgrades": "upgrade_levels", "stats": "hexes,played", "flags": "flags", "world": "", "parts": "", "districts": "districts",
		"current_hub": "", "planet_state": "", "orbit": "orbit",
	}
	assert_eq(got, want, "the required-field table")


## Every top-level key set to each JSON type: the shape check either refuses the file (the copy
## before it loads) or the load runs without a script error.
func test_c231_wrong_types_at_the_top_level() -> void:
	var d: Dictionary = H.rich_save()
	var base: Dictionary = _load(d)["fp"]
	var refused: int = 0
	var accepted: int = 0
	var stopped: Array[String] = []
	var reset: Array[String] = []
	for k: String in d.keys():
		for i: int in H.WRONG.size():
			var bad: Dictionary = d.duplicate(true)
			if typeof(H.js({"v": d[k]})["v"]) == typeof(H.WRONG[i]):
				continue  # the right type
			bad[k] = H.WRONG[i]
			var r: Dictionary = _load(bad)
			if not r["ok"]:
				refused += 1
				continue
			accepted += 1
			if r["errors"] > 0:
				stopped.append("%s=%s" % [k, H.WRONG_NAMES[i]])
			elif not (H.fp_delta(base, r["fp"])[0] as Array).is_empty():
				reset.append("%s=%s" % [k, H.WRONG_NAMES[i]])
	gut.p("[c231] wrong types: %d cases, refused %d, accepted %d, script stopped %d %s, progress down %d %s" % [refused + accepted, refused, accepted,
		stopped.size(), str(stopped), reset.size(), str(reset)])
	assert_eq(refused + accepted, 75)
	assert_eq(stopped, [] as Array[String], "accepted wrong types that stop a script")
	assert_eq(reset, [] as Array[String], "accepted wrong types that lose progress")


# --- C232 ---------------------------------------------------------------------------------------

## One smallest save per migration branch; each loads to what the branch promises.
func test_c232_historical_fixtures() -> void:
	var fxs: Array = H.fixtures()
	var per_version: Dictionary = {}
	for fx: Dictionary in fxs:
		per_version[fx["v"]] = int(per_version.get(fx["v"], 0)) + 1
		assert_true(SaveManager.well_formed(H.js(fx["d"])), "%s: has a save's shape" % fx["id"])
		var r: Dictionary = _load(fx["d"])
		assert_eq(r["errors"], 0, "%s: no script stopped" % fx["id"])
		assert_eq(int(r["p"]["version"]), GameState.SAVE_VERSION, fx["id"])
		assert_eq(H.check(fx, r["p"]), "", fx["id"])
	gut.p("[c231] fixtures: %d, per written version %s" % [fxs.size(), str(per_version)])
	for v: int in range(0, GameState.SAVE_VERSION + 1):
		assert_true(per_version.has(v), "a fixture for version %d" % v)


## Each fixture is minimal: with any one of the keys it sets beyond the version's bare save taken
## away, the branch's outcome is no longer met (so no key in it is decoration).
func test_c232_fixtures_are_minimal() -> void:
	var decoration: Array[String] = []
	var checked: int = 0
	for fx: Dictionary in H.fixtures():
		var bare: Dictionary = H.base(int(fx["v"]))
		var extra: Array = []
		for p: Array in H.key_paths(fx["d"], 2):
			if not H.get_at(bare, p)[0] or H.canon(H.get_at(bare, p)[1]) != H.canon(H.get_at(fx["d"], p)[1]):
				if p.size() == 2 or not (H.get_at(fx["d"], p)[1] is Dictionary) or not H.get_at(bare, p)[0]:
					extra.append(p)
		var full: Dictionary = _load(fx["d"])["p"]
		for p: Array in extra:
			var cut: Dictionary = (fx["d"] as Dictionary).duplicate(true)
			if H.get_at(bare, p)[0]:
				H.set_at(cut, p, (H.get_at(bare, p)[1] as Variant))
			else:
				H.erase_at(cut, p)
			checked += 1
			var r: Dictionary = _load(cut)
			# A key is needed when the load comes out differently without it, or when the branch
			# used it up (the loaded save no longer holds the value the fixture set).
			var kept: Array = H.get_at(full, p)
			var used_up: bool = not kept[0] or H.canon(kept[1]) != H.canon(H.get_at(fx["d"], p)[1])
			if r["ok"] and H.canon(r["p"]) == H.canon(full) and not used_up:
				decoration.append("%s without %s" % [fx["id"], _path(p)])
	gut.p("[c231] minimality: %d single-key cuts, %d change nothing %s" % [checked, decoration.size(), str(decoration)])
	assert_eq(decoration, [] as Array[String])


# --- C231 / C233: the profile file ---------------------------------------------------------------

func _rich_profile() -> Dictionary:
	var p: Dictionary = CradleMode.default_profile()
	p.merge({"starseeds": 12.0, "starseeds_total": 40.0, "unlocked": true, "name": "Mika", "heirlooms": {"keen_scoop": 2},
		"saved_unix": 1765003600.0, "wren_relay": 1, "travel_upgrades": {"scoop_width": 3},
		"homeward": {"pct": {"verdance": 0.5}, "beats": ["first_light"], "relics": [], "techs": [], "whole_cells": true}}, true)
	var w2: Dictionary = (p["worlds"][0] as Dictionary).duplicate(true)
	w2.merge({"index": 1, "slot": 1, "claimed": 2}, true)
	(p["worlds"] as Array).append(w2)
	p["current"] = 1
	return H.js(p)


func _profile_fp(p: Variant) -> Dictionary:
	if not (p is Dictionary):
		return {"starseeds": 0.0, "total": 0.0, "unlocked": 0.0, "heirlooms": 0.0, "worlds": 0.0, "current": 0.0, "named": 0.0, "pct": 0.0}
	var d: Dictionary = p
	var hl: float = 0.0
	if d.get("heirlooms") is Dictionary:
		for k: Variant in d["heirlooms"]:
			hl += float(d["heirlooms"][k])
	var hw: Variant = d.get("homeward")
	return {"starseeds": float(d.get("starseeds", 0.0)), "total": float(d.get("starseeds_total", 0.0)), "unlocked": 1.0 if d.get("unlocked", false) else 0.0,
		"heirlooms": hl, "worlds": float((d.get("worlds", []) as Array).size()), "current": float(d.get("current", 0)),
		"named": 1.0 if d.has("name") else 0.0, "pct": float(((hw as Dictionary).get("pct", {}) as Dictionary).size()) if hw is Dictionary else 0.0}


## The profile file has no shape check: which keys does CradleMode.from_dict need, and which
## wrong types stop it? (A stopped from_dict leaves no profile; the next profile save writes a new one.)
func test_c231_profile_fields() -> void:
	var d: Dictionary = _rich_profile()
	_errors()
	var base: Dictionary = _profile_fp(CradleMode.from_dict(d.duplicate(true)))
	assert_eq(_errors(), 0)
	var again: Dictionary = H.js(CradleMode.from_dict(d.duplicate(true)))
	assert_eq(H.canon(H.js(CradleMode.from_dict(again.duplicate(true)))), H.canon(again), "a loaded profile loads to itself")
	var missing: Dictionary = {}
	for k: String in d.keys():
		var cut: Dictionary = d.duplicate(true)
		cut.erase(k)
		var got: Variant = CradleMode.from_dict(cut)
		assert_eq(_errors(), 0, "profile without %s: no script stopped" % k)
		missing[k] = ",".join(PackedStringArray(H.fp_delta(base, _profile_fp(got))[0]))
		_say("profile missing %-16s -> down[%s]" % [k, missing[k]])
	var stopped: Array[String] = []
	var reset: Array[String] = []
	var cases: int = 0
	for k: String in d.keys():
		for i: int in H.WRONG.size():
			if typeof(d[k]) == typeof(H.WRONG[i]):
				continue
			var bad: Dictionary = d.duplicate(true)
			bad[k] = H.WRONG[i]
			cases += 1
			var got: Variant = CradleMode.from_dict(bad)
			var down: Array = H.fp_delta(base, _profile_fp(got))[0]
			if _errors() > 0:
				stopped.append("%s=%s" % [k, H.WRONG_NAMES[i]])
			elif down.size() > (2 if k == "worlds" else 1 if k in ["starseeds", "starseeds_total", "unlocked", "heirlooms", "current", "name", "homeward"] else 0):  # no world list: no selected world either
				reset.append("%s=%s:%s" % [k, H.WRONG_NAMES[i], ",".join(PackedStringArray(down))])
	gut.p("[c231] profile: %d keys, missing -> %s" % [d.size(), str(missing)])
	gut.p("[c231] profile wrong types: %d cases, script stopped %d %s, more than its own field lost %d %s" % [cases, stopped.size(), str(stopped), reset.size(), str(reset)])
	assert_eq(cases, 60)
	assert_eq(reset, [] as Array[String], "a wrong type never costs more than its own field")
	if not stopped.is_empty():
		pending("REPRODUCED on base: %d of %d wrong-typed profile fields stop CradleMode.from_dict with a script error" % [stopped.size(), cases])


# --- C233 ---------------------------------------------------------------------------------------

func _fast(d: Dictionary) -> Dictionary:
	GameState.from_dict(SaveManager.migrate(d.duplicate(true)))
	return H.fingerprint()


## Every subset of the top-level keys of a mid-game save (2^15 partial dictionaries). All have a
## save's shape for load_game; the test counts those that load with less progress than the save
## held, and how many a completeness rule (the keys every build has written) would refuse.
func test_c233_partial_dictionaries_exhaustive() -> void:
	var d: Dictionary = H.rich_save()
	var keys: Array = d.keys()
	var base: Dictionary = _fast(d)
	var total: int = 1 << keys.size()
	var accepted: int = 0
	var reset: int = 0
	var gain: int = 0
	var caught: int = 0
	var left: Dictionary = {}
	var t0: int = Time.get_ticks_msec()
	_errors()
	for mask: int in range(1, total):  # 0 is the empty dict: load_game refuses it
		var part: Dictionary = {}
		for i: int in keys.size():
			if mask & (1 << i):
				part[keys[i]] = d[keys[i]]
		if not SaveManager.well_formed(part):
			continue
		accepted += 1
		var delta: Array = H.fp_delta(base, _fast(part))
		if not (delta[1] as Array).is_empty():
			gain += 1
		if (delta[0] as Array).is_empty():
			continue
		reset += 1
		if not H.complete(part):
			caught += 1
		else:
			var missing: Array[String] = []
			for k: String in keys:
				if not part.has(k):
					missing.append(k)
			for k: String in delta[0]:
				left[k] = true
	assert_eq(_errors(), 0, "no partial dictionary stops a script")
	gut.p("[c231] partial dicts: %d non-empty subsets of %d keys, accepted %d, progress down %d, progress up %d, refused by the completeness rule %d, still down after it %d (measures %s), %d ms" % [
		total - 1, keys.size(), accepted, reset, gain, caught, reset - caught, str(left.keys()), Time.get_ticks_msec() - t0])
	assert_eq(accepted, total - 1, "the shape check accepts every partial dictionary")
	assert_eq(reset, 32255)
	assert_gt(caught, 30000, "the rule refuses nearly all of them")


func _slot_cubes() -> float:
	return BigNum.from_serialized((SaveManager.read_dict(SaveManager.slot_path()).get("currencies", {}) as Dictionary).get("cubes", [0.0, 0.0])).to_float()


## The failing case, through the files: a save cut down to one key sits over a good backup.
## Today load_game returns true with an empty game and two saves later the progress is gone.
## With the proposed rule (docs/claude2/C231.md, C233) the backup loads instead.
func test_c233_partial_save_must_not_replace_progress() -> void:
	var good: Dictionary = H.rich_save()
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), good))
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), {"version": 7.0}))  # the good save is the .bak now
	GameState.new_game()
	_errors()
	assert_true(SaveManager.load_game())
	_errors()  # the proposed rule warns that the file was set aside
	var cubes: float = GameState.get_currency("cubes").to_float()
	if cubes < 1.0:
		assert_true(SaveManager.save_game(false))
		assert_true(SaveManager.save_game(false))
		var kept: bool = false
		for f: String in DirAccess.get_files_at(SaveManager.save_dir()):
			var c: Dictionary = SaveManager.read_dict(SaveManager.save_dir().path_join(f))
			if BigNum.from_serialized((c.get("currencies", {}) as Dictionary).get("cubes", [0.0, 0.0])).to_float() > 1.0:
				kept = true
		_errors()
		assert_false(kept, "base behaviour changed: some file still holds the progress")
		pending("REPRODUCED on base: {\"version\":7} loads as an empty game over a good backup and after two saves no file holds the 12,000 cubes")
		return
	assert_almost_eq(cubes, H.bn(good["currencies"]["cubes"]), 0.01, "the backup loaded")
	assert_true(SaveManager.save_game(false))
	assert_almost_eq(_slot_cubes(), cubes, 0.01)


## A save without its version key is a v0 save to migrate(): every step runs again on current data.
func test_c233_missing_version_runs_every_migration_again() -> void:
	var d: Dictionary = H.rich_save()
	var base: Dictionary = _load(d)["fp"]
	var levels: Array[int] = []
	var cur: Dictionary = d
	for i: int in 3:
		cur = cur.duplicate(true)
		cur.erase("version")
		var r: Dictionary = _load(cur)
		levels.append(int(r["fp"]["upgrade_levels"]))
		cur = r["p"]
	gut.p("[c231] no version key: upgrade levels %d -> %s over three loads (old_save_grant every time)" % [int(base["upgrade_levels"]), str(levels)])
	assert_eq(levels[0], int(base["upgrade_levels"]) + 9, "base: Compartment Size +4 and Scoop Speed +5 for free")
	assert_eq(levels[2], int(base["upgrade_levels"]) + 27)


## Single values inside the dictionaries that mend() drops: the load goes on and that balance or
## level starts from zero, while the save before it (.bak) is never looked at.
func test_c233_mended_values_reset_silently() -> void:
	var d: Dictionary = H.rich_save()
	var base: Dictionary = _load(d)["fp"]
	var rows: Array[String] = []
	var bads: Array = H.WRONG + [[1.0], [null, 0.0], -5.0, [-1.0, 2.0]]
	for path: Array in [["currencies", "cubes"], ["currencies", "parts"], ["upgrades", "scoop_width"], ["stats", "hexes_cleaned"], ["stats", "time_played"]]:
		var n_down: int = 0
		var n_err: int = 0
		for bad: Variant in bads:
			var m: Dictionary = d.duplicate(true)
			H.set_at(m, path, bad)
			var r: Dictionary = _load(m)
			if not r["ok"]:
				continue
			n_err += int(r["errors"] > 0)
			n_down += int(not (H.fp_delta(base, r["fp"])[0] as Array).is_empty())
		rows.append("%s: %d/%d load with less, %d stop a script" % [_path(path), n_down, bads.size(), n_err])
	gut.p("[c231] mended values: %s" % "; ".join(PackedStringArray(rows)))
	assert_eq(rows.size(), 5)


# --- C234 ---------------------------------------------------------------------------------------

## migrate -> load -> save, three times over, in memory: the first trip settles every fixture and
## the next two change nothing.
func test_c234_three_round_trips_in_memory() -> void:
	var cases: Array = H.fixtures()
	cases.append({"id": "rich", "d": H.rich_save()})
	var real: Dictionary = _real()
	if not real.is_empty():
		cases.append({"id": "real", "d": real})
	var drift: Array[String] = []
	for fx: Dictionary in cases:
		var p1: Dictionary = _load(fx["d"])["p"]
		var p2: Dictionary = _load(p1)["p"]
		var p3: Dictionary = _load(p2)["p"]
		if H.canon(p1) != H.canon(p2) or H.canon(p2) != H.canon(p3):
			var df: Array = H.diff(p1, p3)
			drift.append("%s: %s" % [fx["id"], str(df[0] + df[1] + df[2])])
	gut.p("[c231] round trips in memory: %d saves x 3, drifting %d %s" % [cases.size(), drift.size(), str(drift)])
	assert_eq(drift, [] as Array[String])


## The same through the files: write_dict, load_game, save_game, read the slot back; three times.
func test_c234_three_round_trips_through_files() -> void:
	var cases: Array = H.fixtures()
	cases.append({"id": "rich", "d": H.rich_save()})
	var drift: Array[String] = []
	var t0: int = Time.get_ticks_msec()
	for fx: Dictionary in cases:
		SaveManager.delete_save()
		assert_true(SaveManager.write_dict(SaveManager.slot_path(), fx["d"]), fx["id"])
		var seen: Array[String] = []
		for trip: int in 3:
			GameState.new_game()
			assert_true(SaveManager.load_game(), "%s trip %d loads" % [fx["id"], trip])
			assert_true(SaveManager.save_game(false), "%s trip %d saves" % [fx["id"], trip])
			var back: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
			back.erase("saved_unix")
			seen.append(H.canon(back))
		if seen[0] != seen[1] or seen[1] != seen[2]:
			drift.append(str(fx["id"]))
		elif fx.has("expect"):
			assert_eq(H.check(fx, JSON.parse_string(seen[2])), "", "%s after three trips" % fx["id"])
	assert_eq(_errors(), 0, "no script stopped")
	gut.p("[c231] round trips through files: %d saves x 3, drifting %d %s, %d ms" % [cases.size(), drift.size(), str(drift), Time.get_ticks_msec() - t0])
	assert_eq(drift, [] as Array[String])


## Each migration step run twice against once, on the fixtures of its version: which steps
## depend on the version key to run only once?
func test_c234_steps_run_twice() -> void:
	var steps: Dictionary = {
		1: func(d: Dictionary) -> Dictionary: return SaveManager.migrate_v2(d),
		2: func(d: Dictionary) -> Dictionary: return Pace.migrate_save(d),
		3: func(d: Dictionary) -> Dictionary: return SaveManager.migrate_v4(d),
		4: func(d: Dictionary) -> Dictionary: return SaveManager.drop_ledger(d),
		5: func(d: Dictionary) -> Dictionary: return SaveManager.drop_offline(d),
		6: func(d: Dictionary) -> Dictionary: return SaveManager.drop_planting(d),
	}
	var twice: Dictionary = {}
	for fx: Dictionary in H.fixtures():
		var v: int = fx["v"]
		if not steps.has(v):
			continue
		var once: Dictionary = (steps[v] as Callable).call(H.js(fx["d"]))
		var again: Dictionary = (steps[v] as Callable).call(H.js(once))
		if H.canon(H.js(once)) != H.canon(H.js(again)):
			var df: Array = H.diff(H.js(once), H.js(again))
			if not twice.has(v):
				twice[v] = []
			(twice[v] as Array).append("%s: %s" % [fx["id"], str(df[0] + df[1] + df[2])])
	gut.p("[c231] steps run twice, not idempotent: %s" % str(twice))
	var ids: Array = twice.keys()
	ids.sort()
	assert_eq(ids, [2, 3, 5], "the steps that are not safe to run again (v2->v3 pace grant, v3->v4 parts marker, v5->v6 clocks)")


## A current save whose version number is set back to each older version: what a second pass
## of the steps from there does to it.
func test_c234_version_set_back() -> void:
	var d: Dictionary = _load(H.rich_save())["p"]
	(d["flags"] as Dictionary)["research"] = {"done": ["haul_rig"], "active": {"id": "crew_radio", "dur": 120.0, "start": 1300.0}}
	(d["flags"] as Dictionary)["rocket_ready_at"] = 1400.0
	d = _load(d)["p"]
	var base: Dictionary = H.fingerprint()
	var changed: Dictionary = {}
	for v: int in range(0, GameState.SAVE_VERSION + 1):
		var back: Dictionary = d.duplicate(true)
		back["version"] = float(v)
		var r: Dictionary = _load(back)
		assert_eq(r["errors"], 0)
		var df: Array = H.diff(d, r["p"])
		changed[v] = df[0] + df[1] + df[2]
		_say("version set back to %d: %s" % [v, str(changed[v])])
	gut.p("[c231] version set back: leaves changed per version %s" % str(changed.keys().map(func(v: int) -> String: return "%d:%d" % [v, (changed[v] as Array).size()])))
	assert_eq((changed[7] as Array).size(), 0)
	assert_eq((changed[6] as Array).size(), 1, "v6: only the planting_dropped mark")
	assert_true((changed[2] as Array).has("/upgrades/scoop_speed"), "v2: the pace grant is paid again")
	assert_false((changed[3] as Array).has("/upgrades/scoop_speed"))


# --- C235 ---------------------------------------------------------------------------------------

## The mutation pool: every key path two levels deep erased, set to each wrong JSON type, and the
## version set back. A mutation set "fails" when the load is accepted and then stops a script,
## loses progress or gains it.
func _pool(d: Dictionary) -> Array:
	var pool: Array = []
	for p: Array in H.key_paths(d, 2):
		pool.append([p, "erase", null])
		var here: Variant = H.get_at(d, p)[1]
		for i: int in H.WRONG.size():
			if typeof(here) != typeof(H.WRONG[i]):
				pool.append([p, "set", H.WRONG[i]])
	for v: int in range(0, GameState.SAVE_VERSION):
		pool.append([["version"], "set", float(v)])
	pool.append([["version"], "set", -1.0])
	pool.append([["current_hub"], "set", 1.0])
	pool.append([["current_hub"], "set", 5.0])
	pool.append([["current_hub"], "set", -1.0])
	pool.append([["created_unix"], "set", INF])
	pool.append([["currencies", "cubes"], "set", [INF, 0.0]])
	pool.append([["currencies", "cubes"], "set", [1.0, 400.0]])
	return pool


var _base_fp: Dictionary = {}
var _base_d: Dictionary = {}


func _why(muts: Array) -> String:
	var r: Dictionary = _load(H.mutated(_base_d, muts))
	if not r["ok"]:
		return ""
	if r["errors"] > 0:
		return "script stopped"
	var delta: Array = H.fp_delta(_base_fp, r["fp"])
	if not (delta[0] as Array).is_empty():
		return "less: " + ",".join(PackedStringArray(delta[0]))
	if not (delta[1] as Array).is_empty():
		return "more: " + ",".join(PackedStringArray(delta[1]))
	return ""


## Shrinks the whole pool to single-field cases and checks them against the committed corpus
## (tools/claude2/c231/corpus.json). C231_WRITE_CORPUS=/abs/path writes a new one.
func test_c235_single_field_corpus() -> void:
	_base_d = H.rich_save()
	_base_fp = _load(_base_d)["fp"]
	var pool: Array = _pool(_base_d)
	var singles: Array = []
	var quiet: Array = []
	var refused: int = 0
	for m: Array in pool:
		var why: String = _why([m])
		if why != "":
			singles.append({"mutation": H.mut_name(m), "path": _path(m[0]), "kind": m[1], "value": m[2], "effect": why})
		else:
			quiet.append(m)
			refused += int(not _load(H.mutated(_base_d, [m]))["ok"])
	# Combinations: ddmin over the mutations that are harmless (or refused) alone.
	var combos: Array = []
	var stats: Dictionary = {}
	var rest: Array = quiet.duplicate()
	var failing := func(ms: Array) -> bool: return _why(ms) != ""
	while rest.size() >= 2 and failing.call(rest) and combos.size() < 40:
		var small: Array = H.shrink(rest, failing, stats)
		combos.append({"mutations": small.map(func(m: Array) -> String: return H.mut_name(m)), "effect": _why(small)})
		rest.erase(small[0])
	gut.p("[c231] corpus: pool %d mutations, %d fail alone, %d refused by the shape check, %d harmless; combinations of harmless ones that fail: %d (ddmin calls %d)" % [
		pool.size(), singles.size(), refused, quiet.size() - refused, combos.size(), int(stats.get("calls", 0))])
	for c: Dictionary in combos:
		gut.p("[c231]   combo %s -> %s" % [str(c["mutations"]), c["effect"]])
	var by_effect: Dictionary = {}
	for s: Dictionary in singles:
		var e: String = str(s["effect"])
		by_effect[e] = int(by_effect.get(e, 0)) + 1
	gut.p("[c231] corpus effects: %s" % str(by_effect))
	_errors()  # the engine warns "Exponent too high" when it parses the pool's cubes = [1, 400]
	var out: String = OS.get_environment("C231_WRITE_CORPUS")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify({"base": "tools/claude2/c231/schema_diff.gd rich_save()", "singles": singles, "combos": combos}, "\t"))
		f.close()
	if not FileAccess.file_exists(CORPUS):
		pending("no corpus file yet")
		return
	var corpus: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CORPUS))
	_errors()  # the same engine warning for the corpus's 1e+400
	var want: Dictionary = {}
	for s: Dictionary in corpus["singles"]:
		want[s["mutation"]] = s["effect"]
	var got: Dictionary = {}
	for s: Dictionary in singles:
		got[s["mutation"]] = s["effect"]
	assert_eq(got.size(), want.size(), "as many single-field cases as the corpus")
	for k: String in want:
		assert_eq(str(got.get(k, "(loads clean)")), str(want[k]), k)
	assert_eq(combos.size(), (corpus["combos"] as Array).size(), "combinations")


# --- C232 finding: the Signal Jammer refund ---------------------------------------------------------------

## One jammer in the district the player stands in is one refund (900 cubes, 42 parts). Every build
## wrote that district twice (to_dict: "world" and districts[str(current_hub)]) and drop_ledger
## counts both copies, so base pays 1800 cubes and 84 parts.
func test_c232_jammer_refund_is_paid_once() -> void:
	var fx: Dictionary = {}
	for f: Dictionary in H.fixtures():
		if f["id"] == "v4_jammer_current_district":
			fx = f
	var r: Dictionary = _load(fx["d"])
	var cubes: float = H.bn(r["p"]["currencies"]["cubes"])
	var parts: float = H.bn(r["p"]["currencies"]["parts"])
	gut.p("[c231] one jammer at the current district refunds %s cubes, %s parts" % [str(cubes), str(parts)])
	if is_equal_approx(cubes, 1800.0) and is_equal_approx(parts, 84.0):
		pending("REPRODUCED on base: a v4 save with one Signal Jammer at the current district is refunded twice (1800 cubes, 84 parts)")
		return
	assert_almost_eq(cubes, 900.0, 0.01)
	assert_almost_eq(parts, 42.0, 0.01)


# --- C233 finding: the profile file ---------------------------------------------------------------

## One wrong-typed value in the profile file (JSON writes NaN as null), through the files:
## load_profile, then two profile saves. Does any copy still hold the Starseeds and heirlooms?
func test_c233_profile_with_one_null_field() -> void:
	var good: Dictionary = _rich_profile()
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), good))
	var bad: Dictionary = good.duplicate(true)
	bad["starseeds_total"] = null
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), bad))  # the good profile is the .bak now
	CradleMode.profile = {}
	_errors()
	CradleMode.load_profile()
	var stopped: int = _errors()
	var loaded: Dictionary = _profile_fp(CradleMode.to_dict())
	assert_true(CradleMode.save_profile())
	assert_true(CradleMode.save_profile())
	var holders: Array[String] = []
	for f: String in DirAccess.get_files_at(SaveManager.save_dir()):
		var c: Dictionary = SaveManager.read_dict(SaveManager.save_dir().path_join(f))
		if float(c.get("starseeds", 0.0) if c.get("starseeds", 0.0) is float else 0.0) > 1.0:
			holders.append(f)
	_errors()
	gut.p("[c231] profile with starseeds_total null: script errors %d, loaded %s, files that still hold the Starseeds after two saves: %s" % [stopped, str(loaded), str(holders)])
	if loaded["starseeds"] < 1.0:
		assert_eq(stopped, 1, "base: from_dict stops at the null")
		pending("REPRODUCED on base: a profile with one null number loads as a new profile (0 Starseeds, 1 world); files still holding the old one after two saves: %s" % str(holders))
		return
	assert_almost_eq(float(loaded["starseeds"]), 12.0, 0.01, "the other fields load")
	assert_eq(float(loaded["heirlooms"]), 2.0)
	assert_eq(float(loaded["worlds"]), 2.0)
