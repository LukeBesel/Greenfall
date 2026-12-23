extends "res://tools/tw_grove_preview.gd"
## Dev: plays the big wind (planet/planets/tidewell/wind_run.gd) from the warning to the lamp, without
## playing up to it. Added to the world by `--tw-wind[=DIR]`; DIR (absolute) gets pictures. He flies
## where the marker sends him, walks with the motor's own keys, presses E, picks on the storm chart
## and turns the light with the keys. Only the trash of the marked hexes is swept for him.
##   godot --headless --path . -- --fresh --save-dir=tw_wind --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --rocket-tier=9 --hop-skip --tw-wind
## `--tw-wind-at=ready|watch|shore|lamp`: starts there; `--tw-wind-one=SITE`: plays that island only;
## `--tw-wind-to=ready|watch|shore|lamp`: stops when that part begins; `--tw-wind-save=N`: saves after
## N units of the work (or, with `--tw-wind-at=watch|shore`, N finds / flocks) and quits,
## `--tw-wind-resume` (same --save-dir, without --fresh) goes on. `[tw-wind] ok / FAIL` lines are its
## checks; it quits when done, 1 after a FAIL.

const PARTS: Array[String] = ["warn", "ready", "watch", "shore", "lamp", "over"]
const WIND: Dictionary = {"trail": "mail", "part": "wind"}
var _wind: Node3D


func _go() -> void:
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	await _seconds(3.0)
	_lumi = _world.get("patch") as Patch
	_run_ = PlanetSteps.trail(_world)
	_wind = _run_.parts["wind"]
	var card: Objectives = _world.get("objectives") as Objectives
	if not DevHooks.has("tw-wind-resume"):
		await _skip_to_wind(card)
	while not _wind.ready_ and _now() < 400.0:
		await get_tree().process_frame
	_say("the chapter is there (%s), card %s" % [_wind.phase(), card.current().get("id")], _wind.ready_ and str(card.current().get("part")) == "wind")
	if not _wind.ready_:
		return _end()
	if DevHooks.has("tw-wind-resume"):
		print("[tw-wind] resumed: %s" % JSON.stringify(GameState.flags["tw_wind"]).left(900))
	if DevHooks.has("tw-wind-one"):
		_wind.pick(int(DevHooks.get_f("tw-wind-one", 1.0)))
	var from: float = _now()
	var at: float = from
	var part: String = _part_now()
	while _wind.phase() != "over":
		if _part_now() != part:
			_say("%s in %.1f min, card %s" % [part, (_now() - at) / 60.0, card.current().get("id")], true)
			at = _now()
			part = _part_now()
			if DevHooks.has("tw-wind-one") and _wind.order().size() > 0 or DevHooks.get_s("tw-wind-to", "") == _wind.phase():
				return _end()
		if DevHooks.has("tw-wind-save") and _count_now() >= int(DevHooks.get_f("tw-wind-save", 1.0)):
			SaveManager.save_game(true, true)
			print("[tw-wind] saved in %s with %d done" % [_part_now(), _count_now()])
			return _end()
		if not await _wind_on():
			return _end()
	_say("the whole chapter in %.1f min" % ((_now() - from) / 60.0), true)
	await _seconds(3.0)
	_say("the card goes on (%s)" % card.current().get("id"), str(card.current().get("part")) != "wind")
	_say("the weather is the planet's own again", float(_wind.sky.level) == 0.0)
	print("[tw-wind] places: %s" % JSON.stringify(_wind.state["places"]))
	_end()


func _part_now() -> String:
	return "%s %d" % [_wind.phase(), _wind.order().size()] if _wind.phase() == "ready" else _wind.phase()


func _count_now() -> int:
	match _wind.phase():
		"ready": return _wind.order().size() * _wind.units() + _wind.units_done(_wind.site_now())
		"watch": return int(_wind.state["watch"])
		"shore": return int(GameState.stats.get("tw_wind_shore", 0))
	return 0


