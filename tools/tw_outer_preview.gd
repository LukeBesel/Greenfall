extends "res://tools/tw_mail_preview.gd"
## Dev: plays the outer islands' own jobs (planet/planets/tidewell/outer_play.gd: the terns, the
## cannery's valves, the Far Light) the way a player does. Added to the world by `--tw-outer[=DIR]`;
## DIR (absolute) gets pictures. Flies to each island (`--tw-outer-at=SITE`: only that one, 9 to 11),
## counts the steps before the job as done, then follows the card's marker on foot, presses E, and
## works the crane with the walking keys. Only the trash of a marked hex is swept for him.
##   godot --headless --path . -- --fresh --save-dir=tw_outer --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --rocket-tier=9 --hop-skip --tw-outer
## `[tw-outer] ok / FAIL` lines are its checks; it quits when done, 1 after a FAIL.

var _hp: HubPurpose
var _swept: int = 0


func _go() -> void:
	_world = get_parent()
	while Loader.busy() or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not _pictures()
	await _seconds(3.0)
	_lumi = _world.get("patch") as Patch
	_hp = OrbitSites.of(_world).purpose
	for site: int in [9, 10, 11]:
		if DevHooks.has("tw-outer-at") and site != int(DevHooks.get_f("tw-outer-at", 9.0)):
			continue
		await _visit(site)
	_end()


func _visit(site: int) -> void:
	var job: Dictionary = {}
	for s: Dictionary in HubPlan.chain(_hp.planet, site):
		if s["do"] == "job":
			job = s
	_say("%s: flown to site %d" % [job["id"], site], await _hp.sites.hop_to(site))
	for k: int in 240:
		if _hp.site == site and not _hp.landmark(site).is_empty():
			break
		await _seconds(0.5)
	var card: Objectives = _world.get("objectives") as Objectives
	card.revealed = true
	card.step = card.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find("hub_wake_%d" % int(HubPlan.entry(_hp.planet, site)["order"]))
	GameState.flags["objective_step"] = card.step
	for s: Dictionary in HubPlan.chain(_hp.planet, site):
		if s["do"] == "job":
			break
		if s["do"] == "clean":
			HubPlan.state(site)["clean_best"] = int(s["hexes"])
		elif s["do"] == "build":
			FarYard.of(_world).build(site, str(s["id"]), true)
	for k: int in 120:
		if not _hp.job_focus().is_empty():
			break
		await _seconds(0.25)
	var asked: Vector2i = HubPlan.job_count(site, job)
	_say("%s: %d of %d laid out" % [job["id"], asked.y, int(job["count"])], asked.y == int(job["count"]))
	await _picture("%s_start" % job["id"])
	var at: float = _now()
	var said: String = ""
	_swept = 0
	while not _hp.job_focus().is_empty() and HubPlan.job_count(site, job).x < asked.y:
		var now: Dictionary = _hp.job_focus()
		if str(now["text"]) != said:
			said = str(now["text"])
			print("[tw-outer]   %.1f min  %s  (card: %s)" % [(_now() - at) / 60.0, said, card.current().get("desc", "")])
			var marker: Variant = card.waypoint_target()
			if not (marker is Vector3 and (marker as Vector3).distance_to(now["pos"]) < 2.0):
				_say("%s: the marker stands there" % job["id"], false)
		if now.has("hex") and _lumi.global_position.distance_to(now["pos"]) < 11.0:
			_steer(Vector3.ZERO)
			_world.get("orbit").get("crews").call("work_cell", int(now["hex"]), 0.0)
			_world.get("orbit").call("on_hex_clean", int(now["hex"]), true)
			_swept += 1
			await _seconds(0.5)
		elif _lumi.has_meta("aboard"):
			if not await _hook_to(now["pos"]):
				return
		elif not await _walk(now):
			return
	await _seconds(4.0)
	await _picture("%s_done" % job["id"])
	_say("%s: done in %.1f min, %d hexes swept for him, next is '%s'" % [job["id"], (_now() - at) / 60.0, _swept, _hp.current_step(site).get("do", "")], HubPlan.job_count(site, job).x == asked.y and (HubPlan.woken(site) or _hp.current_step(site).get("do", "") == "wake"))
	_say("he can walk again", not _lumi.has_meta("aboard") and _lumi.sphere_motor.speed_mult > 0.0)


