extends GutTest
## Fast controls for the floor check in the live walk (bash tests/run_finds_ground.sh).
## Check each model too: a perfectly placed origin can still leave its mesh in mid-air.

const Walk := preload("res://tests/support/finds_ground_walk.gd")
const Model := preload("res://tests/support/model_check.gd")

var _field: SphereField
var _pad: Transform3D


func before_all() -> void:
	var grid := SphereGrid.for_hex_size(4, 10.0)
	var terrain := SphereTerrain.new(grid)
	_pad = terrain.site_transform(terrain.reserve_site(0, 48.0))
	_field = SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()))


## Height at the centre of a pad on the side of the globe, measured along its local up.
func _slab(y: float, angle: float, layer: int, size: float = 8.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size, 0.1, size)
	cs.shape = box
	body.add_child(cs)
	add_child_autofree(body)
	var tilt := Basis(Vector3.RIGHT, angle)
	body.global_transform = _pad * Transform3D(tilt, Vector3.UP * y - tilt.y * 0.05)
	return body


func _item(y: float) -> Node3D:
	var n := Node3D.new()
	add_child_autofree(n)
	n.global_transform = _pad.translated_local(Vector3.UP * y)
	return n


func test_an_anchor_on_the_height_field_floats_above_a_sloping_bank() -> void:
	_slab(-0.16, 0.18, PhysLayers.WORLD).add_to_group("ground")
	_slab(0.6, 0.0, PhysLayers.MOUND)
	_slab(0.8, 0.0, PhysLayers.PROP)
	_slab(2.3, 0.0, PhysLayers.WORLD)  # a roof
	var n := _item(0.0)
	EggProps.collider(n, Vector3.ONE, Vector3.UP * 0.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_string_contains(Walk.ground_fault(_field, n), "above")
	assert_true(Walk.ground_fault(_field, _item(2.3)).contains("above"), "the roof cannot be a floor")
	n.global_position = _pad * Vector3(0, -0.16, 0)
	assert_eq(Walk.ground_fault(_field, n), "", "ignores the roof, the junk and its own body")


func test_under_a_deck_is_not_on_it() -> void:
	_slab(0.8, 0.0, PhysLayers.WORLD)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_string_contains(Walk.ground_fault(_field, _item(0.0)), "under")
	assert_eq(Walk.ground_fault(_field, _item(0.8)), "")


func test_a_finds_own_box_is_not_a_ledge_on_a_broad_deck() -> void:
	_slab(0.8, 0.0, PhysLayers.WORLD)
	var n := _item(0.8)
	EggProps.collider(n, Vector3.ONE * 0.5, Vector3.UP * 0.25)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(Walk.ground_fault(_field, n), "", "all deck samples exclude the find")
	_slab(1.3, 0.0, PhysLayers.PROP, 0.6)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_string_contains(Walk.ground_fault(_field, n), "blocked")


func test_water_rejects_the_bed_but_accepts_a_walkable_deck() -> void:
	var n := _item(0.0)
	var cell := _field.hex_at_exact(n.global_position)
	var was: int = _field.hex_water[cell]
	_field.hex_water[cell] = 1
	_slab(0.0, 0.0, PhysLayers.WORLD).add_to_group("ground")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(Walk.ground_fault(_field, n), "in water")
	_slab(0.8, 0.0, PhysLayers.WORLD)
	n.global_position = _pad * Vector3(0, 0.8, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(Walk.ground_fault(_field, n), "")
	_field.hex_water[cell] = was


func test_a_high_drift_is_detected_even_with_a_box_and_a_roof() -> void:
	_slab(0.0, 0.0, PhysLayers.WORLD).add_to_group("ground")
	_slab(5.0, 0.0, PhysLayers.WORLD)
	var n := _item(0.0)
	EggProps.collider(n, Vector3.ONE, Vector3.UP * 0.5)
	var old_planet := PlanetCfg.current
	PlanetCfg.use_planet("rime")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(Walk.ground_fault(_field, n), "", "headroom under a roof")
	# A one-sided drift has no upward ray hit from below, unlike the roof.
	var snow := StaticBody3D.new()
	snow.collision_layer = PhysLayers.WORLD
	var surface := PlaneMesh.new()
	surface.size = Vector2(8.0, 8.0)
	var shape := CollisionShape3D.new()
	shape.shape = surface.create_trimesh_shape()
	snow.add_child(shape)
	add_child_autofree(snow)
	snow.global_transform = _pad.translated_local(Vector3.UP * 2.6)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var fault := Walk.ground_fault(_field, n)
	PlanetCfg.use_planet(old_planet)
	assert_string_contains(fault, "drift")


func test_a_narrow_shelf_is_not_a_deck() -> void:
	_slab(1.35, 0.0, PhysLayers.WORLD, 0.7)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_string_contains(Walk.ground_fault(_field, _item(1.35)), "ledge")


func test_flat_ground_and_a_missing_chunk() -> void:
	var n := _item(0.0)
	await get_tree().physics_frame
	assert_eq(Walk.ground_fault(_field, n), "no floor")
	_slab(0.0, 0.0, PhysLayers.WORLD).add_to_group("ground")
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(Walk.ground_fault(_field, n), "")


func test_every_planets_finds_have_feet_at_their_origin() -> void:
	var planets := Treasures.planets()
	for pid: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		assert_has(planets, pid)
	var seen: Dictionary = {}
	for pid: String in planets:
		var finds: Array = Treasures.all(pid) + Treasures.cds(pid)
		assert_gt(finds.size(), 0, pid)
		for d: Dictionary in finds:
			var label := "%s %s" % [pid, d["id"]]
			assert_false(seen.has(d["id"]), label + " needs a unique collection id")
			seen[d["id"]] = true
			var model := CdFinds.build_cd() if d.has("cd") else TreasureProps.build(str(d["kind"]))
			var box: AABB = Model.measure(model)["box"]
			assert_gt(box.size.y, 0.0, label)
			assert_between(box.position.y, -0.035, 0.025, label)
			model.free()
