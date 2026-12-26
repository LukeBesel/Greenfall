extends Node
## Dev: one kind of Ochre's small surprises without waiting for it (planet/planets/ochre/fun/).
##   --ochre-fun=<id>[:<what>]   once the game is up, runs that part's  func demo(p: Node, what: String) -> void
##   --ochre-fun-shots=DIR       (absolute) where picture() saves; nothing is saved without it or headless.
##   --ochre-fun-asleep          leaves the bases as the save has them (else all are awake, the tower stands).
##   --ochre-fun-dusk            in the evening light. dusk() and noon() do the same from a demo.
## godot --headless --path . -- --fresh --save-dir=fun_<id> --planet-start=ochre --orbit-planet=ochre \
##     --orbit --no-intro --rocket --ochre-fun=<id>
## "[ochre-fun] ok / FAIL" lines are the checks; it quits when the demo is over, with 1 after a FAIL.

var fun: OchreFun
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
	var spec: PackedStringArray = DevHooks.get_s("ochre-fun", "").split(":")
	var part: OchreFunPart = fun.parts.get(spec[0])
	lumi = world.get("patch") as Patch
	while not fun.parts.values().all(func(o: OchreFunPart) -> bool: return o.planned):
		await get_tree().process_frame
	check("there is a part called %s with a demo" % spec[0], part != null and part.has_method("demo"))
	if _fails > 0:
		get_tree().quit(1)
		return
	if not DevHooks.has("ochre-fun-asleep"):
		for site: int in range(1, HubPlan.main_total("ochre")):
			HubPlan.state(site)["woken"] = true
			HubPlan.state(site)["seen"] = true
		var tower: SignalTower = world.get_node_or_null("SignalTower") as SignalTower
		while tower != null and SignalTower.tier() < 3:
			tower.raise()
	await wait(4.0)
	if DevHooks.has("ochre-fun-dusk"):
		dusk()
	await part.call("demo", self, spec[1] if spec.size() > 1 else "")
	print("[ochre-fun] %s" % ("PASS" if _fails == 0 else "FAIL"))
	get_tree().quit(0 if _fails == 0 else 1)


## Flies to another base by the rocket and waits until Lumi stands there.
func fly(site: int) -> void:
	var s: OrbitSites = OrbitSites.of(world)
	s.hop_to(site)
	await wait(2.0)
	for i: int in 150:
		await wait(1.0)
		if not s.hop.flying and fun.parts.values()[0].base_near(lumi.global_position) == site:
			break
	await wait(5.0)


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
	print("[ochre-fun] %s %s" % ["ok  " if ok else "FAIL", what])


func dusk() -> void:
	_light(OchreLampSwitch.DUSK)


func noon() -> void:
	_light(0.5)


func _light(tod: float) -> void:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	sky.time_of_day = tod
	sky.spin = sky.phase_for(tod, lumi.global_position)
	sky.frozen = true


## Saves what the player sees, or the view of a camera at `eye` looking at `at` (both in the world).
func picture(eye: Variant = null, at: Variant = null) -> void:
	var dir: String = DevHooks.get_s("ochre-fun-shots", "")
	if not dir.is_absolute_path() or DisplayServer.get_name() == "headless":
		return
	var cam: Camera3D = null
	if eye is Vector3 and at is Vector3:
		cam = Camera3D.new()
		world.add_child(cam)
		cam.fov = 55.0
		cam.far = 7000.0
		cam.look_at_from_position(eye, at, (at as Vector3).normalized())
		cam.make_current()
	await wait(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [dir, DevHooks.get_s("ochre-fun", "x").replace(":", "_"), _shots])
	_shots += 1
	if cam != null:
		cam.queue_free()
