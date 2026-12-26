extends Node
## Dev: one mark of the "Clean N%" steps without cleaning up to it (systems/marks/, docs/CLEAN_MARKS.md).
##   --mark=<id>         its share counts as reached. Lumi is set down at its base, it plays, then its own
##                       func demo(p: Node) -> void  runs, if it has one. Then he leaves and comes back.
##   --mark-shots=DIR    (absolute) pictures while it plays and after; and what picture() takes in a demo.
##                       Not with --no-hud: without the message bar WREN never ends his lines, and it waits for them.
##   --mark-dusk         in the evening light. dusk() and noon() do the same from a demo.
##   --mark-stay         leaves the game running once it has played, to look around by hand.
##   --mark-dir=res://D  a folder with <id>.gd and marks.json in place of the planet's own (tests/fixtures/marks).
## godot --headless --path . -- --fresh --save-dir=mark_<id> --planet-start=<planet> --orbit-planet=<planet> \
##     --orbit --no-intro --rocket --mark=<id>
## "[mark] ok / FAIL" lines are the checks; it quits at the end, with 1 after a FAIL.

const FAR_M: float = 900.0

var marks: CleanMarks
var world: Node
var lumi: Patch
var _shots: int = 0
var _fails: int = 0


## --mark-dir: read by CleanMarks.attach before it plans.
func folder() -> String:
	return DevHooks.get_s("mark-dir", "").trim_suffix("/")


func _ready() -> void:
	_run.call_deferred()


func mark() -> CleanMark:
	return marks.marks.get(DevHooks.get_s("mark", ""))


func _run() -> void:
	world = marks.world
	marks.set_process(false)
	while Loader.busy() or world.get("objectives") == null:
		await get_tree().process_frame
	var id: String = DevHooks.get_s("mark", "")
	lumi = world.get("patch") as Patch
	check("there is a mark called %s in %s's marks.json" % [id, marks.planet], mark() != null)
	if _fails > 0:
		_quit()
		return
	var tower := world.get_node_or_null("SignalTower") as SignalTower
	while tower != null and SignalTower.tier() < 3:
		tower.raise()
	var tut := world.get("tutorial") as Tutorial
	if tut != null and not tut.done():
		tut.skip()
	if DevHooks.has("mark-dusk"):
		dusk()
	await wait(3.0)
	var wren := world.get("wren") as Wren
	if wren != null:
		wren.line_out.connect(func(text: String, _stage: int) -> void: print("[mark] WREN: %s" % text))
	EventBus.toast.connect(func(text: String, kind: String) -> void: print("[mark] message bar (%s): %s" % [kind, text]))
	RenderingServer.render_loop_enabled = not DevHooks.has("mark-shots")  # drawn only for its pictures: far quicker without a graphics card
	await _go_there()
	_ground()
	var s: Dictionary = CleanMarks.st()  # everything below it is behind him, it is the next to come
	s["planet"] = marks.planet
	s["top"] = maxf(float(s.get("top", 0.0)), mark().pct)
	s["seen"] = marks.marks.keys().filter(func(k: String) -> bool: return k != id and marks.reached(k))
	s["wait"] = [id]
	s["called"] = []
	marks.clock = CleanMarks.SETTLE_S + 1.0
	marks.set_process(true)
	await _until(func() -> bool: return marks.playing_id == id, DevHooks.get_f("mark-wait", 300.0))  # after a landing WREN has a lot to say
	if marks.playing_id != id and not id in (s["seen"] as Array):
		print("[mark] it waits: free %s, quiet %s, surprise '%s', clock %.0f, reached %s, sees %s, base %s, line %s" % [marks.play_free(), marks.quiet(),
			Surprises.on(world), marks.clock, marks.reached(id), marks._sees(mark(), lumi.global_position), marks.can_stand(mark()), marks._can_say(mark())])
		var banter := world.get_node_or_null("Banter") as Banter
		var juno := GlimDirector.of(world)
		print("[mark] quiet: gauge %s, grounded %s, held %s, banter %s, wren %d, juno %s, bar %s '%s'" % [lumi.thermal.needs_gauge(), lumi.sphere_motor.grounded, lumi.cine_hold,
			banter.playing if banter != null else {}, wren.queued() if wren != null else 0, juno != null and (juno._moment or juno.panel != null and juno.panel.is_open),
			Subtitles.current.needs_bar() if is_instance_valid(Subtitles.current) else false, lumi.global_position])
	check("it plays when nothing else is going on", marks.playing_id == id or id in (s["seen"] as Array))
	for gap: float in [0.3, 1.2, 2.0, 3.0]:
		await wait(gap)
		await picture()
	await _until(func() -> bool: return marks.playing_id != id, CleanMarks.MAX_PLAY_S + 5.0)
	check("it stands", mark().standing)
	var at: Vector3 = middle()
	var up: Vector3 = at.normalized()
	var side: Vector3 = (lumi.global_position - at).slide(up).normalized()
	await picture(at + side * 11.0 + up * 4.0, at)
	await picture(at + side.rotated(up, 1.9) * 11.0 + up * 4.0, at)
	if DevHooks.has("mark-stay"):
		return
	if mark().has_method("demo"):
		await mark().call("demo", self)
	if mark().site() >= 0:
		await _leave_and_return()
	print("[mark] %s" % ("PASS" if _fails == 0 else "FAIL"))
	_quit()


