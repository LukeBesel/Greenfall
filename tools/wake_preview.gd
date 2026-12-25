extends Node
## Dev: plays the wakes of a planet's bases (planet/sites/wake/) without playing up to them.
## --wake-show=SITE[,SITE..] flies to each base, stands Lumi at its landmark and wakes it for free.
## --wake-pics=DIR (absolute, on a real screen) takes pictures at --wake-at=0.6,1.8,3.2,5 seconds.
## --wake-again also flies home and back and checks that what a wake leaves behind still stands.
## --wake-saved (no --fresh, on the save of an earlier run): the bases are awake already, looks only.
##   godot --headless --path . -- --fresh --save-dir=wake --planet-start=PLANET --orbit-planet=PLANET \
##       --no-intro --rocket-tier=9 --hop-skip --wake-show=2,3
## (Verdance: --orbit --open-planets in place of the two planet flags.) `[wake] ok / FAIL` lines; quits
## when done, 1 after a FAIL.

const MOST_S: float = 40.0

var purpose: HubPurpose
var world: Node
var lumi: Node3D
var _fails: int = 0


func _ready() -> void:
	purpose = get_parent() as HubPurpose
	world = purpose.so.w
	_go.call_deferred()


func _go() -> void:
	while Loader.busy() or world.get("interactables") == null or world.get("patch") == null:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = not _pictures()
	await _wait(2.0)
	lumi = world.get("patch") as Node3D
	DevHooks.args["rocket-tier"] = str(RocketTiers.max_tier())
	for s: String in DevHooks.get_s("wake-show", "").split(",", false):
		await _show(int(s))
	if DevHooks.has("wake-save"):
		SaveManager.save_game(true, true)
		SaveManager.finish_write()
	print("[wake] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	RenderingServer.render_loop_enabled = true
	get_tree().quit(mini(_fails, 1))


func _show(i: int) -> void:
	if not await _fly(i):
		return
	var id: String = str(HubPlan.entry(purpose.planet, i).get("id", i))
	var where: Dictionary = purpose.landmark(i)
	await _stand(where)
	var m: WakeMoment = purpose.moment
	if HubPlan.woken(i):
		_say("%s: awake already, %d things stand from its wake" % [id, _staying(i)], true)
		await _pic("%s_awake" % id)
		return
	var seen: Dictionary = {"over": false}
	m.over.connect(func(_s: int) -> void: seen["over"] = true, CONNECT_ONE_SHOT)
	await _pic("%s_asleep" % id)
	_say("%s wakes" % id, purpose.wake(i, true))
	_say("%s has a moment (%s)" % [id, ", ".join((m.plan.get("acts", []) as Array).map(func(a: Dictionary) -> String: return str(a.get("do", a.get("script", "")).get_file())))], m.playing())
	var from: float = 0.0
	for at: String in DevHooks.get_s("wake-at", "0.6,1.8,3.2,5").split(",", false):
		while m.playing() and m.t < float(at):
			await get_tree().process_frame
		if m.playing():
			await _pic("%s_%s" % [id, at.replace(".", "_")])
	while m.playing() and from < MOST_S:
		await get_tree().process_frame
		from += get_process_delta_time()
	_say("%s: over after %.1f s" % [id, m.t], bool(seen["over"]))
	var follow: Camera3D = (purpose.so.cam as SphereCam).camera
	_say("%s: the view is Lumi's again" % id, get_viewport().get_camera_3d() == follow)
	await _wait(0.6)
	await _pic("%s_after" % id)
	if DevHooks.has("wake-again"):
		var left: int = _staying(i)
		await _fly(0)
		if await _fly(i):
			_say("%s: %d things stand after a flight away and back (%d before)" % [id, _staying(i), left], _staying(i) == left)
			await _stand(purpose.landmark(i))
			await _pic("%s_back" % id)


func _staying(i: int) -> int:
	return (purpose.moment._stay.get(i, []) as Array).size()


func _fly(i: int) -> bool:
	if purpose.site != i:
		await purpose.sites.hop_to(i)
		var most: float = 120.0
		while (purpose.site != i or purpose.sites.hop.flying or purpose.sm.prefab(i) == null) and most > 0.0:
			await get_tree().process_frame
			most -= get_process_delta_time()
		await _wait(2.0)
	_say("at site %d" % i, purpose.site == i)
	return purpose.site == i


## Lumi 6 m from the landmark's foot on the pad's side, looking at it.
func _stand(where: Dictionary) -> void:
	var foot: Vector3 = where["pos"]
	var up: Vector3 = where["up"]
	var side: Vector3 = (purpose.sm.pad_xf(purpose.site).origin - foot).slide(up).normalized()
	var field: SphereField = world.get("field") as SphereField
	lumi.global_position = field.terrain.ground((foot + side * 8.0).normalized()) + up * 1.2
	(lumi as Patch).sphere_motor.hv = Vector3.ZERO
	(lumi as Patch).sphere_motor.fwd = -side
	(purpose.so.cam as SphereCam).reset_frame(-side)
	await _wait(1.2)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _pictures() -> bool:
	return DevHooks.has("wake-pics") and DisplayServer.get_name() != "headless"


func _pic(name_: String) -> void:
	if not _pictures():
		return
	Engine.time_scale = 0.01  # the frames a picture needs are slow here: the moment waits for them
	RenderingServer.render_loop_enabled = true
	for k: int in 5:
		await RenderingServer.frame_post_draw
	var path: String = "%s/%s_%s.png" % [DevHooks.get_s("wake-pics", "/tmp"), purpose.planet, name_]
	get_viewport().get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
	Engine.time_scale = 1.0
	print("[wake] picture %s" % path)


func _say(what: String, ok: bool) -> void:
	print("[wake] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1
