extends GutTest
## [todo-qa] GF-060: a buried part laid before a hub's solids stood (Ochre's ground plate) moves
## to open ground once they do (SphereField.reseat_parts); parts in the open stay put.

var _grid: SphereGrid
var _terrain: SphereTerrain


func before_all() -> void:
	_grid = SphereGrid.for_hex_size(7, 10.0)
	_terrain = SphereTerrain.new(_grid, 4471)


func _solid_over(at: Vector3) -> StaticBody3D:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var sb := StaticBody3D.new()
	sb.collision_layer = PhysLayers.SOLID
	holder.add_child(sb)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 1.5, 4.0)  # a slab standing on the part, like a base's ground plate
	cs.shape = box
	sb.add_child(cs)
	var up: Vector3 = at.normalized()
	sb.global_transform = Transform3D(SphereGrid.frame(up), at + up * 0.75)
	return sb


func test_a_part_under_a_solid_moves_out_and_the_rest_stay() -> void:
	var f := SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)
	var start: int = _grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	var cs: PackedInt32Array = _grid.cells_around(start, 6)
	for c: int in cs:
		f.materialize(c)
	assert_gt(f.part_pos.size(), 1, "the patch holds parts")
	var buried: Vector3 = f.part_pos[0]
	var others: PackedVector3Array = f.part_pos.slice(1)
	var sb := _solid_over(buried)
	for k: int in 3:
		await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = sb.get_world_3d().direct_space_state
	var t: TargetReach = TargetReach.for_field(f, space)
	# Parts that happen to lie under the slab too move with the first; everything else stays.
	var under: int = 0
	for i: int in f.part_pos.size():
		under += 1 if t.why(f.part_pos[i]) == "solid" else 0
	assert_eq(t.why(buried), "solid", "the slab stands on the first part")
	assert_eq(f.reseat_parts(Array(cs), space), under)
	assert_ne(f.part_pos[0], buried, "it moved")
	assert_eq(t.why(f.part_pos[0]), "", "to open ground")
	assert_lt(f.part_pos[0].distance_to(buried), 8.0, "close by, just off the slab")
	for i: int in others.size():
		if t.why(others[i]) == "":
			assert_eq(f.part_pos[i + 1], others[i], "a part in the open stays where it lay")
	assert_eq(f.reseat_parts(Array(cs), space), 0, "a second pass moves nothing")


func test_a_found_part_is_left_alone() -> void:
	var f := SphereField.new(_grid, _terrain, SphereCells.new(_grid.cell_count()), 4471)
	var start: int = _grid.cell_at(Vector3(-0.5, 0.4, 0.7).normalized())
	var cs: PackedInt32Array = _grid.cells_around(start, 6)
	for c: int in cs:
		f.materialize(c)
	assert_gt(f.part_pos.size(), 0)
	var at: Vector3 = f.part_pos[0]
	f.part_found[0] = 1
	var sb := _solid_over(at)
	for k: int in 3:
		await get_tree().physics_frame
	f.reseat_parts(Array(cs), sb.get_world_3d().direct_space_state)
	assert_eq(f.part_pos[0], at)
