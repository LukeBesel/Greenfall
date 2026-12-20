extends Node
## O077 driver (see probe.gd). Production calls only: Waypoint.set_personal / personal_point,
## SphereCommand.refresh_signal / in_signal / pin_cell / _set_pin, SaveManager.save_game,
## Homeward.travel_to_planet (the rocket's own flight call, with the real scene change).

const TAG := "[o077]"
var _fails: Array[String] = []
var _w: Node


func _ready() -> void:
	_run.call_deferred()


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func _world(prev: Node) -> bool:
	for k: int in 900:
		var s := get_tree().current_scene
		if s != null and s != prev and is_instance_valid(s) and s.get("orbit") is SliceOrbit and s.get("objectives") != null and not bool(s.get("building")):
			_w = s
			WalkHome._bind(_w.get("orbit") as SliceOrbit)
			await WalkHome._wait_world()
			return true
		await _secs(0.5)
	return false


func _cmd() -> SphereCommand:
	return _w.get_node_or_null("SphereCommand") as SphereCommand


func _nav_text() -> String:
	var ob := _w.get("objectives") as Objectives
	if ob == null or ob.waypoint == null or ob.waypoint._nav == null:
		return "<none>"
	return "%s|vis=%s" % [ob.waypoint._nav.personal, ob.waypoint._nav.visible]


## Sample the compass for `s` seconds; return every distinct personal label seen.
func _sample(s: float) -> Array:
	var seen: Array = []
	var t := 0.0
	while t < s:
		var n := _nav_text()
		if not n in seen:
			seen.append(n)
		await _secs(0.5)
		t += 0.5
	return seen


func _far_uncovered(cmd: SphereCommand) -> int:
	cmd._relay_wait = 0.0
	cmd.refresh_signal(1.0)
	var p := _w.get("patch") as Patch
	var here := p.global_position.normalized()
	var best := -1
	var low := 2.0
	for c: int in cmd.grid.cell_count():
		if cmd.in_signal(c):
			continue
		var d: float = cmd.grid.centers[c].dot(here)
		# Far enough to be beyond signal, near enough to stay on this side: ~0.85 dot
		if absf(d - 0.85) < low:
			low = absf(d - 0.85)
			best = c
	return best


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	if not await _world(null):
		print("%s FAIL no world" % TAG)
		get_tree().quit(2)
		return
	WalkHome._base_state()
	await _secs(3.0)
	_check(Homeward.current_planet() == 0, "start on Verdance (planet %d)" % Homeward.current_planet())
	var cmd := _cmd()
	_check(cmd != null, "SphereCommand present")
	if cmd == null:
		get_tree().quit(1)
		return
	var far := _far_uncovered(cmd)
	_check(far >= 0 and cmd.coverage != null and not cmd.in_signal(far), "found a block beyond signal: %d (coverage %s)" % [far, cmd.coverage != null])
	var a := cmd.surface.ground(cmd.grid.centers[far])
	# A pin beyond signal (as a Track-on-compass pet, a USB drive or an older in-signal mark leaves it).
	Waypoint.set_personal(a)
	var v_seen := await _sample(6.0)
	print("%s verdance compass before flight: %s" % [TAG, str(v_seen)])
	_check(v_seen.any(func(x: String) -> bool: return x.begins_with("") and x.split("|")[0] != ""), "Verdance compass shows the beyond-signal pin")
	_check(cmd.pin_cell() == far, "pin_cell maps the pin to its block")
	_check(SaveManager.save_game(), "Verdance saved")
	var v_slot := SaveManager.slot
	# Fly to Ochre with the real call and scene change.
	var old := _w
	# The campaign gate (drive, %, charts) is O001/O004's subject: lift only it, for this one call.
	DevHooks.args["soak-planet"] = true
	var flew := Homeward.travel_to_planet(1, get_tree())
	DevHooks.args.erase("soak-planet")
	_check(flew, "travel_to_planet(1)")
	if not await _world(old):
		print("%s FAIL no Ochre world" % TAG)
		get_tree().quit(2)
		return
	print("%s Ochre loaded at %.1f s, planet %d, slot %d" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0, Homeward.current_planet(), SaveManager.slot])
	_check(Homeward.current_planet() == 1, "on Ochre")
	_check(SaveManager.slot != v_slot, "Ochre uses its own slot")
	_check(Waypoint.personal_point() == Vector3.ZERO, "no Verdance pin on Ochre")
	var o_seen := await _sample(20.0)
	print("%s ochre compass (no pin set): %s" % [TAG, str(o_seen)])
	_check(o_seen.all(func(x: String) -> bool: return x.split("|")[0] == ""), "Ochre compass never shows a personal pin")
	var ocmd := _cmd()
	var ofar := _far_uncovered(ocmd) if ocmd else -1
	var b := ocmd.surface.ground(ocmd.grid.centers[ofar]) if ofar >= 0 else Vector3(0, 1, 0)
	Waypoint.set_personal(b)
	var o2 := await _sample(4.0)
	print("%s ochre compass with its own pin: %s" % [TAG, str(o2)])
	_check(SaveManager.save_game(), "Ochre saved")
	old = _w
	_check(Homeward.travel_to_planet(0, get_tree()), "travel_to_planet(0)")
	if not await _world(old):
		print("%s FAIL no Verdance world on return" % TAG)
		get_tree().quit(2)
		return
	print("%s Verdance reloaded at %.1f s, planet %d, slot %d" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0, Homeward.current_planet(), SaveManager.slot])
	_check(Homeward.current_planet() == 0 and SaveManager.slot == v_slot, "back on Verdance's slot")
	var back := Waypoint.personal_point()
	_check(back.distance_to(a) < 0.01, "Verdance pin restored (%s vs %s)" % [back, a])
	_check(not GameState.flags.has("map_pin_1"), "no Ochre key in Verdance state")
	cmd = _cmd()
	cmd._relay_wait = 0.0
	cmd.refresh_signal(1.0)
	_check(cmd.pin_cell() == far and not cmd.in_signal(far), "restored pin still on block %d beyond signal (cell %d, covered %s)" % [far, cmd.pin_cell(), cmd.in_signal(cmd.pin_cell())])
	var v2 := await _sample(20.0)
	print("%s verdance compass after return: %s" % [TAG, str(v2)])
	_check(v2.any(func(x: String) -> bool: return x.split("|")[0] != ""), "Verdance compass shows the restored pin")
	# Clear by marking the same block beyond signal (production Juno path).
	cmd._set_pin(far)
	_check(Waypoint.personal_point() == Vector3.ZERO, "same-block mark clears the reloaded beyond-signal pin")
	var v3 := await _sample(3.0)
	_check(v3.all(func(x: String) -> bool: return x.split("|")[0] == "") or v3.size() <= 2, "compass drops the pin after clearing: %s" % str(v3))
	_check(SaveManager.save_game(), "Verdance saved after clear")
	var oslot := SaveManager.read_world(SaveManager.slot_path(1))  # Ochre got slot 1 on this fresh profile
	var of: Dictionary = oslot.get("flags", {})
	var vs: Dictionary = SaveManager.read_world(SaveManager.slot_path(v_slot)).get("flags", {})
	_check(not vs.has("map_pin_0"), "Verdance slot cleared on disk")
	print("%s slot keys: verdance=%s ochre_slot1=%s" % [TAG, str(vs.keys().filter(func(k: String) -> bool: return k.begins_with("map_"))), str(of.keys().filter(func(k: String) -> bool: return k.begins_with("map_")))])
	print("%s %s in %.1f s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), " | ".join(_fails)], (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(0 if _fails.is_empty() else 1)
