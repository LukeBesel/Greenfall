extends Node
## O137 driver (see letter_probe.gd). Lines: [o137] T=<s> ...

var _kill := ""
var _inspect := false
var _t := 0.0
var _phase := "boot"
var _tries := 0
var _done_at := -1.0
var _launch_at := -1.0
var _credits_end := -1.0
var _w: Node
var _seen := {}
var _sub := ""
var _traveled := false
var _wait := 0.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keep logging while the credits pause the tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o137-kill="):
			_kill = a.trim_prefix("--o137-kill=")
		elif a.begins_with("--o137-wait="):
			_wait = float(a.trim_prefix("--o137-wait="))
		elif a == "--o137-inspect":
			_inspect = true
	EventBus.toast.connect(func(text: String, kind: String) -> void: _log("toast(%s) %s" % [kind, text]))


func _log(s: String) -> void:
	print("[o137] T=%.2f wall=%.2f %s" % [_t, Time.get_ticks_msec() / 1000.0, s])


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _state(tag: String) -> void:
	var s: Dictionary = Homeward.state()
	var due: Array = (s["beats"] as Array).filter(func(b: String) -> bool: return b.contains("due") or b.contains("pending"))
	var parts: Array[String] = [
		"planet %d" % Homeward.current_planet(), "drive %d" % Homeward.drive(), "done %s" % str(Homeward.done()),
		"launched %s" % str(s.get("launched", false)), "home_last_seed %s" % str(GameState.flags.get("home_last_seed", false)),
		"bloom_finale_seen %s" % str(GameState.flags.get("bloom_finale_seen", false)), "credits_seen %s" % str(GameState.flags.get("credits_seen", false)),
		"pending beats %s" % str(due), "rime_restored beat %s" % str(Homeward.beat_done("rime_restored")),
		"codex rime %s" % str(Codex.is_unlocked("homeward:rime_restored")), "all_restored %s" % str(Homeward.all_restored()),
		"home_ready %s" % str(HomewardDirector.home_ready(_w)), "at_home_site %s" % str(Homeward.at_home_site(_w)),
		"wren awake %s" % str((_w.get("wren") as Wren).awake() if _w.get("wren") else false)]
	_log("%s: %s" % [tag, ", ".join(parts)])


func _watch() -> void:
	var wr := _w.get("wren") as Wren
	if wr and not _seen.has("wren"):
		_seen["wren"] = true
		wr.line_started.connect(func(text: String, _st: int) -> void: _log("wren.line_started %s" % text))
	var bar := Subtitles.current
	var txt := bar.current_text() if is_instance_valid(bar) else ""
	if txt != _sub:
		_sub = txt
		_log("subtitle page: '%s'" % txt.replace("\n", " "))
	for k: String in ["Homecoming.playing", "film_holds_toasts", "launching", "done", "credits", "paused"]:
		var v: bool
		match k:
			"Homecoming.playing": v = Homecoming.playing
			"film_holds_toasts": v = Subtitles.film_holds_toasts
			"launching": v = bool(_w.get("launching"))
			"done": v = Homeward.done()
			"credits": v = _credits() != null
			"paused": v = get_tree().paused
		if _seen.get(k, false) != v:
			_seen[k] = v
			_log("%s -> %s" % [k, str(v)])
			if k == "done" and v:
				_done_at = _t
			if k == "credits" and not v and _done_at >= 0.0:
				_credits_end = _t


func _credits() -> Node:
	for n: Node in get_tree().current_scene.find_children("*", "CanvasLayer", true, false):
		if n is CreditsRoll:
			return n
	return null


func _process(delta: float) -> void:
	_t += delta
	if _phase == "boot":
		_w = _world()
		if _w != null and _t > 3.0 and HomewardDirector.of(_w) != null and (not _traveled or OrbitSites.of(_w).sm.planet_id == "verdance"):
			_t = 0.0
			_phase = "inspect" if _inspect else "setup"
			_state("booted")
		elif _t > 400.0:
			print("[o137] FAIL no world")
			get_tree().quit(1)
		return
	if not is_instance_valid(_w) or _w != get_tree().current_scene:
		return
	_watch()
	var director := HomewardDirector.of(_w)
	match _phase:
		"setup":
			if Homeward.current_planet() != 0:
				# The fixture ends on Anvil. Fly home the production way (switch_world, arrival).
				_log("travel_to_planet(0) from planet %d -> %s" % [Homeward.current_planet(), str(Homeward.travel_to_planet(0, get_tree()))])
				_phase = "boot"
				_traveled = true
				_seen.erase("wren")
				_t = 0.0
				return
			if _t < 12.0:
				return  # let the landing and arrival settle
			# The outstanding letter: Rime was banked in a scene that boarded before a quiet moment.
			var beats: Array = Homeward.state()["beats"]
			beats.erase("rime_restored")
			if not beats.has(Homeward.SYSTEM_VOICE_DUE):
				beats.append(Homeward.SYSTEM_VOICE_DUE)
			var patched := (load("res://systems/homeward.gd") as GDScript).get_script_constant_map().has("RESTORED_DUE")
			if patched:
				beats.append("rime_restored_due")
			Homeward.state()["drive"] = 7
			GameState.flags["home_last_seed"] = false
			Homeward.save()
			director._restore_records()  # what Continue runs
			director._build_home_site()
			_log("setup (patched %s)" % str(patched))
			_state("before planting")
			_phase = "plant"
			_t = 0.0
		"plant":
			if _t >= _wait:
				_state("E: _use_bed (plant) after %.1f s" % _t)
				director._use_bed()
				_phase = "launch"
		"launch":
			if _launch_at < 0.0 and _t >= _wait + 0.5 + 2.0 * _tries and HomewardDirector.home_ready(_w):
				_tries += 1
				_log("E: launch_home try %d -> %s" % [_tries, str(HomewardDirector.launch_home(_w))])
			if _launch_at < 0.0 and (bool(_w.get("launching")) or Homecoming.playing):
				_launch_at = _t
			if _launch_at >= 0.0:
				if _kill == "takeoff" and _t - _launch_at >= 0.2 or _kill == "done" and _done_at >= 0.0:
					_state("KILL at %s" % _kill)
					OS.kill(OS.get_process_id())
				if _credits_end >= 0.0 and _t - _credits_end >= 20.0:
					_state("20 s after the credits")
					get_tree().quit(0)
			if _t > 400.0:
				_state("TIMEOUT")
				get_tree().quit(1)
		"inspect":
			if _tries == 0 and _t > 1.0:
				_tries = 1
				_state("after Continue")
			if _t > 25.0:
				_state("25 s after Continue")
				get_tree().quit(0)
