extends "res://tools/tw_outer_preview.gd"
## Dev: leaves in the middle of a chapter by rocket and comes back, on Tidewell. Added to the world by
## `--tw-travel=CASE,CASE...`; every case is staged, then played with the real E and the real flights:
##   mail:K (K legs sailed)   song:K (part K: 0-2 places, 3 nets, 4 bells, 5 deep, 6 log)
##   grove:K (K islets planted, -1: the trays aren't aboard)   terns  valves  crane
##   rime:song, rime:grove (to Rime and back, with the outer islands half done)
##   whale (low and high graphics, three window sizes; with --tw-travel-shots=DIR and a display: pictures)
##   save (without --fresh: what the card says after an older save is loaded, for a minute)
##   old:before, old:side (makes the loaded save one from before the mail, "side" with 10 to 12 awake; saves, quits)
##   godot --headless --path . -- --fresh --save-dir=tw_travel --planet-start=tidewell --orbit-planet=tidewell \
##       --no-intro --rocket-tier=9 --hop-skip --tw-travel=mail:1,song:3
## `[tw-travel] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.

const AWAY: int = 5  # a base no boat calls at

static var _left: Dictionary = {}  # what it was like when he left for Rime
static var _failed: int = 0

var _card: Objectives
var _song: Node
var _grove: Node


func _go() -> void:
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not DevHooks.has("tw-travel-shots")  # only for the pictures
	await _seconds(3.0)
	_lumi = _world.get("patch") as Patch
	_hp = OrbitSites.of(_world).purpose
	_card = _world.get("objectives") as Objectives
	_run_ = PlanetSteps.trail(_world)
	_song = _run_.parts["song"]
	_grove = _run_.parts["grove"]
	if not _left.is_empty():
		await _home_again()
		return _end()
	for what: String in DevHooks.get_s("tw-travel", "mail:1").split(","):
		var part: String = what.get_slice(":", 0)
		var k: String = what.get_slice(":", 1) if ":" in what else "0"
		print("[tw-travel] --- %s" % what)
		if part == "rime":
			await _stage_plays()
			await _stage(k, 3 if k == "song" else 1)
			await _to_rime(k)
			return
		elif part == "save":
			await _look_at_save()
		elif part == "whale":
			await _look_at_whale()
		elif part == "old":
			_make_old(k)
		elif part in ["terns", "valves", "crane"]:
			await _leave_play({"terns": 9, "valves": 10, "crane": 11}[part])
		else:
			await _leave_boat(part, int(k))
	_end()


# --- The boat's chapters --------------------------------------------------------------------------

func _to_step(id: String) -> void:
	_card.revealed = true
	_card.step = _card.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find(id)
	GameState.flags["objective_step"] = _card.step


func _deliver(leg: int) -> void:
	for k: int in _run_.spots_of(leg):
		if not _run_._done("%d:%d" % [leg, k]):
			_run_._state["done"].append("%d:%d" % [leg, k])
	if not _run_._read(leg):
		_run_._state["read"].append(leg)
	_run_._count(leg)


