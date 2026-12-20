extends Node
## [O128] O011 + O012 part 1 fixes together (applied in a disposable copy), with a profile rename
## right after the return flight's arrival, every file mutation of both killable. Built on
## tools/opus/o127/xfer_node.gd (same seed, same 1-cube-per-away-second crew stand-in).
## Original O127 header:
## [O127] Lose the departure write just as away income settles, then reconcile the retry.
## Driver pattern from tools/opus/o011/xfer_node.gd (O011 worker) and tools/opus/o126: one step of
## a planet transfer per process, so the LD_PRELOAD shim (tools/opus/o126/crashfs.c) can kill it
## before any file mutation under the save folder.
##
## What is added: the real RemoteProgress.arrive() runs on every world load, as
## slice_orbit.restore does on a landing AND on Continue, with a crew stand-in (Pay) whose catch_up
## pays exactly 1 cube per away second it is given. So the cubes paid ARE the away seconds paid,
## and a double or lost payment shows as a cube difference in the ledger.
##
## Phases (user args after --):
##   seed      Verdance pad save, real flight to Ochre, 600 s of play on Ochre counted for
##             Verdance (RemoteProgress.add_away + flush), Ochre pad save.
##   xfer      Ochre -> Verdance: travel_to_planet, prepare_arrival, arrive(), arrival checkpoint.
##   settle    Continue (+ arrive); if the trip rolled back, pad save and fly again; save; then a
##             fresh-state Continue (+ arrive) and the ledger.
## Always with --save-dir=NAME and a private XDG_DATA_HOME.

const LaunchScene := preload("res://tools/opus/o126/launch_scene.gd")
const AWAY_S := 600.0


## A crew of one Scoopie whose catch_up pays 1 cube per second of away play it receives.
class Pay extends OrbitCrews:
	var given: float = 0.0
	func catch_up(play_s: float, _pace: float = 1.0) -> Dictionary:
		given += play_s
		return {"cubes": play_s, "waiting_value": 0.0, "cells": 0, "hubs": [], "trade_mult": 1.0}


var _args: Dictionary = {}
var _paid: Array = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o128-"):
			_args[a.get_slice("=", 0).trim_prefix("--o128-")] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _arg(k: String, d: String = "") -> String:
	return str(_args.get(k, d))


func _crews() -> Pay:
	var globe := OrbitPlanet.new()
	globe.grid = SphereGrid.for_hex_size(2, 10.0)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	var c := Pay.new()
	c.setup(globe)
	c.crew = SphereCrew.new()
	var prior := SphereCrew.active
	c.crew.visuals = false
	c.crew.setup(globe.grid, globe.cells, null, SphereSurface.new(globe.grid.radius_m))
	SphereCrew.active = prior
	c.crew.hub_cell = 1
	c.crew.depot_cell = 1
	c.crew.spawn("scoopie", 0, 1, 1)
	c.globe = null  # arrive() then skips the site manager (no planet %)
	return c


## What slice_orbit.restore does after the crew is restored: pay this world's away time.
func _land() -> void:
	if Homeward.current_planet() != 0:
		return
	var res := RemoteProgress.arrive(_crews())
	_paid.append(float(res.get("cubes", 0.0)))
	print("[o128] arrive paid %.1f" % float(res.get("cubes", 0.0)))


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not CradleMode.persist:
		push_error("[o128] persist is off: pass --save-dir")
		get_tree().quit(3)
		return
	Loader.set_process(false)
	var code := 0
	match _arg("phase"):
		"seed":
			code = await _seed()
		"xfer":
			code = await _xfer(0, true)
		"continue":
			code = 0 if _continue() else 4
			_dump(_arg("out"))
		"settle":
			if not _continue():
				_dump(_arg("out"))
				get_tree().quit(5)
				return
			if Homeward.current_planet() != 0:
				SaveManager.save_game(false)
				code = await _xfer(0, true)
			if not SaveManager.save_game(false):
				code = 7
			# The next session: a fresh state, Continue, the landing code runs again.
			CradleMode.reload_for_profile()
			GameState.new_game()
			_paid.clear()
			if not _continue():
				code = 6
			_dump(_arg("out"))
		_:
			code = 2
	get_tree().quit(code)


func _continue() -> bool:
	var saved := CradleMode.read_continue_save()
	if saved.is_empty():
		return false
	if not SaveManager.load_game():
		return false
	_land()
	return true


func _seed() -> int:
	GameState.new_game()
	GameState.add_currency("cubes", BigNum.from_float(1000.0))
	GameState.add_currency("parts", BigNum.from_float(37.0))
	if not SaveManager.save_game(false):
		return 10
	if await _xfer(1, false) != 0:
		return 11
	GameState.add_currency("cubes", BigNum.from_float(50.0))  # Glass on Ochre
	RemoteProgress.add_away(CradleMode.worlds()[0], AWAY_S)
	CradleMode.save_profile()
	if not SaveManager.save_game(false):
		return 12
	return 0


func _xfer(k: int, land: bool) -> int:
	var sc := LaunchScene.new()
	sc.launching = true
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	GameState.flags["arrived_from_rocket"] = true
	if not Homeward.travel_to_planet(k, get_tree()):
		return 20
	await get_tree().process_frame
	Loader.active = false
	get_tree().current_scene = null
	sc.queue_free()
	await get_tree().process_frame
	OrbitSites.prepare_arrival()
	if land:
		_land()
	if not SaveManager.save_game(false):
		return 21
	print("[o128] arrival checkpoint written")
	if land and _arg("rename", "") != "":
		# The title's profile rename (ProfileSlots.rename on the current profile writes the profile).
		if not ProfileSlots.rename(SaveManager.profile_slot, _arg("rename")):
			return 22
		print("[o128] renamed")
	return 0


func _num(v: Variant) -> float:
	return BigNum.from_serialized(v).to_float() if v != null else 0.0


func _dump(out: String) -> void:
	var led := {}
	led["planet"] = Homeward.current_planet()
	led["slot"] = SaveManager.slot
	led["cubes"] = GameState.get_currency("cubes").to_float()
	led["remote_cubes"] = float(GameState.stats.get("remote_cubes", 0.0))
	led["claim_id"] = int(GameState.flags.get("landing_claim_id", 0))
	led["paid_this_load"] = _paid
	var worlds := []
	for w: Dictionary in CradleMode.worlds():
		worlds.append({"planet": str(w.get("planet", "verdance")), "slot": int(w.get("slot", -1)),
			"away_s": float(w.get("away_s", 0.0)), "claim": w.get("landing_claim", {})})
	led["worlds"] = worlds
	led["name"] = str(CradleMode.profile.get("name", ""))
	var slots := {}
	for w: Dictionary in CradleMode.worlds():
		var s := int(w.get("slot", -1))
		var d := SaveManager.read_world(SaveManager.slot_path(s))
		slots[str(s)] = null if d.is_empty() else {"cubes": _num(d.get("currencies", {}).get("cubes")),
			"remote_cubes": float(d.get("stats", {}).get("remote_cubes", 0.0)),
			"claim_id": int(d.get("flags", {}).get("landing_claim_id", 0))}
	led["slots"] = slots
	print("[o128] ledger ", JSON.stringify(led))
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(led, "  ", true))
		f.close()
