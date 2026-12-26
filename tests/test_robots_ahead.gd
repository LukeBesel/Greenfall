extends GutTest
## What the first robot out of the Bot Bay needs is made ahead (RobotsAhead, RobotVisual.fetch_parts).


func test_every_kind_of_this_planet_stands() -> void:
	assert_has(RobotsAhead.kinds(), "scoopie")
	for id: String in RobotsAhead.kinds():
		var shown := RobotsAhead.stand(id)
		assert_gt(shown.find_children("*", "MeshInstance3D", true, false).size(), 3, id)
		shown.free()


func test_every_look_is_drawn() -> void:
	assert_eq(Economy.robot_tiers.size(), 4)
	for tier: int in Economy.robot_tiers.size():
		var shown := RobotsAhead.stand("scoopie", tier)
		assert_eq((shown.get_child(0) as RobotVisual).look, str(Economy.robot_tiers[tier]["look"]))
		assert_eq(shown.get_child(1).find_children("*", "Sprite3D", true, false).size(), BotBadge.pips_for(tier), "the rank")
		assert_true(shown.get_child(1).get_child(0) is BotSign, "and the dot")
		shown.free()


func test_machines_stand_alone() -> void:
	for make: Callable in RobotsAhead.machines():
		var shown: Node3D = make.call()
		add_child_autofree(shown)
		assert_gt(shown.find_children("*", "MeshInstance3D", true, false).size(), 0, shown.name)
	assert_eq(RobotsAhead.machines().size(), 6 if Hub.rocket_built() else 7)


## The light over a new machine is copied by hand: the same pipelines as the real one's.
func test_reveal_parts_match_the_reveal() -> void:
	var real := MachineReveal.new()
	real.target = Vector3(0, 0, 9)
	add_child_autofree(real)
	var copy: Node3D = RobotsAhead.reveal_parts()
	autofree(copy)
	var ours: Dictionary = {}
	for mi: Node in copy.get_children():
		ours[RobotsAhead.key_of(mi as GeometryInstance3D)] = true
	var theirs: Dictionary = {}
	for mi: Node in real.find_children("*", "MeshInstance3D", true, false):
		theirs[RobotsAhead.key_of(mi as GeometryInstance3D)] = true
	assert_eq(theirs.size(), 2)
	assert_eq(ours, theirs)


func test_a_copy_needs_the_same_pipelines() -> void:
	var rain := CPUParticles3D.new()
	rain.mesh = QuadMesh.new()
	var many := MultiMeshInstance3D.new()
	many.multimesh = MultiMesh.new()
	many.multimesh.use_colors = true
	many.multimesh.mesh = BoxMesh.new()
	var sprite := Sprite3D.new()
	var one := MeshInstance3D.new()
	one.mesh = BoxMesh.new()
	one.set_surface_override_material(0, StandardMaterial3D.new())
	one.visible = false
	for gi: GeometryInstance3D in [rain, many, sprite, one]:
		gi.add_child(Node3D.new())
		var copy: GeometryInstance3D = RobotsAhead.copy_of(gi)
		assert_eq(RobotsAhead.key_of(copy), RobotsAhead.key_of(gi))
		assert_true(copy.visible)
		assert_eq(copy.get_child_count(), 0)
		copy.free()
		gi.free()


func test_parts_read_ahead_are_the_parts_read_at_once() -> void:
	RobotVisual._load_wparts()
	var at_once: Dictionary = RobotVisual._wparts.duplicate()
	RobotVisual._part_files.clear()
	RobotVisual._wparts.clear()
	RobotVisual._lamp_mat = null
	await RobotVisual.fetch_parts()
	for part: String in RobotVisual._wparts:
		assert_true(at_once.has(part), part)
		assert_eq((RobotVisual._wparts[part] as Mesh).get_aabb(), (at_once[part] as Mesh).get_aabb(), part)
	RobotVisual._load_wparts()
	assert_not_null(RobotVisual._lamp_mat)


func test_the_rocket_read_ahead_is_the_one_read_at_once() -> void:
	ShipModel._load()
	var at_once: Dictionary = _rocket_parts()
	ShipModel._parts.clear()
	await ShipModel.fetch()
	assert_eq(_rocket_parts(), at_once)
	assert_false(FileLine.busy(ShipModel.MODEL_PATH), "nothing is left on its way")


## Sizes and places only: a mesh that is still held would not be read again.
func _rocket_parts() -> Dictionary:
	var out: Dictionary = {}
	for part: String in ShipModel._parts:
		out[part] = [(ShipModel._parts[part]["mesh"] as Mesh).get_aabb(), ShipModel._parts[part]["pos"]]
	return out


## A plain load() of a file that a thread is reading can stand still for good.
func test_a_rocket_built_while_its_file_is_read_takes_the_file_over() -> void:
	ShipModel._load()
	var parts: Dictionary = _rocket_parts()
	assert_gt(parts.size(), 10)
	ShipModel._parts.clear()
	ShipModel.fetch()  # not awaited: the player builds the rocket now
	var asked: bool = FileLine._now.has(ShipModel.MODEL_PATH) or FileLine._next.has(ShipModel.MODEL_PATH)
	assert_true(asked, "it is being read")
	ShipModel._load()
	assert_false(FileLine._now.has(ShipModel.MODEL_PATH) or FileLine._next.has(ShipModel.MODEL_PATH), "no thread is left with it")
	assert_eq(_rocket_parts(), parts)
	for i: int in 3:
		await get_tree().process_frame
	assert_false(FileLine._done.has(ShipModel.MODEL_PATH), "nothing is kept")
	assert_eq(_rocket_parts(), parts)
