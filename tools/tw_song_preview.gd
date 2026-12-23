extends "res://tools/tw_mail_preview.gd"
## Dev: plays the song under the water (planet/planets/tidewell/song_run.gd) from the mail boat at home
## to the log on North Quay, without playing up to it. Added to the world by `--tw-song[=DIR]`; DIR
## (absolute) gets pictures. Counts the mail as delivered, sets the card to the first step, and steers
## the boat with the motor's own keys: by the rings to each listening place, slowly alongside the
## whale, then ahead of it from bell to bell.
##   godot --headless --path . -- --fresh --save-dir=tw_song --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --rocket-tier=9 --hop-skip --tw-song
## `--tw-song-from=K`: parts before K are done (3 nets, 4 bells, 5 deep water, 6 the log);
## `--tw-song-to=K`: stops when part K begins; `--tw-song-help`: he only drifts until the marker helps;
## `--tw-song-save`: saves after the second cut and quits, `--tw-song-resume` (without --fresh) goes on.
## `--tw-song-auto` with `--autoplay`: the test player does the sailing.
## `[tw-song] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.

const NAMES: Array[String] = ["first place", "second place", "third place", "nets", "bells", "deep water", "log"]
var _song: Node3D
var _logged: float = 0.0
var _seen: Dictionary = {}


func _go() -> void:
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not _pictures()
	await _seconds(3.0)
	_lumi = _world.get("patch") as Patch
	_run_ = PlanetSteps.trail(_world)
	_song = _run_.parts["song"]
	var card: Objectives = _world.get("objectives") as Objectives
	if not DevHooks.has("tw-song-resume"):
		await _skip_to_it(card)
	while not _song.ready_ and _now() < 600.0:
		await get_tree().process_frame
	if not _song.ready_:
		print("[tw-song] mail ready %s, card %s, steps to it %d, saved %s, laying %s, cells %s" % [_run_.ready_, card.current().get("id"), _run_.steps_to("tw_song_boat"), GameState.flags.has("tw_song"), _song._laying, GameState.flags.get("tw_mail_run", "-")])
	_say("the places are found", _song.ready_ and not _song.over())
	if not _song.ready_ or _song.over():
		return _end()
	await _seconds(1.0)
	print("[tw-song] on the card: %s | %s" % [card.current().get("id"), card.current().get("desc")])
	if DevHooks.has("tw-song-resume"):
		_say("it goes on where it was: part %d, %d nets cut, whale at %.0f m" % [_song.part_now(), int(GameState.stats.get("tw_song_free", 0)), float(_song._state["m"])], _song.part_now() == 3 and int(GameState.stats.get("tw_song_free", 0)) == 2)
	var last: int = int(DevHooks.get_f("tw-song-to", 7.0))
	var at: float = _now()
	var part: int = _song.part_now()
	var said: String = ""
	var t0: float = _now()
	while _song.part_now() < last:
		if _song.part_now() != part:
			_say("%s in %.1f min, card %s" % [NAMES[part], (_now() - at) / 60.0, card.current().get("id")], true)
			part = _song.part_now()
			at = _now()
		if _now() - at > 420.0:
			_say("stuck in %s at %s: %s" % [NAMES[part], _lumi.global_position, card.current().get("desc")], false)
			break
		var says: String = str(card.current().get("desc", ""))
		if says != said:
			said = says
			print("[tw-song]   %.1f min  %s" % [(_now() - t0) / 60.0, says])
		if DevHooks.has("tw-song-save") and int(GameState.stats.get("tw_song_free", 0)) >= 2:
			await _seconds(2.0)
			SaveManager.save_game(true, true)
			print("[tw-song] saved with two nets cut")
			return _end()
		if DevHooks.has("tw-song-auto"):
			await get_tree().process_frame
		else:
			await _follow()
		if DevHooks.has("tw-song-log") and _now() > _logged:
			_logged = _now() + 6.0
			var l: Vector3 = _song.whale.global_transform.affine_inverse() * _lumi.global_position
			print("[tw-song]     boat %.1f %.1f of the whale, %.1f m to go, %.1f m/s, whale %.0f m sunk %.2f, held %.1f" % [l.x, l.z, _lumi.global_position.distance_to(_song._goal()), _lumi.sphere_motor.hv.length(), float(_song._state["m"]), _song._sunk, _song._held_t])
	_say("%s in %.1f min" % [NAMES[mini(part, 6)], (_now() - at) / 60.0], _song.part_now() >= last)
	if _song.over():
		await _seconds(3.0)
		var viewer: DocumentView = _world.get("doc_view") as DocumentView
		if viewer.is_open and not DevHooks.has("tw-song-auto"):
			await _picture("log")
			viewer.close_doc()
		var t1: float = _now()
		while card.current().get("id") != "tw_grove_load" and _now() - t1 < 30.0:
			await get_tree().process_frame
		if not DevHooks.has("tw-song-auto"):
			await _seconds(4.0)
			_say("he leaves the wheel by himself", not _run_.boat.aboard)
		_say("the card goes on to %s" % card.current().get("id"), card.current().get("id") == "tw_grove_load")
		_say("the whole round took %.1f min" % ((_now() - t0) / 60.0), true)
	_end()


