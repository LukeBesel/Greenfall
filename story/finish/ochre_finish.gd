class_name OchreFinish
extends Node
## [ochre-finish] Ochre's finish moment: the short film that plays when the planet reaches 100%
## clean. First the pit as it was found: dust, dead machines. The spring at Spring Terraces breaks
## through, runs down the benches, fills a pool on every one of them and the pond on the pit's floor;
## grass, flowers and palms follow the water, the player's robots at work among them, the wind pump
## turns. Then sundown: Lumi and Juno on the rim, the first picture's view again with water on every
## bench, and Sam's 332 lamps waking from the lamp beside him to every base on the horizon. No words.
## After it the game says its usual "Ochre is restored. System: N%." and files the letter.
##
##   OchreFinish.play(host, {"world": world}, done)
## adds the film under `host` and calls `done` when the game has the screen back. `world` is the
## game world (the node with hud, patch, orbit...); without one the host is used.
##
## The film is drawn on a set of its own (story/finish/ochre_finish_set.gd) and uses the shared
## film helper (story/cine.gd) for the black bars, Space / A to pause, Esc / B to skip and the
## hand-back of camera, HUD and controls. It writes nothing to the save and touches nothing in the
## world: watched, skipped at any moment or closed with the game, the world is the same.
## Shots, timings and every number: data/planets/ochre/finish_shots.json (docs/planets/OCHRE.md
## "Finish moment").
##
## Dev flags: --ochre-finish-at=S starts S seconds in; --ochre-finish-skip-at=S presses Esc at S;
## --ochre-finish-pause-at=S presses Space at S and again 30 frames later; --ochre-finish-state
## prints what the film could have disturbed, before and after ("same world: true");
## --intro-frames=DIR --intro-every=K saves the film as pictures (tools/intro_capture.gd).

signal finished

const SHOTS_PATH := "res://data/planets/ochre/finish_shots.json"
const Synth := preload("res://audio/ambience_synth.gd")
const STAGE_LAYER: int = 15  # over the world's own cards, under the menus (story/finish/verdance_finish.gd)
const TAG := "[ochre-finish]"

## True while the film owns the screen.
static var playing: bool = false
static var _cfg_cache: Dictionary = {}
static var _bed_cache: Dictionary = {}

var world: Node
var _done := Callable()
var _cfg: Dictionary = {}
var _cine: Cine
var _set: OchreFinishSet
var _layer: CanvasLayer
var _shots: Array = []  # [start, end, shot]
var _total: float = 0.0
var _t: float = 0.0  # film seconds (tools/intro_capture.gd reads it)
var _over: bool = false
var _shot_i: int = -1
var _began_i: int = -1
var _cues_done: Dictionary = {}
var _beds: Dictionary = {}  # id -> AudioStreamPlayer
var _fading_out: bool = false
var _took_3d: bool = false
var _pause_frames: int = -1
var _tracks: Dictionary = {}
var _veil: ColorRect
var _veil_tween: Tween


## The shot table (read once).
static func table() -> Dictionary:
	if _cfg_cache.is_empty():
		var f := FileAccess.open(SHOTS_PATH, FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text()) if f else null
		_cfg_cache = d if d is Dictionary else {"shots": []}
	return _cfg_cache


## The film's length in seconds.
static func total_seconds() -> float:
	var s: float = 0.0
	for sh: Dictionary in table().get("shots", []):
		s += float(sh.get("dur", 0.0))
	return s


static func play(host: Node, ctx: Dictionary = {}, done: Callable = Callable()) -> OchreFinish:
	var f := OchreFinish.new()
	f.name = "OchreFinish"
	var w: Variant = ctx.get("world")
	f.world = w if w is Node else host
	f._done = done
	host.add_child(f)
	f._run.call_deferred()
	return f


## True until the game has the screen back (tools/intro_capture.gd asks).
func busy() -> bool:
	return not _over


