extends "res://tools/tw_grove_preview.gd"
## Dev: plays the lost ferry (planet/planets/tidewell/lost_run.gd) from the log at the Old Ferry Dock
## to the bell on its frame, without playing up to it. Added to the world by `--tw-lost[=DIR]`; DIR
## (absolute) gets pictures. The mail and the forest count as done; then he follows the card's marker
## with the motor's own keys, and tools/tw_lost_hands.gd plays the screens with the game's actions.
##   godot --headless --path . -- --fresh --save-dir=tw_lost --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --rocket-tier=9 --hop-skip --tw-lost
## `--tw-lost-from=ID`: a step of the card to start at (tw_lost_2, tw_lost_sound ..), set down beside it;
## `--tw-lost-save=ID`: saves and quits once the card is at that step (tw_lost_sound: after two casts,
## tw_lost_raise: after the first thing is up), `--tw-lost-resume` (without --fresh) goes on from there.
## `--tw-lost-look`: only the view from each lookout and through its glass, on the bearing.
## `[tw-lost] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.

const FERRY: Dictionary = {"trail": "mail", "part": "ferry"}
const LIMIT_S: float = 420.0     # one step may take so long
var _lost: Node
var _hands: Node
var _card_: Objectives
var _seen: Dictionary = {}


func _go() -> void:
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not _pictures()
	await _seconds(3.0)
	_lumi = _world.get("patch") as Patch
	_run_ = PlanetSteps.trail(_world)
	_grove = _run_.parts["grove"]
	_lost = _run_.parts["ferry"]
	_hands = _world.get_node("LostHands")
	_card_ = _world.get("objectives") as Objectives
	var from: String = DevHooks.get_s("tw-lost-from", "")
	if not DevHooks.has("tw-lost-resume"):
		await _skip_to_ferry(from)
	while not _lost.ready_ and _now() < 400.0:
		await get_tree().process_frame
	_say("the places are found", _lost.ready_)
	if not _lost.ready_:
		return _end()
	_tell_places()
	if DevHooks.has("tw-lost-resume"):
		_say("it goes on where it was: card %s, %d casts, up %s" % [_card_.current().get("id"), _lost._state["casts"].size(), _lost._state["up"]], _card_.current().get("id") == _lost.stage())
		var hub: int = OrbitSites.of(_world).nearest_hub(_lumi.global_position) if OrbitSites.of(_world).has_method("nearest_hub") else -1
		print("[tw-lost] he is at %s (hub %d), %.0f m from the dock, %.0f m from the boat, the card sends him to base %d, rocket %s" % [_lumi.global_position, hub, _lumi.global_position.distance_to(_lost._landing()), _run_.boat.global_position.distance_to(_lumi.global_position), _run_.trail_site(FERRY), OrbitSites.of(_world).rocket_spot.visible])
		_say("the boat is there", _run_.boat.global_position.distance_to(_lumi.global_position) < 700.0)
	elif DevHooks.has("tw-lost-look"):
		await _look_round()
		return _end()
	elif from == "":
		_hands.wrong_first = true
		_say("the card asks for the log (%s)" % _card_.current().get("id"), _card_.current().get("id") == "tw_lost_log")
		_say("the marker sends him to the dock's rocket", _run_.trail_site(FERRY) == 7)
		_say("flown to the Old Ferry Dock", await OrbitSites.of(_world).hop_to(7))
		await _seconds(6.0)
		_say("the boat came round to the dock", _run_.boat.global_position.distance_to(_lost._landing()) < 5.0)
	await _play()
	_end()


## At each lookout: from behind him, and through the glass once it stands on the bearing.
func _look_round() -> void:
	_hands.set_process(false)
	for i: int in _lost.count():
		var key: String = _lost.key_of(i)
		for k: String in _lost.FULL:
			GameState.stats[k] = _lost.FULL[k] if k == "tw_lost_log" or k < key else 0
		_lumi.global_position = _lost.post_xf(i) * Vector3(0.0, 1.0, -4.5)
		_lumi.set_forward((_lost.post_xf(i) as Transform3D).basis.z) if _lumi.has_method("set_forward") else null
		await _seconds(5.0)
		await _picture("lookout_%d" % (i + 1))
		_lost._use_post(i)
		await _seconds(1.5)
		var goes: float = _lost.scope.aim_error_deg()
		_lost.scope._hand.x += goes
		await _seconds(2.0)
		print("[tw-lost] %d: aim off by %.2f, marks %s" % [i + 1, _lost.scope.aim_error_deg(), _lost._marks.map(func(m: Node3D) -> String: return "%s on screen %s, seen %s" % [m.global_position.distance_to(_lumi.global_position), get_viewport().get_camera_3d().unproject_position(m.global_position + m.global_basis.y * 6.0), m.is_visible_in_tree()])])
		await _picture("glass_%d" % (i + 1))
		_lost.scope.queue_free()
		_lost.scope = null
		get_viewport().get_camera_3d()
		await _seconds(1.0)


