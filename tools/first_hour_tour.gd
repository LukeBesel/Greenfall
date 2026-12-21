class_name FirstHourTour
extends RefCounted
## [first-hour] Dev: the looks a player meets in the first hour, from one load (rendered runs).
## `--fh-tour=PREFIX [--fh-tour-at=150] [--fh-views=yard,air,river]`: the start yard from the play
## camera, the town from the air (about where the rocket comes in), then Lumi at the Wend Bridge:
## the river from the bank, toward the low sun, and from high up. Each by day and at golden hour.
## Hooked in OrbitSites._setup. Frames: PREFIX<view>_<day|gold>.png.

const DAY_T: float = 0.42
const GOLD_T: float = 0.715


static func run(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var prefix: String = DevHooks.get_s("fh-tour", "screenshots/fh_")
	var want: PackedStringArray = DevHooks.get_s("fh-views", "yard,air,river").split(",")
	await DevHooks.wait_wall(DevHooks.get_f("fh-tour-at", 150.0))
	var patch: Patch = so.w.get("patch") as Patch
	var sky: SkyDirector = so.w.get("sky_director") as SkyDirector
	var g: OrbitPlanet = so.globe
	if patch == null or sky == null or g == null:
		print("[fh-tour] no world")
		tree.quit(1)
		return
	var home: Vector3 = patch.global_position
	var up: Vector3 = home.normalized()
	var fwd: Vector3 = -so.cam.camera.global_basis.z
	fwd = (fwd - up * fwd.dot(up)).normalized()
	if want.has("yard"):
		await _pair(so, sky, so.cam.camera, prefix + "yard")
	if want.has("air"):
		var air: Camera3D = _cam(so, home + up * 150.0 - fwd * 240.0, home + fwd * 60.0, up)
		await _pair(so, sky, air, prefix + "air")
		var air2: Camera3D = _cam(so, home + up * 420.0 - fwd * 420.0, home + fwd * 120.0, up)
		await _pair(so, sky, air2, prefix + "air_high")
	if want.has("river") and Bellford.active():
		var b: Bellford = Bellford.inst
		var br: Dictionary = b.geo.get("bridge", {})
		var N: Vector2 = b.geo["N"]
		var T: Vector2 = b.geo["T"]
		var a: float = float(br.get("a", 0.0))
		var mid: float = (a + float(br.get("b", 0.0))) * 0.5
		var at: Vector3 = b.world_at(N * (a - 6.0))
		patch.place_on_sphere(at + at.normalized() * 0.5, b.world_at(N * (a - 1.0)) - at)
		so.cam.snap()
		await DevHooks.wait_wall_for(20.0)  # the near ring (water surface, life) follows Lumi
		var look: Vector3 = b.world_at(N * mid)
		var ru: Vector3 = look.normalized()
		await _pair(so, sky, so.cam.camera, prefix + "river_play")
		var e1: Vector3 = b.world_at(N * (a - 10.0) + T * 38.0)
		await _pair(so, sky, _cam(so, e1 + e1.normalized() * 9.0, look + ru * 2.0, ru), prefix + "river_side")
		var e2: Vector3 = b.world_at(N * (mid - 70.0) + T * 70.0)
		await _pair(so, sky, _cam(so, e2 + e2.normalized() * 55.0, look, ru), prefix + "river_high")
		var e3: Vector3 = b.world_at(N * (mid - 150.0) + T * 160.0)
		await _pair(so, sky, _cam(so, e3 + e3.normalized() * 190.0, look, ru), prefix + "river_top")
		# Toward the low sun over the water: the glitter path.
		_set_time(sky, GOLD_T)
		await DevHooks.wait_wall_for(4.0)
		var s: Vector3 = sky.sun.global_basis.z
		s = (s - ru * s.dot(ru)).normalized()
		var mid_w: Vector3 = b.world_at(N * mid + T * 26.0)
		var eye: Vector3 = mid_w - s * 26.0
		eye = g.terrain.ground(eye.normalized()) + ru * 3.0
		var sunc: Camera3D = _cam(so, eye, mid_w + s * 60.0 + ru * 5.0, ru)
		await _shot(so, sky, sunc, GOLD_T, prefix + "river_sun_gold")
		await _shot(so, sky, sunc, 0.735, prefix + "river_sun_late")
	print("[fh-tour] done")
	tree.quit(0)


static func _pair(so: SliceOrbit, sky: SkyDirector, cam: Camera3D, name: String) -> void:
	await _shot(so, sky, cam, DAY_T, name + "_day")
	await _shot(so, sky, cam, GOLD_T, name + "_gold")


static func _shot(so: SliceOrbit, sky: SkyDirector, cam: Camera3D, t: float, name: String) -> void:
	_set_time(sky, t)
	cam.current = true
	for n: Node in so.w.get_tree().root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	await DevHooks.wait_wall_for(DevHooks.get_f("fh-settle", 7.0))
	DevHooks.save_viewport(name + ".png")
	print("[fh-tour] %s: time %.3f haze %.2f" % [name, sky.time_of_day, sky.haze])


static func _cam(so: SliceOrbit, eye: Vector3, target: Vector3, up: Vector3) -> Camera3D:
	var c := Camera3D.new()
	c.name = "FirstHourCam"
	c.far = 6000.0
	c.fov = 58.0
	so.w.add_child(c)
	c.look_at_from_position(eye, target, up)
	return c


static func _set_time(sky: SkyDirector, t: float) -> void:
	sky.time_of_day = t
	sky.frozen = true
