extends Node
## Dev: one of Ochre's side moments without playing up to it (planet/planets/ochre/moments/).
##   --ochre-moment=<id>          opens the moments, flies Lumi to that one, then plays it by its own
##                                marker: goes to target() and presses E there until it is done.
##   --ochre-moment-shots=DIR     (absolute) a picture before, after every press and at the end.
##   --ochre-moment-cam=x,y,z;x,y,z  camera and what it looks at, in the base's frame (else over Lumi's shoulder).
##   --ochre-moment-done          only shows it finished.
##   --ochre-moment-card=MIN      the card asks for it (every goal before it counts as done) and Lumi starts
##                                at the depot; with --autoplay the test player follows the card, MIN minutes at most.
##   --ochre-moment-dusk          in the evening light.
## godot --headless --path . -- --fresh --save-dir=mo --planet-start=ochre --orbit-planet=ochre \\
##     --orbit --no-intro --rocket --ochre-moment=mirrors
## A moment may have  func demo(preview: Node) -> void  of its own when going to target() and pressing E
## is not how it is played. "[ochre-moment] ok / FAIL" lines are the checks; it quits when they are done.

var moments: OchreMoments
var world: Node
var lumi: Patch
var _shots: int = 0
var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	world = get_parent()
	var line: OchreLampLine = world.get_node("OchreLampLine") as OchreLampLine
	while Loader.busy() or world.get("objectives") == null or not line.ready_:
		await get_tree().process_frame
	var m: OchreMoment = moments.moments.get(DevHooks.get_s("ochre-moment", ""))
	if m == null:
		check("there is a moment called %s" % DevHooks.get_s("ochre-moment", ""), false)
		get_tree().quit(1)
		return
	for site: int in range(1, HubPlan.main_total("ochre")):
		HubPlan.state(site)["woken"] = true
		HubPlan.state(site)["seen"] = true
	var tower: SignalTower = world.get_node_or_null("SignalTower") as SignalTower
	while tower != null and SignalTower.tier() < 3:
		tower.raise()
	GameState.flags[OchreMoments.OPEN] = true
	lumi = world.get("patch") as Patch
	if DevHooks.has("ochre-moment-card"):
		await _by_card(m)
		return
	if m.base() != 0:
		OrbitSites.of(world).hop_to(m.base())
	for i: int in 150:
		await wait(1.0)
		if m.built and not OrbitSites.of(world).hop.flying:
			break
	check("it stands when Lumi is there", m.built)
	await wait(6.0)
	if DevHooks.has("ochre-moment-dusk"):
		var sky: SkyDirector = world.get("sky_director") as SkyDirector
		sky.time_of_day = OchreLampSwitch.DUSK
		sky.spin = sky.phase_for(OchreLampSwitch.DUSK, lumi.global_position)
		sky.frozen = true
	if DevHooks.has("ochre-moment-done"):
		m.finish_all()
		m.clear()
		m.build()
		await wait(3.0)
		await picture(m)
	else:
		await picture(m)
		if m.has_method("demo"):
			await m.call("demo", self)
		else:
			await _play(m)
		check("it is done: %d of %d" % [m.count(), m.parts()], m.is_done())
		await wait(4.0)
		await picture(m)
	print("[ochre-moment] %s" % ("PASS" if _fails == 0 else "FAIL"))
	get_tree().quit(0 if _fails == 0 else 1)


func _by_card(m: OchreMoment) -> void:
	var steps: Objectives = world.get("objectives") as Objectives
	steps.revealed = true
	steps.step = steps.chain.size()
	GameState.flags["objective_step"] = steps.step
	var goals: Goals = steps.goals()
	var id: String = "ochre_side_" + m.id
	for i: int in goals.chain.size():
		if str(goals.chain[i]["id"]) == id:
			break
		goals._done[str(goals.chain[i]["id"])] = true
	GameState.flags["goals_done"] = goals._done.keys()
	await wait(3.0)
	var def: Dictionary = steps.current()
	check("the card asks for it: %s" % def.get("id"), str(def.get("id")) == id)
	check("the marker stands somewhere: %s" % steps.step_target(def), steps.step_target(def).get("pos") is Vector3)
	print("[ochre-moment] title '%s', why '%s', fly to '%s'" % [Objectives.task_title(def), Objectives.step_why(def), steps.flight_destination(def)])
	var last: int = -1
	var t: float = 0.0
	while t < DevHooks.get_f("ochre-moment-card", 15.0) * 60.0 and not m.is_done():
		await wait(1.0)
		t += 1.0
		if m.count() != last or int(t) % 60 == 0:
			last = m.count()
			var at: Variant = m.target()
			print("[ochre-moment] %.0f s  %d of %d, %.0f m from the marker, E wanted %s, prompt '%s'" % [t, last, m.parts(), (at as Vector3).distance_to(lumi.global_position) if at is Vector3 else -1.0, m.wants_press(), (world.get("interactables") as Interactables).prompt(lumi.global_position)])
	check("done by the card in %.1f minutes: %d of %d" % [t / 60.0, m.count(), m.parts()], m.is_done())
	await wait(4.0)
	check("the card moves on: %s" % steps.current().get("id"), str(steps.current().get("id")) != id)
	print("[ochre-moment] %s" % ("PASS" if _fails == 0 else "FAIL"))
	get_tree().quit(0 if _fails == 0 else 1)


## The card's way: to the marker, press E, again.
func _play(m: OchreMoment) -> void:
	for i: int in m.parts() * 6 + 10:
		var at: Variant = m.target()
		if m.is_done() or not at is Vector3:
			break
		await go(at)
		var words: String = (world.get("interactables") as Interactables).prompt(lumi.global_position)
		if m.wants_press():
			check("a prompt at the marker: %s" % words, words != "")
			await press()
		await wait(2.5)
		await picture(m)


## Sets Lumi down beside a place, on free ground if there is any within 2 m.
func go(at: Vector3) -> void:
	var up: Vector3 = at.normalized()
	var side: Vector3 = (lumi.global_position - at).slide(up)
	side = side.normalized() if side.length() > 0.1 else up.cross(Vector3.RIGHT).normalized()
	lumi.place_on_sphere(at + side * 1.8 + up * 0.6, -side)
	await wait(1.0)


func press(action: String = "interact") -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)
		await wait(0.15)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func check(what: String, ok: bool) -> void:
	_fails += 0 if ok else 1
	print("[ochre-moment] %s %s" % ["ok  " if ok else "FAIL", what])


func picture(m: OchreMoment) -> void:
	var dir: String = DevHooks.get_s("ochre-moment-shots", "")
	if not dir.begins_with("/") or DisplayServer.get_name() == "headless":
		return
	var cam: Camera3D = null
	var spec: PackedStringArray = DevHooks.get_s("ochre-moment-cam", "").split(";", false)
	if spec.size() == 2:
		cam = Camera3D.new()
		world.add_child(cam)
		cam.fov = 58.0
		cam.far = 7000.0
		var f: Transform3D = m.site_xf()
		cam.look_at_from_position(f * _vec(spec[0]), f * _vec(spec[1]), f.basis.y.normalized())
		cam.make_current()
	await wait(1.0)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [dir, m.id, _shots])
	_shots += 1
	if cam != null:
		cam.queue_free()


func _vec(s: String) -> Vector3:
	var p: PackedFloat64Array = s.split_floats(",")
	return Vector3(p[0], p[1], p[2])
