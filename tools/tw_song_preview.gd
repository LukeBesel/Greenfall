extends "res://tools/tw_mail_preview.gd"
## Dev: plays the song under the water (planet/planets/tidewell/song_run.gd) from the mail boat at home
## to the log on North Quay, without playing up to it. Added to the world by `--tw-song[=DIR]`; DIR
## (absolute) gets pictures. Counts the mail as delivered, sets the card to the first step, and steers
## the boat with the motor's own keys: by the rings to each listening place, slowly alongside the
## whale, then ahead of it from bell to bell.
##   godot --headless --path . -- --fresh --save-dir=tw_song --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --rocket-tier=9 --hop-skip --tw-song
## `--tw-song-from=K`: parts before K are done (3 nets, 4 breath, 5 the shoals, 6 bells, 7 horn, 8 deep water, 9 the log);
## `--tw-song-to=K`: stops when part K begins; `--tw-song-help`: he only drifts until the marker helps;
## `--tw-song-save=K`: saves in the middle of part K and quits, `--tw-song-resume=K` (without --fresh)
## goes on; `--tw-song-away`: in part 6 he steps off, is off to other bases, and comes back;
## `--tw-song-greet`: after the chapter he sails on until the whales greet him.
## `--tw-song-auto` with `--autoplay`: the test player does the sailing.
## `[tw-song] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.

const NAMES: Array[String] = ["first place", "second place", "third place", "nets", "breath", "shoals", "bells", "horn", "deep water", "log"]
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
		_say("it goes on where it was: part %d, %s, whale at %.0f m" % [_song.part_now(), _counts(), float(_song._state["m"])], _song.part_now() == int(DevHooks.get_f("tw-song-resume", 3.0)) and str(GameState.flags.get("tw_song_dev", "")) == _counts())
	var last: int = int(DevHooks.get_f("tw-song-to", 10.0))
	var at: float = _now()
	var part: int = _song.part_now()
	var said: String = ""
	var t0: float = _now()
	while _song.part_now() < last:
		if _song.part_now() != part:
			_say("%s in %.1f min, card %s, local time %.2f" % [NAMES[part], (_now() - at) / 60.0, card.current().get("id"), (_world.get("sky_director") as SkyDirector).time_of_day], true)
			part = _song.part_now()
			at = _now()
		if _now() - at > 420.0:
			_say("stuck in %s at %s: %s" % [NAMES[part], _lumi.global_position, card.current().get("desc")], false)
			break
		var says: String = str(card.current().get("desc", ""))
		if says != said:
			said = says
			print("[tw-song]   %.1f min  %s" % [(_now() - t0) / 60.0, says])
		if DevHooks.has("tw-song-save") and part == int(DevHooks.get_f("tw-song-save", 3.0)) and (_half(part) or _song._deep_t > 10.0):
			await _seconds(2.0)
			GameState.flags["tw_song_dev"] = _counts()
			SaveManager.save_game(true, true)
			print("[tw-song] saved in part %d: %s, whale at %.0f m" % [part, _counts(), float(_song._state["m"])])
			return _end()
		if DevHooks.has("tw-song-away") and part == 6 and _half(part) and not _seen.has("away"):
			_seen["away"] = true
			await _go_away(card)
		if DevHooks.has("tw-song-auto"):
			await get_tree().process_frame
		else:
			await _follow()
		if DevHooks.has("tw-song-log") and _now() > _logged:
			_logged = _now() + 6.0
			var l: Vector3 = _song.whale.global_transform.affine_inverse() * _lumi.global_position
			print("[tw-song]     boat %.1f %.1f of the whale, %.1f m to go, %.1f m/s, whale %.0f m sunk %.2f, held %.1f" % [l.x, l.z, _lumi.global_position.distance_to(_song._goal()), _lumi.sphere_motor.hv.length(), float(_song._state["m"]), _song._sunk, _song._held_t])
			if part == 5:
				print("[tw-song]     %.1f m off the shoal at %.0f m, herded %.2f, up %.1f" % [_song._off_shoal().length(), _song.shoal_m(_song._stat("tw_song_feed")), _song.herded(), _song._lunge_t])
	_say("%s in %.1f min" % [NAMES[mini(part, 9)], (_now() - at) / 60.0], _song.part_now() >= last)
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
		if DevHooks.has("tw-song-greet"):
			await _wait_for_greeting(card)
	_end()


