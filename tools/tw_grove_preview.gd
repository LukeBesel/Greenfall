extends "res://tools/tw_mail_preview.gd"
## Dev: plays the walking forest (planet/planets/tidewell/grove_run.gd) from the quay's landing to the
## hat on its hook, without playing up to it. Added to the world by `--tw-grove[=DIR]`; DIR (absolute)
## gets pictures. Sets the card to the first step with the mail delivered, flies to North Quay, and
## then follows the card's marker: he sails with the motor's own keys, steps ashore, walks to each
## stake and presses E. Only the trash of the marked hexes is swept for him, once he stands by them.
##   godot --headless --path . -- --fresh --save-dir=tw_grove --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --rocket-tier=9 --hop-skip --tw-grove
## `--tw-grove-from=K`: islets before K count as planted; `--tw-grove-to=N`: stops after N islets;
## `--tw-grove-save`: saves in the middle of an islet and quits, `--tw-grove-resume` (without --fresh)
## goes on from there. `[tw-grove] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.

const DEF: Dictionary = {"trail": "mail", "part": "grove"}
var _grove: Node
var _turtles: Array[int] = [0, 0]  # met on the way to Turtle Islet (sea_life.gd, "trek"): groups, pictures


func _go() -> void:
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not _pictures()
	await _seconds(3.0)
	_lumi = _world.get("patch") as Patch
	_run_ = PlanetSteps.trail(_world)
	_grove = _run_.parts["grove"]
	var card: Objectives = _world.get("objectives") as Objectives
	var sites: OrbitSites = OrbitSites.of(_world)
	if not DevHooks.has("tw-grove-resume"):
		await _skip_to_it(card)
	while not _grove.ready_ and _now() < 400.0:
		await get_tree().process_frame
	_say("the islets are found", _grove.ready_)
	if not _grove.ready_:
		return _end()
	for i: int in _grove.count():
		print("[tw-grove] islet %d (%s): %d hexes, %d spots, %d of its hexes dirty" % [i + 1, _grove._find(i), (_grove._state["islets"][i]["cells"] as Array).size(), _grove._spots(i).size(), _dirty(i)])
	if DevHooks.has("tw-grove-resume"):
		_say("it goes on where it was: islet %d, %d done, card %s" % [_grove.islet_now() + 1, int(GameState.stats.get(_grove.key_of(_grove.islet_now()), 0)), card.current().get("id")],
			int(GameState.stats.get(_grove.key_of(_grove.islet_now()), 0)) > 0 and str(card.current().get("part")) == "grove")
	else:
		if not DevHooks.has("tw-grove-from"):
			_say("the card asks for the mangroves (%s)" % card.current().get("id"), card.current().get("id") == "tw_grove_load")
			_say("the marker sends him to the quay's rocket", _run_.trail_site(DEF) == 1)
		_say("flown to North Quay", await sites.hop_to(1))
		await _seconds(6.0)
		_say("the boat came round to the quay", _run_.boat.global_position.distance_to(_run_.dock_xf(2).origin) < 5.0)
	var last: int = mini(int(DevHooks.get_f("tw-grove-to", 99.0)), _grove.count())
	var at: float = _now()
	var islet: int = -2
	while not _grove.over() and (_grove.islet_now() < last or last == _grove.count()):
		var now: int = _grove.islet_now() if _grove.loaded() else -1
		if now != islet:
			if islet >= -1:
				_say("%s in %.1f min, card %s" % ["the trays are aboard" if islet < 0 else "islet %d planted" % (islet + 1), (_now() - at) / 60.0, card.current().get("id")], true)
			islet = now
			at = _now()
		if DevHooks.has("tw-grove-save") and now == 0 and int(GameState.stats.get("tw_grove_1", 0)) >= 2:
			SaveManager.save_game(true, true)
			print("[tw-grove] saved on islet 1 with 2 done")
			return _end()
		if not await _step_on():
			return _end()
	if _grove.over():
		await _seconds(2.0)
		_say("the hat hangs, %.1f min after the last islet" % ((_now() - at) / 60.0), true)
		_say("he left the wheel by himself", not _run_.boat.aboard)
		_say("the card goes on to the next base (%s)" % card.current().get("id"), card.current().get("id") == "hub_fly_12")
		var mark: Variant = card.waypoint_target()
		_say("the marker shows the way home", mark is Vector3)
		var before: int = _dirty(0)
		await _seconds(60.0)
		_say("the roots clean on by themselves: islet 1 had %d dirty hexes, a minute later %d" % [before, _dirty(0)], _dirty(0) < before or before == 0)
	_end()


