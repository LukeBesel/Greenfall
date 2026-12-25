extends "res://tools/tw_mail_preview.gd"
## Dev: plays the miners' long joke on Ochre (planet/planets/ochre/ochre_signs.gd) on foot, from
## wherever the save has Lumi: to each fallen sign, E, then the tap. Added by `--ochre-signs-play[=DIR]`;
## DIR (absolute) gets pictures. Only the trash of a sign's own hex, or of one he is stuck at, is swept for him.
##   godot --headless --path . -- --orbit --no-intro --save-dir=NAME --ochre-signs-play
## `[signs] ok / FAIL` lines are its checks; it saves and quits when done, 1 after a FAIL.
## With `--ochre-signs-kept` it only looks whether a save still has them all.

var tag: String = "[signs]"
var flag: String = "ochre-signs-play"
var _signs: OchreSigns
var _swept: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	super()


## A question (a parcel from another planet) stops the game until it is answered.
func _process(_delta: float) -> void:
	if not get_tree().paused:
		return
	for box: Node in get_tree().root.find_children("*", "ChoiceBox", true, false):
		if not box.is_queued_for_deletion():
			print("%s   answers a question" % tag)
			(box as ChoiceBox).answer(0)
			return


func _physics_process(delta: float) -> void:
	if not get_tree().paused:
		_clock += delta


func _go() -> void:
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).sm == null:
		await get_tree().process_frame
	await _seconds(3.0)
	_lumi = _world.get("patch") as Patch
	var found: Array[Node] = _world.find_children("*", "OchreSigns", true, false)
	_signs = found[0] as OchreSigns if not found.is_empty() else null
	for k: int in 120:
		if _signs != null and _signs.planned:
			break
		await _seconds(0.5)
	if _signs == null or _signs.places.is_empty():
		_say("the signs have a place in this save", false)
		return _end()
	if DevHooks.has("ochre-signs-kept"):
		_say("%d stand, the tap runs: %s" % [_signs.count(), _signs.is_open()], _signs.count() == OchreSigns.N and _signs.is_open())
		return _end()
	_say("the first sign is %.0f m from Lumi" % _signs.places[0].origin.distance_to(_lumi.global_position), true)
	for k: int in OchreSigns.N:
		if not await _walk_to(_signs.places[k] * Vector3(0, 0, 2.0)):
			return _end()
		if _signs.stuck(k):  # not if he cleaned it on his way
			await _picture("fallen_%d" % (k + 1))
			await _press()
			_say("sign %d stays down while its hex is dirty" % (k + 1), _signs.up()[k] == "0")
			_sweep(_signs._cell(k))
			await _seconds(0.5)
		await _press()
		await _seconds(2.0)
		_say("sign %d stands: %s" % [k + 1, _signs.line(k)], _signs.up()[k] == "1")
		await _picture("sign_%d" % (k + 1))
	var had: float = GameState.currencies["cubes"].to_float() if GameState.currencies.get("cubes") is BigNum else 0.0
	if not await _walk_to(_signs.places[OchreSigns.TAP] * Vector3(0, 0, 2.2)):
		return _end()
	await _press()
	await _seconds(9.0)
	_say("the tap runs, Glass %.0f before, %.0f after" % [had, GameState.currencies["cubes"].to_float()], _signs.is_open() and GameState.currencies["cubes"].to_float() > had)
	await _picture("tap")
	await _press()
	await _seconds(1.0)
	_say("%d hexes swept for him" % _swept, true)
	SaveManager.save_game(true, true)
	_end()


## On foot along a path round buildings and water, until he stands there.
func _walk_to(goal: Vector3) -> bool:
	var t0: float = _now()
	var looked: float = -INF
	var best: float = INF
	var moved: float = _now()
	var path: Array[Vector3] = []
	while get_tree().paused:
		await get_tree().process_frame
	while (_lumi.global_position - goal).slide(_lumi.up()).length() > 0.8:
		if _now() - t0 > 600.0:
			_steer(Vector3.ZERO)
			_say("he got there, %.0f m left" % _lumi.global_position.distance_to(goal), false)
			return false
		var next: Vector3 = goal if path.is_empty() else path[0]
		if _lumi.global_position.distance_to(next) < best - 0.5:  # solid trash throws him back and forth
			best = _lumi.global_position.distance_to(next)
			moved = _now()
		if _now() - moved > 3.0:
			_sweep((_world.get("field") as SphereField).hex_at(_lumi.global_position + (goal - _lumi.global_position).slide(_lumi.up()).normalized() * 5.0))
			moved = _now()
			looked = -INF
			path.clear()
			best = INF
		if path.is_empty() and _now() - looked > 4.0:
			looked = _now()
			print("%s   %.0f s: %.0f m left" % [tag, _now() - t0, _lumi.global_position.distance_to(goal)])
			path.assign(WalkJourney._plan_path(OrbitSites.of(_world).so, _lumi, goal, 90))
		while not path.is_empty() and path[0].distance_to(_lumi.global_position) < 1.5:
			path.pop_front()
			looked = _now()
			best = INF
		_steer(((goal if path.is_empty() else path[0]) - _lumi.global_position).slide(_lumi.up()).normalized())
		await get_tree().physics_frame
	_steer(Vector3.ZERO)
	await _seconds(0.4)
	return true


func _sweep(cell: int) -> void:
	if (_world.get("field") as HexField).is_clean(cell):
		return
	_world.get("orbit").get("crews").call("work_cell", cell, 0.0)
	_world.get("orbit").call("on_hex_clean", cell, true)
	_swept += 1


func _pictures() -> bool:
	return DevHooks.get_s(flag, "1") != "1" and DisplayServer.get_name() != "headless"


func _picture(name_: String) -> void:
	if not _pictures():
		return
	_shots += 1
	for k: int in 8:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [DevHooks.get_s(flag, "1"), _shots, name_])


func _say(what: String, ok: bool) -> void:
	print("%s %s %s" % [tag, "ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _end() -> void:
	print("%s %s" % [tag, "PASS" if _fails == 0 else "%d FAILED" % _fails])
	get_tree().quit(mini(_fails, 1))