func _quit() -> void:
	get_tree().quit(0 if _fails == 0 else 1)


## Beside where it will stand, on the side of the base's middle, facing it.
func _go_there() -> void:
	var at: Variant = mark().stand_point()
	if not at is Vector3:
		return
	var up: Vector3 = (at as Vector3).normalized()
	var mid: Vector3 = mark().site_xf().origin
	var side: Vector3 = (mid - (at as Vector3)).slide(up)
	var to: Vector3 = (at as Vector3) + side.normalized() * minf(side.length(), 9.0)
	if side.length() < 1.0:  # the base's own middle: a step off it
		side = mark().site_xf().basis.z
		to = mid + side * 6.0
	lumi.place_on_sphere(to + up * 0.8, -side)
	var so := world.get("orbit") as SliceOrbit
	if so != null and so.cam != null:
		so.cam.reset_frame(-side)
	await _until(func() -> bool: return marks.can_stand(mark()), 120.0)
	check("its base is built", marks.can_stand(mark()))
	await wait(3.0)


## What still lies on ground that is kept free. Floating trash keeps off it too, but only while its hex has another
## spot for it (SphereField._float_off): a mark in the water is worth a look.
func _ground() -> void:
	var at: Variant = mark().stand_point()
	if not at is Vector3:
		return
	var s: OrbitSites = OrbitSites.of(world)
	var field := world.get("field") as SphereField
	print("[mark] %d live pieces of trash on ground that is kept free, within 60 m of Lumi" % s.keep_out_junk(60.0))
	if field.hex_water[s.sm.grid.cell_at(at as Vector3)] == 1:
		print("[mark] NOTE it stands in water: floating trash only keeps off if its hex has other room")


func _leave_and_return() -> void:
	var was: CleanMark = mark()
	var from: Vector3 = lumi.global_position
	var up: Vector3 = from.normalized()
	lumi.place_on_sphere(up.rotated(up.cross(Vector3.RIGHT).normalized(), FAR_M / up.dot(from)) * from.length(), up.cross(Vector3.RIGHT))
	await wait(2.0)
	check("it is gone when he is far away", not is_instance_valid(was) and not mark().standing)
	lumi.place_on_sphere(from, up.cross(Vector3.RIGHT))
	await _until(func() -> bool: return mark().standing, 120.0)
	check("it stands again when he is back, without its moment", mark().standing and marks.playing_id == "")


func _until(ok: Callable, most_s: float) -> void:
	var t: float = 0.0
	while t < most_s and not bool(ok.call()):
		await get_tree().process_frame
		t += get_process_delta_time()


## The middle of what it has put up.
func middle() -> Vector3:
	var box := AABB()
	for n: Node in mark().find_children("*", "VisualInstance3D", true, false):
		var v := n as VisualInstance3D
		if v is Light3D or not v.is_visible_in_tree():
			continue
		var b: AABB = v.global_transform * v.get_aabb()
		box = b if box.size == Vector3.ZERO else box.merge(b)
	if box.size != Vector3.ZERO:
		return box.get_center()
	var at: Variant = mark().stand_point()
	return at if at is Vector3 else lumi.global_position


# --- For a mark's demo -----------------------------------------------------------------------------

## Sets Lumi down `beside` metres from a place, facing it.
func go(at: Vector3, beside: float = 1.8) -> void:
	var up: Vector3 = at.normalized()
	var side: Vector3 = (lumi.global_position - at).slide(up)
	side = side.normalized() if side.length() > 0.1 else up.cross(Vector3.RIGHT).normalized()
	lumi.place_on_sphere(at + side * beside + up * 0.6, -side)
	await wait(1.0)


func press(action: String = "interact") -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)
		await wait(0.15)


func prompt() -> String:
	return (world.get("interactables") as Interactables).prompt(lumi.global_position)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool) -> void:
	_fails += 0 if ok else 1
	print("[mark] %s %s" % ["ok  " if ok else "FAIL", what])


func dusk() -> void:
	_light(0.79)


func noon() -> void:
	_light(0.5)


func _light(tod: float) -> void:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	sky.time_of_day = tod
	sky.spin = sky.phase_for(tod, lumi.global_position)
	sky.frozen = true


## Saves what the player sees, or the view of a camera at `eye` looking at `at` (both in the world).
func picture(eye: Variant = null, at: Variant = null) -> void:
	var out: String = DevHooks.get_s("mark-shots", "")
	if not out.is_absolute_path() or DisplayServer.get_name() == "headless":
		return
	var cam: Camera3D = null
	if eye is Vector3 and at is Vector3:
		cam = Camera3D.new()
		world.add_child(cam)
		cam.fov = 55.0
		cam.far = 7000.0
		cam.look_at_from_position(eye, at, (at as Vector3).normalized())
		cam.make_current()
	RenderingServer.render_loop_enabled = true
	if cam != null:
		await wait(0.6)
	for i: int in 4:  # the first ones after a pause still upload what is new
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [out, DevHooks.get_s("mark", "x"), _shots])
	RenderingServer.render_loop_enabled = false
	_shots += 1
	if cam != null:
		cam.queue_free()
