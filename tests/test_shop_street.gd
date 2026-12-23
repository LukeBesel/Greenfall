extends GutTest
## The Quay shop standing in a town's street (planet/shop_bay.gd): in the facade batches, with a way in.

var city: CityView
var layout: CityLayout


func before_all() -> void:
	layout = CityLayout.new(4471, 108.0)


func _build() -> void:
	city = CityView.new()
	city.skyline = false
	city.flush_walks = true
	add_child_autofree(city)
	await city.build(layout, StandardMaterial3D.new())
	await wait_physics_frames(3)


func _shops() -> Array:
	var out: Array = []
	for bd: Dictionary in layout.all_buildings():
		if ShopBay.houses(layout).has(bd["rect"]):
			out.append(bd)
	return out


func _batch(state: String) -> CityView.FacadeBatch:
	return city._facades["%s|%s" % [ShopBay.KIT, state]]


func test_every_town_gets_one_or_two_shops_in_whole_houses() -> void:
	for sd: int in 40:
		var l := CityLayout.new(4471 + sd * 7919, 108.0)
		var with: Dictionary = ShopBay.houses(l)
		assert_between(with.size(), 0, ShopBay.MOST)
		for bd: Dictionary in l.all_buildings():
			if with.has(bd["rect"]):
				assert_false(bd["ruined"])
				assert_eq(bd["style"] == "factory", false)
				assert_gt(int(bd["bays"]), ShopBay.DOOR_BAY + 1)
	assert_gt(_shops().size(), 0, "the start town has one")


func test_the_shops_are_one_batch_of_two_draws_and_grow_over_when_the_block_is_clean() -> void:
	await _build()
	var broken := _batch("Ruined")
	var clean := _batch("Overgrown")
	assert_eq(broken.mesh.visible_instance_count, _shops().size())
	assert_eq(clean.mesh.visible_instance_count, 0)
	assert_eq(broken.mesh.mesh.get_surface_count(), 2)
	var done: Dictionary = {}
	for s: Dictionary in broken.slots:
		done[s["block"]] = true
	broken.refresh(done)
	clean.refresh(done)
	assert_eq(broken.mesh.visible_instance_count, 0)
	assert_eq(clean.mesh.visible_instance_count, _shops().size())


## Same random draws: every other wall piece stays where it was.
func test_the_rest_of_the_street_does_not_change() -> void:
	await _build()
	var with: Dictionary = _pieces()
	DevHooks.args["no-shops"] = ""
	await _build()
	DevHooks.args.erase("no-shops")
	var without: Dictionary = _pieces()
	var gone: int = 0
	var fresh: int = 0
	for k: String in without:
		gone += int(not with.has(k))
	for k: String in with:
		fresh += int(not without.has(k))
	gut.p("[shop] pieces %d before, %d now: %d taken out, %d new" % [without.size(), with.size(), gone, fresh])
	assert_between(gone, 4 * _shops().size(), 11 * _shops().size(), "only what stood in the shop's four bays")
	assert_eq(fresh, 3 * _shops().size(), "the shop, and the kit wall and door at the back of its room")


func _pieces() -> Dictionary:
	var out: Dictionary = {}
	for n: Node in city.get_children():
		if n is MultiMeshInstance3D and n.has_meta("inst_xf"):
			for xf: Transform3D in n.get_meta("inst_xf"):
				out["%s %s %s" % [(n as MultiMeshInstance3D).multimesh.mesh.get_aabb(), xf.origin.snappedf(0.01), xf.basis.z.round()]] = true
	return out


## Lumi's body (0.50 m radius, 0.95 m high) from the pavement into the room and out again.
func test_lumi_walks_in_and_out_without_catching() -> void:
	await _build()
	for bd: Dictionary in _shops():
		var frame: Array = BuildingDetail.facade_frame(bd["rect"], bd["face"])
		var x := Vector3((frame[1] as Vector2).x, 0, (frame[1] as Vector2).y)
		var z := Vector3((bd["face"] as Vector2).x, 0, (bd["face"] as Vector2).y)
		var way: Vector2 = ShopBay.door(bd)
		for aside: float in [-0.2, 0.0, 0.2]:
			var out_ := Vector3(way.x, 0.725, way.y) + x * aside + z * 2.4
			assert_almost_eq(_walk(out_, -z, 4.9), 4.9, 0.02, "in, %.1f m aside" % aside)
			assert_almost_eq(_walk(out_ - z * 4.9, z, 4.9), 4.9, 0.02, "and out")
		assert_lt(_walk(Vector3(way.x, 0.725, way.y) + z * 2.4, -z, 9.0), 5.4, "the back wall stops")
		assert_lt(_walk(Vector3(way.x, 0.725, way.y) + x * 3.2 + z * 2.4, -z, 9.0), 2.45, "the shop window stops")
		assert_lt(_walk(Vector3(way.x, 0.725, way.y) - x * 3.0 + z * 2.4, -z, 9.0), 2.45, "and so does the next house bay")


func _walk(from: Vector3, dir: Vector3, dist: float) -> float:
	var body := CylinderShape3D.new()
	body.radius = 0.5
	body.height = 0.95
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = dir * dist
	q.margin = 0.0
	return city.get_world_3d().direct_space_state.cast_motion(q)[0] * dist


func test_nothing_is_put_down_in_the_doorway() -> void:
	var doors: Array = ShopBay.doors(layout)
	assert_eq(doors.size(), _shops().size())
	for d: Array in doors:
		var at := Vector3((d[0] as Vector2).x, 0.1, (d[0] as Vector2).y)
		var along := Vector3((d[1] as Vector2).x, 0, (d[1] as Vector2).y)
		for s: float in [-1.4, -0.1, 0.0, 0.7]:
			assert_almost_eq((ShopBay.clear_of(doors, at + along * s) - at).length(), 1.5, 0.001)
		assert_eq(ShopBay.clear_of(doors, at + along * 2.0), at + along * 2.0)
		for s: float in [-2.0, 0.0, 1.4]:
			var sign_: Vector3 = ShopBay.sign_at(doors, at + along * s)
			assert_almost_eq((sign_ - at).dot(along), -2.93, 0.001, "over the bay beside it")
		assert_eq(ShopBay.sign_at(doors, at + along * 4.0), at + along * 4.0)


func test_the_room_has_no_flickering_faces() -> void:
	var g := BuildingDetail.Geo.new()
	ShopBay.room(g, Transform3D.IDENTITY, BuildingDetail.T_CONCRETE)
	assert_lt(g.tri_count(), 130)
	assert_eq(CoplanarAudit.audit(g.v)["pairs"], 0)


func test_the_shop_brings_no_new_shader() -> void:
	var had: Array = Economy.read_json("res://data/shader_preheat.json")["materials"].map(_plain)
	var kit: Dictionary = await ShopBay.load_kit()
	for state: String in ShopBay.STATES:
		for s: int in 2:
			var m: Material = (kit[state] as Mesh).surface_get_material(s)
			assert_true(had.has(_plain(ShaderPreheat.settings_of(m))), "%s %d: %s" % [state, s, ShaderPreheat.settings_of(m)])


func _plain(d: Dictionary) -> String:
	var keys := d.keys()
	keys.sort()
	return str(keys.map(func(k: Variant) -> String: return "%s=%d" % [k, int(d[k])]))