func _tell_places() -> void:
	for i: int in _lost.count():
		var up: Vector3 = (_lost.post_xf(i) as Transform3D).origin.normalized()
		var eye: Vector3 = _lost.post_xf(i) * _lost.Props.EYE
		var line: Array = []
		for e: Array in _lost.cfg["posts"][i]["marks"]:
			var at: Vector3 = _lost.mark_at(i, e)
			line.append("%s %.0f m" % [e[0], at.distance_to(eye)] if at != Vector3.ZERO else "%s NOWHERE" % e[0])
			if e == _lost.cfg["posts"][i]["marks"][0]:
				_say("lookout %d has the mark its note names" % (i + 1), at != Vector3.ZERO)
		print("[tw-lost] %s: %.1f m up, boat %.0f m away, bearing %.1f, %.0f m to the crossing, %s" % [_lost.Words.post_name(i), eye.length() - _run_.boat_sea(up), _lost._moor(i).distance_to(eye), _lost.bearing(i), eye.normalized().angle_to(_lost._cross()) * _run_.lane.radius, line])
	print("[tw-lost] she lies %.0f m from the crossing" % (_lost._cross().angle_to(_lost._wreck()) * _run_.lane.radius))


## The mail and the forest are done, the boat lies at home, the card stands at the ferry's log or later.
func _skip_to_ferry(from: String) -> void:
	_card_.revealed = true
	var ids: Array = _card_.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	GameState.stats["tw_mail_boat"] = 1
	_set_step(ids.find("tw_mail_home"))
	while not _run_.ready_ and _now() < 400.0:
		await get_tree().process_frame
	for leg: int in _run_.legs():
		for k: int in _run_.spots_of(leg):
			_run_._state["done"].append("%d:%d" % [leg, k])
		_run_._state["read"].append(leg)
		_run_._count(leg)
	_run_._moor_at(_run_.legs())
	_grove._skip()
	_set_step(ids.find("tw_lost_log"))
	while not _lost.ready_ and _now() < 400.0:
		await get_tree().process_frame
	if from != "" and _lost.ready_:
		for key: String in _lost.FULL:
			if key == from:
				break
			GameState.stats[key] = _lost.FULL[key]
		if from == "tw_lost_home":
			_lost._state["up"] = ["net", "bell", "box"]
		_set_step(ids.find(from))
		_lost._dress_boat()
		var at: Vector3 = _lost._sail_to()
		_lumi.global_position = at + at.normalized() * 1.5
		_run_.boat.moor(_lost._off(at.normalized(), 40.0, 60.0 if from != "tw_lost_raise" else 6.0), _lost._north(at.normalized()))
		_lumi.global_position = _run_.boat.global_position + _run_.boat.global_basis.x * 3.0 + at.normalized() * 0.8
	await _seconds(1.5)


func _set_step(i: int) -> void:
	_card_.step = i
	GameState.flags["objective_step"] = i


func _play() -> void:
	var stage: String = _lost.stage()
	var at: float = _now()
	var began: float = _now()
	while _lost.stage() != "":
		if _lost.stage() != stage:
			_say("%s in %.1f min, card %s" % [stage, (_now() - at) / 60.0, _card_.current().get("id")], true)
			stage = _lost.stage()
			at = _now()
		if _now() - at > LIMIT_S:
			_say("%s takes too long" % stage, false)
			return
		if _save_now(stage):
			SaveManager.save_game(true, true)
			print("[tw-lost] saved at %s: %d casts, up %s" % [stage, _lost._state["casts"].size(), _lost._state["up"]])
			return
		if await _screens():
			continue
		if not await _go_on():
			return
	await _seconds(2.6)
	await _picture("bell_hangs")
	await _seconds(6.0)
	await _real(1.0)
	if (_world.get("doc_view") as DocumentView).is_open:
		(_world.get("doc_view") as DocumentView).close_doc()
		await _seconds(1.0)
	_say("the whole of it: %.1f min" % ((_now() - began) / 60.0), true)
	_say("he left the wheel by himself", not _run_.boat.aboard)
	_say("the card goes on (%s)" % _card_.current().get("id"), str(_card_.current().get("id")) == "tw_wind_warn")  # the big wind follows
	_say("the marker shows the way on", _card_.waypoint_target() is Vector3)
	_say("the controls are his again", (_lumi.input as PlayerInput).enabled and not get_tree().paused)