func _run() -> void:
	playing = true
	_cfg = table()
	var at: float = 0.0
	for sh: Dictionary in _cfg.get("shots", []):
		_shots.append([at, at + float(sh.get("dur", 0.0)), sh])
		at += float(sh.get("dur", 0.0))
	_total = at
	var check: bool = DevHooks.has("ochre-finish-state")
	var before: Dictionary = _fingerprint() if check else {}
	if check and DevHooks.has("ochre-finish-control"):
		# Dev: no film at all, only the same stretch of game time. What the game changes by itself
		# in that time (it keeps running under any film) is what the film cases are judged against.
		await get_tree().create_timer(_total, true, false, true).timeout
		_t = _total
		_report(before, "no film")
		_finish()
		return
	print("%s the spring breaks through (%.1f s, %d shots)" % [TAG, _total, _shots.size()])
	_cine = Cine.new()
	_cine.world = world
	add_child(_cine)
	_cine.begin()
	StoryScene.stand_still(world)
	if DevHooks.has("intro-frames"):  # dev: the film as a frame sequence
		var cap: Node = DevHooks.tool("intro_capture").new()
		cap.set("intro", self)
		add_child(cap)
	var first_fade: float = float(_cfg.get("lead_in", 0.6))
	_cine.fade_to(1.0, first_fade)
	_layer = CanvasLayer.new()
	_layer.layer = STAGE_LAYER
	add_child(_layer)
	_set = OchreFinishSet.new()
	_set.cfg = _cfg
	_set.visible = false
	_layer.add_child(_set)
	_veil = ColorRect.new()
	_veil.color = Color.BLACK
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_veil)
	_make_beds()
	# The world goes to black while the set is built behind it.
	var waited: float = 0.0
	while (waited < first_fade + 0.05 or not _set.built) and not _cine.skipped:
		await _cine.frame
		waited += get_process_delta_time()
	if not _cine.skipped:
		get_viewport().disable_3d = true
		_took_3d = true
		_set.visible = true
		_cine.fade_to(0.0, 0.05)  # the set's own black (_veil) is up: the helper's can go
		_t = clampf(DevHooks.get_f("ochre-finish-at", 0.0), 0.0, _total)
		var skip_at: float = DevHooks.get_f("ochre-finish-skip-at", -1.0)
		var pause_at: float = DevHooks.get_f("ochre-finish-pause-at", -1.0)
		if DevHooks.has("ochre-finish-stills"):
			await _stills()
		elif not DevHooks.has("intro-frames"):
			await _warm()
		_step(0.0)
		while _t < _total and not _cine.skipped:
			await _cine.frame
			var dt: float = get_process_delta_time()
			_t += dt
			_step(dt)
			if skip_at >= 0.0 and _t >= skip_at:
				skip_at = -1.0
				_press("ui_cancel")
			if pause_at >= 0.0 and _t >= pause_at:
				pause_at = -1.0
				_pause_frames = 30
				_press("ui_accept")
			elif _pause_frames > 0:
				_pause_frames -= 1
				if _pause_frames == 0:
					_press("ui_accept")
	var was_skipped: bool = _cine.skipped
	_quiet_beds(0.3)
	if _set.visible:
		# The set goes to black (at once on Esc), the film helper's own black comes up behind it,
		# and only then is the set taken away: the world is never seen for a frame in between.
		_veil_to(1.0, 0.2)
		_cine.fade_to(1.0, 0.2)
		await StoryScene.wait(self, 0.3)
	_close_set()
	_cine.end()
	await _cine.ended
	_over = true
	playing = false
	if check:
		await get_tree().process_frame  # the film helper has left the tree by now
	_report(before, "skipped" if was_skipped else "watched")
	_finish()


func _report(before: Dictionary, how: String) -> void:
	_over = true
	playing = false
	print("%s over at %.1f s (%s)" % [TAG, _t, how])
	if before.is_empty():
		return
	var after: Dictionary = _fingerprint()
	var diff: String = _diff(before, after)
	print("%s same world: %s%s" % [TAG, str(diff == ""), "" if diff == "" else "  " + diff])
	print("%s end state: %s" % [TAG, JSON.stringify(after.get("state", {}))])
	print("%s notes the game wrote meanwhile: %s" % [TAG, ",".join(_changed(before["flags"], after["flags"]))])


func _finish() -> void:
	if _done.is_valid():
		_done.call()
	finished.emit()
	queue_free()


