extends Node
## O136 driver (see seed_probe.gd). Lines: [o136] ...

var _kill := ""
var _inspect := false
var _t := 0.0
var _phase := "boot"
var _mark := -1.0
var _done_at := -1.0
var _tries := 0
var _cubes0 := 0.0
var _home := false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o136-kill="):
			_kill = a.trim_prefix("--o136-kill=")
		elif a == "--o136-inspect":
			_inspect = true
		elif a == "--o136-home":
			_home = true


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _goal_done(id: String) -> bool:
	return id in (GameState.flags.get("goals_done", []) as Array)


func _state(w: Node, tag: String) -> void:
	var s: Dictionary = Homeward.state()
	var ob := w.get("objectives") as Objectives if w else null
	var cur: Dictionary = ob.current() if ob else {}
	var dir := HomewardDirector.of(w) if w else null
	var bed: Node3D = dir._bed if dir else null
	var sprout: Node3D = bed.get_node_or_null("Sprout") as Node3D if bed else null
	print("[o136] %s: drive %d, launched %s, done %s, home_last_seed %s, stat last_seed %d, stat homecoming %d, goal home_last_seed %s, goal home_launch %s, cubes %.0f (delta %.0f), finale %s, credits %s, playing %s, launching %s, home_ready %s, card '%s' (%s), bed %s sprout %s, codex homecoming %s, profile unlocked %s" % [
		tag, Homeward.drive(), str(s.get("launched", false)), str(Homeward.done()), str(GameState.flags.get("home_last_seed", false)),
		int(GameState.stats.get("last_seed", 0)), int(GameState.stats.get("homecoming", 0)),
		str(_goal_done("home_last_seed")), str(_goal_done("home_launch")), _cubes(), _cubes() - _cubes0,
		str(GameState.flags.get("bloom_finale_seen", false)), str(GameState.flags.get("credits_seen", false)),
		str(Homecoming.playing), str(w.get("launching")) if w else "?", str(HomewardDirector.home_ready(w)) if w else "?",
		str(cur.get("text", "")), str(cur.get("id", "")), str(bed != null), str(sprout.visible) if sprout else "?",
		str(Codex.is_unlocked("homeward:homecoming")), str(CradleMode.profile.get("unlocked", false))])


func _press(w: Node) -> void:
	var dir := HomewardDirector.of(w)
	if dir == null or dir._bed == null:
		print("[o136] no bed (director %s)" % str(dir != null))
		return
	dir._use_bed()


func _kill_now(w: Node, why: String) -> void:
	_state(w, "KILL at %s" % why)
	OS.kill(OS.get_process_id())


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot":
			if _home and w != null and _t > 4.0 + 3.0 * _tries:
				# Fixture builder: fly the walk-planets save back to Verdance (the real interplanet hop).
				# Retried: OrbitSites._begin_launch quietly refuses while a save fails (O009 note 2).
				_tries += 1
				var ok: bool = await OrbitSites.of(w).launch_planet(Homeward.PLANET_BASE)
				print("[o136] on planet %d: launch_planet(Verdance) try %d -> %s" % [Homeward.current_planet(), _tries, str(ok)])
				if ok:
					_phase = "fly"
					_t = 0.0
				elif _tries > 12:
					get_tree().quit(1)
				return
			if w != null and _t > 4.0 and HomewardDirector.of(w) != null and HomewardDirector.of(w)._bed != null:
				_cubes0 = _cubes()
				_state(w, "booted")
				if _inspect:
					_phase = "inspect"
				else:
					# Fixture: checkpoint the dev drive/pct so only the planting is unsaved.
					_phase = "checkpoint"
				_t = 0.0
			elif _t > 400.0:
				print("[o136] FAIL no world/bed")
				get_tree().quit(1)
		"checkpoint":
			# Fixture: one synchronous checkpoint so only the planting is unsaved. save_game refuses
			# for the first seconds after boot (loader fade): retry once a second.
			if _t > 1.0:
				_t = 0.0
				_tries += 1
				var why := "loading %s, launching %s, in_flight %s" % [str(SaveManager.loading()), str(w.get("launching")), str(SaveManager.in_flight())]
				var ok := SaveManager.save_game()
				print("[o136] checkpoint try %d -> %s (%s)" % [_tries, str(ok), why])
				if ok:
					_cubes0 = _cubes()
					_tries = 0
					_phase = "plant"
				elif _tries > 60:
					get_tree().quit(1)
		"plant":
			if _t > 2.0:
				_press(w)
				_state(w, "planted (E pressed once)")
				_phase = "after_plant"
				_t = 0.0
				if _kill == "planted":
					_kill_now(w, "planted, no save")
		"after_plant":
			if _kill == "autosaved" and _mark < 0.0:
				_mark = _t
				# The real autosave path: SaveManager._process at AUTOSAVE_INTERVAL calls this.
				var ok := SaveManager.save_game(true, true)
				SaveManager.finish_write()
				print("[o136] autosave (background) -> %s" % str(ok))
				_kill_now(w, "autosave written right after planting")
			if _kill == "goalpaid":
				if _goal_done("home_last_seed") and _mark < 0.0:
					_mark = _t
					print("[o136] goal paid %.1f s after planting" % _t)
				elif _mark >= 0.0 and _t - _mark > 0.2:
					_kill_now(w, "goal paid, unsaved")
			if _kill in ["pressed", "never"] and _t > 3.0 and _mark < 0.0:
				_mark = _t
				_press(w)
				print("[o136] E pressed again (launch)")
			if _kill == "pressed" and _mark >= 0.0 and _t - _mark > 0.05 and (Homecoming.playing or bool(w.get("launching"))):
				_kill_now(w, "launch pressed, before done")
			if _kill == "never":
				if Homeward.done() and _done_at < 0.0:
					_done_at = _t
				if _done_at >= 0.0 and not Homecoming.playing and _t - _done_at > 6.0:
					_state(w, "ending finished")
					get_tree().quit(0)
			if _t > 300.0:
				_state(w, "TIMEOUT")
				get_tree().quit(1)
		"fly":
			if w != null and Homeward.current_planet() == 0 and _t > 20.0 and not bool(w.get("launching")):
				print("[o136] on Verdance at hub %d, save -> %s" % [OrbitSites.of(w).sm.nearest, str(SaveManager.save_game())])
				_state(w, "fixture on Verdance")
				get_tree().quit(0)
			elif _t > 400.0:
				print("[o136] FAIL fly, planet %d" % Homeward.current_planet())
				get_tree().quit(1)
		"inspect":
			if _t > 12.0 and _tries == 0:
				_tries = 1
				_state(w, "after Continue (12 s)")
				if not GameState.flags.get("home_last_seed", false):
					_press(w)
					_state(w, "replanted")
				_t = 0.0
			elif _tries == 1 and _t > 4.0:
				_tries = 2
				_state(w, "before launch")
				_press(w)
				print("[o136] launch pressed")
				_t = 0.0
			elif _tries == 2:
				if Homeward.done() and _done_at < 0.0:
					_done_at = _t
				if _done_at >= 0.0 and not Homecoming.playing and _t - _done_at > 6.0:
					_state(w, "ending finished after Continue")
					get_tree().quit(0)
				if _t > 300.0:
					_state(w, "TIMEOUT after Continue")
					get_tree().quit(1)