## The boat's two rounds are over and the card stands at the storm warning, or later.
func _skip_to_wind(card: Objectives) -> void:
	card.revealed = true
	var ids: Array = card.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	GameState.stats["tw_mail_boat"] = 1
	for key: String in ["tw_grove_load", "tw_grove_quay"]:
		GameState.stats[key] = 1
	for i: int in 5:
		GameState.stats["tw_grove_%d" % (i + 1)] = 9
	card.step = ids.find("tw_mail_home")
	GameState.flags["objective_step"] = card.step
	while not _run_.ready_ and _now() < 400.0:
		await get_tree().process_frame
	for leg: int in _run_.legs():
		for k: int in _run_.spots_of(leg):
			_run_._state["done"].append("%d:%d" % [leg, k])
		_run_._state["read"].append(leg)
		_run_._count(leg)
	_run_._moor_at(_run_.legs())
	card.step = ids.find("tw_wind_warn")
	GameState.flags["objective_step"] = card.step
	while not _wind.ready_ and _now() < 400.0:
		await get_tree().process_frame
	var to: int = PARTS.find(DevHooks.get_s("tw-wind-at", "warn"))
	if to >= 1:
		GameState.stats["tw_wind_warn"] = 1
	if to >= 2:
		for r: Dictionary in _wind.rows():
			_wind.state["order"].append(int(r["site"]))
			GameState.stats["tw_wind_%d" % _wind.order().size()] = _wind.units()
	if to >= 3:
		GameState.stats["tw_wind_watch"] = 1
	if to >= 4:
		GameState.stats["tw_wind_shore"] = _wind.shore_count()
	card.step = ids.find(["tw_wind_warn", "tw_wind_1", "tw_wind_watch", "tw_wind_shore", "tw_wind_lamp"][maxi(to, 0)])
	GameState.flags["objective_step"] = card.step
	await _seconds(1.0)


## One thing on: a flight, a pick on the chart, a letter closed, the night, or a walk and E.
func _wind_on() -> bool:
	var viewer: DocumentView = _world.get("doc_view") as DocumentView
	if viewer != null and viewer.is_open:
		await _picture("letter")
		viewer.close_doc()
		await _seconds(0.4)
		return true
	if bool(_wind.chart.is_open):
		await _seconds(0.6)
		await _picture("chart")
		await _tap("ui_accept")
		await _seconds(0.6)
		_say("a pick on the chart closes it (site %d)" % _wind.site_now(), not bool(_wind.chart.is_open))
		return not bool(_wind.chart.is_open)
	if bool(_wind.watch.running):
		return await _night()
	var sites: OrbitSites = OrbitSites.of(_world)
	var stop: int = _wind.trail_site()
	if stop >= 0:
		_say("flown to site %d" % stop, await sites.hop_to(stop))
		await _seconds(4.0)
		return true
	var t0: float = _now()
	while not _wind.trail_target() is Vector3:
		await get_tree().process_frame
		if _part_changed() or bool(_wind.chart.is_open) or (viewer != null and viewer.is_open):
			return true
		if _now() - t0 > 30.0:
			_say("no marker in %s" % _part_now(), false)
			return false
	return await _walk_to_mark()


var _last_part: String = ""


func _part_changed() -> bool:
	var was: String = _last_part
	_last_part = _part_now()
	return was != "" and was != _last_part


