extends Node
## O193 bench: drives the real Audio autoload, a real TunesDirector (the CD player / radio), a real
## Subtitles bar (WREN lines) and the pause menu's exact calls through nested / interleaved
## start-stop orders in REAL time, and measures the Music / Songs / Ambience bus volumes against
## the un-ducked baseline. Loaded at runtime (it references autoloads), never by production code.
##
## Interrupters (all production calls; only the order and timing are synthetic):
##   W  WREN line   start: Subtitles.queue_line(text, "wren")   stop: Subtitles.clear() (line cut / skipped)
##   R  radio       start: TunesDirector.set_radio("sunbaked")  stop: TunesDirector.set_radio(Tunes.OFF)
##   E  ending      start: Audio.set_music_mood("homecoming")   stop: Audio.set_music_mood("explore")
##   P  pause menu  start: tree.paused = true; ui_modal_changed(true)   stop: tree.paused = false; ui_modal_changed(false)
##      (the same two calls, in the same order, as ui/pause_menu.gd:249-251 / :234-235)

const Director := preload("res://audio/tunes_director.gd")
const BUSES: Array[String] = ["Music", "Songs", "Ambience"]
const SONG: String = "sunbaked"
const LINE: String = "Signal steady."
const TOL_DB: float = 0.1

var subs: Node  # Subtitles (pausable, like in the world scene)
var holder: Node
var d: Node  # TunesDirector for the radio
var base: Dictionary = {}
var _saved: Dictionary = {}
var _global_ctx: String = ""
var _ready_ok: bool = false


func setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var Au: Node = get_node("/root/Audio")
	var gs: Node = get_node("/root/GameState")
	_saved = {"flags": gs.get("flags").duplicate(true), "mood": Au.call("get_music_mood")}
	gs.set("flags", {"songs": {"found": [SONG], "first_cd": true}})
	var tunes: Variant = load("res://systems/tunes.gd")
	var ov: Dictionary = {}
	for s: Dictionary in tunes.songs():
		ov[str(s["id"])] = tunes.path(str(s["id"])) != ""
	tunes.set("file_override", ov)
	var g: Node = Au.get_node_or_null("TunesDirector")
	if g:
		_global_ctx = str(g.get("context"))
		g.call("set_context", "none")
	_reset_audio()
	Au.call("set_music_mood", "explore")
	d = Director.new()
	d.name = "O193Radio"
	add_child(d)
	d.call("set_context", "play")
	d.set("gap_left", 1.0e9)  # no background shuffle song in the way: only the radio plays songs here
	holder = Node.new()
	holder.name = "World"
	holder.process_mode = Node.PROCESS_MODE_PAUSABLE  # Subtitles lives in the (pausable) world scene
	add_child(holder)
	var S: Variant = load("res://ui/subtitles.gd")
	subs = S.new()
	subs.set("world", holder)
	holder.add_child(subs)
	Au.call("apply_volumes")
	base = bus_db()
	_ready_ok = true


func teardown() -> void:
	var tree := get_tree()
	if tree.paused:
		tree.paused = false
		get_node("/root/EventBus").ui_modal_changed.emit(false)
	var Au: Node = get_node("/root/Audio")
	if d:
		d.call("set_context", "none")
	_reset_audio()
	Au.call("set_music_mood", str(_saved.get("mood", "explore")))
	get_node("/root/GameState").set("flags", _saved.get("flags", {}))
	load("res://systems/tunes.gd").set("file_override", {})
	var g: Node = Au.get_node_or_null("TunesDirector")
	if g and _global_ctx != "":
		g.call("set_context", _global_ctx)


func _reset_audio() -> void:
	var Au: Node = get_node("/root/Audio")
	Au.set("_duck_until_us", 0)
	Au.set("_duck", 0.0)
	Au.call("apply_volumes")


func bus_db() -> Dictionary:
	var out: Dictionary = {}
	for b: String in BUSES:
		var i: int = AudioServer.get_bus_index(b)
		out[b] = AudioServer.get_bus_volume_db(i) if i >= 0 else 0.0
	return out


func song_player() -> AudioStreamPlayer:
	return d.get("_p")[d.get("_main")] as AudioStreamPlayer


func fire(ev: String) -> void:
	var tree := get_tree()
	var bus: Node = get_node("/root/EventBus")
	match ev:
		"W+": subs.call("queue_line", LINE, "wren")
		"W-": subs.call("clear")
		"R+": d.call("set_radio", SONG)
		"R-": d.call("set_radio", load("res://systems/tunes.gd").OFF)
		"E+": get_node("/root/Audio").call("set_music_mood", "homecoming")
		"E-": get_node("/root/Audio").call("set_music_mood", "explore")
		"P+":
			tree.paused = true
			bus.ui_modal_changed.emit(true)
		"H":  # a big moment hides the bar for 1.5 s; the line waits (Subtitles.hush)
			subs.call("hush", 1.5)
		"P-":
			tree.paused = false
			bus.ui_modal_changed.emit(false)


## What should hold once every interrupter is over: from the event list alone.
static func expect_radio_on(events: Array) -> bool:
	var on: bool = false
	for e: String in events:
		if e == "R+":
			on = true
		elif e == "R-":
			on = false
	return on


static func expect_paused(events: Array) -> bool:
	var on: bool = false
	for e: String in events:
		if e == "P+":
			on = true
		elif e == "P-":
			on = false
	return on