func _stage(part: String, k: int) -> void:
	GameState.stats["tw_mail_boat"] = 1
	_to_step("tw_mail_boat")
	while not _run_.ready_ and _now() < 400.0:
		await get_tree().process_frame
	_run_.boat.running = true
	for leg: int in (k if part == "mail" else _run_.legs()):
		_deliver(leg)
	if part == "mail":
		var stop: int = _run_.leg_now()
		_run_._state["done"].append("%d:0" % stop)
		_run_._count(stop)
		_run_._moor_at(stop)
		return
	_run_._moor_at(_run_.legs())
	_to_step("tw_song_boat")
	while not _song.ready_ and _now() < 600.0:
		await get_tree().process_frame
	if part == "grove":
		_song._skip()
		_to_step("tw_grove_load")
		while not _grove.ready_ and _now() < 800.0:
			await get_tree().process_frame
		_run_._moor_at(int(_grove.cfg["quay"]))
		if k >= 0:
			GameState.stats["tw_grove_load"] = 1
		for i: int in maxi(k, 0):
			for s: int in _grove._spots(i).size():
				_grove._state["done"].append("%d:%d" % [i, s])
			_grove._count(i)
		if k >= 0 and k < _grove.count():
			_grove._state["done"].append("%d:0" % k)
			_grove._count(k)
		_grove._dress_boat()
		if k > 0:  # the boat lies by the islet that was planted last
			var by: Vector3 = _grove._moor_at(k - 1)
			_run_.boat.moor(by, (_grove._moor_at(k) - by).slide(by.normalized()).normalized())
		_to_step("tw_grove_load" if k < 0 else "tw_grove_%d" % (k + 1) if k < _grove.count() else "tw_grove_quay")
		return
	GameState.stats["tw_song_boat"] = 1
	for i: int in mini(k, 3):
		GameState.stats["tw_song_%d" % (i + 1)] = 1
	_song._state["found"] = mini(k, 3)
	if k > 3:
		GameState.stats["tw_song_free"] = 4
		_song.whale.set_nets(0)
		_song._state["m"] = 210.0
	if k > 4:
		GameState.stats["tw_song_bells"] = 4
		_song._state["bells"] = [0, 1, 2, 3]
		_song._state["m"] = _song._lead.length_m() - 120.0
	if k > 5:
		GameState.stats["tw_song_deep"] = 1
	_song._keep()
	_to_step(["tw_song_1", "tw_song_2", "tw_song_3", "tw_song_free", "tw_song_bells", "tw_song_deep", "tw_song_log"][k])
	if k > 0:  # the boat lies where this part goes on
		var at: Vector3 = _song.place_at(mini(k, 3) - 1) if k <= 3 else (_song._on_lead(float(_song._state["m"]) + 40.0) as Transform3D).origin
		_run_.boat.moor(at, (_song._goal() - at).slide(at.normalized()).normalized())


func _by_boat() -> void:
	var boat: Node3D = _run_.boat
	_lumi.global_position = boat.global_position + boat.global_basis.x * 3.2 + boat.global_position.normalized() * 1.0
	await _seconds(1.5)


func _board() -> bool:
	for turn: int in 5:
		if _run_.boat.aboard:
			break
		await _press()
		await _seconds(0.5)
	return _run_.boat.aboard


func _sail_on(s: float) -> void:
	var t0: float = _now()
	while _now() - t0 < s and _run_.boat.aboard:
		var way: Variant = PlanetSteps.trail(_world).trail_way(_card.current())
		if way is Vector3:
			_steer(((way as Vector3) - _lumi.global_position).slide(_lumi.up()).normalized())
		await get_tree().physics_frame
	_steer(Vector3.ZERO)
	await _seconds(2.5)


func _facts() -> Dictionary:
	var out: Dictionary = {"step": _card.current().get("id")}
	for k: String in GameState.stats:
		if k.begins_with("tw_"):
			out[k] = float(GameState.stats[k])
	for site: int in [9, 10, 11]:
		out["done%d" % site] = _marks(site)
	out["light"] = GameState.flags.get("tw_far_light", false)
	return out


func _marks(site: int) -> Array:
	for s: Dictionary in HubPlan.chain(_hp.planet, site):
		if s["do"] == "job":
			return (HubPlan.job_peek(site, str(s["id"])).get("done", []) as Array).map(func(v: Variant) -> int: return int(v))
	return []


func _differs(a: Dictionary, b: Dictionary) -> Array:
	return a.keys().filter(func(k: String) -> bool: return a[k] != b.get(k)).map(func(k: String) -> String: return "%s %s -> %s" % [k, a[k], b.get(k)])


