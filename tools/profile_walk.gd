extends Node
## Trips and second windows in the real game (headless), one process per step. Start the scene
## tools/profile_walk.tscn on a copy of an earned save, e.g.
##   godot --headless --path . res://tools/profile_walk.tscn -- --orbit --no-intro --save-dir=whole --pw=trip --pw-to=2 --pw-stage=load --pw-end=kill
##   godot ... --pw=look              what Continue gives: planet, robots, money and away counts
## --pw=trip    flies to campaign planet --pw-to and stops the process at --pw-stage:
##              pad (checkpoint written), climb, load (behind the loading screen), land (before the
##              landing is over), landed (its autosave has started), rest (3 s later); --pw-end=kill|quit
##              --pw-away=S first adds S play seconds of absence to every other planet
## --pw=window  another copy saves over this game; then --pw-pick=0 (title, Continue) or 1 (keep this one)
## Prints lines starting with [pw].

var _t0: int = Time.get_ticks_msec()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "ProfileWalk"
	_run.call_deferred()


func _say(s: String) -> void:
	print("[pw] %5.1f %s" % [(Time.get_ticks_msec() - _t0) / 1000.0, s])


func _run() -> void:
	var root := get_tree().root
	get_parent().remove_child(self)
	root.add_child(self)
	get_tree().current_scene = null
	Loader.goto("res://scenes/slice.tscn")
	await _playing()
	if DevHooks.has("pw-away"):  # so many play seconds were spent elsewhere, on every other planet
		for w: Dictionary in RemoteProgress.visited_worlds():
			RemoteProgress.add_away(w, DevHooks.get_f("pw-away", 0.0))
		CradleMode.save_profile()
	_digest("start")
	match DevHooks.get_s("pw", "look"):
		"trip":
			await _trip(int(DevHooks.get_f("pw-to", 0.0)), DevHooks.get_s("pw-stage", "rest"))
		"window":
			await _window(int(DevHooks.get_f("pw-pick", 0.0)))
	_say("done")
	get_tree().quit()


func _slice() -> Node:
	return get_tree().current_scene


func _playing() -> void:
	while Loader.active or _slice() == null or _slice().get("orbit") == null or bool(_slice().get("building")):
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout


func _stop() -> void:
	_digest("stop")
	if DevHooks.get_s("pw-end", "kill") == "kill":
		OS.kill(OS.get_process_id())
	else:
		root_close()
	while true:
		await get_tree().process_frame


func root_close() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()


func _trip(k: int, stage: String) -> void:
	var os_: OrbitSites = _slice().get("orbit").get("sites")
	var w := _slice()
	var go := func() -> void: _say("launch: %s" % str(await os_.launch_planet(Homeward.PLANET_BASE - k)))
	go.call()
	if stage == "pad":
		await _stop()
	await get_tree().create_timer(1.5).timeout
	if stage == "climb":
		await _stop()
	while is_instance_valid(w) and _slice() == w and not Loader.active:
		await get_tree().process_frame
	_say("left")
	if stage == "load":
		await get_tree().create_timer(0.5).timeout
		await _stop()
	while Loader.active or _slice() == null or _slice().get("orbit") == null or bool(_slice().get("building")):
		await get_tree().process_frame
	if stage == "land":
		_say("in flight: %s" % str(SaveManager.in_flight()))
		await _stop()
	while SaveManager.in_flight() or SaveManager._write_task < 0 and SaveManager._timer > 0.5 and not _slot_newer():
		await get_tree().process_frame
	if stage == "landed":
		await _stop()
	await get_tree().create_timer(3.0).timeout
	_digest("arrived")
	await _stop()


func _slot_newer() -> bool:
	return FileAccess.file_exists(SaveManager.slot_path()) and FileAccess.get_modified_time(SaveManager.slot_path()) * 1000 > int(Time.get_unix_time_from_system() * 1000.0) - 3000


func _window(pick: int) -> void:
	assert(SaveManager.save_game())
	var was := _slice()
	var path := SaveManager.slot_path()
	var d := SaveManager.read_dict(path)
	d["flags"]["pw_who"] = "other window"
	d["saved_unix"] = float(d["saved_unix"]) + 3600.0
	SaveManager.write_dict(path, d)
	GameState.flags["pw_who"] = "this window"
	SaveManager.save_game(true, true)
	while not is_instance_valid(SaveManager._other_box):
		await get_tree().process_frame
	_say("asked: %s" % str(SaveManager._other_box.buttons.map(func(b: Button) -> String: return b.text)))
	_say("disk: %s, beside it: %s" % [_who(path), _who(path + ".other")])
	SaveManager._other_box.answer(pick)
	await get_tree().create_timer(1.0, true, false, true).timeout
	if pick == 0:
		# Dev arguments make the title continue by itself (main_menu._ready).
		while is_instance_valid(was) and _slice() == was:
			await get_tree().process_frame
		await _playing()
	_say("playing: %s" % str(GameState.flags.get("pw_who")))
	_say("saves: %s, disk: %s" % [str(SaveManager.save_game()), _who(path)])


func _who(p: String) -> String:
	return str((SaveManager.read_dict(p).get("flags", {}) as Dictionary).get("pw_who", "-"))


func _digest(when: String) -> void:
	var o: Dictionary = {"planet": CradleMode.world_name(), "slot": SaveManager.slot, "cubes": GameState.get_currency("cubes").to_float(),
		"parts": GameState.get_currency("parts").to_float(), "claim": GameState.flags.get("landing_claim_id", 0), "upto": GameState.flags.get("landing_paid_upto", -1),
		"flights": Homeward.state().get("flights", 0), "played": int(GameState.stats["time_played"])}
	var sl := _slice()
	if sl and sl.get("orbit") and sl.get("orbit").get("crews") and sl.get("orbit").get("crews").crew:
		o["robots_here"] = sl.get("orbit").get("crews").crew.robots().size()
	var ws: Array = []
	for w: Dictionary in CradleMode.worlds():
		var s := SaveManager.read_world(SaveManager.slot_path(int(w["slot"])))
		var rd: Variant = (s.get("orbit", {}) as Dictionary).get("robots", {})
		ws.append("%s:%d robots away %d/%d claim %s" % [w["name"], (rd as Dictionary).get("robots", []).size() if rd is Dictionary else -1,
			int(RemoteProgress.away_s(w)), int(RemoteProgress.away_total(w)), str((w.get("landing_claim", {}) as Dictionary).get("id", "-"))])
	o["worlds"] = ws
	_say("%s %s" % [when, JSON.stringify(o)])
