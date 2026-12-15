extends GutTest
## [todo-qa] Robots' building circles on the prefab planets (robots/sphere/sphere_obstacles.gd).
## A base's batched trimesh (pad dressing and a hut in one mesh) is cut at robot height instead of
## boxed: boxed, its circles tiled the whole pad and idle Haul Bugs stood "inside" it at Tidewell,
## Rime and Anvil bases. A base's own terrain (group "ground", Rime's drifts) is no wall at all.

var surface: SphereSurface
var yard: SitePrefab


func before_each() -> void:
	var grid := SphereGrid.for_freq(32, 10.0)
	surface = SphereSurface.new(grid.radius_m)
	yard = SitePrefab.new()
	add_child_autofree(yard)
	var up := grid.centers[100]
	yard.global_transform = Transform3D(SphereGrid.frame(up), surface.ground(up))


## A 20 m flat slab 0.2 m thick with a 3 m hut on one corner, one mesh (as a kit batches them).
func _batched_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slab := BoxMesh.new()
	slab.size = Vector3(20, 0.2, 20)
	st.append_from(slab, 0, Transform3D(Basis(), Vector3(0, 0.1, 0)))
	var hut := BoxMesh.new()
	hut.size = Vector3(3, 3, 3)
	st.append_from(hut, 0, Transform3D(Basis(), Vector3(7, 1.5, 7)))
	return st.commit()


func _body(shape: Shape3D, ground: bool = false) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	if ground:
		b.add_to_group("ground")
	yard.add_child(b)
	return b


func _inside(walls: Array, x: float, z: float) -> bool:
	var d: Vector3 = surface.up_at(yard.to_global(Vector3(x, 0, z)))
	for ob: Array in walls:
		if d.angle_to(ob[0]) * surface.radius < float(ob[1]):
			return true
	return false


func test_batched_trimesh_is_cut_not_boxed() -> void:
	yard.planet_id = "anvil"
	_body(_batched_mesh().create_trimesh_shape())
	var walls := SphereObstacles.circles(yard, surface)
	assert_false(walls.is_empty(), "the hut still blocks")
	assert_true(_inside(walls, 5.6, 7.0), "the hut's wall is a wall")
	assert_false(_inside(walls, 0.0, 0.0), "the open pad in the middle is free")
	assert_false(_inside(walls, -6.0, -4.0), "the far side of the pad is free")


func test_verdance_keeps_its_boxes() -> void:
	yard.planet_id = "verdance"
	_body(_batched_mesh().create_trimesh_shape())
	var walls := SphereObstacles.circles(yard, surface)
	assert_true(_inside(walls, 0.0, 0.0), "Verdance's own sites are unchanged (they bring their own boxes)")


func test_ground_shell_is_no_wall() -> void:
	yard.planet_id = "rime"
	var drift := BoxMesh.new()
	drift.size = Vector3(40, 4, 40)
	_body(drift.create_trimesh_shape(), true)
	assert_eq(SphereObstacles.circles(yard, surface).size(), 0, "robots drive over a base's own terrain")
