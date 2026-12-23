extends Node
## Dev: sails the last mail's round (planet/planets/tidewell/mail_run.gd) without playing up to it.
## Added to the world by `--tw-mail[=DIR]`; DIR (absolute) gets pictures. Sets the card to the mail
## boat, presses E there, then steers along the lane with the motor's own keys, spot by spot.
##   godot --headless --path . -- --fresh --save-dir=tw_mail --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --rocket-tier=9 --tw-mail
## `--tw-mail-from=K`: legs before K count as sailed; `--tw-mail-legs=N`: stops after leg N. With
## pictures he is set down near each kind of spot instead of sailing there. `[tw-mail] ok / FAIL` lines are its checks; it quits
## when they are done, 1 after a FAIL.

const LOST_S: float = 45.0

var _fails: int = 0
var _world: Node
var _run_: Node
var _lumi: Patch
var _shots: int = 0
var _clock: float = 0.0  # game seconds


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	await _seconds(3.0)
	_lumi = _world.get("patch") as Patch
	_run_ = _world.get_node_or_null("MailRun")
	if _run_ == null:
		_run_ = PlanetSteps.trail(_world)
	var card: Objectives = _world.get("objectives") as Objectives
	if DevHooks.has("tw-mail-resume"):
		await _resume(card)
		return _end()
	card.revealed = true
	var ids: Array = card.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	var t0: int = Time.get_ticks_msec()
	if not _pictures() and not GameState.flags.has("tw_mail"):  # the lanes are looked for during the last island, the boat waits for its step
		card.step = ids.find("tw_mail_boat") - 3
		GameState.flags["objective_step"] = card.step
		while _run_._ahead.is_empty() and Time.get_ticks_msec() - t0 < 60000:
			await get_tree().process_frame
		_say("the lanes are found before the boat's step (%.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0), _run_._ahead.has("lanes") and _run_.boat == null)
	card.step = ids.find("tw_mail_boat")
	GameState.flags["objective_step"] = card.step
	t0 = Time.get_ticks_msec()
	while not _run_.ready_ and Time.get_ticks_msec() - t0 < (60000 if not _pictures() else 900000):
		await get_tree().process_frame
	_say("the round is laid out (%.1f s)" % ((Time.get_ticks_msec() - t0) / 1000.0), _run_.ready_ and _run_.boat != null)
	if not _run_.ready_ or _run_.boat == null:
		return _end()
	for leg: int in _run_.legs():
		var tight: int = 0
		for c: Variant in GameState.flags["tw_mail"]["lanes"][leg]:
			tight += 0 if _run_.lane.roomy(int(c)) else 1
		print("[tw-mail] leg %d: %.0f m, %d hexes, %d of them by a shore" % [leg + 1, _run_.length_m(leg), (GameState.flags["tw_mail"]["lanes"][leg] as Array).size(), tight])
	var boat: Node3D = _run_.boat
	var up: Vector3 = boat.global_position.normalized()
	_lumi.global_position = boat.global_position + boat.global_basis.x * 3.0 + up * 0.5
	await _seconds(1.0)
	_say("the card asks for the boat", str(card.current().get("id")) == "tw_mail_boat")
	var mark: Variant = card.waypoint_target()
	_say("the marker stands on it", mark is Vector3 and (mark as Vector3).distance_to(boat.global_position) < 3.0)
	await _picture("boat_old")
	for turn: int in 4:
		if not boat.aboard:
			await _press()
			await _seconds(0.5)
	_say("Lumi is at the wheel", boat.aboard)
	await _seconds(1.0)
	if _pictures():
		await _look_round()
		return _end()
	var legs: int = int(DevHooks.get_f("tw-mail-legs", 9.0))
	var first: int = int(DevHooks.get_f("tw-mail-from", 1.0)) - 1
	for leg: int in first:
		for k: int in _run_.spots_of(leg):
			_run_._state["done"].append("%d:%d" % [leg, k])
		_run_._state["read"].append(leg)
		_run_._count(leg)
	if first > 0:
		_lumi.global_position = (_run_.dock_xf(first) as Transform3D).origin + _run_.dock_xf(first).origin.normalized() * 1.5
		await _seconds(3.0)
	for leg: int in range(first, mini(_run_.legs(), legs)):
		if not await _sail(leg, card):
			return _end()
	if legs >= _run_.legs():
		await _seconds(1.5)
		_say("he leaves the wheel by himself after the last letter", not boat.aboard)
		var tower: Node3D = _world.get_node_or_null("SignalTower") as Node3D
		var next: Variant = card.waypoint_target()
		print("[tw-mail] ashore %.0f m from home, the marker: %s" % [_lumi.global_position.distance_to(OrbitSites.of(_world).sm.pad_xf(0).origin), next])
		if tower != null:
			_say("the card's marker shows him the signal tower", next is Vector3 and (next as Vector3).distance_to(tower.global_position) < 12.0)
		boat.board()
		await _seconds(1.0)
		_say("he may take the boat out again", boat.aboard)
		await _ram_the_shore()
		await _press()
		await _seconds(1.0)
		_say("he steps off", not boat.aboard)
		await _seconds(1.5)
		_say("the card goes on to the radio (%s)" % card.current().get("id"), str(card.current().get("id")) == "tw_answer")
	_end()


## After a quit in the middle of a leg: what was done is done, the boat is there, and he sails on.
func _resume(card: Objectives) -> void:
	for k: int in 600:
		if _run_.ready_:
			break
		await get_tree().process_frame
	var leg: int = _run_.leg_now()
	var boat: Node3D = _run_.boat
	_say("the round is there again: leg %d, %d done, card %s" % [leg + 1, int(GameState.stats.get(_run_.key_of(leg), 0)), card.current().get("id")],
		_run_.ready_ and int(GameState.stats.get(_run_.key_of(leg), 0)) > 0 and str(card.current().get("trail")) == "mail")
	print("[tw-mail] Lumi is %.0f m from the boat, trail_site %d, boat on water %s" % [_lumi.global_position.distance_to(boat.global_position), _run_.trail_site({}), _run_.lane.open(_run_.lane.grid.cell_at_exact(boat.global_position))])
	var site: int = _run_.trail_site({})
	if site >= 0:
		_say("flown to site %d" % site, await OrbitSites.of(_world).hop_to(site))
		await _seconds(6.0)
		_say("the boat came round to him (%.0f m)" % _lumi.global_position.distance_to(boat.global_position), _lumi.global_position.distance_to(boat.global_position) < 700.0)
	if _lumi.global_position.distance_to(boat.global_position) > 4.0:
		_lumi.global_position = boat.global_position + boat.global_basis.x * 3.0 + boat.global_position.normalized() * 0.5
		await _seconds(1.0)
	for turn: int in 4:
		if not boat.aboard:
			await _press()
			await _seconds(0.5)
	_say("Lumi is at the wheel", boat.aboard)
	await _sail(leg, card)


func _sail(leg: int, card: Objectives) -> bool:
	var t0: float = _now()
	var hexes: float = float(GameState.stats.get("hexes_cleaned", 0))
	var best: float = INF
	var still: float = _now()
	var goal := Vector3.ZERO
	var dry: int = 0
	while _run_.leg_now() == leg:
		if DevHooks.has("tw-mail-save") and int(GameState.stats.get(_run_.key_of(leg), 0)) >= int(DevHooks.get_f("tw-mail-save", 3.0)):
			for k: int in 180:  # out in the lane, under way
				_steer((_run_.trail_way({"trail": "mail"}) - _lumi.global_position).slide(_lumi.up()).normalized())
				await get_tree().physics_frame
			SaveManager.save_game(true, true)
			print("[tw-mail] saved aboard on leg %d with %d done, at %s" % [leg + 1, int(GameState.stats[_run_.key_of(leg)]), _lumi.global_position])
			return false
		var def: Dictionary = {"trail": "mail"}
		var to: Vector3 = _run_.trail_target(def)
		if to != goal:
			goal = to
			best = INF
			still = _now()
		var left: float = _lumi.global_position.distance_to(to)
		if left < best - 1.0:
			best = left
			still = _now()
		elif _now() - still > LOST_S:
			_say("leg %d: stuck %.0f m from the next spot at %s" % [leg + 1, left, _lumi.global_position], false)
			return false
		var way: Vector3 = _run_.trail_way(def)
		var on: Vector3 = (way - _lumi.global_position).slide(_lumi.up())
		_steer(on.normalized() if left > 3.0 else Vector3.ZERO)
		if not _run_.lane.open(_run_.lane.grid.cell_at_exact(_lumi.global_position)):
			dry += 1
		if left < 4.0:
			_steer(Vector3.ZERO)
			await _seconds(0.4)
			await _picture("leg%d_before" % (leg + 1))
			await _press()
			await _seconds(0.6)
			var viewer: DocumentView = _world.get("doc_view") as DocumentView
			if viewer.is_open:
				await _picture("leg%d_letter" % (leg + 1))
				viewer.close_doc()
				await _seconds(0.5)
			else:
				await _seconds(1.0)
				await _picture("leg%d_after" % (leg + 1))
			if _run_.trail_target(def) == to and _run_.leg_now() == leg:
				_say("leg %d: E did nothing at %s" % [leg + 1, to], false)
				return false
		await get_tree().physics_frame
	_steer(Vector3.ZERO)
	_say("leg %d: sailed in %.1f min, %d hexes cleaned on the way" % [leg + 1, (_now() - t0) / 60.0, int(float(GameState.stats.get("hexes_cleaned", 0)) - hexes)], true)
	_say("leg %d: never ashore (%d ticks)" % [leg + 1, dry], dry == 0)
	await _seconds(0.8)
	return true


## Straight at the island with the keys held: the boat must stay on the water and come away again.
func _ram_the_shore() -> void:
	var land: Vector3 = (_run_.hubs[0] as Vector3) * _lumi.global_position.length()
	var dry: int = 0
	var t0: float = _now()
	while _now() - t0 < 25.0:
		_steer((land - _lumi.global_position).slide(_lumi.up()).normalized())
		dry += 0 if _run_.lane.open(_run_.lane.grid.cell_at_exact(_lumi.global_position)) else 1
		await get_tree().physics_frame
	var from: Vector3 = _lumi.global_position
	t0 = _now()
	while _now() - t0 < 6.0:
		_steer((from - land).slide(_lumi.up()).normalized())
		await get_tree().physics_frame
	_steer(Vector3.ZERO)
	_say("steered at the island he stays afloat (%d ticks ashore) and gets away again (%.0f m)" % [dry, from.distance_to(_lumi.global_position)], dry == 0 and from.distance_to(_lumi.global_position) > 15.0)
	await _seconds(4.0)


## The walking keys, held toward a direction on the ground: what Lumi's own input would say.
func _steer(dir: Vector3) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var up: Vector3 = _lumi.up()
	var ahead: Vector3 = (-cam.global_basis.z).slide(up).normalized() if cam != null else _lumi.forward()
	var side: Vector3 = ahead.cross(up)
	for pair: Array in [["move_forward", dir.dot(ahead)], ["move_back", -dir.dot(ahead)], ["move_right", dir.dot(side)], ["move_left", -dir.dot(side)]]:
		if float(pair[1]) > 0.05:
			Input.action_press(pair[0], float(pair[1]))
		else:
			Input.action_release(pair[0])


func _physics_process(delta: float) -> void:
	_clock += delta


func _now() -> float:
	return _clock


func _press() -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = down
		Input.parse_input_event(ev)
		await _seconds(0.15)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


func _pictures() -> bool:
	return DevHooks.get_s("tw-mail", "1") != "1" and DisplayServer.get_name() != "headless"


## One picture of everything: under way in the trash, a buoy down and up, a sack, a landing, its
## letter, the big bell.
func _look_round() -> void:
	for stop: Array in [[0, 0, "buoy"], [0, 2, "sack"], [0, -1, "landing"], [5, -1, "bell"]]:
		var leg: int = stop[0]
		var k: int = stop[1]
		for l: int in leg:
			for j: int in _run_.spots_of(l):
				if not _run_._done("%d:%d" % [l, j]):
					_run_._state["done"].append("%d:%d" % [l, j])
			if not _run_._read(l):
				_run_._state["read"].append(l)
			_run_._count(l)
		var goal: float = _run_.length_m(leg) * (float(k + 1) / (_run_.spots_of(leg) + 1) if k >= 0 else 1.0)
		var from: Transform3D = _run_._on_lane(leg, goal - 62.0)
		_lumi.global_position = from.origin + from.basis.y * 1.5
		_lumi.sphere_motor.fwd = -from.basis.z
		((_world.get("orbit") as SliceOrbit).cam as SphereCam).reset_frame(-from.basis.z)
		await _seconds(6.0)
		var to: Vector3 = (_run_.spot_xf(leg, k) as Transform3D).origin if k >= 0 else (_run_.dock_xf(leg + 1) as Transform3D).origin
		var t0: float = _now()
		while _lumi.global_position.distance_to(to) > (13.0 if k >= 0 else 5.0) and _now() - t0 < 20.0:
			_steer(((_run_._on_lane(leg, goal) as Transform3D).origin - _lumi.global_position).slide(_lumi.up()).normalized())
			if _now() - t0 > 3.0 and _shots == 1:
				await _picture("under_way")
			await get_tree().physics_frame
		_steer(Vector3.ZERO)
		await _picture("%s_before" % stop[2])
		while _lumi.global_position.distance_to(to) > 8.0 and k >= 0 and _now() - t0 < 40.0:
			_steer((to - _lumi.global_position).slide(_lumi.up()).normalized())
			await get_tree().physics_frame
		_steer(Vector3.ZERO)
		await _press()
		await _seconds(0.7)
		var viewer: DocumentView = _world.get("doc_view") as DocumentView
		if viewer.is_open:
			await _picture("%s_letter" % stop[2])
			viewer.close_doc()
		await _seconds(1.6)
		await _picture("%s_after" % stop[2])


func _picture(name_: String) -> void:
	if not _pictures():
		return
	var dir: String = DevHooks.get_s("tw-mail", "1")
	_shots += 1
	await _seconds(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [dir, _shots, name_])


func _say(what: String, ok: bool) -> void:
	print("[tw-mail] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _end() -> void:
	print("[tw-mail] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))