func _leave_boat(part: String, k: int) -> void:
	await _stage(part, k)
	var name_: String = "%s:%d" % [part, k]
	var sites: OrbitSites = OrbitSites.of(_world)
	var boat: Node3D = _run_.boat
	await _by_boat()
	_say("%s: at the wheel" % name_, await _board())
	await _sail_on(4.0)
	await _press()
	if boat.aboard:  # E was for something in the lane
		await _seconds(1.0)
		await _press()
	await _seconds(1.0)
	_say("%s: stepped off in the middle (speed %.1f, part %d)" % [name_, _lumi.sphere_motor.hv.length(), _song.part_now()], not boat.aboard)
	var def: Dictionary = _card.current()
	var before: Dictionary = _facts()
	var at_boat: float = _lumi.global_position.distance_to(boat.global_position)
	_say("%s: the card is '%s' (%s), the boat lies by him (%.0f m)" % [name_, def.get("id"), _card.texts(def)[0], at_boat], str(def.get("trail")) == "mail" and at_boat < 12.0)
	_say("%s: flown to base %d" % [name_, AWAY + 1], await sites.hop_to(AWAY))
	await _seconds(4.0)
	var want: int = int(_run_.cfg["stops"][_run_.recall_stop()])
	var site: int = _run_.trail_site(_card.current())
	var mark: Variant = _card.waypoint_target()
	_say("%s: away, the card sends him to base %d (asked %d): %s" % [name_, want + 1, site + 1, _card.texts(_card.current())], site == want)
	_say("%s: away, the marker stands on the rocket (%s)" % [name_, mark], mark is Vector3 and (mark as Vector3).distance_to(sites.rocket_spot.global_position) < 6.0)
	_say("%s: flown back to base %d" % [name_, want + 1], await sites.hop_to(want))
	await _seconds(4.0)
	var dock: Vector3 = _run_.dock_xf(_run_.recall_stop()).origin
	_say("%s: the boat came round to the landing (%.0f m off it, %.0f m from him)" % [name_, boat.global_position.distance_to(dock), boat.global_position.distance_to(_lumi.global_position)],
		boat.global_position.distance_to(_lumi.global_position) < 350.0)  # left near by, it stays where it lies
	mark = _card.waypoint_target()
	var quay_work: bool = part == "grove" and k < 0 or part == "grove" and k >= 5 or part == "song" and k == 6  # he is asked onto the quay itself
	_say("%s: back, the marker stands on the boat (%s)" % [name_, mark], mark is Vector3 and (mark as Vector3).distance_to(boat.global_position) < (40.0 if quay_work else 4.0))
	_say("%s: nothing was lost or done twice %s" % [name_, _differs(before, _facts())], _differs(before, _facts()).is_empty())
	await _by_boat()
	_say("%s: at the wheel again" % name_, await _board())
	var goal: Variant = _run_.trail_target(_card.current())
	var from: Vector3 = _lumi.global_position
	var t0: float = _now()
	while from.distance_to(_lumi.global_position) < 60.0 and _now() - t0 < 60.0 and _run_.boat.aboard and not quay_work:
		await _sail_on(4.0)
	_say("%s: he sails on, %.0f m so far (goal %s)" % [name_, from.distance_to(_lumi.global_position), goal], quay_work or from.distance_to(_lumi.global_position) > 40.0)
	# Off again without stepping off first: the boat stays, he is on his feet at the other base.
	_say("%s: flown off from the wheel" % name_, await sites.hop_to(AWAY))
	await _seconds(3.0)
	_say("%s: he walks there, the boat was left at sea" % name_, not boat.aboard and not _lumi.has_meta("aboard") and boat.global_position.distance_to(_lumi.global_position) > 100.0 and _lumi.sphere_motor.speed_mult > 0.0)


# --- The plays ------------------------------------------------------------------------------------

func _job_of(site: int) -> Dictionary:
	for s: Dictionary in HubPlan.chain(_hp.planet, site):
		if s["do"] == "job":
			return s
	return {}


func _arrive_at(site: int) -> bool:
	if _hp.site != site and not await _hp.sites.hop_to(site):
		return false
	for k: int in 240:
		var play: Variant = _hp.jobs.get("_play")
		if _hp.site == site and is_instance_valid(play) and (play as Node).call("count") > 0:
			break
		await _seconds(0.25)
	await _seconds(1.0)
	return is_instance_valid(_hp.jobs.get("_play"))


func _clear(hex: int) -> void:
	_world.get("orbit").get("crews").call("work_cell", hex, 0.0)
	_world.get("orbit").call("on_hex_clean", hex, true)


