extends GutTest
## [anvil-looks] Anvil's 20 bases: every one builds at stage 1 and stage 5, the ten bases with a
## design of their own (11-20) are not their prefab again, each keeps the yard core clear for the
## player's machines, names its own landmark spot and stays in line with the older hubs' cost.

const PREVIEW := preload("res://planet/planets/anvil/site_preview.gd")

var _made: Dictionary = {}


func _hubs() -> Array:
	return AnvilEnv.planet_entry().get("hubs", [])


## Builds one base and keeps what the tests read from it (the site itself is freed at once).
func _build(prefab: String, hub: Dictionary, index: int, stage: int) -> Dictionary:
	var key: String = "%s:%s:%d:%d" % [prefab, hub.get("id", ""), index, stage]
	if _made.has(key):
		return _made[key]
	var site_root := Node3D.new()
	add_child(site_root)
	var opts: Dictionary = {"hub_index": index, "seed": 4471 + index * 7919, "hub": hub}
	var built: Node3D = AnvilSites.build(site_root, prefab, stage, 1.0 if stage >= 4 else 0.0, opts)
	var names: Array = []
	for c: Node in built.get_children():
		if c is MeshInstance3D:
			names.append(String(c.name))
	names.sort()
	var lm_hits: int = 0
	if built.has_meta("landmark"):
		lm_hits = _solid_near(built, (built.get_meta("landmark") as Dictionary)["pos"], 1.4)
	var out: Dictionary = {"lm_hits": lm_hits, "ok": built != null, "children": built.get_child_count(), "stage": int(built.get_meta("stage")),
		"look": str(built.get_meta("look", "")), "landmark": built.get_meta("landmark", {}), "names": names,
		"stats": PREVIEW.stats(built)}
	site_root.free()
	_made[key] = out
	return out


## Corners and centres of collidable triangles (SitePrefab's rule: meshes 0.9 m tall or more, not
## the ground) standing 0.45 to 2.5 m up within r of a site-local spot: 0 means Lumi can stand there.
func _solid_near(built: Node3D, spot: Vector3, r: float) -> int:
	var hits: int = 0
	var inv: Transform3D = built.global_transform.affine_inverse()
	for n: Node in built.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.visible or mi.mesh.get_aabb().size.y < 0.9 or mi.has_meta("no_collide") or String(mi.name) == "Ground":
			continue
		var xf: Transform3D = inv * mi.global_transform
		var f: PackedVector3Array = mi.mesh.get_faces()
		for k: int in range(0, f.size(), 3):
			for p: Vector3 in [xf * f[k], xf * f[k + 1], xf * f[k + 2], xf * ((f[k] + f[k + 1] + f[k + 2]) / 3.0)]:
				if p.y > 0.45 and p.y < 2.5 and Vector2(p.x - spot.x, p.z - spot.z).length() < r:
					hits += 1
	return hits


func test_every_base_builds_ruined_and_restored() -> void:
	var hubs: Array = _hubs()
	assert_eq(hubs.size(), 20, "Anvil has 20 bases")
	for i: int in hubs.size():
		var hub: Dictionary = hubs[i]
		for stage: int in [1, 5]:
			var built: Dictionary = _build(str(hub["prefab"]), hub, i, stage)
			assert_true(bool(built["ok"]), "%s stage %d" % [hub["id"], stage])
			assert_gt(int(built["children"]), 6, "%s stage %d has content" % [hub["id"], stage])
			assert_eq(int(built["stage"]), stage)


func test_core_is_clear_everywhere() -> void:
	var hubs: Array = _hubs()
	for i: int in hubs.size():
		var hub: Dictionary = hubs[i]
		if str(hub["prefab"]) in ["foundry_tower", "lava_forge", "ruined_smelter"]:
			continue  # the landmark sites keep their yard off-centre (yard_frame)
		for stage: int in [1, 5]:
			var s: Dictionary = _build(str(hub["prefab"]), hub, i, stage)["stats"]
			assert_eq(int(s["core_hits"]), 0, "%s stage %d: something stands in the 12 m core: %s" % [hub["id"], stage, str(s["core_where"])])


