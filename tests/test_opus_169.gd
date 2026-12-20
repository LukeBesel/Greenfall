extends GutTest
## O169 (docs/opus/O169.md): three consecutive remote settlements against a fully reloaded
## independent ledger.
##
## Real production calls: RemoteProgress.add_away / credit_elapsed / landing_claim / arrive,
## CradleMode.save_profile / load_profile / from_dict, SaveManager.write_dict / read_save (the real
## write-then-rename with its .bak and the real fallback to it), GameState.add_away_cubes. Files go
## to user://o169/ (run with an isolated XDG_DATA_HOME). Stand-ins:
##  - the home world's slot is a small file {cubes, flags} written with SaveManager.write_dict (the
##    real save_game needs a loaded world); it holds exactly what arrive() reconciles against:
##    flags.landing_claim_id and the wallet;
##  - OrbitCrews.catch_up pays 1 cube per away second handed to it (an exact, independent ledger).
##
## Each settlement: Lumi plays T s on world B (home A's record gets the time, profile flushed as every
## save does), flies home (departure profile write), the home slot is read from disk, arrive() pays,
## the slot is saved. Then a FULL reload: statics reset, profile and slot read back from disk, and
## arrive() runs again as a Continue onto home does (it must pay nothing new). Then Lumi plays 60 s at
## home (B's record grows, the profile is written again) and leaves. After three settlements, one
## more full reload + Continue. Ledger: cubes in the home slot on disk == seconds played away.
##
## Fault per settlement k (1..3), applied right after that landing's writes, before the reload:
##  - slot_lost: the home slot write never lands (crash after arrive, before the save);
##  - profile_bak: profile.save becomes unreadable after the slot checkpoint but before the profile
##    write that follows it (SaveManager._saved); read_save falls back to profile.save.bak: the
##    departure write, which still holds the stay that was just paid;
##  - profile_rollback: after every write of the landing, an older profile copy (the departure
##    write) replaces profile.save (a cloud copy from another machine, a restored backup);
##  - both: slot write lost and profile damaged.

const DIR := "user://o169"
const STAYS: Array[float] = [300.0, 450.0, 600.0]


class PayCrews extends OrbitCrews:
	var calls: Array[float] = []

	func catch_up(play_s: float, _pace: float = 1.0) -> Dictionary:
		calls.append(play_s)
		return {"cubes": play_s, "waiting_value": 0.0, "cells": 0, "units": play_s}


var _keep := {}
var _made: Array[Object] = []
var _slot_path := ""


func before_each() -> void:
	_keep = {"cubes": GameState.get_currency("cubes"), "persist": CradleMode.persist, "profile": CradleMode.profile.duplicate(true),
		"flags": GameState.flags.duplicate(true), "stats": GameState.stats.duplicate(true), "orbit": GameState.orbit.duplicate(true),
		"override": CradleMode.path_override}
	DirAccess.make_dir_recursive_absolute(DIR)
	for f: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR.path_join(f))
	CradleMode.persist = true
	CradleMode.path_override = DIR.path_join("profile.save")
	_slot_path = DIR.path_join("home_slot.save")
	_reset_statics()


func after_each() -> void:
	GameState.currencies["cubes"] = _keep["cubes"]
	CradleMode.persist = _keep["persist"]
	CradleMode.profile = _keep["profile"]
	CradleMode.path_override = _keep["override"]
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]
	GameState.orbit = _keep["orbit"]
	_reset_statics()
	for o: Object in _made:
		if is_instance_valid(o):
			o.free()
	_made.clear()


func _reset_statics() -> void:
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


func _crews() -> PayCrews:
	var c := PayCrews.new()
	c.crew = SphereCrew.new()
	c.crew.units.append({"type": "scoopie", "tier": 0, "role": "clean", "hub": 0})
	_made.append(c.crew)
	_made.append(c)
	return c


## A fresh two-world profile on disk (A = home, index 0; B = index 1, slot 1), home slot with 0 cubes.
func _fresh() -> void:
	CradleMode.profile = CradleMode.default_profile()
	var b: Dictionary = CradleMode._add_world(1)
	b["visited"] = true
	CradleMode.profile["current"] = 0
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	GameState.flags = {}
	GameState.orbit = {}
	assert_true(CradleMode.save_profile())
	_save_slot()


func _save_slot() -> bool:
	return SaveManager.write_dict(_slot_path, {"cubes": GameState.get_currency("cubes").to_float(), "flags": GameState.flags.duplicate(true)})


func _load_slot() -> void:
	var d: Dictionary = SaveManager.read_save(_slot_path)
	GameState.currencies["cubes"] = BigNum.from_float(float(d.get("cubes", 0.0)))
	GameState.flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	GameState.orbit = {}


## A full reload: every static and the in-memory profile and slot dropped, read back from disk.
func _reload() -> void:
	_reset_statics()
	CradleMode.profile = {}
	CradleMode.load_profile()
	_load_slot()


func _home() -> Dictionary:
	return CradleMode.worlds()[0]


