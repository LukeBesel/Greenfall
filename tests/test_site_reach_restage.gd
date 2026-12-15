extends GutTest
## [q03] SiteReach.audit is a coroutine (it yields between cells under a play budget). fix_anchors
## runs it on the prefab's content (`only`); a restage while it waits (SitePrefab.set_state /
## set_stage -> build() frees the content) left it flood-filling with a freed node: "Lambda capture
## at index 6 was freed" and "Cannot call method 'is_ancestor_of' on a null value" for every cell
## left (11 000 error lines on one Ochre hub restored by the Q03 probe). It must give up instead,
## as it already does when the prefab itself goes away.


class FakeGlobe:
	extends Node3D
	var grid: SphereGrid
	var terrain: SphereTerrain


func test_an_audit_whose_content_is_rebuilt_mid_way_gives_up() -> void:
	var g := FakeGlobe.new()
	g.grid = SphereGrid.for_hex_size(4, 10.0)
	g.terrain = SphereTerrain.new(g.grid, 7)
	add_child_autofree(g)
	var up: Vector3 = Vector3(0.3, 0.9, 0.2).normalized()
	var p := SitePrefab.new()
	g.add_child(p)
	p.global_transform = Transform3D(SphereGrid.frame(up), g.terrain.ground(up))
	p.set_anchor("rocket_pad", Vector3.ZERO)
	var content := Node3D.new()
	content.name = "Content"
	p.add_child(content)
	p.content = content
	await get_tree().physics_frame
	SiteReach.play_budget(get_tree(), 1)  # yield as often as it can: the first pause comes at once
	var out: Array = [null]
	var run := func() -> void:
		out[0] = await SiteReach.audit(p, g.terrain, content)
	run.call()
	await get_tree().process_frame
	content.free()  # what SitePrefab.build() does to the old content on a restage
	for k: int in 300:
		if out[0] != null:
			break
		await get_tree().process_frame
	SiteReach.play_budget(get_tree(), 0)
	assert_not_null(out[0], "the audit came back within 300 frames")
	assert_true(out[0] is Dictionary and (out[0] as Dictionary).is_empty(), "it gave up (an empty result), not a walk grid built with a freed node")