## The mail is out, the boat lies at home and the card stands at the first step of the forest.
func _skip_to_it(card: Objectives) -> void:
	card.revealed = true
	var ids: Array = card.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	GameState.stats["tw_mail_boat"] = 1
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
	card.step = ids.find("tw_grove_load")
	GameState.flags["objective_step"] = card.step
	while not _grove.ready_ and _now() < 400.0:
		await get_tree().process_frame
	if DevHooks.has("tw-grove-from"):
		GameState.stats["tw_grove_load"] = 1
		for i: int in int(DevHooks.get_f("tw-grove-from", 0.0)):
			for k: int in _grove._spots(i).size():
				_grove._state["done"].append("%d:%d" % [i, k])
			_grove._count(i)
		_grove._dress_boat()
		card.step = ids.find("tw_grove_%d" % (_grove.islet_now() + 1))
		GameState.flags["objective_step"] = card.step
	await _seconds(1.0)


func _dirty(i: int) -> int:
	var cells: SphereCells = _run_.lane.cells
	return (_grove._state["islets"][i]["cells"] as Array).filter(func(c: int) -> bool: return cells.is_dirty(c)).size()


## To the card's marker, and E there. False when he gets no nearer.
func _step_on() -> bool:
	var to: Variant = _run_.trail_target(DEF)
	if not to is Vector3:
		_say("no marker, islet %d" % (_grove.islet_now() + 1), false)
		return false
	var goal: Vector3 = to
	var best: float = INF
	var still: float = _now()
	var aboard: bool = _run_.boat.aboard
	var path: Array[Vector3] = []
	var looked: float = _now()
	var tries: int = 0
	while true:
		var next: Variant = _run_.trail_target(DEF)
		if not next is Vector3 or (next as Vector3).distance_to(goal) > 1.0 or _run_.boat.aboard != aboard:
			_steer(Vector3.ZERO)
			return true
		var left: float = _lumi.global_position.distance_to(goal)
		var hex: int = _run_.trail_hex(DEF)
		if hex >= 0 and _lumi.global_position.distance_to(_run_.lane.grid.centers[hex] * _lumi.global_position.length()) < 13.0:
			_steer(Vector3.ZERO)
			if _worth_a_picture():
				await _picture("hex_before")
			var world_orbit: Node = _world.get("orbit")
			world_orbit.get("crews").call("work_cell", hex, 0.0)
			world_orbit.call("on_hex_clean", hex, true)
			await _seconds(0.6)
			if _run_.trail_hex(DEF) == hex:
				_say("the hex stays dirty", false)
				return false
		if aboard:
			await _look_at_turtles()
		if left < best - 0.5:
			best = left
			still = _now()
		elif _now() - still > (LOST_S if aboard else 25.0):
			_steer(Vector3.ZERO)
			_say("stuck %.1f m from the marker (islet %d, aboard %s, spot %d) at %s" % [left, _grove.islet_now() + 1, aboard, _grove.next_spot(_grove.islet_now()) if _grove.islet_now() < _grove.count() else -1, _lumi.global_position], false)
			return false
		if not aboard and _now() - maxf(still, looked) > 3.0:  # something stands in between: look for a way round
			looked = _now()
			path.assign(WalkJourney._plan_path(OrbitSites.of(_world).so, _lumi, goal, 90))
			tries += 1
			if path.is_empty() and tries <= 6:  # right against it: a few steps aside, as a player does
				var aside: Vector3 = (goal - _lumi.global_position).slide(_lumi.up()).normalized().rotated(_lumi.up(), PI * 0.62 * (1.0 if tries % 2 == 0 else -1.0))
				var t1: float = _now()
				while _now() - t1 < 1.2 + 0.4 * tries:
					_steer(aside)
					await get_tree().physics_frame
				path.assign(WalkJourney._plan_path(OrbitSites.of(_world).so, _lumi, goal, 90))
				if path.is_empty():
					_sweep_ahead(goal)
				still = _now() - 5.0
		while not path.is_empty() and path[0].distance_to(_lumi.global_position) < 1.0:
			path.pop_front()
			still = maxf(still, _now() - 5.0)
		var way: Vector3 = _run_.trail_way(DEF) if aboard else (goal if path.is_empty() else path[0])
		_steer((way - _lumi.global_position).slide(_lumi.up()).normalized())
		if left < (4.0 if aboard else 2.4):
			_steer(Vector3.ZERO)
			await _seconds(0.5 if not aboard else 1.5)
			var shown: bool = _worth_a_picture()
			if shown:
				await _picture("before")
			await _press()
			await _seconds(0.7)
			var viewer: DocumentView = _world.get("doc_view") as DocumentView
			if viewer.is_open:
				await _picture("note")
				viewer.close_doc()
			await _seconds(1.0)
			if shown:
				await _picture("after")
			return true
		await get_tree().physics_frame
	return true


