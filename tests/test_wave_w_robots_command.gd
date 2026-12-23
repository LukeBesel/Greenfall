extends GutTest
## The Command view's card reads the other bases now and then, not for every drawn frame.

const HOME := 100

var _g: SphereGrid


class CountingCrew extends SphereCrew:
	var asked: Dictionary = {}  # hub -> how often its bales were counted

	func bales_waiting(hub: int, enough: int = 0) -> int:
		asked[hub] = int(asked.get(hub, 0)) + 1
		return super(hub, enough)


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)


func _far_hub() -> int:
	var best := 0
	for c: int in range(0, _g.cell_count(), 37):
		if _g.distance_m(HOME, c) > _g.distance_m(HOME, best):
			best = c
	return best


func test_the_card_counts_the_other_bases_twice_a_second() -> void:
	var far := _far_hub()
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := CountingCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.set_process(false)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, far])
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[HOME])
	crew.focus = lumi
	crew.spawn("scoopie", 0, HOME, HOME)
	crew.spawn("scoopie", 0, far, far)
	var cam := SphereCam.new()
	cam.target = lumi
	cam.surface = surface
	add_child_autofree(cam)
	cam.view = "command"
	cam.set_physics_process(false)
	cam.set_process(false)
	cam.command_focus = _g.centers[HOME]
	var ground := surface.ground(_g.centers[HOME])
	cam.camera.look_at_from_position(ground + _g.centers[HOME] * 80.0, ground, SphereMath.any_perpendicular(_g.centers[HOME]))
	var cmd := SphereCommand.new()
	cmd.crew = crew
	cmd.surface = surface
	cmd.cam = cam
	cmd.grid = _g
	add_child_autofree(cmd)
	var drawn: Array[int] = [0]
	cmd.overlay.draw.connect(func() -> void: drawn[0] += 1)
	for i: int in 30:
		await get_tree().process_frame
	assert_gt(drawn[0], 20, "the view is drawn every frame")
	var counted := int(crew.asked.get(far, 0))
	assert_gt(counted, 0, "the other base is on the card")
	assert_lt(counted * 2, drawn[0], "but not counted again for every frame")
	await get_tree().create_timer(0.6).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	assert_gt(int(crew.asked.get(far, 0)), counted, "and it is kept up to date")