## Runs one order. `gap_s` real seconds between events, then up to `settle_s` for recovery.
## Returns a result row (see keys below). Must be awaited.
func run(events: Array, gap_s: float = 0.4, settle_s: float = 7.0) -> Dictionary:
	var Au: Node = get_node("/root/Audio")
	var tree := get_tree()
	var t0: int = Time.get_ticks_usec()
	var next_i: int = 0
	var last_ev_s: float = 0.0
	var dev_last_s: float = -1.0  # last time after the final event any bus was off baseline
	var max_over_db: float = 0.0  # loudest a bus got above its baseline (anywhere in the run)
	var song_over_db: float = 0.0
	var under_duck_s: float = 0.0  # a WREN line on screen, world running, and no duck scheduled
	var orphan_duck_s: float = 0.0  # no line queued or shown, world running, music held ducked
	var prev_s: float = 0.0
	var song_cap: float = float(d.get("SONG_DB"))
	var tunes: Variant = load("res://systems/tunes.gd")
	song_cap = float(tunes.cfg().get("song_db", song_cap)) + float(tunes.trim_db(SONG))
	var done_s: float = INF
	var sp: AudioStreamPlayer = song_player()
	while true:
		await tree.process_frame
		var now_s: float = (Time.get_ticks_usec() - t0) / 1000000.0
		var dt: float = now_s - prev_s
		prev_s = now_s
		while next_i < events.size() and now_s >= next_i * gap_s:
			fire(str(events[next_i]))
			last_ev_s = now_s
			next_i += 1
		var now_us: int = Time.get_ticks_usec()
		var b: Dictionary = bus_db()
		var off: bool = false
		for k: String in BUSES:
			var dv: float = float(b[k]) - float(base[k])
			max_over_db = maxf(max_over_db, dv)
			if absf(dv) > TOL_DB:
				off = true
		sp = song_player()
		if sp.stream:
			song_over_db = maxf(song_over_db, sp.volume_db - song_cap)
		var world_runs: bool = not tree.paused and not bool(Au.call("is_world_paused"))
		var line_up: bool = int(subs.get("_phase")) in [1, 2, 3] and not bool(subs.get("_speech_hidden"))
		if world_runs and line_up and not bool(subs.get("_under_screen")) and float(subs.get("_hush_s")) <= 0.0 and now_us >= int(Au.get("_duck_until_us")):
			under_duck_s += dt
		var speech_any: bool = bool(subs.call("is_busy"))
		if world_runs and not speech_any and now_us < int(Au.get("_duck_until_us")):
			orphan_duck_s += dt
		if next_i >= events.size():
			if off or float(Au.call("get_duck")) > 0.0:
				dev_last_s = now_s
			if done_s == INF:
				done_s = now_s
			if now_s - done_s >= settle_s:
				break
			# Early out: everything settled, line gone and no duck pending, radio where it should be.
			if not off and float(Au.call("get_duck")) == 0.0 and now_us >= int(Au.get("_duck_until_us")) \
					and not speech_any and now_s - done_s >= 2.5 and _radio_ok(events):
				break
	var fb: Dictionary = bus_db()
	var row: Dictionary = {
		"events": " ".join(PackedStringArray(events)),
		"final": fb,
		"final_dev_db": _max_dev(fb),
		"duck": float(Au.call("get_duck")),
		"recovery_s": maxf(0.0, dev_last_s - last_ev_s) if dev_last_s >= 0.0 else 0.0,
		"max_over_db": max_over_db,
		"song_over_db": song_over_db,
		"under_duck_s": under_duck_s,
		"orphan_duck_s": orphan_duck_s,
		"radio_on": d.call("current") == SONG,
		"radio_expect": expect_radio_on(events),
		"song_paused": song_player().stream != null and song_player().stream_paused,
		"world_paused": bool(Au.call("is_world_paused")),
		"paused_expect": expect_paused(events),
	}
	row["ok"] = _verdict(row)
	await cleanup()
	return row


func _radio_ok(events: Array) -> bool:
	return (d.call("current") == SONG) == expect_radio_on(events)


func _max_dev(b: Dictionary) -> float:
	var m: float = 0.0
	for k: String in BUSES:
		m = maxf(m, absf(float(b[k]) - float(base[k])))
	return m


static func _verdict(r: Dictionary) -> String:
	var bad: Array[String] = []
	if bool(r["paused_expect"]):
		return "n/a (ends paused)"
	if float(r["final_dev_db"]) > TOL_DB:
		bad.append("stuck %+.2f dB" % float(r["final_dev_db"]))
	if float(r["max_over_db"]) > TOL_DB:
		bad.append("over-loud +%.2f dB" % float(r["max_over_db"]))
	if float(r["song_over_db"]) > TOL_DB:
		bad.append("song over cap +%.2f dB" % float(r["song_over_db"]))
	if bool(r["radio_on"]) != bool(r["radio_expect"]):
		bad.append("radio %s, expected %s" % [r["radio_on"], r["radio_expect"]])
	if bool(r["song_paused"]) and bool(r["radio_expect"]):
		bad.append("song left stream_paused")
	if bool(r["world_paused"]):
		bad.append("world sound left held")
	return "ok" if bad.is_empty() else ", ".join(bad)


## Puts every interrupter back to its rest state and waits for the duck to clear.
func cleanup() -> void:
	var tree := get_tree()
	if tree.paused:
		fire("P-")
	subs.call("clear")
	d.call("set_radio", load("res://systems/tunes.gd").OFF)
	get_node("/root/Audio").call("set_music_mood", "explore")
	_reset_audio()
	for i: int in 3:
		await tree.process_frame
	# Clear the director's slots so the next run starts from silence.
	for i: int in (d.get("_slot") as Array).size():
		d.call("_clear_slot", i)
	d.set("moment", "")
	d.set("_moment_id", "")
	d.set("_ending_played", false)
	d.set("gap_left", 1.0e9)
	subs.set("_starts", [] as Array[float])
	await tree.process_frame
