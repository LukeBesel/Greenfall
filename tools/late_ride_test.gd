extends Node3D
## Checks of a late work's ride (systems/late/late_ride.gd) with the real Lumi on a round ground, without the game:
##   godot --headless --path . res://tools/late_ride_test.tscn
## and pictures of a whole ride as the player sees it (rendered, best with --fixed-fps 30):
##   godot --path . --rendering-driver opengl3 --fixed-fps 30 res://tools/late_ride_test.tscn -- --shots=DIR
##       [--at=1,4,9,...] seconds since E, [--night=1] [--stage=2] [--tower=0] [--low=1]
##   --view=DIR --cams=...   stills as tools/late_view.sh, with the tower standing in it

const Ride := preload("res://systems/late/late_ride.gd")
const MODEL := "res://planet/late/ochre/long_slide.gd"
const TOWER := "res://planet/late/ochre/night_sun.gd"
const R: float = 1564.0  # Ochre


class Globe extends Node:
	var streamer: Variant = null
	var field: Variant = null
	var surf: SphereSurface
	func to_dirh(p: Vector3) -> Array:
		var d: Vector3 = surf.up_at(p)
		return [d.x, d.y, d.z, surf.altitude(p)]


class Orbit extends Node:
	var globe := Globe.new()


class World extends Node3D:
	var patch: Patch
	var interactables: Interactables
	var hud: CanvasLayer
	var orbit := Orbit.new()
	var field: Variant = null
	var depot: Node3D
	var garden: Variant = null
	var screen: bool = false
	var bot: Variant = null
	func any_screen_open() -> bool:
		return screen
	func interact_prompt(p: Patch) -> String:
		return interactables.prompt(p.global_position)
	func try_interact(p: Patch) -> void:
		interactables.try_use(p.global_position)
	func persist_save() -> void:
		GameState.orbit = {"lumi": {"at": orbit.globe.to_dirh(patch.global_position), "fwd": [0, 0, 1]}}


## A model with the least a ride needs: no car, no camera, no numbers of its own.
class Plain extends Node3D:
	func ride_path() -> Curve3D:
		var c := Curve3D.new()
		c.add_point(Vector3(0, 20, 0), Vector3.ZERO, Vector3(0, 0, 14))
		c.add_point(Vector3(18, 10, 30), Vector3(-6, 3, -10), Vector3(6, -3, 10))
		c.add_point(Vector3(0, 0.3, 70), Vector3(0, 0, -14), Vector3.ZERO)
		return c
	func ride_lift() -> Array[Vector3]:
		return [Vector3(-3, 0, 0), Vector3(-3, 20, 0)]


var w: World
var surf: SphereSurface
var lumi: Patch
var cam: SphereCam
var model: Node3D
var ride: Node3D
var _bad: int = 0
var _n: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	JunkCube.planet_radius = R
	if DevHooks.has("shots"):
		await _shots()
	if DevHooks.has("view"):
		await _view()
	if not DevHooks.has("shots") and not DevHooks.has("view"):
		await _tests()
	get_tree().quit(mini(_bad, 100))


func ok(good: bool, what: String) -> void:
	_n += 1
	if not good:
		_bad += 1
	print("[ride-test] %s  %s" % ["ok  " if good else "FAIL", what])


# --- the stage --------------------------------------------------------------------------------------------

