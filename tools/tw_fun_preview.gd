extends Node
## Dev: plays one kind of Tidewell's small surprises (planet/planets/tidewell/fun_<part>.gd) from
## first to last without playing up to it. Added to the world by `--tw-fun=PART`; `--tw-fun-pics=DIR`
## (absolute) takes pictures on a real screen. The part's own demo(p) does it, with these helpers:
## seconds(), fly(), awake_all(), story_told(), stand_at(), look_at(), press(), until(), pic(), say().
##   godot --headless --path . -- --fresh --save-dir=tw_fun_PART --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --rocket-tier=9 --hop-skip --tw-fun=PART
## `--tw-fun-save` / `--tw-fun-resume` (the second without --fresh) are for the part's own check of a
## quit and a load: save_and_quit(). `[tw-fun] ok / FAIL` lines are its checks; it quits when done, 1
## after a FAIL.

var world: Node
var fun: Node3D
var lumi: Patch
var purpose: HubPurpose
var _fails: int = 0
var _shots: int = 0
var _clock: float = 0.0


func _ready() -> void:
	_go.call_deferred()


func _process(delta: float) -> void:
	_clock += delta


func _go() -> void:
	await play(DevHooks.get_s("tw-fun", ""))
	end()


## Waits for the world and plays one part. tests/test_tidewell_chess.gd plays by this too, with a
## say() of its own.
func play(id: String) -> void:
	world = get_parent()
	fun = world.get_node_or_null("TideFun")
	while fun == null or not fun.ready_ or Loader.busy():
		await get_tree().process_frame
		if fun == null:
			fun = world.get_node_or_null("TideFun")
	RenderingServer.render_loop_enabled = not pictures()
	await seconds(2.0)
	lumi = fun.lumi
	purpose = fun.purpose
	DevHooks.args["rocket-tier"] = str(RocketTiers.max_tier())
	if not fun.parts.has(id):
		say("a part called '%s'" % id, false)
		return
	fun.parts = {id: fun.parts[id]}  # the other parts keep still meanwhile
	await fun.parts[id].demo(self)


func saving() -> bool:
	return DevHooks.has("tw-fun-save")


func resuming() -> bool:
	return DevHooks.has("tw-fun-resume")


## Counts every base as awake (or the ones given) and the harbour radio as answered.
func awake_all(sites: Array = range(12)) -> void:
	for i: int in sites:
		if i > 0 and not HubPlan.woken(i):
			purpose.wake(i, true)
	await seconds(1.0)


func story_told() -> void:
	GameState.flags["tw_harbour_answered"] = true


## Flies there and waits until the base's own frame (HubFrame) has followed. purpose.site alone is not
## enough: the landing sets it, but while the frame is still laying out an earlier base (just after a load,
## or on a slow computer) the next look sets it back to that one for some seconds.
func fly(site: int) -> bool:
	if purpose.site == site:
		return true
	var frame: HubFrame = purpose.so.hub_frame
	var ok: bool = await purpose.sites.hop_to(site)
	var t0: float = _clock
	while (purpose.site != site or frame.hub != site or purpose.sites.hop.flying or not purpose.sm.prefab(site)) and _clock - t0 < 120.0:
		await get_tree().process_frame
	await seconds(2.0)
	if not ok or purpose.site != site:
		print("[tw-fun] flight to %d: landed %s, site %d, frame %d, waited %.0f s" % [site, ok, purpose.site, frame.hub, _clock - t0])
	say("flown to site %d" % site, ok and purpose.site == site)
	return purpose.site == site


## Lumi on his feet at `off_m` from a place, on the side of the pad (or of `from`), looking at it.
func stand_at(at: Vector3, off_m: float = 1.8, from: Vector3 = Vector3.INF) -> void:
	var up: Vector3 = at.normalized()
	var side: Vector3 = ((fun.pad(maxi(purpose.site, 0)) if from == Vector3.INF else from) - at).slide(up).normalized()
	var to: Vector3 = fun.field.terrain.ground((at + side * off_m).normalized())
	lumi.global_position = to + up * 1.2
	lumi.sphere_motor.hv = Vector3.ZERO
	lumi.sphere_motor.fwd = -side
	look_at_(at)
	await seconds(1.2)


## The camera behind Lumi, turned toward a place.
func look_at_(at: Vector3) -> void:
	var cam: SphereCam = (world.get("orbit") as SliceOrbit).cam as SphereCam
	cam.reset_frame((at - lumi.global_position).slide(lumi.up()).normalized())


## Presses E as a player does.
func press() -> void:
	(world.get("interactables") as Interactables).try_use(lumi.global_position)
	await seconds(0.3)


func prompt() -> String:
	return (world.get("interactables") as Interactables).prompt(lumi.global_position)


## Waits until test() holds; false after `most` game seconds.
func until(test: Callable, most: float = 30.0) -> bool:
	var t0: float = _clock
	while not bool(test.call()):
		if _clock - t0 > most:
			return false
		await get_tree().process_frame
	return true


func seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func now() -> float:
	return _clock


func pictures() -> bool:
	return DevHooks.has("tw-fun-pics") and DisplayServer.get_name() != "headless"


## A picture from the play camera; from `eye` looking at `at` when given.
func pic(name_: String, at: Vector3 = Vector3.INF, eye: Vector3 = Vector3.INF) -> void:
	if not pictures():
		return
	_shots += 1
	var own: Camera3D = null
	var was: Camera3D = get_viewport().get_camera_3d()
	if eye != Vector3.INF:
		own = Camera3D.new()
		own.fov = 55.0
		own.far = was.far
		own.environment = was.environment
		own.attributes = was.attributes
		world.add_child(own)
		own.look_at_from_position(eye, at, eye.normalized())
		own.make_current()
	RenderingServer.render_loop_enabled = true
	for k: int in 6:
		await RenderingServer.frame_post_draw
	var path: String = "%s/%02d_%s.png" % [DevHooks.get_s("tw-fun-pics", "/tmp"), _shots, name_]
	get_viewport().get_texture().get_image().save_png(path)
	RenderingServer.render_loop_enabled = false
	if own != null:
		was.make_current()
		own.queue_free()
	print("[tw-fun] picture %s" % path)


func save_and_quit() -> void:
	SaveManager.save_game(true, true)
	SaveManager.finish_write()
	say("saved", true)
	end()


func say(what: String, ok: bool) -> void:
	print("[tw-fun] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func end() -> void:
	RenderingServer.render_loop_enabled = true
	print("[tw-fun] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))
