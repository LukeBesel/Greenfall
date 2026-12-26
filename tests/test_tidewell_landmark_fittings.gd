extends GutTest
## The hub order, rather than site index, seeds the shared model on a raft.
## Built-in cranes and exhausts use the ship's frame and the hub id instead.
const Fittings := preload("res://planet/sites/hub_landmarks_tidewell.gd")


func test_the_twelve_real_hubs_pick_one_route_each() -> void:
	var planet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/tidewell/planet.json"))
	var raft_count: int = 0
	var native_count: int = 0
	for hub: Dictionary in planet["hubs"]:
		var kind: String = str(hub["landmark"]["kind"])
		var order: int = int(hub["order"])
		var id: String = str(hub["id"])
		var prefab: String = str(hub["prefab"])
		var built: Dictionary = TideSite.LANDMARKS_BUILT.get(prefab, {})
		var fixed := KitMesh.Builder.new()
		var ruin := KitMesh.Builder.new()
		var awake := KitMesh.Builder.new()
		var future := KitMesh.Builder.new()
		Fittings.native_fit(id, Transform3D.IDENTITY, fixed, ruin, awake, future)
		if built.has(kind):
			native_count += 1
			for part: KitMesh.Builder in [fixed, ruin, awake, future]:
				assert_gt(part.tri_count(), 0, id)
				assert_true(part.lights.is_empty(), id)
			assert_false(fixed.surf.has("trim"), id)
			assert_false(ruin.surf.has("trim"), id)
			var extra := KitMesh.Builder.new()
			Fittings.raft(extra, kind, order, "restored")
			assert_eq(extra.tri_count(), 0, id)
		else:
			raft_count += 1
			assert_true(TideSite.LANDMARK_RAFTS.has(prefab), id)
			assert_eq(fixed.tri_count() + ruin.tri_count() + awake.tri_count() + future.tri_count(), 0, id)
			for phase: String in ["broken", "repaired", "restored"]:
				_check_raft(kind, order, phase)
	assert_eq(native_count, 5)
	assert_eq(raft_count, 7)


func _check_raft(kind: String, order: int, phase: String) -> void:
	var label: String = "%s %d %s" % [kind, order, phase]
	var cfg: Dictionary = HubLandmarks.kind_cfg(kind, "tidewell")
	var parts: Array = HubLandmarks._geometry(kind, phase, order, cfg)
	var body: KitMesh.Builder = parts[0]
	var data: HubLandmarks.Data = parts[1]
	# Build the same shell without the maritime fittings, before the LOD pass.
	var plain: Array = HubLandmarks._geometry(kind, phase, order, HubLandmarks.kind_cfg(kind, ""))
	var stock: KitMesh.Builder = plain[0]
	var old: HubLandmarks.Data = plain[1]
	assert_gt(body.tri_count(), stock.tri_count(), label)
	assert_eq(data.top, old.top, label)
	assert_eq(data.kiosk, old.kiosk, label)
	assert_eq(data.solids, old.solids, label)
	assert_eq(body.lights, stock.lights, label)
	assert_eq(data.spin_at, old.spin_at, label)
	assert_eq(data.spin_axis, old.spin_axis, label)
	assert_eq(data.spin_speed, old.spin_speed, label)
	assert_not_null(data.spin_mesh, label)
	if data.spin_mesh != null:
		assert_eq(data.spin_mesh, old.spin_mesh, label)
		assert_lt(body.tri_count() * 3 + data.spin_mesh.get_faces().size(), 50000 * 3, label)
		assert_lte(body.surface_count() + data.spin_mesh.get_surface_count(), 14, label)


func test_warming_one_planet_never_aliases_another() -> void:
	HubLandmarks.warm("lighthouse", "repaired", 6, "tidewell")
	var other := HubLandmarks.data_for("lighthouse", "repaired", 6, "verdance")
	var bell := HubLandmarks.data_for("lighthouse", "repaired", 6, "tidewell")
	assert_ne(bell.mesh, other.mesh)
	assert_gt(bell.tris, other.tris)
	assert_eq(other, HubLandmarks.data_for("lighthouse", "repaired", 6, "verdance"))
	assert_eq(bell, HubLandmarks.data_for("lighthouse", "repaired", 6, "tidewell"))