func _open_play(site: int) -> Node:
	_say("site %d: the job stands there" % site, await _arrive_at(site))
	await _skip_to(site, _card)
	for k: int in 120:
		if not _hp.job_focus().is_empty():
			break
		await _seconds(0.25)
	return _hp.jobs.get("_play")


func _leave_play(site: int) -> void:
	var play: Node = await _open_play(site)
	var cam: SphereCam = (_world.get("orbit") as SliceOrbit).cam
	var view: Array = [cam.collide_mask, cam.prop_mask, _lumi.sphere_motor.speed_mult, _lumi.sphere_motor.can_jump]
	if site == 9:
		_hp.jobs.call("count_done", 1)
		_clear(play.spot_hex(0))
		_lumi.global_position = play.spot_at(0) + play.spot_at(0).normalized() * 1.0
		await _seconds(1.0)
		play.call("_call", 0)
		await _seconds(1.0)
		_say("terns: a brood follows him (card: %s)" % _hp.job_focus().get("text"), int(play.get("_led")) == 0)
	elif site == 10:
		play.call("state")["read"] = true
		for k: int in play.call("count"):
			_clear(play.spot_hex(k))
		await _seconds(0.5)
		for line: int in 3:
			play.call("_turn", play.call("_valve_of", line))
			await _seconds(0.3)
		_say("valves: three are shut %s" % str(_marks(site)), _marks(site).size() == 3)
	else:
		await _to_lever(play)
		_say("crane: the lever is in his hand", bool(play.get("_aboard")) and cam.target == play.get("_eye"))
		play.set("_at", _flat(play, (play.get("_lying")[0] as Node3D).global_position))
		await _seconds(0.3)
		await _press()
		await _seconds(6.0)
		_say("crane: a girder hangs on the hook", int(play.get("_held")) == 0)
	var before: Array = _marks(site)
	_say("site %d: flown away in the middle" % site, await _hp.sites.hop_to(AWAY))
	await _seconds(3.0)
	_say("site %d: there he walks, the camera is his own again" % site, cam.target == _lumi and not _lumi.has_meta("aboard") and view == [cam.collide_mask, cam.prop_mask, _lumi.sphere_motor.speed_mult, _lumi.sphere_motor.can_jump])
	_say("site %d: away, the card sends him back there: %s" % [site, _card.texts(_card.current())], _card.current().get("id") == "hub_wake_%d" % int(HubPlan.entry(_hp.planet, site)["order"]))
	var mark: Variant = _card.waypoint_target()
	_say("site %d: away, the marker stands on the rocket (%s)" % [site, mark], mark is Vector3 and (mark as Vector3).distance_to(_hp.sites.rocket_spot.global_position) < 6.0)
	_say("site %d: back again" % site, await _arrive_at(site))
	await _seconds(1.5)
	play = _hp.jobs.get("_play")
	var now: Dictionary = _hp.job_focus()
	_say("site %d: %s done as before, the card: %s" % [site, _marks(site), now.get("text")], _marks(site) == before and not now.is_empty())
	mark = _card.waypoint_target()
	_say("site %d: the marker stands there" % site, mark is Vector3 and now.has("pos") and (mark as Vector3).distance_to(now["pos"]) < 2.0)
	if site == 9:
		_say("terns: the brood waits at its place again", int(play.get("_led")) == -1 and (play.get("_broods")[0] as Node).get_child_count() == 3)
		play.call("_call", 0)
		_say("terns: it can be called again", int(play.get("_led")) == 0)
	elif site == 10:
		play.call("_turn", play.call("_valve_of", 3))
		await _seconds(0.5)
		_say("valves: the rhyme goes on with the fourth %s" % str(_marks(site)), _marks(site).size() == 4)
	else:
		_say("crane: the girder lies where it lay", (play.get("_lying")[0] as Node3D).visible and not (play.get("_aside")[0] as Node3D).visible)
		await _to_lever(play)
		_say("crane: the lever works again", bool(play.get("_aboard")) and cam.target == play.get("_eye"))
		await _seconds(0.5)
		await _views(play, cam)
		play.call("_leave")
		for k: int in 7:
			_hp.jobs.call("count_done", k)
		_clear(play.spot_hex(7))
		play.call("_take_lens")
		_say("crane: the lens is on his back", is_instance_valid(play.get("_carried")))
		_say("crane: flown away with the lens", await _hp.sites.hop_to(AWAY))
		await _seconds(2.0)
		_say("crane: nothing hangs on him there", _lumi.get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Lens")).is_empty() and not is_instance_valid(play))
		await _arrive_at(site)
		await _seconds(1.5)
		play = _hp.jobs.get("_play")
		_say("crane: back, he has the lens again, the card: %s" % _hp.job_focus().get("text"), is_instance_valid(play.get("_carried")))
		play.call("_put_lens")
		await _seconds(0.5)
		_say("crane: the Far Light shines", bool(GameState.flags.get("tw_far_light", false)) and play.get("_beam") != null)


func _flat(play: Node, at: Vector3) -> Vector2:
	var p: Vector3 = (play.get("_crane") as Node3D).to_local(at)
	return Vector2(p.x, p.z)


func _to_lever(play: Node) -> void:
	for k: int in 20:
		var hex: int = play.call("_dirty")
		if hex < 0:
			break
		_clear(hex)
		await _seconds(0.1)
	var cab: Node3D = play.get("_cab")
	_lumi.global_position = cab.global_position + cab.global_position.normalized() * 0.8
	await _seconds(1.0)
	for turn: int in 4:
		if play.get("_aboard"):
			return
		await _press()
		await _seconds(0.4)


## Low graphics and another window size, with the lever in hand.
func _views(play: Node, cam: SphereCam) -> void:
	for size: Vector2i in [Vector2i(960, 540), Vector2i(720, 900), Vector2i(1280, 720)]:
		get_window().size = size
		for low: bool in [true, false]:
			_graphics(low)
			await _seconds(0.8)
			var eye: Vector3 = (play.get("_eye") as Node3D).global_position
			var c: Camera3D = get_viewport().get_camera_3d()
			_say("crane: %s, %s graphics: the view stays on the hook (%.0f m)" % [size, "low" if low else "high", c.global_position.distance_to(eye)],
				cam.target == play.get("_eye") and c.global_position.distance_to(eye) < 30.0 and (-c.global_basis.z).dot((eye - c.global_position).normalized()) > 0.8)
			await _shot("crane_%d_%s" % [size.x, "low" if low else "high"])


## The whale in its nets seen from the boat, at each window size and with both graphics settings.
func _look_at_whale() -> void:
	await _stage("song", 3)
	var at: Transform3D = _song._on_lead(float(_song._state["m"]), 13.0)
	_run_.boat.moor(at.origin, -at.basis.x)
	await _by_boat()
	_say("whale: at the wheel", await _board())
	var cam: SphereCam = (_world.get("orbit") as SliceOrbit).cam
	cam.reset_frame(-at.basis.x)
	for size: Vector2i in [Vector2i(960, 540), Vector2i(720, 900), Vector2i(1280, 720)]:
		get_window().size = size
		for low: bool in [true, false]:
			_graphics(low)
			await _seconds(2.0)
			var whale: Node3D = _song.whale
			var solid: Array = whale.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.is_visible_in_tree() and m.mesh != null)
			_say("whale: %s, %s graphics: it lies there, %d parts shown, %.0f m from the boat, the camera on him" % [size, "low" if low else "high", solid.size(), whale.global_position.distance_to(_lumi.global_position)],
				whale.visible and not solid.is_empty() and whale.global_position.distance_to(_lumi.global_position) < 40.0 and cam.target == _lumi)
			await _shot("whale_%d_%s" % [size.x, "low" if low else "high"])