func _counts() -> String:
	return " ".join(["free", "breath", "feed", "bells", "horn", "deep"].map(func(k: String) -> String: return "%s %d" % [k, int(GameState.stats.get("tw_song_" + k, 0))]))


func _half(part: int) -> bool:
	match part:
		3: return int(GameState.stats.get("tw_song_free", 0)) >= 2
		4: return int(GameState.stats.get("tw_song_breath", 0)) >= 4
		5: return int(GameState.stats.get("tw_song_feed", 0)) >= 1
		6: return int(GameState.stats.get("tw_song_bells", 0)) >= 2
		7: return int(GameState.stats.get("tw_song_horn", 0)) >= 1
	return part != 8


## Off the boat in the middle of the lead, to his first base and then to the quay's: the boat comes
## round to the quay, and the marker leads back to the whale, which has waited.
func _go_away(card: Objectives) -> void:
	_steer(Vector3.ZERO)
	await _seconds(6.0)
	var m: float = _song._state["m"]
	for k: int in 3:
		if _run_.boat.aboard and _run_.boat.lumi.sphere_motor.hv.length() < 3.0:
			_run_._use_boat()
		await _seconds(1.0)
	_say("he steps off in the middle of the lead; the card says: %s" % card.current().get("desc"), not _run_.boat.aboard)
	await _seconds(8.0)
	_say("the whale waits (%.0f m, was %.0f)" % [float(_song._state["m"]), m], absf(float(_song._state["m"]) - m) < 30.0)
	var stops: Array = _run_.cfg["stops"]
	_lumi.global_position = _run_.hubs[int(stops[int(_song.cfg["home"])])] * (_song.lane.radius + 6.0)
	await _seconds(5.0)
	_say("from his first base the marker sends him to the quay's (site %d)" % _song.trail_site(), _song.trail_site() == int(stops[int(_song.cfg["quay"])]))
	_lumi.global_position = _run_.hubs[int(stops[int(_song.cfg["quay"])])] * (_song.lane.radius + 6.0)
	await _seconds(5.0)
	var off: float = _run_.boat.global_position.distance_to(_run_.dock_xf(int(_song.cfg["quay"])).origin)
	_say("the boat has come round to the quay (%.0f m)" % off, off < 5.0)
	_lumi.global_position = _run_.boat.global_position + _run_.boat.global_position.normalized() * 1.2 + _run_.boat.global_basis.x * 3.4
	await _seconds(1.0)
	_run_._use_boat()
	var t: float = _now()
	while (_song._way == null or _song._looking) and _now() - t < 40.0:
		await get_tree().process_frame
	_say("aboard again, a way back is found (%.0f m to go)" % _lumi.global_position.distance_to(_song._goal()), _run_.boat.aboard and _song._way != null)