## Dev (--ochre-finish-stills=3,9.5,14 --ochre-finish-out=DIR): one picture at each of those film
## seconds, then the film ends. For judging a shot without rendering the whole film.
func _stills() -> void:
	var dir: String = DevHooks.get_s("ochre-finish-out", "screenshots/ochre_finish/stills")
	if not dir.begins_with("/"):
		dir = ProjectSettings.globalize_path("res://" + dir)
	DirAccess.make_dir_recursive_absolute(dir)
	for part: String in DevHooks.get_s("ochre-finish-stills", "").split(",", false):
		_t = clampf(float(part), 0.0, _total - 0.01)
		_shot_i = -1
		_step(0.0)
		_veil_to(0.0, 0.0)
		_fading_out = true
		for k: int in 4:
			await _cine.frame
		get_viewport().get_texture().get_image().save_jpg("%s/still_%05d.jpg" % [dir, int(round(_t * 100.0))], 0.9)
	_t = _total


## Every shot drawn once behind the black, so nothing has to be made ready in the middle of the film.
func _warm() -> void:
	var from: float = _t
	for s: Array in _shots:
		if _cine.skipped:
			break
		_t = lerpf(float(s[0]), float(s[1]), 0.5)
		_shot_i = _shots.find(s)  # no fade, no line in the log
		_step(0.0, true)
		await _cine.frame
	_t = from
	_shot_i = -1


## The film's own black over the set. One tween at a time: a new fade ends the one before it.
func _veil_to(a: float, dur: float) -> void:
	if _veil_tween:
		_veil_tween.kill()
	if dur <= 0.0:
		_veil.color.a = a
		return
	_veil_tween = _veil.create_tween()
	_veil_tween.tween_property(_veil, "color:a", a, dur)


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)


func _close_set() -> void:
	if _took_3d:
		_took_3d = false
		get_viewport().disable_3d = false
	if _layer and is_instance_valid(_layer):
		_layer.queue_free()
	_layer = null
	_set = null


func _exit_tree() -> void:
	# Closed with the game, or the world was left mid-film: nothing of the film may stay behind.
	if _took_3d and is_inside_tree():
		_took_3d = false
		get_viewport().disable_3d = false
	if not _over:
		playing = false


# --- One frame ---------------------------------------------------------------------------------

static func _ease(k: float, how: String) -> float:
	match how:
		"linear": return k
		"in": return k * k
		"out": return 1.0 - (1.0 - k) * (1.0 - k)
		"smoother": return k * k * k * (k * (k * 6.0 - 15.0) + 10.0)
	return k * k * (3.0 - 2.0 * k)  # inout


static func _v(a: Variant, fb: Vector3 = Vector3.ZERO) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and (a as Array).size() >= 3 else fb


## A track's value at film second t: [[second, value], ...], eased between the keys.
static func track(keys: Variant, t: float, fallback: float = 0.0) -> float:
	if not (keys is Array) or (keys as Array).is_empty():
		return fallback
	var list: Array = keys
	if t <= float(list[0][0]):
		return float(list[0][1])
	for i: int in range(1, list.size()):
		if t <= float(list[i][0]):
			var a: Array = list[i - 1]
			var b: Array = list[i]
			var k: float = (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001)
			return lerpf(float(a[1]), float(b[1]), _ease(k, str(b[2]) if b.size() > 2 else "inout"))
	return float(list[list.size() - 1][1])


