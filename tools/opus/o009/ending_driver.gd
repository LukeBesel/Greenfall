extends Node
## O009 driver (see ending_probe.gd). Lines: [o009] ...

var _kill := ""
var _inspect := false
var _t := 0.0
var _phase := "boot"
var _t0 := -1.0
var _done_at := -1.0
var _tries := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o009-kill="):
			_kill = a.trim_prefix("--o009-kill=")
		elif a == "--o009-inspect":
			_inspect = true


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _state(w: Node, tag: String) -> void:
	var s: Dictionary = Homeward.state()
	var ob := w.get("objectives") as Objectives if w else null
	var cur: Dictionary = ob.current() if ob else {}
	var p := w.get("patch") as Node3D if w else null
	var os_ := OrbitSites.of(w) if w else null
	print("[o009] %s: drive %d, launched %s, done %s, home_last_seed %s, bloom_finale_seen %s, credits_seen %s, stat homecoming %d, Homecoming.playing %s, launching %s, home_ready %s, at_home_site %s, card '%s' (%s), Lumi visible %s cine_hold %s at site %d, rocket_site %d, profile unlocked %s" % [
		tag, Homeward.drive(), str(s.get("launched", false)), str(Homeward.done()), str(GameState.flags.get("home_last_seed", false)),
		str(GameState.flags.get("bloom_finale_seen", false)), str(GameState.flags.get("credits_seen", false)), int(GameState.stats.get("homecoming", 0)),
		str(Homecoming.playing), str(w.get("launching")) if w else "?", str(HomewardDirector.home_ready(w)) if w else "?", str(Homeward.at_home_site(w)),
		str(cur.get("text", "")), str(cur.get("id", "")), str(p.visible) if p else "?", str(p.get("cine_hold")) if p else "?",
		os_.sm.nearest if os_ else -9, os_.rocket_site() if os_ else -9, str(CradleMode.profile.get("unlocked", false))])


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot":
			if w != null and _t > 3.0:
				_phase = "inspect" if _inspect else "watch"
				_t = 0.0
				_state(w, "booted")
			elif _t > 400.0:
				print("[o009] FAIL no world")
				get_tree().quit(1)
		"watch":
			# Retry every 2 s: OrbitSites._begin_launch quietly refuses while SaveManager.save_game fails.
			if _t0 < 0.0 and HomewardDirector.home_ready(w) and _t >= 2.0 * _tries:
				_tries += 1
				print("[o009] home_ready at %.1f s: launch_home try %d -> %s" % [_t, _tries, str(HomewardDirector.launch_home(w))])
			if _t0 < 0.0 and (Homecoming.playing or bool(w.get("launching"))):
				_t0 = _t
				print("[o009] launch seen at %.1f s (playing %s)" % [_t, str(Homecoming.playing)])
			if _t0 >= 0.0:
				var since := _t - _t0
				if Homeward.done() and _done_at < 0.0:
					_done_at = _t
					print("[o009] done set %.1f s after launch" % since)
				var hit := false
				match _kill:
					"takeoff": hit = since >= 0.2
					"space": hit = since >= 10.0
					"vault": hit = since >= 35.0
					"done": hit = _done_at >= 0.0
					"credits": hit = _done_at >= 0.0 and _t - _done_at >= 4.0
				if hit:
					_state(w, "KILL at %s (%.1f s after launch)" % [_kill, since])
					OS.kill(OS.get_process_id())
				if _kill == "never" and _done_at >= 0.0 and not Homecoming.playing and _t - _done_at > 5.0:
					_state(w, "ending finished")
					get_tree().quit(0)
			if _t > 300.0:
				_state(w, "TIMEOUT")
				get_tree().quit(1)
		"inspect":
			if _t > 15.0 and _tries == 0:
				_tries = 1
				_state(w, "after Continue (15 s)")
				if HomewardDirector.home_ready(w):
					var ok := HomewardDirector.launch_home(w)
					print("[o009] replay: launch_home -> %s" % str(ok))
				else:
					print("[o009] replay: home_ready false, launch_home not offered")
				_t = 0.0
			elif _tries == 1 and _t > 12.0:
				_tries = 2
				_state(w, "12 s after the replay try")
				get_tree().quit(0)