## Each group of turtles he catches up with on the long sail, and a picture when they are close.
func _look_at_turtles() -> void:
	var sea: Node = get_tree().get_first_node_in_group("sea_life")
	if sea == null:
		return
	var met: int = (sea.get("_trek_met") as Array).size()
	if met > _turtles[0]:
		print("[tw-grove] turtles, group %d: %s in the sea, %.0f m left" % [met, sea.call("census").get("sea_turtle"), float(sea.get("_trek_way").length_m()) - float(sea.get("_trek_way").nearest_m(_lumi.global_position))])
		_turtles[0] = met
	if _turtles[1] < met and _pictures():
		for o: Variant in sea.get("ones"):
			var to: Vector3 = o.up * o.sea - _lumi.global_position
			if o.what == "trek" and to.length() < 17.0 and to.dot(-_lumi.get_viewport().get_camera_3d().global_basis.z) > 9.0:
				_turtles[1] = met
				await _picture("turtles_%d" % met)
				return


## A heap in the way: the hex in front of him is swept, as a player would.
func _sweep_ahead(goal: Vector3) -> void:
	var grid: SphereGrid = _run_.lane.grid
	var cells: SphereCells = _run_.lane.cells
	var on: Vector3 = (goal - _lumi.global_position).slide(_lumi.up()).normalized()
	for m: float in [0.0, 6.0, 12.0]:
		var c: int = grid.cell_at_exact(_lumi.global_position + on * m)
		if cells.is_dirty(c):
			print("[tw-grove] a heap in the way, swept hex %d" % c)
			_world.get("orbit").get("crews").call("work_cell", c, 0.0)
			_world.get("orbit").call("on_hex_clean", c, true)
			return


func _pictures() -> bool:
	return DevHooks.get_s("tw-grove", "1") != "1" and DisplayServer.get_name() != "headless"


## Only the pictured frames are drawn: at software speed the way between them would take an hour.
func _picture(name_: String) -> void:
	if not _pictures():
		return
	_shots += 1
	RenderingServer.render_loop_enabled = true
	for k: int in 8:  # the camera and the light settle
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [DevHooks.get_s("tw-grove", "1"), _shots, name_])
	RenderingServer.render_loop_enabled = false


## Pictured on an islet: the first mangrove and what lies there, not every one between.
func _worth_a_picture() -> bool:
	var i: int = _grove.islet_now()
	return not _grove.loaded() or i >= _grove.count() or _grove.next_spot(i) == 0 or _grove.next_spot(i) == _grove._spots(i).size() - 1