func _save_now(stage: String) -> bool:
	if DevHooks.get_s("tw-lost-save", "") != stage:
		return false
	match stage:
		"tw_lost_sound": return _lost._state["casts"].size() >= 2
		"tw_lost_raise":
			if _lost._state["up"].is_empty():
				return false
			if _lost.dive != null:
				_lost.dive.close()
	return true


## A screen is up: the hands play it. True while one is.
func _screens() -> bool:
	for what: String in ["scope", "chart", "dive"]:
		var screen: Variant = _lost.get(what)
		if screen != null and is_instance_valid(screen) and screen.is_open:
			_steer(Vector3.ZERO)
			var key: String = "%s_%s_%d" % [what, _lost.stage(), _lost._state["up"].size()]
			if not _seen.has(key):
				_seen[key] = true
				await _real(2.6)
				await _picture(key)
			await get_tree().process_frame
			return true
	var viewer: DocumentView = _world.get("doc_view") as DocumentView
	if viewer.is_open:
		_steer(Vector3.ZERO)
		await _real(0.6)
		await _picture("paper_%s" % _lost.stage())
		viewer.close_doc()
		return true
	return false


## Time that also runs while a screen holds the world.
func _real(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


## A tick toward the marker, or E there. False when he is stuck.
var _goal := Vector3.ZERO
var _best: float = INF
var _still: float = 0.0
var _path: Array[Vector3] = []
var _looked: float = 0.0


func _go_on() -> bool:
	var to: Variant = _run_.trail_target(FERRY)
	if not to is Vector3:
		await _seconds(0.3)
		return true
	var goal: Vector3 = to
	var aboard: bool = _run_.boat.aboard
	if goal.distance_to(_goal) > 3.0:
		_goal = goal
		_best = INF
		_path.clear()
		_still = _now()
	var p: Vector3 = _lumi.global_position
	var left: float = (goal - p).slide(_lumi.up()).length()
	if left < _best - 0.5:
		_best = left
		_still = _now()
	elif _now() - _still > (LOST_S if aboard else 30.0):
		_steer(Vector3.ZERO)
		_say("stuck %.1f m from the marker at %s (aboard %s)" % [left, _lost.stage(), aboard], false)
		await _picture("stuck")
		return false
	if not aboard and _now() - maxf(_still, _looked) > 2.5:
		_looked = _now()
		_path.assign(WalkJourney._plan_path(OrbitSites.of(_world).so, _lumi, goal, 90))
		if _path.is_empty() or _now() - _still > 5.0:
			_sweep_ahead(goal)
	while not _path.is_empty() and _path[0].distance_to(p) < 1.0:
		_path.pop_front()
	var reach: float = 4.0 if aboard else 2.6
	if left < reach:
		_steer(Vector3.ZERO)
		if not aboard or _lumi.sphere_motor.hv.length() < 2.0:
			var key: String = "%s_%s" % [_lost.stage(), "aboard" if aboard else "ashore"]
			if not _seen.has(key):
				_seen[key] = true
				await _seconds(0.8)
				await _picture(key)
			await _press()
			await _seconds(0.8 if not _lost._lowering else 4.5)
			if _lost._state["casts"].size() == 3 and not _seen.has("casts"):
				_seen["casts"] = true
				await _picture("three_casts")
		else:
			await _seconds(0.3)
		return true
	var way: Variant = _run_.trail_way(FERRY) if aboard else (goal if _path.is_empty() else _path[0])
	_steer(((way as Vector3) - p).slide(_lumi.up()).normalized() * (0.35 if aboard and left < 14.0 else 1.0))
	if aboard and left > 150.0 and _now() - _still < 0.1 and not _seen.has("sailing") and _lost.stage() == "tw_lost_1":
		_seen["sailing"] = true
		await _picture("sailing")
	await get_tree().physics_frame
	return true


func _pictures() -> bool:
	return DevHooks.get_s("tw-lost", "1") != "1" and DisplayServer.get_name() != "headless"


func _picture(name_: String) -> void:
	if not _pictures():
		return
	_shots += 1
	var sky: Node = _world.get("orbit").get("layers").get("sky")  # by day
	sky.set("spin", float(sky.get("spin")) + (0.42 - SkyDirector.local_time_at(sky.get("spin"), _lumi.global_position)) * TAU)
	RenderingServer.render_loop_enabled = true
	for k: int in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [DevHooks.get_s("tw-lost", "1"), _shots, name_])
	RenderingServer.render_loop_enabled = false


func _say(what: String, ok: bool) -> void:
	print("[tw-lost] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1