## Toward the focus till it changes or he stands by it, then E.
func _walk(now: Dictionary) -> bool:
	var goal: Vector3 = now["pos"]
	var best: float = INF
	var still: float = _now()
	var path: Array[Vector3] = []
	var tries: int = 0
	var looked: float = _now()
	var near: float = 2.6 if now.has("dock") else 2.0
	while true:
		var next: Dictionary = _hp.job_focus()
		if next.is_empty() or (next["pos"] as Vector3).distance_to(goal) > 1.0 or next.has("hex") != now.has("hex"):
			_steer(Vector3.ZERO)
			return true
		var left: float = _lumi.global_position.distance_to(goal)
		if now.has("hex") and left < 11.0:
			return true
		if left < near:
			_steer(Vector3.ZERO)
			await _seconds(0.5)
			await _picture("before")
			await _press()
			await _seconds(0.8)
			var viewer: DocumentView = _world.get("doc_view") as DocumentView
			if viewer.is_open:
				await _picture("page")
				viewer.close_doc()
			await _seconds(0.6)
			return true
		if left < best - 0.5:
			best = left
			still = _now()
		elif _now() - still > 40.0:
			_say("stuck %.1f m from the marker (%s) at %s" % [left, now["text"], _lumi.global_position], false)
			return false
		elif _now() - maxf(still, looked) > 3.0:
			looked = _now()
			path.assign(WalkJourney._plan_path(OrbitSites.of(_world).so, _lumi, goal, 90))
			tries += 1
			if path.is_empty():
				var aside: Vector3 = (goal - _lumi.global_position).slide(_lumi.up()).normalized().rotated(_lumi.up(), PI * 0.6 * (1.0 if tries % 2 == 0 else -1.0))
				var t1: float = _now()
				while _now() - t1 < 1.0 + 0.4 * tries:
					_steer(aside)
					await get_tree().physics_frame
				_sweep_ahead(goal)
		while not path.is_empty() and path[0].distance_to(_lumi.global_position) < 1.0:
			path.pop_front()
			still = maxf(still, _now() - 5.0)
		var way: Vector3 = goal if path.is_empty() else path[0]
		_steer((way - _lumi.global_position).slide(_lumi.up()).normalized())
		await get_tree().physics_frame
	return true


func _sweep_ahead(goal: Vector3) -> void:
	var field: SphereField = _world.get("field") as SphereField
	var on: Vector3 = (goal - _lumi.global_position).slide(_lumi.up()).normalized()
	for m: float in [0.0, 6.0, 12.0]:
		var c: int = field.hex_at(_lumi.global_position + on * m)
		if not (field as HexField).is_clean(c):
			_world.get("orbit").get("crews").call("work_cell", c, 0.0)
			_world.get("orbit").call("on_hex_clean", c, true)
			_swept += 1
			return


## With the crane's lever in hand: the keys move the hook over the focus, then E.
func _hook_to(goal: Vector3) -> bool:
	var play: Node = _hp.jobs.get("_play")
	var t0: float = _now()
	while _now() - t0 < 60.0:
		if not _lumi.has_meta("aboard"):
			return true
		var crane: Node3D = play.get("_crane")
		var at: Vector2 = play.get("_at")
		var hook: Vector3 = crane.to_global(Vector3(at.x, 0, at.y))
		var go: Vector3 = (goal - hook).slide(_lumi.up())
		if play.get("_busy"):
			_steer(Vector3.ZERO)
		elif go.length() < 0.7:
			_steer(Vector3.ZERO)
			await _seconds(0.5)
			await _picture("hook")
			await _press()
			await _seconds(0.5)
			while is_instance_valid(play) and play.get("_busy"):
				await get_tree().process_frame
			await _picture("lifted")
			return true
		else:
			_steer(go.normalized() * clampf(go.length() / 2.0, 0.35, 1.0))
		await get_tree().physics_frame
	_say("the hook never got there, %.1f m off" % (goal - (play.get("_crane") as Node3D).global_position).length(), false)
	return false


func _pictures() -> bool:
	return DevHooks.get_s("tw-outer", "1") != "1" and DisplayServer.get_name() != "headless"


func _picture(name_: String) -> void:
	if not _pictures():
		return
	_shots += 1
	RenderingServer.render_loop_enabled = true
	for k: int in 8:  # the camera and the light settle
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [DevHooks.get_s("tw-outer", "1"), _shots, name_])
	RenderingServer.render_loop_enabled = false


func _say(what: String, ok: bool) -> void:
	print("[tw-outer] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _end() -> void:
	print("[tw-outer] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))