## A round planet with a real Lumi; the model stands at `dir`, turned by `yaw`.
func _set_up(dir: Vector3, yaw: float, plain: bool = false, radius: float = R, centre := Vector3.ZERO, collider: bool = true) -> void:
	w = World.new()
	w.name = "World"
	w.add_to_group("persist")
	add_child(w)
	w.add_child(w.orbit)
	w.orbit.add_child(w.orbit.globe)
	surf = SphereSurface.new(radius, centre)
	w.orbit.globe.surf = surf
	if collider:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = radius
		cs.shape = sh
		sb.add_child(cs)
		sb.add_to_group("ground")
		w.add_child(sb)
		sb.position = centre
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	w.hud = CanvasLayer.new()
	w.add_child(w.hud)
	lumi = Patch.new()
	lumi.world = w
	lumi.input = SphereInput.new()
	(lumi.input as SphereInput).body = lumi
	w.patch = lumi
	cam = SphereCam.new()
	cam.surface = surf
	cam.target = lumi
	lumi.enable_sphere(surf, cam)
	w.add_child(lumi)
	w.add_child(cam)
	if plain:
		model = Plain.new()
	else:
		model = (load(MODEL) as GDScript).call("build", int(DevHooks.get_f("stage", 2)), {"low": DevHooks.get_f("low", 0.0) > 0.0, "seed": 1})
	model.transform = Transform3D(SphereMath.basis_from_up_fwd(dir, SphereMath.any_perpendicular(dir).rotated(dir, yaw)), surf.ground(dir))
	w.add_child(model)
	if not plain:
		SitePrefab.collision_for(model, model)
	ride = Ride.attach(w, model)
	await _ticks(3)
	_to_foot()
	await _ticks(20)


func _to_foot(off := Vector3(0.9, 0, 1.2)) -> void:
	var l: Array[Vector3] = model.call("ride_lift")
	lumi.place_on_sphere(model.global_transform * (l[0] + off), model.global_basis * Vector3(0, 0, -1))
	cam.reset_frame(lumi.forward())


func _tear_down() -> void:
	w.queue_free()
	await _ticks(3)


