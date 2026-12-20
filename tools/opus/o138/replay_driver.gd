extends Node
## O138 driver (see replay_probe.gd).

var _mode := ""
var _t := 0.0
var _phase := "boot"
var _tries := 0
var _world_id := 0
var _rolled := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o138="):
			_mode = a.trim_prefix("--o138=")


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null or Loader.busy():
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _state(w: Node, tag: String) -> void:
	var s: Dictionary = Homeward.state()
	var ob := w.get("objectives") as Objectives if w else null
	var cur: Dictionary = ob.current() if ob else {}
	var codex: Variant = GameState.flags.get("codex", [])
	print("[o138] %s | profile %d '%s' slot %d | drive %d launched %s done %s unlocked %s | flags finale %s credits %s last_seed %s ending_seen %s | codex %d homecoming_page %s | stats homecoming %s time %.0f | statics Homecoming %s BloomFinale %s/%s Verdance %s Cradle %s film_hold %s | mood '%s' | system_pct %.3f hud %.3f | goal '%s' | world %s" % [
		tag, SaveManager.profile_slot, str(CradleMode.profile.get("name", "")), SaveManager.slot,
		Homeward.drive(), str(s.get("launched", false)), str(Homeward.done()), str(CradleMode.profile.get("unlocked", false)),
		str(GameState.flags.get("bloom_finale_seen", false)), str(GameState.flags.get("credits_seen", false)), str(GameState.flags.get("home_last_seed", false)), str(GameState.flags.get(VerdanceEnding.FLAG, false)),
		(codex as Array).size() if codex is Array else -1, str(Codex.is_unlocked("homeward:homecoming")),
		str(GameState.stats.get("homecoming", "-")), float(GameState.stats.get("time_played", 0.0)),
		str(Homecoming.playing), str(BloomFinale.playing), str(BloomFinale.wrapping_up), str(VerdanceEnding.playing), str(CradleAnswers.playing), str(Subtitles.film_holds_toasts),
		Audio.get_music_mood(), Homeward.system_pct(), Homeward.hud_fraction(false), str(cur.get("id", "")), str(w.get_instance_id()) if w else "-"])


func _disk(n: int, tag: String) -> void:
	var prof: Dictionary = SaveManager.read_world(SaveManager.profile_dir(n).path_join("profile.save"))
	var hw: Dictionary = prof.get("homeward", {}) if prof.get("homeward") is Dictionary else {}
	var w0: Dictionary = SaveManager.read_world(SaveManager.profile_dir(n).path_join("slot_0.save")) if FileAccess.file_exists(SaveManager.profile_dir(n).path_join("slot_0.save")) else {}
	print("[o138] disk p%d %s | profile '%s' done %s launched %s | slot0 %s stats homecoming %s finale %s credits %s" % [n, tag, str(prof.get("name", "")),
		str(hw.get("done", "-")), str(hw.get("launched", "-")), "present" if not w0.is_empty() else "absent",
		str((w0.get("stats", {}) as Dictionary).get("homecoming", "-")), str((w0.get("flags", {}) as Dictionary).get("bloom_finale_seen", "-")), str((w0.get("flags", {}) as Dictionary).get("credits_seen", "-"))])
	print("[o138] p%d dir files: %s" % [n, str(DirAccess.get_files_at(SaveManager.profile_dir(n)))])


## Skip films and credits as a player pressing Esc would.
func _skip_all(w: Node) -> void:
	for c: Node in w.get_children():
		if c is Homecoming and (c as Homecoming)._c != null:
			(c as Homecoming)._c.skipped = true
		if c is CreditsRoll and not c.is_queued_for_deletion():
			if not c.has_meta("o138"):
				c.set_meta("o138", true)
				_rolled += 1
				print("[o138] credits roll #%d seen" % _rolled)
			(c as CreditsRoll).skip()


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	if w:
		_skip_all(w)
	if _t > 600.0:
		_state(w, "TIMEOUT in " + _phase)
		get_tree().quit(1)
	match _phase:
		"boot":
			if w != null and _t > 4.0:
				_state(w, "booted (%s)" % _mode)
				_phase = "launch" if _mode == "make" else "replay"
				_t = 0.0
		"launch":
			if not Homecoming.playing and not Homeward.done() and HomewardDirector.home_ready(w) and _t >= 3.0 * _tries:
				_tries += 1
				print("[o138] launch_home try %d -> %s" % [_tries, str(HomewardDirector.launch_home(w))])
			if Homeward.done() and not Homecoming.playing and _t > 5.0:
				_state(w, "first ending over")
				print("[o138] save_game -> %s" % str(SaveManager.save_game()))
				SaveManager.finish_write()
				_disk(1, "after make")
				get_tree().quit(0)
		"replay":
			_disk(1, "before replay")
			print("[o138] REPLAY: Homecoming.play_now on the finished profile")
			Homecoming.play_now(w)
			_phase = "replaying"
			_t = 0.0
		"replaying":
			if not Homecoming.playing and _t > 2.0:
				_phase = "switching"
				await get_tree().create_timer(2.0).timeout
				SaveManager.finish_write()
				_state(w, "after replay (credits rolls seen %d)" % _rolled)
				_disk(1, "after replay")
				_world_id = w.get_instance_id()
				print("[o138] PROFILE 2: set_profile(2), reload_for_profile, start_new_game")
				SaveManager.set_profile(2)
				CradleMode.reload_for_profile()
				print("[o138] start_new_game -> %s" % str(ProfilePicker.start_new_game("Second")))
				_state(null, "profile 2 before load")
				(get_tree().root.get_node("/root/Loader") as LoadingScreen).goto("res://scenes/slice.tscn")
				_phase = "newgame"
				_t = 0.0
		"newgame":
			if w != null and w.get_instance_id() != _world_id and _t > 20.0:
				_state(w, "profile 2 new campaign, 20 s in")
				SaveManager.save_game()
				SaveManager.finish_write()
				_disk(2, "after new campaign save")
				_disk(1, "untouched?")
				get_tree().quit(0)