func test_ten_extra_bases_have_their_own_design() -> void:
	var hubs: Array = _hubs()
	var seen: Dictionary = {}
	for i: int in range(10, 20):
		var hub: Dictionary = hubs[i]
		var id: String = str(hub["id"])
		assert_true(AnvilHubs.LOOKS.has(id), id + " has a design of its own")
		assert_eq(AnvilHubs.look_id(str(hub["prefab"]), {"hub": hub}), id)
		var own: Dictionary = _build(str(hub["prefab"]), hub, i, 5)
		assert_eq(str(own["look"]), id)
		# The prefab as bases 1-10 build it (no hub entry): its named pieces must differ.
		var plain: Dictionary = _build(str(hub["prefab"]), {}, i, 5)
		assert_ne(own["names"], plain["names"], id + " is built from other pieces than " + str(hub["prefab"]))
		assert_true(not (own["landmark"] as Dictionary).is_empty(), id + " places its landmark")
		var lm: Dictionary = own["landmark"]
		var pos: Vector3 = lm["pos"]
		assert_gt(Vector2(pos.x, pos.z).length(), 13.0, id + ": the landmark spot is outside the core")
		assert_gt((lm["top"] as Vector3).y, 7.0, id + ": the landmark stands tall")
		for stage: int in [1, 5]:
			assert_eq(int(_build(str(hub["prefab"]), hub, i, stage)["lm_hits"]), 0, "%s stage %d: something solid stands on the landmark spot" % [id, stage])
		var look: Dictionary = AnvilHubs.LOOKS[id]
		assert_false(seen.has(look["landmark"]), id + ": landmark name used twice")
		seen[look["landmark"]] = true
		assert_false(seen.has(look["accent"]), id + ": accent used twice")
		seen[look["accent"]] = true
	# No two of the ten share their named pieces either.
	var sets: Dictionary = {}
	for i: int in range(10, 20):
		var key: String = str(_build(str(hubs[i]["prefab"]), hubs[i], i, 5)["names"])
		assert_false(sets.has(key), "%s reads like %s" % [hubs[i]["id"], sets.get(key, "")])
		sets[key] = hubs[i]["id"]


func test_bases_one_to_ten_are_unchanged() -> void:
	var hubs: Array = _hubs()
	for i: int in 10:
		assert_eq(AnvilHubs.look_id(str(hubs[i]["prefab"]), {"hub": hubs[i]}), "", str(hubs[i]["id"]) + " keeps its prefab")


func test_cost_stays_in_line() -> void:
	var hubs: Array = _hubs()
	var worst_old: Dictionary = {"tris": 0, "surfaces": 0, "lights": 0}
	var rows: Array = []
	for i: int in hubs.size():
		var hub: Dictionary = hubs[i]
		for stage: int in [1, 5]:
			var s: Dictionary = _build(str(hub["prefab"]), hub, i, stage)["stats"]
			rows.append("[anvil-hubs] %-16s stage %d tris %6d mm_tris %7d surfaces %3d meshes %3d lights %2d" % [hub["id"], stage, s["tris"], s["mm_tris"], s["surfaces"], s["meshes"], s["lights"]])
			if i < 10:
				for k: String in worst_old:
					worst_old[k] = maxi(int(worst_old[k]), int(s[k]))
			else:
				for k: String in worst_old:
					assert_lte(int(s[k]), int(worst_old[k]), "%s stage %d: %s over the heaviest older base" % [hub["id"], stage, k])
	for row: String in rows:
		print(row)


func test_ten_designs_build_at_every_stage() -> void:
	var hubs: Array = _hubs()
	for i: int in range(10, 20):
		var hub: Dictionary = hubs[i]
		for stage: int in [2, 3, 4]:
			var built: Dictionary = _build(str(hub["prefab"]), hub, i, stage)
			assert_true(bool(built["ok"]) and int(built["stage"]) == stage, "%s stage %d builds" % [hub["id"], stage])
			assert_eq(int(built["stats"]["core_hits"]), 0, "%s stage %d: the core is clear: %s" % [hub["id"], stage, str(built["stats"]["core_where"])])
			assert_eq(int(built["lm_hits"]), 0, "%s stage %d: the landmark spot is free" % [hub["id"], stage])