func _shot(name_: String) -> void:
	if not DevHooks.has("tw-travel-shots") or DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for k: int in 6:  # the camera and the light settle
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [DevHooks.get_s("tw-travel-shots", ""), name_])
	RenderingServer.render_loop_enabled = false


func _graphics(low: bool) -> void:
	Settings.quality = Settings.Quality.LOW if low else Settings.Quality.HIGH
	Settings.apply_quality_to_tree(get_tree().current_scene)


# --- Older saves ----------------------------------------------------------------------------------

func _make_old(side: String) -> void:
	for all: Dictionary in [GameState.flags, GameState.stats]:
		for k: Variant in all.keys():
			if ["tw_mail", "tw_song", "tw_grove", "tw_harbour_answered", "tw_far_light"].any(func(pre: String) -> bool: return str(k).begins_with(pre)):
				all.erase(k)
	if side == "side":
		for site: int in [9, 10, 11]:
			_hp.wake(site, true)
	var ids: Array = _card.chain.map(func(d: Dictionary) -> String: return str(d["id"])).filter(func(id: String) -> bool:
		return not (id.begins_with("tw_mail") or id.begins_with("tw_song") or id.begins_with("tw_grove") or id.get_slice("_", 2) in ["10", "11", "12"]))
	GameState.flags["route_ids"] = ids
	GameState.flags["route_done"] = []
	GameState.flags["objective_step"] = ids.find("tw_answer")
	SaveManager.save_game(true, true)
	print("[tw-travel] saved as before the mail, at %s, awake %d" % [ids[GameState.flags["objective_step"]], HubPlan.woken_count(_hp.planet)])