## The tracks with the stream's place names turned into metres: a value may be a number or a
## name from OchreFinishSet.marks, with metres added or taken off ("crest", "bench_top+40").
func _resolve(tracks: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in tracks.keys():
		if k.begins_with("_"):
			continue
		var keys: Array = []
		for e: Array in tracks[k]:
			var key: Array = e.duplicate()
			if key[1] is String:
				var txt: String = key[1]
				var plus: float = 0.0
				for sign_: String in ["+", "-"]:
					if txt.contains(sign_):
						plus = float(txt.get_slice(sign_, 1)) * (1.0 if sign_ == "+" else -1.0)
						txt = txt.get_slice(sign_, 0)
				if not _set.marks.has(txt):
					push_warning("OchreFinish: track %s names no place '%s'" % [k, txt])
				key[1] = float(_set.marks.get(txt, 0.0)) + plus
			keys.append(key)
		out[k] = keys
	return out


func _step(dt: float, silent: bool = false) -> void:
	var i: int = 0
	while i + 1 < _shots.size() and _t >= float(_shots[i][1]):
		i += 1
	var sh: Dictionary = _shots[i][2]
	var t0: float = _shots[i][0]
	var dur: float = maxf(float(_shots[i][1]) - t0, 0.001)
	if i != _shot_i:
		_shot_i = i
		print("%s shot %-8s %5.1f - %5.1f s" % [TAG, str(sh.get("id", "")), t0, float(_shots[i][1])])
		_veil_to(0.0, float(sh.get("fade_in", 0.0)))
		_fading_out = false
	var fo: float = float(sh.get("fade_out", 0.0))
	if fo > 0.0 and not _fading_out and _t >= float(_shots[i][1]) - fo:
		_fading_out = true
		_veil_to(1.0, fo)
	# What the water, the green and the machines are doing at this second.
	if _tracks.is_empty():
		_tracks = _resolve(_cfg.get("tracks", {}))
	for k: String in _set.amounts.keys():
		if _tracks.has(k):
			_set.amounts[k] = track(_tracks[k], _t)
	if Settings.reduced_motion:
		_set.amounts["glint"] = 0.0
	if i != _began_i:
		_began_i = i
		_set.show_found(bool(sh.get("found", false)))
		_set.life.begin_shot(sh)
	var hour: Variant = sh.get("look", "day")
	if hour is Array:
		_set.set_look(str(hour[0]), str(hour[1]), _ease(clampf((_t - t0) / dur, 0.0, 1.0), str(sh.get("look_ease", "inout"))))
	else:
		_set.set_look(str(hour), str(hour), 0.0)
	_set.amounts["wide"] = float(sh.get("stream_wide", 1.0))
	# The camera.
	var c: Dictionary = sh.get("cam", {})
	var k: float = _ease(clampf((_t - t0) / dur, 0.0, 1.0), str(c.get("ease", "inout")))
	var anchor: String = str(c.get("anchor", "spring"))
	var look_anchor: String = str(c.get("look_anchor", anchor))
	var from: Vector3 = _v(c.get("from"), Vector3(0, 3, -12))
	if Settings.reduced_motion:
		k = 1.0  # the camera stands where the shot would have ended
	var on_bench: bool = bool(c.get("on_bench", false))
	var at: Vector3 = from.lerp(_v(c.get("to"), from), k)
	var pos: Vector3 = _set.bench_point(anchor, at) if on_bench else _set.world_point(anchor, at)
	var lf: Vector3 = _v(c.get("look_from"))
	var look_at: Vector3 = lf.lerp(_v(c.get("look_to"), lf), k)
	var look: Vector3 = _set.bench_point(look_anchor, look_at) if on_bench else _set.world_point(look_anchor, look_at)
	var fov: Array = c.get("fov", [45.0, 45.0])
	_set.place_camera(pos, look, lerpf(float(fov[0]), float(fov[1]), k), float(sh.get("near", 0.2)))
	_set.frame(_t, dt, _t - t0)
	if not silent:
		_sound()


# --- Sound: the game's own sounds, nothing new --------------------------------------------------

func _make_beds() -> void:
	for id: String in (_cfg.get("beds", {}) as Dictionary).keys():
		if id.begins_with("_"):
			continue
		if not _bed_cache.has(id):
			var pcm: PackedFloat32Array = Synth.loop_pcm(id)  # the planet beds' own loops (audio/ambience_synth.gd)
			if pcm.is_empty():
				continue
			_bed_cache[id] = StorySfx.wav(pcm, true)
		var p := AudioStreamPlayer.new()
		p.name = "Bed_" + id
		p.bus = "Ambience"
		p.stream = _bed_cache[id]
		p.volume_db = -80.0
		add_child(p)
		_beds[id] = p


func _sound() -> void:
	for id: String in _beds:
		var b: Dictionary = _cfg["beds"][id]
		var level: float = track(b.get("keys", []), _t)
		var p: AudioStreamPlayer = _beds[id]
		if level <= 0.001:
			if p.playing:
				p.stop()
			continue
		AudioVol.set_db(p, linear_to_db(level) + float(b.get("db", -18.0)))
		if not p.playing and not Audio.holds(p):
			p.play()
	for cue: Array in _cfg.get("sfx", []):
		var key: String = "%s@%s" % [str(cue[1]), str(cue[0])]
		if _t >= float(cue[0]) and not _cues_done.has(key):
			_cues_done[key] = true
			if _t - float(cue[0]) > 1.0:
				continue  # started past it (--ochre-finish-at)
			if str(cue[1]).begins_with("sting:"):
				Audio.music_sting(str(cue[1]).trim_prefix("sting:"))
			elif Audio.has_sound(str(cue[1])):
				Audio.film_cue(str(cue[1]), float(cue[2]) if cue.size() > 2 else 1.0, float(cue[3]) if cue.size() > 3 else -8.0)


func _quiet_beds(s: float) -> void:
	for id: String in _beds:
		var p: AudioStreamPlayer = _beds[id]
		if p.playing:
			var tw := p.create_tween().set_ignore_time_scale()
			tw.tween_property(p, "volume_db", -60.0, s)
			tw.tween_callback(p.stop)


# --- Dev: what the film could have disturbed ----------------------------------------------------

## Clocks and counters that run on while any film plays (the world is not stopped under it), and
## the photo album, which takes its "first arrival" picture on a wall clock of its own.
const _CLOCKS: Array[String] = ["saved_unix", "time_played", "play_time", "playtime", "session_s", "game_time", "day_time", "tod", "clock", "uptime", "t", "album"]


static func _strip(v: Variant) -> Variant:
	if v is Dictionary:
		var out: Dictionary = {}
		for k: Variant in (v as Dictionary).keys():
			if not (str(k) in _CLOCKS):
				out[k] = _strip(v[k])
		return out
	if v is Array:
		var list: Array = []
		for e: Variant in v:
			list.append(_strip(e))
		return list
	return v


func _fingerprint() -> Dictionary:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var patch: Variant = world.get("patch")
	var hud: Variant = world.get("hud")
	var input_on: Variant = null
	if is_instance_valid(patch) and patch.get("input") is PlayerInput:
		input_on = (patch.get("input") as PlayerInput).enabled
	var state: Dictionary = {
		"camera_node": str(cam.get_path()) if cam else "none",
		"hud": bool(hud.visible) if hud != null else false,
		"controls": input_on,
		"lumi_visible": bool(patch.visible) if is_instance_valid(patch) else false,
		"time_scale": Engine.time_scale,
		"paused": get_tree().paused,
		"draws_3d": not get_viewport().disable_3d,
		"world_sound_held": Audio.is_world_paused(),
		"toasts_held": Subtitles.film_holds_toasts,
		"films": get_tree().get_nodes_in_group(StoryScene.FILMS).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size(),
		"homeward": JSON.stringify(_strip(Homeward.state()), "", true).md5_text(),
	}
	return {
		"state": state,
		"lumi": var_to_str(patch.global_transform) if is_instance_valid(patch) and patch is Node3D else "none",
		"flags": (_strip(GameState.flags) as Dictionary).duplicate(true),
		"homeward_text": JSON.stringify(_strip(Homeward.state()), "", true),
	}


## The game's own notes (GameState.flags, top level) that differ. The game runs on under the film
## and writes these by itself, so they are listed and compared with a run that had no film.
static func _changed(a: Dictionary, b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: Variant in b.keys():
		if not a.has(k) or JSON.stringify(a[k], "", true) != JSON.stringify(b[k], "", true):
			out.append(str(k))
	for k: Variant in a.keys():
		if not b.has(k):
			out.append(str(k))
	out.sort()
	return out


static func _diff(a: Dictionary, b: Dictionary) -> String:
	var out: Array[String] = []
	for k: String in (a["state"] as Dictionary).keys():
		if str(a["state"][k]) != str(b["state"][k]):
			out.append("%s: %s -> %s" % [k, str(a["state"][k]), str(b["state"][k])])
	if str(a["lumi"]) != str(b["lumi"]):
		out.append("lumi moved")
	for k: String in ["homeward_text"]:
		var x: String = a[k]
		var y: String = b[k]
		if x != y:
			var i: int = 0
			while i < mini(x.length(), y.length()) and x[i] == y[i]:
				i += 1
			out.append("%s: ...%s -> ...%s" % [k, x.substr(maxi(0, i - 50), 120), y.substr(maxi(0, i - 50), 120)])
	return "; ".join(out)
