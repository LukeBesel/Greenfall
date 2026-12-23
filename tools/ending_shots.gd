extends Node
## Dev: Verdance's ending in pictures (rendered runs, story/verdance_ending.gd on_world_ready).
##   --verdance-ending=1 --ending-shots=/abs/PREFIX   a PNG of every step (each part of the film,
##       the numbers, the credits, the next-planet card, play again after it), then quits
##       (--ending-skip: skips the film after its first seconds)
##   --ending-still=/abs/PREFIX   the home yard as a new game has it, from the film's camera
##       (PREFIX_film.jpg is the source of ui/pictures/ending_before.png); add
##       --ending-yaws=8 for that many views round the pad

##   --ending-stage   first makes the save one that has earned it: 15% clean, WREN's exit lines said
##   --ending-auto [--ending-close=film|stats|credits|next|play]   lets story/ending_watch.gd start
##       it as in the game, and closes the window when that step is on screen (with --save-dir: the
##       close-and-reload check, tools/check_ending_reload.sh)

const HOLD_S: float = 2.2

var _w: Node
var _prefix: String
var _seen: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_w = get_parent()
	if DevHooks.has("ending-stage"):
		_stage()
	if DevHooks.has("ending-close"):
		_close_at(DevHooks.get_s("ending-close", "film"))
	if DevHooks.has("ending-still"):
		_prefix = DevHooks.get_s("ending-still", "user://ending")
		_stills()
	elif DevHooks.has("ending-shots"):
		_prefix = DevHooks.get_s("ending-shots", "user://ending")
		_steps()


func _shot(id: String, ext: String = "png") -> void:
	if _seen.has(id):
		return
	_seen[id] = true
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	var out: String = "%s_%s.%s" % [_prefix, id, ext]
	if ext == "jpg":
		img.save_jpg(out, 0.9)
	else:
		img.save_png(out)
	print("[ending-shots] ", out)


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _steps() -> void:
	while _w.get_node_or_null("VerdanceEnding") == null:
		await get_tree().process_frame
	var film: VerdanceEnding = _w.get_node("VerdanceEnding") as VerdanceEnding
	if DevHooks.has("ending-skip"):  # straight to the numbers, with the key a player would press
		await _wait(2.5)
		var skip := InputEventAction.new()
		skip.action = "ui_cancel"
		skip.pressed = true
		Input.parse_input_event(skip)
		await _wait(0.5)
	while is_instance_valid(film) and film.busy():
		var now: Array = film._part_at(film._t) if film.onward else [VerdanceEnding.SHOTS[VerdanceEnding.shot_at(film._t)][0], 0.6, 0.0]
		if now[0] == "now" and float(now[2]) > VerdanceEnding.WIPE_S * 0.5:
			await _shot("film_now_wipe")
		if now[0] == "space" and float(now[1]) > 0.2:
			await _shot("film_space_brown")
		if float(now[1]) > (0.6 if now[0] != "space" and now[0] != "rest" else 0.88 if now[0] == "space" else 0.72):
			await _shot("film_" + str(now[0]))
		await get_tree().process_frame
	await _wait(HOLD_S)
	await _shot("stats")
	var stats: EndingStats = film.get_node_or_null("EndingStats") as EndingStats if is_instance_valid(film) else null
	if stats:
		stats.close()
	var roll: CreditsRoll = null
	while is_instance_valid(film) and roll == null:
		for n: Node in _w.get_children():
			roll = n as CreditsRoll if n is CreditsRoll else roll
		await get_tree().process_frame
	for at: Array in [["credits_planet", 1.2], ["credits_falling", 7.0], ["credits_rest", 14.0]]:
		while is_instance_valid(roll) and roll._show_t < float(at[1]):
			await get_tree().process_frame
		await _shot(str(at[0]))
	if is_instance_valid(roll):
		roll.skip()
	var card: ToBeContinued = null
	while is_instance_valid(film) and (card == null or card._t < 1.5):
		for n: Node in film.get_children():
			card = n as ToBeContinued if n is ToBeContinued else card
		await get_tree().process_frame
	if is_instance_valid(film):
		for n: Node in film.get_children():
			if n is ToBeContinued:
				await _shot("next")
				(n as ToBeContinued).close_card()
	await _wait(HOLD_S * 2.0)
	await _shot("play_again")
	print("[ending-shots] step in the save: '%s', paused %s" % [VerdanceEnding.step(), str(get_tree().paused)])
	get_tree().quit()