func _ticks(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
	await get_tree().process_frame


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await _ticks(2)


## Nothing of the ride is left on him, the camera or the screen, and he can walk.
func _all_back(what: String) -> void:
	ok(not ride.call("busy") if is_instance_valid(ride) else true, what + ": the ride is over")
	ok(lumi.can_process() and lumi.process_mode == Node.PROCESS_MODE_INHERIT, what + ": his body is in play")
	ok(lumi.visible and lumi.model.is_visible_in_tree() and lumi.model.process_mode == Node.PROCESS_MODE_INHERIT, what + ": he is seen")
	ok((lumi.input as PlayerInput).enabled and not lumi.cine_hold, what + ": his keys are back")
	ok(cam.target == lumi and cam.is_processing() and cam.is_physics_processing(), what + ": the camera follows him")
	ok(w.hud.visible, what + ": the panels are back")
	var a: float = surf.altitude(lumi.global_position)
	ok(a > -0.2 and a < 1.9 and lumi.global_basis.y.dot(lumi.up()) > 0.999, what + ": he stands on the ground (%.2f m)" % a)
	await _ticks(4)
	var q := PhysicsPointQueryParameters3D.new()
	q.position = lumi.global_position + lumi.up() * 0.7
	q.collision_mask = 2
	ok(not get_world_3d().direct_space_state.intersect_point(q).is_empty(), what + ": his collider is in the world")
	var from: Vector3 = lumi.global_position
	Input.action_press("move_forward")
	await _ticks(50)
	Input.action_release("move_forward")
	ok(lumi.global_position.distance_to(from) > 0.6, what + ": he walks (%.1f m)" % lumi.global_position.distance_to(from))


# --- the checks --------------------------------------------------------------------------------------------

func _tests() -> void:
	_check_line()
	await _set_up(Vector3(0.42, 0.61, -0.35).normalized(), 0.8)
	ok(ride != null and Ride.attach(w, model) == ride, "attach makes one ride and finds it again")
	ok(w.interactables.prompt(lumi.global_position) != "", "E at the lift's foot: \"%s\"" % w.interactables.prompt(lumi.global_position))
	lumi.place_on_sphere(model.global_transform * Vector3(0, 0, 6.4), lumi.forward())
	await _ticks(2)
	ok(w.interactables.nearest(lumi.global_position).is_empty(), "no prompt under the gallery, 58 m below the path's start")
	_to_foot()
	await _ticks(4)
	await _whole_ride()
	await _all_back("a whole ride")
	await _early(3.0, "ended on the lift", &"interact")
	await _early(16.0, "ended on the way down", &"pause")
	await _paused()
	await _save()
	await _freed()
	await _tear_down()
	# A bare model, somewhere else on the planet; then the whole world goes in the middle of a ride.
	await _set_up(Vector3(-0.2, -0.9, 0.3).normalized(), 2.6, true)
	await _whole_ride()
	await _all_back("a model with only a path and a lift")
	_to_foot()
	await _ticks(4)
	ride.call("start")
	await _ticks(500)
	var on: bool = ride.call("busy")
	await _tear_down()
	ok(on and not is_instance_valid(ride), "the world left in the middle of a ride: no errors")
	print("[ride-test] %d checks, %d failed" % [_n, _bad])


func _check_line() -> void:
	var path: GDScript = load("res://planet/late/ochre/long_slide_path.gd")
	var t0: int = Time.get_ticks_usec()
	var d: Dictionary = path.call("data")
	print("[ride-test] the line: %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	var c: Curve3D = d["curve"]
	var l: float = c.get_baked_length()
	var pos: PackedVector3Array = d["pos"]
	var worst_turn: float = 0.0
	var worst_jerk: float = 0.0
	var steep: float = 0.0
	var off: float = 0.0
	var tight: float = INF
	var prev_t := Vector3.ZERO
	var prev_k := Vector3.INF
	var ds: float = 0.5
	var n: int = int(l / ds)
	for i: int in n:
		var a: Vector3 = c.sample_baked(i * ds, true)
		var b: Vector3 = c.sample_baked((i + 1) * ds, true)
		var t: Vector3 = (b - a).normalized()
		steep = maxf(steep, rad_to_deg(asin(-t.y)))
		off = maxf(off, a.distance_to((path.call("frame", i * ds) as Transform3D).origin))
		if i > 0:
			var k: Vector3 = (t - prev_t) / ds
			if rad_to_deg(prev_t.angle_to(t)) > 5.2:
				print("[ride-test]   a bend of %.1f degrees at %.1f m" % [rad_to_deg(prev_t.angle_to(t)), i * ds])
			worst_turn = maxf(worst_turn, rad_to_deg(prev_t.angle_to(t)))
			tight = minf(tight, 1.0 / maxf(k.length(), 1e-6))
			if prev_k != Vector3.INF:
				worst_jerk = maxf(worst_jerk, (k - prev_k).length())
			prev_k = k
		prev_t = t
	ok(c.get_point_position(0).distance_to(Vector3(0, 58.2, 6)) < 0.01, "the line starts at the gallery")
	var e: Vector3 = c.get_point_position(c.point_count - 1)
	ok(absf(e.x) < 0.05 and absf(e.y - 0.45) < 0.05 and e.z >= 46.0 and e.z <= 48.0, "and ends on the deck %s" % e)
	ok(worst_turn < 5.5 and worst_jerk < 0.06, "no kinks: at most %.2f degrees in half a metre, the bend changes by at most %.3f per metre" % [worst_turn, worst_jerk])
	ok(steep > 20.0 and steep < 35.0, "steepest %.1f degrees, tightest bend %.1f m, length %.1f m" % [steep, tight, l])
	ok(off < 0.05 and absf(l - float(d["length"])) < 0.3, "the glass follows the line (%.3f m, lengths %.2f and %.2f)" % [off, l, float(d["length"])])
	var clear: float = INF
	var tower: float = INF
	for i: int in pos.size():
		if pos[i].y < 56.0 and pos[i].y > 12.0:
			tower = minf(tower, Vector2(pos[i].x, pos[i].z).length())
		for j: int in range(i + 40, pos.size()):
			if Vector2(pos[i].x - pos[j].x, pos[i].z - pos[j].z).length() < 3.6:
				clear = minf(clear, pos[i].y - pos[j].y)
	ok(clear > 4.0 + 1.0, "between turns %.1f m from track to track" % clear)
	_check_room(path)
	ok(tower > 12.5, "at least %.1f m from the tower's axis" % tower)


## Lumi, the lift and both cameras keep off the glass, its supports and the tower's shaft.
func _check_room(path: GDScript) -> void:
	var pos: PackedVector3Array = path.call("data")["pos"]
	var m: Node3D = (load(MODEL) as GDScript).call("build", 2, {"seed": 1})
	var lift: Array[Vector3] = m.call("ride_lift")
	var glass: float = INF
	var where: float = 0.0
	var posts: float = INF
	var sup: Array = (load(MODEL) as GDScript).call("supports")
	for i: int in 201:
		var k: float = i / 200.0
		var c: Vector3 = m.call("ride_lift_cam", k)
		var car: Vector3 = lift[0].lerp(lift[1], k)
		for p: Vector3 in pos:
			for e: Vector3 in [c, car + Vector3(0, 0.5, 0)]:
				if k < 0.95 and p.distance_to(e) < glass:
					glass = p.distance_to(e)
					where = k
		for q: Dictionary in sup:
			var t: Vector3 = q["top"]
			if c.y < t.y + 0.5:
				posts = minf(posts, Vector2(c.x - t.x, c.z - t.z).length())
	ok(glass > 2.4 and posts > 0.6, "the lift and its camera keep %.1f m from the line of the glass (at %.2f), %.1f m from the supports" % [glass, where, posts])
	var eye: float = INF
	for i: int in range(4, int(float(path.call("length")) * 2.0)):
		var o: Vector3 = (path.call("frame", i * 0.5) as Transform3D).origin + Vector3(0, 1.9, 0)
		for q: Dictionary in sup:
			var t: Vector3 = q["top"]
			if o.y < t.y - 0.4 and int(q["low"]) < 0:
				eye = minf(eye, Vector2(o.x - t.x, o.z - t.z).length())
	ok(eye > 1.3, "his way and the camera's keep %.1f m from every support that is not forked over it" % eye)
	m.free()


func _whole_ride() -> void:
	await _ticks(10)
	await _press(&"interact")
	ok(ride.call("busy"), "E starts it")
	ok(not lumi.can_process() and not (lumi.input as PlayerInput).enabled and not w.hud.visible, "he is out of play while he rides")
	var dt: float = 0.0
	var last: Vector3 = lumi.global_position
	var lcam: Transform3D = cam.camera.global_transform
	var jump: float = 0.0
	var cam_v: float = 0.0
	var cam_w: float = 0.0
	var rough: int = 0
	var under: float = INF
	var vmax: float = 0.0
	var vmin: float = INF
	var tilt: float = 1.0
	var slide_from: float = -1.0
	var seen: float = INF
	var d0: float = 0.0
	while ride.call("busy") and dt < 90.0:
		await get_tree().process_frame
		var d: float = get_process_delta_time()
		dt += d
		if not ride.call("busy"):
			break
		jump = maxf(jump, lumi.global_position.distance_to(last))
		var c: Transform3D = cam.camera.global_transform
		if dt > 0.1:
			var cv: float = c.origin.distance_to(lcam.origin) / maxf(d, 0.001)
			var cw: float = rad_to_deg(lcam.basis.get_rotation_quaternion().angle_to(c.basis.get_rotation_quaternion())) / maxf(d, 0.001)
			if cv > 25.0 or cw > 130.0:
				rough += 1
				if rough < 12:
					print("[ride-test]   rough camera at %.2f s, state %d, %.1f m: %.0f m/s, %.0f degrees/s, arm %.2f" % [dt, int(ride.get("state")), float(ride.get("s")), cv, cw, float(ride.get("_arm"))])
			cam_v = maxf(cam_v, cv)
			cam_w = maxf(cam_w, cw)
		last = lumi.global_position
		lcam = c
		under = minf(under, surf.altitude(c.origin))
		if int(ride.get("state")) == 4:
			if slide_from < 0.0:
				slide_from = dt
			var v: float = ride.get("speed")
			vmax = maxf(vmax, v)
			if float(ride.get("s")) > 12.0:
				vmin = minf(vmin, v)
			seen = minf(seen, (-c.basis.z).dot((lumi.global_position + lumi.up() * 0.5 - c.origin).normalized()))
			tilt = minf(tilt, lumi.global_basis.y.dot(lumi.up()))
			d0 = dt
	var over: float = 0.0
	for i: int in 6:
		await get_tree().process_frame
		over = maxf(over, cam.camera.global_position.distance_to(lcam.origin))
	ok(over < 0.8, "play's own camera takes over %.2f m from the ride's" % over)
	var spec: Dictionary = ride.get("_spec")
	print("[ride-test] up %.1f s, down %.1f s, in all %.1f s; %.1f to %.1f m/s; he leans at most %.0f degrees" % [slide_from, d0 - slide_from, dt, vmin, vmax, rad_to_deg(acos(tilt))])
	print("[ride-test] camera: at most %.1f m/s and %.0f degrees/s, at least %.1f m over the ground, he is at most %.0f degrees off its middle" % [cam_v, cam_w, under, rad_to_deg(acos(seen))])
	ok(vmax <= float(spec["max"]) + 0.01, "the speed keeps to its limit")
	ok(cam_v < 30.0 and cam_w < 150.0, "the camera moves evenly")
	ok(jump < 0.6, "he never jumps: at most %.2f m a frame" % jump)
	ok(under > 0.4 and seen > cos(deg_to_rad(38.0)), "the camera stays over the ground and he stays in the picture")
	if model.has_method("ride_lift_car"):
		ok(dt > 25.0 and dt < 45.0, "the whole ride takes %.1f s" % dt)
		var e: Vector3 = model.global_transform.affine_inverse() * lumi.global_position
		ok(absf(e.x) < 0.3 and e.z > 47.0 and e.z < 49.4 and lumi.forward().dot(model.global_basis.z) > 0.99, "he stands on the deck facing the yard %s" % e)
		ok((model.call("ride_lift_car") as Node3D).position.y < 0.5, "the lift is down again")
	ok(cam.frame.z.dot(lumi.forward()) < -0.99, "the camera is behind him")


func _early(at: float, what: String, key: StringName) -> void:
	_to_foot()
	await _ticks(30)
	await _press(&"interact")
	ok(ride.call("busy"), what + ": started")
	while float(ride.get("clock")) < at:
		await get_tree().process_frame
	var t: float = 0.0
	await _press(key)
	while ride.call("busy") and t < 3.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	ok(t < 0.6, what + ": he is at the end after %.2f s" % t)
	var e: Vector3 = model.global_transform.affine_inverse() * lumi.global_position
	ok(e.z > 47.0 and absf(e.x) < 0.3, what + ": he stands at the end")
	await _all_back(what)


## On the way down, `at` metres along.
func _until(at: float) -> void:
	while ride.call("busy") and float(ride.get("s")) < at:
		await get_tree().process_frame


func _paused() -> void:
	_to_foot()
	await _ticks(30)
	await _press(&"interact")
	await _until(60.0)
	var before: float = ride.get("s")
	get_tree().paused = true
	w.screen = true
	for i: int in 60:
		await get_tree().process_frame
	ok(float(ride.get("s")) == before and ride.call("busy"), "the pause holds the ride (at %.1f m)" % before)
	get_tree().paused = false
	w.screen = false
	(lumi.input as PlayerInput).enabled = true  # as the pause menu does when it closes
	cam.input_enabled = true
	await _ticks(4)
	ok(not (lumi.input as PlayerInput).enabled and float(ride.get("s")) >= before and ride.call("busy"), "after the pause it goes on, and the keys stay with the ride")
	ride.call("finish")
	while ride.call("busy"):
		await get_tree().process_frame
	await _all_back("after a pause")


func _save() -> void:
	_to_foot()
	await _ticks(30)
	var stood: Vector3 = lumi.global_position
	await _press(&"interact")
	await _until(60.0)
	ok(surf.altitude(lumi.global_position) > 10.0, "he is %.0f m up" % surf.altitude(lumi.global_position))
	get_tree().call_group("persist", "persist_save")
	var at: Array = GameState.orbit["lumi"]["at"]
	var p: Vector3 = surf.ground(Vector3(at[0], at[1], at[2])) + Vector3(at[0], at[1], at[2]) * float(at[3])
	ok(p.distance_to(stood) < 0.5 and absf(float(at[3])) < 0.5, "a save now puts him where he got on (%.2f m off, %.2f m up)" % [p.distance_to(stood), float(at[3])])
	ride.call("finish")
	while ride.call("busy"):
		await get_tree().process_frame
	await _ticks(5)


func _freed() -> void:
	_to_foot()
	await _ticks(30)
	var stood: Vector3 = lumi.global_position
	await _press(&"interact")
	await _until(60.0)
	ok(ride.call("busy"), "riding, and the model goes")
	model.queue_free()
	await _ticks(3)
	ok(lumi.global_position.distance_to(stood) < 0.8, "the model freed: he is back where he got on")
	ok(w.interactables.count() == 0, "the model freed: no prompt is left")
	await _all_back("the model freed")


# --- pictures ------------------------------------------------------------------------------------------------

func _stage_look(night: float) -> void:
	var v: Node3D = (load("res://tools/late_view.gd") as GDScript).new()
	v.call("_world", v.get("SKIES")["ochre"], night)
	for c: Node in v.get_children():
		v.remove_child(c)
		add_child(c)
	v.free()


func _flat_stage(night: float) -> void:
	if w != null:
		return
	_stage_look(night)
	await _set_up(Vector3.UP, 0.0, false, 60000.0, Vector3(0, -60000.0, 0), false)
	model.global_transform = Transform3D.IDENTITY
	if DevHooks.get_f("tower", 1.0) > 0.0 and ResourceLoader.exists(TOWER):
		var t: Node3D = (load(TOWER) as GDScript).call("build", 4, {"low": false, "seed": 1})
		if t:
			w.add_child(t)
			SitePrefab.collision_for(t, t)
			if t.has_method("set_night"):
				t.call("set_night", night)
	if model.has_method("set_night"):
		model.call("set_night", night)
	_to_foot()
	await _ticks(20)


func _shots() -> void:
	var out: String = DevHooks.get_s("shots", "/tmp/ride")
	DirAccess.make_dir_recursive_absolute(out)
	await _flat_stage(DevHooks.get_f("night", 0.0))
	var at: PackedFloat64Array = DevHooks.get_s("at", "0.6,3,5,7,9,11,14,18,22,26,30,34,37").split_floats(",")
	ride.call("start", false)
	var i: int = 0
	while ride.call("busy") or i < at.size():
		RenderingServer.render_loop_enabled = i < at.size() and float(ride.get("clock")) > at[i] - 0.09  # the rest is only waiting
		await get_tree().process_frame
		if i < at.size() and (float(ride.get("clock")) >= at[i] or not ride.call("busy")):
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/t%02d.png" % [out, i])
			print("[ride-test] t%02d at %.1f s, %.0f m, %.1f m/s, state %d" % [i, float(ride.get("clock")), float(ride.get("s")), float(ride.get("speed")), int(ride.get("state"))])
			i += 1
	RenderingServer.render_loop_enabled = true
	print("[ride-test] rode %.1f s, top speed %.1f m/s" % [float(ride.get("clock")), float(ride.get("top_speed"))])


func _view() -> void:
	var out: String = DevHooks.get_s("view", "/tmp/ride")
	DirAccess.make_dir_recursive_absolute(out)
	await _flat_stage(DevHooks.get_f("night", 0.0))
	cam.set_process(false)
	for c: String in DevHooks.get_s("cams", "").split(";", false):
		var v: PackedFloat64Array = c.get_slice(":", 1).split_floats(",")
		var at := Vector3(v[3], v[4], v[5])
		var p: float = deg_to_rad(v[1])
		var y: float = deg_to_rad(v[2])
		cam.camera.look_at_from_position(at + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * v[0], at)
		for i: int in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, c.get_slice(":", 0)])
