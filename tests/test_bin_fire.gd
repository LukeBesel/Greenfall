extends GutTest
## The trash bin's fire (systems/camp/bin_fire.gd): every level glows, fed by energy cells; trash
## makes it flare and settle; powering up always ends lit; and nothing stands in a bale's way.

const BALE_HALF_M: float = 0.275

class LumiStand extends Node3D:
	var model: PatchModel


var _calm: bool


func before_each() -> void:
	_calm = Settings.reduced_motion
	Settings.reduced_motion = false


func after_each() -> void:
	Settings.reduced_motion = _calm


func _depot(l: int) -> Depot:
	var d := Depot.new()
	add_child_autofree(d)
	d._build_body(l)
	return d


func _fire(l: int) -> BinFire:
	return _depot(l)._fire


func _of(f: BinFire, param: String) -> float:
	var v: Variant = f._fire.get_shader_parameter(param)
	return float(v) if v != null else (1.0 if param == "power" else 0.0)


func test_every_level_burns_without_a_real_light() -> void:
	for l: int in range(1, 6):
		var f: BinFire = _fire(l)
		assert_not_null(f, "level %d has its fire" % l)
		assert_eq(f.level, l)
		assert_eq(_of(f, "power"), 1.0, "lit from the start")
		assert_eq(f.find_children("*", "Light3D", true, false).size(), 0)
		assert_eq(f.find_children("*", "MeshInstance3D", true, false).size(), 2, "two draws")
		assert_gt(f._hearth.emission_energy_multiplier, 0.5, "the model's own vents glow")


func test_later_levels_have_more_cells() -> void:
	for l: int in range(1, BinFire.CELLS.size()):
		assert_true((BinFire.CELLS[l] as Array).size() >= (BinFire.CELLS[l - 1] as Array).size())
	assert_gt((BinFire.CELLS[-1] as Array).size(), (BinFire.CELLS[0] as Array).size())


func test_the_cells_are_clear_of_a_bale_and_the_press() -> void:
	for l: int in range(1, 6):
		var b: Dictionary = YardArt.bin_body(l)
		autofree(b["root"])
		var fire: BinFire = autofree(BinFire.make(l, float(b["mouth_y"])))
		var verts: PackedVector3Array = (fire.get_node("Cells") as MeshInstance3D).mesh.get_faces()
		var near: float = INF
		var in_press: int = 0
		for v: Vector3 in verts:
			near = minf(near, absf(v.z))
			if l >= 4 and absf(v.x) < 1.0 and v.z > -0.67 and v.z < -0.39 and v.y > 1.3:
				in_press += 1
		# Bales come over the two ends along the middle; the small bin's one cell stands at a corner.
		assert_gt(near, BALE_HALF_M, "level %d" % l)
		assert_eq(in_press, 0, "level %d" % l)


## Low draws a lighter body whose panels lie a centimetre further out: the slots must clear both.
func test_the_glow_shows_outside_on_every_quality() -> void:
	var was: int = Settings.quality
	for q: int in [Settings.Quality.LOW, Settings.Quality.HIGH]:
		Settings.quality = q
		for l: int in range(1, 6):
			var b: Dictionary = YardArt.bin_body(l)
			autofree(b["root"])
			var body: TriangleMesh = ((b["root"] as Node).find_child("Body", true, false) as MeshInstance3D).mesh.generate_triangle_mesh()
			var made: Array = BinFire._mesh_of(l)[0].surface_get_arrays(0)
			var at: PackedVector3Array = made[Mesh.ARRAY_VERTEX]
			var kind: PackedVector2Array = made[Mesh.ARRAY_TEX_UV2]
			var hidden: int = 0
			var slots: int = 0
			for i: int in range(0, at.size(), 6):
				if kind[i].x < 2.5:
					continue
				slots += 1
				var c: Vector3 = (at[i] + at[i + 2]) * 0.5
				var out: Vector3 = Vector3(signf(c.x), 0, 0) if absf(at[i].x - at[i + 2].x) < 0.001 else Vector3(0, 0, signf(c.z))
				hidden += int(not body.intersect_ray(c + out * 0.0005, out).is_empty())
			assert_gt(slots, 10)
			assert_eq(hidden, 0, "level %d, quality %d" % [l, q])
	Settings.quality = was


func test_trash_makes_it_flare_and_settle() -> void:
	var f: BinFire = _fire(1)
	f.burn()
	for i: int in 4:
		f._process(0.05)
	assert_gt(_of(f, "flare"), 0.8, "it swells")
	for i: int in 40:
		f._process(0.05)
	assert_eq(_of(f, "flare"), 0.0, "and settles")
	assert_false(f.is_processing(), "an idle bin does no work")


func test_a_bale_going_in_feeds_the_fire() -> void:
	var d: Depot = _depot(1)
	var cube: JunkCube = JunkCube.create(BigNum.from_float(1.0), {"contents": {"can": 1}})
	add_child(cube)
	d._finish_intake(cube)
	assert_gt(d._fire._fed, 0.0)


func test_reduced_motion_stays_steady() -> void:
	Settings.reduced_motion = true
	var f: BinFire = _fire(3)
	f.burn()
	assert_false(f.is_processing())
	assert_eq(_of(f, "flare"), 0.0)
	f.power_up()
	assert_eq(_of(f, "power"), 1.0, "lit at once")


func test_powering_up_goes_from_cold_to_lit() -> void:
	var d: Depot = _depot(2)
	d.power_up(0.0)
	assert_eq(_of(d._fire, "power"), 0.0, "cold until it is charged")
	await wait_seconds(BinFire.CHARGE_S + BinFire.KINDLE_S + 0.5)
	assert_almost_eq(_of(d._fire, "power"), 1.0, 0.001)


func test_lumis_beam_shows_and_goes() -> void:
	var lumi := LumiStand.new()
	lumi.model = PatchModel.new()
	lumi.add_child(lumi.model)
	add_child_autofree(lumi)
	lumi.position = Vector3(1.5, 0, -1.3)
	var d: Depot = _depot(1)
	d.patch = lumi
	d.power_up(0.0)
	await wait_seconds(BinFire.CHARGE_S * 0.5)
	assert_not_null(d._fire._beam, "the energy is seen going in")
	assert_not_null(lumi.model._beam_target)
	await wait_seconds(BinFire.CHARGE_S)
	assert_null(d._fire._beam)
	assert_null(lumi.model._beam_target, "the arm is free again")


func test_never_left_cold() -> void:
	var d: Depot = _depot(2)
	d.power_up(5.0)
	var f: BinFire = d._fire
	remove_child(d)
	assert_eq(_of(f, "power"), 1.0, "leaving halfway lights it")
	add_child(d)
	d.power_up(5.0)
	d._build_body(3)  # upgraded again before it was lit
	assert_eq(_of(d._fire, "power"), 1.0)
