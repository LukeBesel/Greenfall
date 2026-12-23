extends GutTest
## The glass quarry's splinters and cut blocks share one mesh. A block with an index list once made
## the batch drop every splinter, and nothing complained.


func test_splinters_and_blocks_both_reach_the_shared_mesh() -> void:
	var shard: Mesh = AnvilHubs.shard_mesh(0)
	var block: Mesh = AnvilProps.bevel_box(Vector3(2.0, 1.8, 2.1))
	var mat := StandardMaterial3D.new()
	var batch := PropBatch.Batch.new()
	batch.add(shard, Transform3D(Basis(), Vector3(10, 0, 0)), mat)
	batch.add(block, Transform3D(Basis(), Vector3(-10, 0, 0)), mat)
	batch.add(shard, Transform3D(Basis(), Vector3(20, 0, 0)), mat)
	var root := Node3D.new()
	add_child_autofree(root)
	batch.flush(root)
	var mesh: Mesh = (root.get_child(0) as MeshInstance3D).mesh
	assert_eq(mesh.get_faces().size(), shard.get_faces().size() * 2 + block.get_faces().size())
	assert_gt(mesh.get_aabb().end.x, 19.0, "the last splinter is there")