func _look_at_save() -> void:
	var toasts: Array[String] = []
	EventBus.toast.connect(func(t: String, _k: String) -> void: toasts.append(t))
	var parts: float = GameState.get_currency("parts").to_float()
	var cubes: float = GameState.get_currency("cubes").to_float()
	var seen: String = ""
	var goals: float = float(GameState.stats.get("goals_completed", 0))
	print("[tw-travel] loaded at site %d, awake %d, answered %s" % [_hp.site, HubPlan.woken_count(_hp.planet), GameState.flags.get("tw_harbour_answered", false)])
	var t0: float = _now()
	while _now() - t0 < 90.0:
		var now: String = str(_card.current().get("id"))
		if now != seen:
			print("[tw-travel]   %.1f s  card %s: %s (parts %.0f)" % [_now() - t0, now, _card.texts(_card.current()), GameState.get_currency("parts").to_float()])
			seen = now
		await _seconds(0.25)
	var def: Dictionary = _card.current()
	var mark: Variant = _card.waypoint_target()
	print("[tw-travel] cubes %.0f -> %.0f, parts %.0f -> %.0f, boat %s, said: %s" % [cubes, GameState.get_currency("cubes").to_float(), parts, GameState.get_currency("parts").to_float(), _run_.boat != null, toasts])
	_say("no goal was paid by the load", float(GameState.stats.get("goals_completed", 0)) == goals)
	_say("the card is sensible: %s, marker %s" % [_card.texts(def), mark], not def.is_empty() and str(_card.texts(def)[0]) != "")
	if PlanetSteps.is_hub_step(def):
		_say("it asks for a base that sleeps", not HubPlan.woken(HubPlan.next_site(_hp.planet)))
	if str(def.get("trail")) == "mail":
		_say("its boat is there", _run_.ready_ and _run_.boat != null)


# --- Rime and back --------------------------------------------------------------------------------

## Tern Rocks two broods in, the valves half shut, the Far Light shining.
func _stage_plays() -> void:
	for site: int in [9, 10, 11]:
		await _open_play(site)
		for k: int in ([1, 2] if site == 9 else [0, 1, 2] if site == 10 else [0, 1, 2, 3, 4, 5, 6, 7]):
			_hp.jobs.call("count_done", k)
		if site == 11:
			_hp.jobs.get("_play").call("_set_light")


func _to_rime(part: String) -> void:
	await _by_boat()
	await _board()
	await _sail_on(4.0)
	await _press()
	await _seconds(1.0)
	_say("rime: he left the wheel", not _run_.boat.aboard)
	_left = _facts()
	_left["part"] = part
	_left["boat"] = _run_.boat.global_position
	_left["trees"] = (_grove._state.get("done", []) as Array).size() if _grove.ready_ else 0
	_failed = _fails
	var tree: SceneTree = get_tree()
	var rider := Node.new()  # stays while the worlds change
	tree.root.add_child(rider)
	print("[tw-travel] leaves for Rime with %s" % _left)
	Homeward.travel_to_planet(3, tree)
	_there.call_deferred(tree)


