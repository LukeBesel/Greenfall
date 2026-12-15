extends GutTest
## [todo-qa] A prefab without bodies of its own gets one SiteBody beside its Content
## (SitePrefab.collision_for). fix_anchors audits the Content alone, so it used to miss that body
## and leave the pod door inside Ochre's Fallen Wheel wreck and the landing spot inside the
## Truck Stop's truck (--site-reach on Ochre: hubs 1 and 5 cut off).

var site: SitePrefab
var terrain: SphereTerrain


func _wreck(holder: Node3D, _stage: int, _restoration: float) -> void:
	var r: float = maxf(site.clear_core_m, 9.0)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(4.0, 3.0, 0.6)  # a thin slab: a trimesh only collides at its faces
	mi.mesh = box
	mi.position = Vector3(0, 1.5, r * 0.7)  # over the default door anchor
	holder.add_child(mi)


func before_each() -> void:
	var grid := SphereGrid.new()
	grid.radius_m = 1840.0
	terrain = SphereTerrain.new(grid)
	terrain.set_noise(0.0, 1.0, 0.0, 1.0)
	site = SitePrefab.new()
	site.planet_id = "ochre"
	site.builder = _wreck
	site.position = Vector3.UP * terrain.R
	add_child_autofree(site)
	await site.build()
	for k: int in 3:
		await get_tree().physics_frame


func test_the_site_body_is_beside_the_content() -> void:
	assert_not_null(site.body)
	assert_false(site.content.is_ancestor_of(site.body), "the case this test is about")


func _blocked_near(door: Vector3, only: Node) -> int:
	# A trimesh body only collides where a face crosses Lumi's box: sample across the slab.
	var n: int = 0
	for dz: float in [-0.5, -0.3, 0.0, 0.3, 0.5]:
		if not SiteReach.free_at(site, terrain, door + Vector3(0, 0, dz), only):
			n += 1
	return n


func test_content_audit_counts_the_site_body() -> void:
	var door: Vector3 = site.anchor_local("door").origin
	assert_gt(_blocked_near(door, null), 0, "the whole-site check sees the wreck")
	assert_eq(_blocked_near(door, site.content), _blocked_near(door, null), "and so does a check of the content alone")


func test_fix_anchors_moves_the_door_out_of_the_wreck() -> void:
	var before: Vector3 = site.anchor_local("door").origin
	var moved := await SiteReach.fix_anchors(site, terrain)
	assert_has(moved, "door")
	assert_ne(site.anchor_local("door").origin, before)
	var r: Dictionary = await SiteReach.audit(site, terrain)
	assert_true(bool((r["anchors"] as Dictionary).get("door", false)), "door reachable after the fix")
	assert_eq((r["cut"] as Array).size(), 0)