## One step of steering toward what comes next; stops and presses E where that is wanted.
func _follow() -> void:
	var viewer: DocumentView = _world.get("doc_view") as DocumentView
	if viewer.is_open:
		await _shot_once("page%d" % _song.part_now())
		viewer.close_doc()
		await _seconds(0.5)
		return
	if not _run_.boat.aboard:
		_steer(Vector3.ZERO)
		if _lumi.global_position.distance_to(_run_.boat.global_position) > 4.0:
			_steer((_run_.boat.global_position - _lumi.global_position).slide(_lumi.up()).normalized())
			await get_tree().physics_frame
			return
		await _press()
		await _seconds(1.0)
		return
	var part: int = _song.part_now()
	if _song._deep_t >= 0.0:
		_steer(Vector3.ZERO)
		for beat: float in [6.5, 10.0, 15.0, 18.2]:
			if _song._deep_t > beat:
				await _shot_once("deep%d" % int(beat))
		await get_tree().physics_frame
		return
	if DevHooks.has("tw-song-help") and _song.trail_target() == null:
		_steer(Vector3.ZERO)
		await get_tree().physics_frame
		return
	var goal: Vector3 = _song._goal()
	var way: Vector3 = _song.way_to_goal()
	var left: float = _lumi.global_position.distance_to(goal)
	var slow: float = 1.0
	if part == 3 and _song._off_whale(_lumi.global_position) < 60.0:
		slow = 0.36  # gently
	if part in [4, 5]:
		slow = 0.75
	_steer((way - _lumi.global_position).slide(_lumi.up()).normalized() * slow)
	if part < 3 and left < 160.0:
		await _shot_once("listen%d" % part)
	if part < 3 and _song._is_found(part) and _song._sunk < 0.3:
		await _shot_once("rise%d" % part)
	if part == 4 and _song._moving > 5.0 and _song._sunk < 0.12:
		await _shot_once("lead")
	var press: float = 6.0
	if left < press and (part in [0, 1, 2, 3, 6] or part == 4 and goal.distance_to((_song._on_lead(_song.bell_m(_song._next_bell())) as Transform3D).origin) < 8.0):
		_steer(Vector3.ZERO)
		await _seconds(0.6)
		if part == 3:
			await _shot_once("net%d" % int(GameState.stats.get("tw_song_free", 0)))
		elif part == 4:
			await _shot_once("bell")
		await _press()
		await _seconds(0.8)
		return
	await get_tree().physics_frame


## The mail is out, the boat lies at home and the card stands at the first step of the song.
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
	card.step = ids.find("tw_song_boat")
	GameState.flags["objective_step"] = card.step
	while not _song.ready_ and _now() < 600.0:
		await get_tree().process_frame
	var from: int = int(DevHooks.get_f("tw-song-from", 0.0))
	if from > 0 and _song.ready_:
		GameState.stats["tw_song_boat"] = 1
		for k: int in mini(from, 3):
			GameState.stats["tw_song_%d" % (k + 1)] = 1
		_song._state["found"] = mini(from, 3)
		if from > 3:
			GameState.stats["tw_song_free"] = 4
			_song.whale.set_nets(0)
			_song._state["m"] = 210.0
		if from > 4:
			GameState.stats["tw_song_bells"] = 4
			_song._state["bells"] = [0, 1, 2, 3]
			_song._state["m"] = _song._lead.length_m() - 120.0
		if from > 5:
			GameState.stats["tw_song_deep"] = 1
		card.step = ids.find(["tw_song_boat", "tw_song_2", "tw_song_3", "tw_song_free", "tw_song_bells", "tw_song_deep", "tw_song_log"][from])
		GameState.flags["objective_step"] = card.step
		var at: Vector3 = _song.place_at(mini(from, 3) - 1) if from <= 3 else (_song._on_lead(float(_song._state["m"]) + 40.0) as Transform3D).origin
		var on: Vector3 = (_song._goal() - at).slide(at.normalized()).normalized()
		_run_.boat.moor(at, on)
		_lumi.global_position = at + at.normalized() * 1.2 + on.cross(at.normalized()) * 3.4
	else:
		_lumi.global_position = _run_.boat.global_position + _run_.boat.global_position.normalized() * 1.2 + _run_.boat.global_basis.x * 3.4
	await _seconds(1.5)


func _shot_once(name_: String) -> void:
	if not _pictures() or _seen.has(name_):
		return
	_seen[name_] = true
	var to: Vector3 = _song.whale.global_position if not name_.begins_with("listen") and not name_ == "bell" else _song._goal()
	((_world.get("orbit") as SliceOrbit).cam as SphereCam).reset_frame((to - _lumi.global_position).slide(_lumi.up()).normalized())
	await get_tree().process_frame
	await _picture(name_)


func _pictures() -> bool:
	return DevHooks.get_s("tw-song", "1") != "1" and DisplayServer.get_name() != "headless"


func _picture(name_: String) -> void:
	if not _pictures():
		return
	_shots += 1
	RenderingServer.render_loop_enabled = true
	for k: int in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [DevHooks.get_s("tw-song", "1"), _shots, name_])
	RenderingServer.render_loop_enabled = false


func _say(what: String, ok: bool) -> void:
	print("[tw-song] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _end() -> void:
	_steer(Vector3.ZERO)
	print("[tw-song] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))
