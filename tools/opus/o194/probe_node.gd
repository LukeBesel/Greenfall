extends Node
## O194 driver, see probe.gd. Runs in a private XDG dir and its own --save-dir.
##
## Profiles (fixtures written through the real save path: set_profile, reload_for_profile,
## GameState.new_game, flags, SaveManager.save_game):
##   1 "A": first CD, CDs sunbaked+morning_shift+neon_gutters+clean_sweep, Glim found with Music
##          tier 1 (plays anywhere). The probe picks --o194-a-mode (default neon_gutters) on A's
##          CD player with the real Radio.play() once A's world is up.
##   2 "B": first CD (sunbaked+morning_shift only), Glim found with Music tier 1, radio saved "".
##   3 "C": brand-new profile: no CD at all, no Glim.
## Everything after the seed is real production: Loader.goto(slice), MusicHooks, ExtrasDirector,
## Radio._restore_selection, pause menu quit-to-title sequence, main_menu Tunes.setup_title,
## profile picker _use + reload_current_scene.

const TITLE := "res://scenes/main_menu.tscn"
const GAME := "res://scenes/slice.tscn"
const OWNED := {
	1: ["greenfall_main", "sunbaked", "morning_shift", "neon_gutters", "clean_sweep"],
	2: ["greenfall_main", "sunbaked", "morning_shift"],
	3: ["greenfall_main"],
}

var _args: Dictionary = {}
var _out: Dictionary = {"stops": [], "violations": [], "events": []}
var _cur_profile: int = 0
var _phase: String = "boot"
var _sampling: bool = false
var _frame: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o194-"):
			_args[a.get_slice("=", 0).trim_prefix("--o194-")] = a.get_slice("=", 1)
	_run.call_deferred()