func _play_on(world_index: int, secs: float) -> void:
	# Lumi is on world_index: every other visited world's record gets the time (RemoteProgress.tick).
	CradleMode.profile["current"] = world_index
	for k: int in int(secs):
		var other: Dictionary = CradleMode.worlds()[1 - world_index]
		RemoteProgress.add_away(other, 1.0)
	RemoteProgress._dirty = true
	RemoteProgress.flush()  # with every save of the game


func _corrupt_profile() -> void:
	var f := FileAccess.open(CradleMode.profile_path(), FileAccess.WRITE)
	f.store_string("not a save")
	f.close()


## Runs three settlements; fault (none / slot_lost / profile_bak) at settlement `at`. Returns the ledger.
func _run(fault: String, at: int) -> Dictionary:
	_fresh()
	var c := _crews()
	var played := 0.0
	var paid_calls: Array[float] = []
	for k: int in STAYS.size():
		# On B, the home record accumulates.
		_play_on(1, STAYS[k])
		played += STAYS[k]
		# Fly home: departure profile write, then the home slot is loaded and arrive() pays.
		CradleMode.profile["current"] = 0
		assert_true(CradleMode.save_profile())
		var departure: PackedByteArray = FileAccess.get_file_as_bytes(CradleMode.profile_path())
		_load_slot()
		RemoteProgress.arrive(c)
		var here: bool = k + 1 == at
		var lose_slot: bool = (fault == "slot_lost" or fault == "both") and here
		if not lose_slot:
			_save_slot()
			if (fault == "profile_bak" or fault == "both") and here:
				_corrupt_profile()  # damaged before SaveManager._saved writes the profile again
			else:
				CradleMode.save_profile()  # SaveManager._saved: the profile follows every slot checkpoint
		elif fault == "both":
			_corrupt_profile()
		if fault == "profile_rollback" and here:
			# An older copy of the profile comes back (Steam Cloud's newest-wins with another
			# machine's copy, a restored backup): the departure write, which still lists the stay.
			var f := FileAccess.open(CradleMode.profile_path(), FileAccess.WRITE)
			f.store_buffer(departure)
			f.close()
		# Full reload, then Continue onto home: arrive() again.
		_reload()
		RemoteProgress.arrive(c)
		_save_slot()
		RemoteProgress.flush()
		# A minute at home (B's record grows, the profile is written), then leave for B.
		_play_on(0, 60.0)
		_save_slot()
	_reload()
	RemoteProgress.arrive(c)
	_save_slot()
	var disk: Dictionary = SaveManager.read_save(_slot_path)
	return {"played": played, "slot_cubes": float(disk.get("cubes", -1.0)), "calls": c.calls.duplicate(),
		"paid_s": c.calls.reduce(func(a: float, b: float) -> float: return a + b, 0.0),
		"open_claim": _home().has("landing_claim"), "claim_id": int((disk.get("flags", {}) as Dictionary).get("landing_claim_id", 0))}


func _report(tag: String, r: Dictionary) -> void:
	gut.p("[o169] %s: played away %.0f s, home slot cubes on disk %.0f, catch_up calls %s, claim id %d" % [tag, r["played"], r["slot_cubes"], str(r["calls"]), r["claim_id"]])


func test_clean_three_settlements_pay_each_second_once() -> void:
	var r := _run("none", 0)
	_report("clean", r)
	assert_almost_eq(float(r["slot_cubes"]), float(r["played"]), 1e-6, "every away second paid once")
	assert_eq(int(r["claim_id"]), 3, "three claims")


func test_lost_slot_write_is_repaid_once() -> void:
	for at: int in [1, 2, 3]:
		var r := _run("slot_lost", at)
		_report("slot_lost at %d" % at, r)
		assert_almost_eq(float(r["slot_cubes"]), float(r["played"]), 1e-6, "slot lost at settlement %d: paid once" % at)


## The defect: a profile that falls back to its .bak right after a landing holds the stay that was
## just paid (and the claim before it); the slot already records the newer claim, so landing_claim
## reads the old claim as paid and pays the stay's away_s a second time.
func test_profile_fallback_to_backup_does_not_pay_a_stay_twice() -> void:
	for at: int in [1, 2, 3]:
		var r := _run("profile_bak", at)
		_report("profile_bak at %d" % at, r)
		assert_almost_eq(float(r["slot_cubes"]), float(r["played"]), 1e-6, "profile .bak at settlement %d: paid once (slot %.0f, played %.0f)" % [at, r["slot_cubes"], r["played"]])


func test_profile_rolled_back_to_its_departure_copy_does_not_pay_a_stay_twice() -> void:
	for at: int in [1, 2, 3]:
		var r := _run("profile_rollback", at)
		_report("profile_rollback at %d" % at, r)
		assert_almost_eq(float(r["slot_cubes"]), float(r["played"]), 1e-6, "profile rolled back at settlement %d: paid once (slot %.0f, played %.0f)" % [at, r["slot_cubes"], r["played"]])


## Both at once: the slot write lost and the profile back on its .bak. The stay must still be paid
## (once) on the next landing.
func test_lost_slot_and_profile_backup_pay_once() -> void:
	for at: int in [1, 2, 3]:
		var r := _run("both", at)
		_report("both at %d" % at, r)
		assert_almost_eq(float(r["slot_cubes"]), float(r["played"]), 1e-6, "slot lost + profile .bak at settlement %d: paid once" % at)
