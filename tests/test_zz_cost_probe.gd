extends GutTest
## Temporary (job frame-costs): what each script costs a picture in the real world, headless, at 25 pictures a second.

var _world: Node3D
var _args: Dictionary
var _was: bool
var _fps: int


func before_all() -> void:
	_was = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	_fps = Engine.max_fps
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	DevHooks.args["script-cost"] = "20"
	Settings.quality = 0
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	Engine.max_fps = 25
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or (_world.get("orbit") as SliceOrbit).layers == null or _world.get("codex") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame


func after_all() -> void:
	Engine.max_fps = _fps
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was
	GameState.new_game()


func _internal(n: Node, into: Dictionary) -> void:
	for how: Array in [["idle", n.is_processing_internal()], ["tick", n.is_physics_processing_internal()]]:
		if how[1] and n.can_process():
			var seen: bool = not (n is Node3D) or (n as Node3D).is_visible_in_tree()
			var k: String = "%s %s %s" % [how[0], n.get_class(), "shown" if seen else "hidden"]
			into[k] = int(into.get(k, 0)) + 1
	for c: Node in n.get_children():
		_internal(c, into)


func _report(name_: String) -> void:
	print("[cost] ===== ", name_)
	var tool: Node = null
	for n: Node in (_world.get("orbit") as SliceOrbit).layers.get_children():
		if n.get_script() and (n.get_script() as Script).resource_path.ends_with("script_cost.gd"):
			tool = n
	if tool == null:
		DevHooks.args["script-cost"] = "5"
		tool = (load("res://tools/script_cost.gd") as GDScript).new()
		(_world.get("orbit") as SliceOrbit).layers.add_child(tool)
	var t0: int = Time.get_ticks_msec()
	while int(tool.get("_pictures")) < 240 and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	await get_tree().process_frame
	for what: Array in [["_us", "_pictures"], ["_tick_us", "_ticks"]]:
		var d: Dictionary = tool.get(what[0])
		var keys: Array = d.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return d[a] > d[b])
		var line: String = ""
		for k: String in keys.slice(28, 90):
			line += "%s %d, " % [k, int(d[k]) / maxi(int(tool.get(what[1])), 1)]
		print("[cost] more ", what[0], ": ", line)
	print("[cost] nodes with _process ", (tool.get("_nodes") as Array).size(), ", _physics_process ", (tool.get("_ticking") as Array).size())
	var inside: Dictionary = {}
	_internal(get_tree().root, inside)
	print("[cost] engine's own: ", inside)
	print("[cost] nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " active bodies ", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	tool.free()


func test_costs() -> void:
	await _report("a new game, standing")
	Input.action_press("move_forward")
	await _report("walking")
	Input.action_release("move_forward")
	var so := _world.get("orbit") as SliceOrbit
	var crew: SphereCrew = so.crews.crew
	var around: PackedInt32Array = so.globe.grid.cells_around(so.globe.start_cell(), 3)
	for k: int in 100:
		crew.spawn(["scoopie", "scoopie", "scoopie", "haulbug"][k % 4], 0, around[(k + 1) % around.size()], so.globe.start_cell(), "Probe-%d" % k)
	await _report("100 robots at the start base")
	assert_not_null(crew)