func _wait_for_greeting(card: Objectives) -> void:
	card.step += 0 if card.current().get("part") == "grove" else 1
	if not _run_.boat.aboard:
		_lumi.global_position = _run_.boat.global_position + _run_.boat.global_position.normalized() * 1.2 + _run_.boat.global_basis.x * 3.4
		await _seconds(1.0)
		_run_._use_boat()
	var t: float = _now()
	var nodes: int = _song.get_child_count()
	var lead: RefCounted = _song._lead
	while _song._meet_t < 0.0 and _now() - t < 400.0:
		var on: float = 120.0 + pingpong((_now() - t) * 9.0, lead.length_m() - 200.0)
		_steer((lead.at(on) * _song.lane.radius - _lumi.global_position).slide(_lumi.up()).normalized())
		await get_tree().physics_frame
	_say("the whales come up beside the boat after %.0f s at the wheel" % (_now() - t), _song._meet_t >= 0.0)
	_steer(Vector3.ZERO)
	for beat: float in [6.2, 10.6]:
		while _song._meet_t >= 0.0 and _song._meet_t < beat:
			await get_tree().physics_frame
		await _shot_once("greet%d" % int(beat))
	while _song._meet_t >= 0.0:
		await get_tree().physics_frame
	await _seconds(1.0)
	_say("and nothing of them is left", _song.get_child_count() == nodes and _song._pod.is_empty())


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
		for beat: float in [6.5, 10.0, 15.0, 18.8, 19.3, 23.4]:
			if _song._deep_t > beat:
				await _shot_once("deep%d" % int(beat))
		await get_tree().physics_frame
		return
	if _song._horn_t >= 0.0:
		_steer(Vector3.ZERO)
		if _song._horn_t > 2.4:
			await _shot_once("horn_answer")
		await get_tree().physics_frame
		return
	if part == 7 and _song._at_horn():  # by ear: he turns until the dial is full
		_steer(_song._far_way() * 0.3 if not _song._points() else Vector3.ZERO)
		if _song._points() and _lumi.sphere_motor.hv.length() < 4.0:
			await _shot_once("horn")
			await _seconds(0.8)
			_song._sound_horn()
		await get_tree().physics_frame
		return
	if part == 4 and _song._clumps.is_empty() and not _song._strays():
		_steer(Vector3.ZERO)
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
	if part in [6, 7, 8]:
		slow = 0.75
	_steer((way - _lumi.global_position).slide(_lumi.up()).normalized() * slow)
	if part < 3 and left < 160.0:
		await _shot_once("listen%d" % part)
	if part < 3 and _song._is_found(part) and _song._sunk < 0.3:
		await _shot_once("rise%d" % part)
	if part == 4 and _song._clumps.size() > 1 and left < 26.0:
		await _shot_once("breath%d" % _song._clumps.size())
	if part == 5 and _song._lunge_t >= 0.0:
		_steer(Vector3.ZERO)
		if _song._lunge_t > 1.7:
			await _shot_once("feed_leap")
		await get_tree().physics_frame
		return
	if part == 5 and _song.herded() > 0.55 and _song._lunge_t < 0.0:
		await _shot_once("feed")
	if part == 9 and _song._small != null and _song._small.is_leaping() and _song._small._leap > 1.7:
		await _shot_once("race")
	if part == 6 and _song._moving > 5.0 and _song._sunk < 0.12:
		await _shot_once("lead")
	var press: float = 6.0
	if left < press and (part in [0, 1, 2, 3, 9] or part == 6 and goal.distance_to((_song._on_lead(_song.bell_m(_song._next_bell())) as Transform3D).origin) < 8.0):
		_steer(Vector3.ZERO)
		await _seconds(0.6)
		if part == 3:
			await _shot_once("net%d" % int(GameState.stats.get("tw_song_free", 0)))
		elif part == 6:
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
		_song._keep()
		if from > 3:
			GameState.stats["tw_song_free"] = 4
			_song.whale.set_nets(0)
			_song._state["m"] = 210.0
		if from > 4:
			GameState.stats["tw_song_breath"] = 9
			_song._state["m"] = 212.0
		if from > 5:
			GameState.stats["tw_song_feed"] = 2
			_song._state["m"] = _song.shoal_m(1)
		if from > 6:
			GameState.stats["tw_song_bells"] = 4
			_song._state["bells"] = [0, 1, 2, 3]
			_song._state["m"] = _song.horn_m(0) - 60.0
		if from > 7:
			GameState.stats["tw_song_horn"] = 3
			_song._state["m"] = _song._lead.length_m() - 95.0
		if from > 8:
			GameState.stats["tw_song_deep"] = 1
		card.step = ids.find(["tw_song_boat", "tw_song_2", "tw_song_3", "tw_song_free", "tw_song_breath", "tw_song_feed", "tw_song_bells", "tw_song_horn", "tw_song_deep", "tw_song_log"][from])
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
	# The clock stands with --time, but he has sailed round the globe since: the same hour here.
	(_world.get("sky_director") as SkyDirector).time_of_day = DevHooks.get_f("time", 0.4)
	var to: Vector3 = _song.whale.global_position if _song.whale != null and not name_.begins_with("listen") and not name_ == "bell" else _song._goal() if _song.whale != null else Vector3.UP
	if name_.begins_with("horn"):
		to = _lumi.global_position + _song._far_way() * 50.0
	elif name_ == "feed":
		to = _song._shoal()
	elif name_.begins_with("breath"):
		to = _song._goal()
	elif name_ == "race":
		to = _song._small.global_position
	elif name_.begins_with("greet"):
		to = _song._pod[0].global_position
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
	for k: int in 8:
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