func _walk_to_mark() -> bool:
	var goal: Vector3 = _wind.trail_target()
	var best: float = INF
	var still: float = _now()
	var looked: float = _now()
	var path: Array[Vector3] = []
	var tries: int = 0
	var pressed: int = 0
	var told: float = _now()
	var last_way: Vector3 = goal
	while true:
		var next: Variant = _wind.trail_target()
		if not next is Vector3 or (next as Vector3).distance_to(goal) > 0.8 or bool(_wind.watch.running) or bool(_wind.chart.is_open) or _wind.trail_site() >= 0:
			_steer(Vector3.ZERO)
			return true
		var to: Vector3 = _wind.trail_way()
		var left: float = (_lumi.global_position - goal).slide(_lumi.up()).length()
		var hex: int = _wind.trail_hex()
		if hex >= 0 and left < 13.0:
			_steer(Vector3.ZERO)
			_world.get("orbit").get("crews").call("work_cell", hex, 0.0)
			_world.get("orbit").call("on_hex_clean", hex, true)
			await _seconds(0.5)
			if _wind.trail_hex() == hex:
				_say("the hex stays dirty", false)
				return false
		var there: float = (_lumi.global_position - to).slide(_lumi.up()).length()
		if to.distance_to(last_way) > 0.8:
			best = INF
			path.clear()
			last_way = to
		if there < best - 0.4 or to.distance_to(goal) > 0.5 and there < 1.2:  # nearer, or waiting where it is worth it
			best = minf(best, there)
			still = _now()
		elif _now() - still > 30.0:
			_steer(Vector3.ZERO)
			_say("stuck %.1f m from the marker in %s at %s" % [left, _part_now(), _lumi.global_position], false)
			return false
		if _now() - told > 20.0:
			told = _now()
			print("[tw-wind] on the way in %s, %s: %.1f m to the marker, %.1f m to where to stand" % [_part_now(), _wind.focus(), left, to.distance_to(_lumi.global_position)])
		if _now() - maxf(still, looked) > 3.0:
			looked = _now()
			path.assign(WalkJourney._plan_path(OrbitSites.of(_world).so, _lumi, to, 90))
			tries += 1
			if path.is_empty() and tries <= 6:
				var aside: Vector3 = (to - _lumi.global_position).slide(_lumi.up()).normalized().rotated(_lumi.up(), PI * 0.62 * (1.0 if tries % 2 == 0 else -1.0))
				var t1: float = _now()
				while _now() - t1 < 1.2 + 0.4 * tries:
					_steer(aside)
					await get_tree().physics_frame
				path.assign(WalkJourney._plan_path(OrbitSites.of(_world).so, _lumi, to, 90))
		while not path.is_empty() and path[0].distance_to(_lumi.global_position) < 1.0:
			path.pop_front()
		var way: Vector3 = (path[0] if not path.is_empty() else to) - _lumi.global_position
		way = way.slide(_lumi.up())
		_steer(way.normalized() if way.length() > 0.5 else Vector3.ZERO)
		if left < (1.8 if _now() - still < 2.0 else 2.6) and to.distance_to(goal) <= 0.5:
			_steer(Vector3.ZERO)
			await _seconds(0.3)
			if pressed == 0:
				await _picture("before")
			await _press()
			pressed += 1
			await _seconds(0.7)
			if pressed == 1:
				await _picture("after")
			if pressed > 25:
				_say("E does nothing in %s (%s)" % [_part_now(), _lumi.get("prompt")], false)
				return false
		await get_tree().physics_frame
	return true


## Turns the light the way wind_watch.gd says it is needed.
func _night() -> bool:
	var t0: float = _now()
	var shot: float = 0.0
	while bool(_wind.watch.running):
		var w: float = _wind.watch.want()
		for pair: Array in [["move_right", w], ["move_left", -w]]:
			if float(pair[1]) > 0.05:
				Input.action_press(pair[0], clampf(float(pair[1]), 0.0, 1.0))
			else:
				Input.action_release(pair[0])
		if DevHooks.has("tw-wind-save") and _count_now() >= int(DevHooks.get_f("tw-wind-save", 1.0)):
			break
		if _pictures() and _now() - shot > 20.0:
			shot = _now()
			await _picture("night")
		if _now() - t0 > 600.0:
			_say("the night does not end", false)
			return false
		await get_tree().process_frame
	Input.action_release("move_left")
	Input.action_release("move_right")
	return true


func _tap(action: String) -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)
		await get_tree().create_timer(0.12, true, false, true).timeout


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


func _pictures() -> bool:
	return DevHooks.get_s("tw-wind", "1") != "1" and DisplayServer.get_name() != "headless"


func _picture(name_: String) -> void:
	if not _pictures():
		return
	_shots += 1
	await _seconds(0.4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s_%s.png" % [DevHooks.get_s("tw-wind", "1"), _shots, _part_now().replace(" ", ""), name_])


func _say(what: String, ok: bool) -> void:
	print("[tw-wind] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _end() -> void:
	print("[tw-wind] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))