static func _there(tree: SceneTree) -> void:
	await _landed(tree, 3)
	print("[tw-travel] on %s, card there: %s" % [Homeward.planet_name(Homeward.current_planet()), GameState.flags.get("objective_step")])
	if GameState.flags.has("tw_mail") or GameState.stats.has("tw_mail_leg_1"):
		_failed += 1
		print("[tw-travel] FAIL Tidewell's story came along to Rime")
	Homeward.travel_to_planet(2, tree)


static func _landed(tree: SceneTree, k: int) -> void:
	while true:
		await tree.create_timer(0.5, true, true).timeout
		var w: Node = tree.current_scene
		if w != null and Homeward.current_planet() == k and not Loader.busy() and OrbitSites.of(w) != null and OrbitSites.of(w).purpose != null:
			break
	await tree.create_timer(5.0, true, true).timeout


func _home_again() -> void:
	_fails = _failed
	await _seconds(6.0)
	for k: int in 240:
		if _run_.ready_ and (_song.ready_ or _song.over()) and (_left["part"] != "grove" or _grove.ready_):
			break
		await _seconds(0.25)
	var now: Dictionary = _facts()
	var was: Dictionary = _left.duplicate()
	for k: String in ["part", "boat", "trees"]:
		was.erase(k)
	_say("home from Rime: the story stands where it stood %s" % str(_differs(was, now)), _differs(was, now).is_empty())
	_say("the card: %s" % str(_card.texts(_card.current())), str(_card.current().get("trail")) == "mail")
	_say("the boat lies where he left it (%.0f m)" % _run_.boat.global_position.distance_to(_left["boat"]), _run_.boat.global_position.distance_to(_left["boat"]) < 5.0 or _run_.boat.global_position.distance_to(_run_.dock_xf(_run_.recall_stop()).origin) < 6.0)
	print("[tw-travel] he landed at site %d, %.0f m from the boat, asked to site %d" % [_hp.site, _lumi.global_position.distance_to(_run_.boat.global_position), _run_.trail_site(_card.current())])
	_say("the marker: %s" % _card.waypoint_target(), _card.waypoint_target() is Vector3)
	if _left["part"] == "song":
		_say("the whale is there, still in its nets", is_instance_valid(_song.whale) and _song.part_now() == 3)
	else:
		_say("the planted islet stands (%d of %d)" % [(_grove._state["done"] as Array).size(), _left["trees"]], (_grove._state["done"] as Array).size() == _left["trees"] and _grove.islet_now() == 1)
		_lumi.global_position = _grove._moor_at(0) + _grove._moor_at(0).normalized() * 1.0
		await _seconds(3.0)
		_say("its mangroves are seen", _grove._things.has("0:0"))
	var want: int = int(_run_.cfg["stops"][_run_.recall_stop()])
	if _run_.trail_site(_card.current()) < 0:
		await _hp.sites.hop_to(AWAY)
		await _seconds(2.0)
	await _hp.sites.hop_to(want)
	await _seconds(4.0)
	_say("the boat comes round to base %d (%.0f m)" % [want + 1, _run_.boat.global_position.distance_to(_lumi.global_position)], _run_.boat.global_position.distance_to(_run_.dock_xf(_run_.recall_stop()).origin) < 6.0)
	await _by_boat()
	_say("he takes the wheel", await _board())
	await _press()
	await _seconds(1.0)
	for site: int in [9, 10, 11]:
		_say("site %d stands again, done %s" % [site, _marks(site)], await _arrive_at(site) and _marks(site) == _left["done%d" % site])
	_say("the Far Light shines", _hp.jobs.get("_play").get("_beam") != null)


func _say(what: String, ok: bool) -> void:
	print("[tw-travel] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _end() -> void:
	print("[tw-travel] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


func _pictures() -> bool:
	return false