func _stills() -> void:
	while Loader.busy() or bool(_w.get("building")) or _w.get("sky_director") == null:
		await get_tree().process_frame
	await _wait(6.0)
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		l.set("visible", false)
	for n: Node in VerdanceEnding.guide_marks(_w):
		n.process_mode = Node.PROCESS_MODE_DISABLED
		n.set("visible", false)
	(_w.get("patch") as Node3D).visible = false
	var centre: Vector3 = VerdanceEnding.yard_point(_w, Vector3.ZERO)
	var up: Vector3 = WorldUp.at(_w, centre)
	var sky: SkyDirector = _w.get("sky_director") as SkyDirector
	sky.frozen = true
	sky.spin = sky.phase_for(VerdanceEnding.FILM_HOUR, centre)
	var cam := Camera3D.new()
	cam.far = 4000.0
	cam.near = 0.08
	cam.fov = VerdanceEnding.YARD_FOV
	_w.add_child(cam)
	cam.current = true
	var views: Dictionary = {"film": [VerdanceEnding.YARD_CAM, VerdanceEnding.YARD_LOOK]}
	var n: int = int(DevHooks.get_f("ending-yaws", 0.0))
	for i: int in n:
		var a: float = TAU * i / n
		views["yaw%d" % i] = [Vector3(sin(a) * 22.0, 7.5, cos(a) * 22.0), Vector3(-sin(a) * 9.0, 3.0, -cos(a) * 9.0)]
	for id: String in views:
		cam.global_position = VerdanceEnding.yard_point(_w, views[id][0])
		cam.look_at(VerdanceEnding.yard_point(_w, views[id][1]), up)
		var until: int = Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < until:
			sky.haze = 1.0
			sky.clarity = 0.0
			sky.film_dust = 0.42
			await get_tree().process_frame
		await _shot(id, "jpg")
	get_tree().quit()


func _up() -> void:
	while Loader.busy() or bool(_w.get("building")) or _w.get("orbit") == null or OrbitSites.of(_w) == null:
		await get_tree().process_frame


func _stage() -> void:
	Tunes.st()["first_cd"] = true  # not the hour for the first CD's own scene
	await _up()
	if VerdanceEnding.step() != "":
		return
	WalkPlanets._stage_clean(_w.get("orbit") as SliceOrbit, 0.15)
	Homeward.store_current(Homeward.hud_fraction(false))
	Homeward.mark_beat(StoryArc.exit_beat(0))
	if DevHooks.has("ending-shots"):  # a save's worth of numbers for the pictures
		for kv: Array in [["time_played", 41520.0], ["hexes_cleaned", 3187], ["robots_built", 64], ["plants_sprouted", 18452]]:
			GameState.stats[kv[0]] = kv[1]
		GameState.stats["junk_removed"] = {"plastic": 812000.0}
		GameState.stats["cubes_earned_total"] = BigNum.new(2.84e6).serialize()
		GameState.flags["shards_found"] = range(9)
	print("[ending-stage] %.1f%% clean, the way onward is open" % (Homeward.stored_pct(0) * 100.0))


## What is on screen now: film, stats, credits, next, or "" (the game).
func _on_screen() -> String:
	var e: VerdanceEnding = _w.get_node_or_null("VerdanceEnding") as VerdanceEnding
	if e == null:
		return ""
	if VerdanceEnding.playing:
		return "film"
	if e.get_node_or_null("EndingStats") != null:
		return "stats"
	for n: Node in _w.get_children():
		if n is CreditsRoll:
			return "credits"
	for n: Node in e.get_children():
		if n is ToBeContinued:
			return "next"
	return "between"


func _close_at(id: String) -> void:
	await _up()
	var first: String = ""
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000:
		var now: String = _on_screen()
		if now != "" and now != "between" and first == "":
			first = now
		if now == id or (id == "play" and Time.get_ticks_msec() - t0 > 12000 and now == ""):
			await _wait(1.5)
			print("[ending-close] first on screen '%s', closed in '%s', save step '%s', paused %s, wrapping %s" % [first, now, VerdanceEnding.step(), str(get_tree().paused), str(BloomFinale.wrapping_up)])
			get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
			get_tree().quit()
			return
		match now:  # go on to the step that is asked for
			"film":
				var skip := InputEventAction.new()
				skip.action = "ui_cancel"
				skip.pressed = true
				Input.parse_input_event(skip)
			"stats":
				(_w.get_node("VerdanceEnding/EndingStats") as EndingStats).close()
			"credits":
				for n: Node in _w.get_children():
					if n is CreditsRoll:
						(n as CreditsRoll).skip()
			"next":
				for n: Node in _w.get_node("VerdanceEnding").get_children():
					if n is ToBeContinued:
						(n as ToBeContinued).close_card()
		await _wait(0.5)
	print("[ending-close] FAIL never reached '%s' (now '%s', step '%s')" % [id, _on_screen(), VerdanceEnding.step()])
	get_tree().quit(1)