func _process(_dt: float) -> void:
	if not _sampling:
		return
	_frame += 1
	_sample()


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _wait_scene(path: String, limit_s: float = 300.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit_s * 1000.0:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs and cs.scene_file_path == path and not Loader.active:
			return true
	return false


func _wait_s(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await get_tree().process_frame


func _td() -> Node:
	return Audio.get_node_or_null("TunesDirector")


func _seed(p: int) -> void:
	SaveManager.set_profile(p)
	CradleMode.reload_for_profile()
	GameState.new_game()
	GameState.flags["intro_done"] = true
	if p in [1, 2]:
		var s: Dictionary = Tunes.st()
		s["first_cd"] = true
		var found: Array = OWNED[p].duplicate()
		found.erase("greenfall_main")
		s["found"] = found
		Glim.set_found(true)
		(Glim.st()["tiers"] as Dictionary)["music"] = 1
		Radio.st()["song"] = ""
	assert(SaveManager.save_game(false), "seed save %d" % p)
	_event("seeded p%d found=%s glim_music=%s" % [p, str(Tunes.found()), str(Tunes.glim_music())])


func _run() -> void:
	await _frames(2)
	get_tree().change_scene_to_file("res://scenes/boot.tscn")
	if not await _wait_scene(TITLE):
		_fail("title never came up")
		return
	await _frames(10)
	for p: int in [1, 2, 3]:
		_seed(p)
	# Back to profile 1 and rebuild the title from its save, as a fresh launch on profile 1 does.
	_use(1)
	get_tree().reload_current_scene()
	await _frames(30)
	_sampling = true
	_phase = "title_p1"
	await _wait_s(3.0)
	_stop("title_start")
	var seq: PackedStringArray = str(_args.get("seq", "1,2,1")).split(",")
	for i: int in seq.size():
		var p := int(seq[i])
		if p != _cur_profile:
			# ProfilePicker._use + main_menu._on_profiles_closed(changed=true)
			_phase = "picker_p%d" % p
			_use(p)
			get_tree().reload_current_scene()
			await _frames(5)
			await _wait_s(2.0)
			_stop("title_picked")
		# Continue: ProfilePicker._continue -> go -> main_menu._go -> Loader.goto
		_phase = "loading_p%d" % p
		if not CradleMode.select_world(CradleMode.current_index()):
			_fail("p%d select_world refused" % p)
			return
		SaveManager.enabled = true
		Loader.goto(GAME)
		if not await _wait_scene(GAME):
			_fail("p%d game never loaded" % p)
			return
		_phase = "game_p%d" % p
		_stop("game_loaded")
		await _wait_s(float(_args.get("secs", "8")))
		_stop("game_settled")
		if p == 1 and i == 0:
			var mode := str(_args.get("a-mode", "neon_gutters"))
			var ok := Radio.play(mode)
			_event("p1 Radio.play(%s) -> %s" % [mode, ok])
			await _wait_s(6.0)
			_stop("game_a_selected")
		elif p == 1:
			await _wait_s(4.0)
			_stop("game_a_back")
		# pause_menu._quit_to_title
		_phase = "quit_p%d" % p
		SaveManager.save_game()
		get_tree().paused = false
		EventBus.ui_modal_changed.emit(false)
		Loader.goto(TITLE)
		if not await _wait_scene(TITLE):
			_fail("p%d title never came back" % p)
			return
		_phase = "title_after_p%d" % p
		await _wait_s(float(_args.get("title-secs", "3")))
		_stop("title_after")
	_sampling = false
	_write()
	get_tree().quit(0)


func _use(p: int) -> void:
	_cur_profile = p
	SaveManager.set_profile(p)
	CradleMode.reload_for_profile()


func _event(s: String) -> void:
	print("[o194] " + s)
	_out["events"].append("%d %s %s" % [_frame, _phase, s])


func _fail(msg: String) -> void:
	push_error("[o194] " + msg)
	_out["error"] = msg
	_write()
	get_tree().quit(2)


func _write() -> void:
	var f := FileAccess.open(str(_args.get("out", "user://o194.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify(_out, "  "))
	print("[o194] wrote %d stops, %d violations" % [(_out["stops"] as Array).size(), (_out["violations"] as Array).size()])


## The songs that may be heard right now: on the title, the title profile's owned songs
## (main_menu reads the profile's Continue save); in game, the loaded profile's.
func _allowed() -> Array:
	return OWNED.get(_cur_profile, [])


var _last_key: String = ""

func _sample() -> void:
	var td := _td()
	if td == null:
		return
	var slots: Array = td.get("_slot")
	var players: Array = td.get("_p")
	var audible: Array = []
	for i: int in slots.size():
		var s: Dictionary = slots[i]
		var p: AudioStreamPlayer = players[i]
		if str(s["id"]) != "" and p.playing and float(s["gain"]) > 0.0:
			audible.append(str(s["id"]))
	var key := "%s|%s|%s|%s|%s" % [_phase, td.get("context"), td.get("radio"), ",".join(audible), Audio.get_music_track()]
	if key != _last_key:
		_last_key = key
		_event("state ctx=%s radio=%s audible=%s current=%s synth_track=%s mood=%s" % [td.get("context"), td.get("radio"), str(audible), td.call("current"), Audio.get_music_track(), Audio.get_music_mood()])
	# The loading screen fades: from quit to the title showing, the title profile is still the old one.
	for id: String in audible:
		if not id in _allowed() and not _phase.begins_with("quit_"):
			var v := "%s frame %d: %s audible, not owned by p%d (radio=%s ctx=%s)" % [_phase, _frame, id, _cur_profile, td.get("radio"), td.get("context")]
			if (_out["violations"] as Array).size() < 200 and not (_out["violations"] as Array).has(v):
				_out["violations"].append(v)
	if str(td.get("context")) == "play" and _phase.begins_with("game_p"):
		var r := str(td.get("radio"))
		if r != "" and r != "shuffle" and r != "off" and not r in _allowed():
			var v2 := "%s: director.radio=%s not owned by p%d" % [_phase, r, _cur_profile]
			if not (_out["violations"] as Array).has(v2):
				_out["violations"].append(v2)


func _stop(stage: String) -> void:
	var td := _td()
	var d: Dictionary = {"stage": stage, "phase": _phase, "profile": _cur_profile, "frame": _frame}
	for k: String in ["context", "radio", "recent", "moment", "scratch", "hush", "paused", "listening_paused",
			"menu_pool", "_ending_played", "_scratch_waiting", "_case_in_transit", "_first_waiting", "gap_left"]:
		d["td." + k] = var_to_str(td.get(k))
	d["td.current"] = td.call("current")
	d["td.radio_source"] = str(td.get("radio_source").get_path()) if td.get("radio_source") else "null"
	d["td.listener"] = str(td.get("listener").get_path()) if td.get("listener") else "null"
	var slots: Array = td.get("_slot")
	d["td.slots"] = var_to_str(slots)
	for k: String in ["_hold_id", "_hush_by", "_world_holds", "film_plays", "_tunes_hush", "_theme_world", "_planet_id", "music_enabled", "_duck", "_hush"]:
		d["audio." + k] = var_to_str(Audio.get(k))
	d["audio.track"] = Audio.get_music_track()
	d["audio.mood"] = Audio.get_music_mood()
	d["audio.score_muted"] = Audio.is_score_muted()
	for b: String in ["Master", "Music", "Songs", "Ambience", "SFX", "UI"]:
		var idx := AudioServer.get_bus_index(b)
		d["bus." + b] = "%.2f mute=%s" % [AudioServer.get_bus_volume_db(idx), AudioServer.is_bus_mute(idx)] if idx >= 0 else "-"
	d["settings.music"] = Settings.music_volume
	d["save.songs"] = var_to_str(GameState.flags.get("songs"))
	d["save.radio"] = var_to_str(GameState.flags.get("radio"))
	d["save.glim_music"] = Tunes.glim_music()
	d["profile_slot"] = SaveManager.profile_slot
	_out["stops"].append(d)
	print("[o194] stop %s p%d ctx=%s radio=%s current=%s recent=%s" % [stage, _cur_profile, d["td.context"], d["td.radio"], d["td.current"], d["td.recent"]])
