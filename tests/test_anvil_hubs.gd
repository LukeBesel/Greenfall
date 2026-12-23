extends GutTest
## [anvil-looks] Anvil's 20 bases: every one builds at stage 1 and stage 5, the ten bases with a
## design of their own (11-20) are not their prefab again, each keeps the yard core clear for the
## player's machines, names its own landmark spot and costs no more than Cinder Gate.

const PREVIEW := preload("res://planet/planets/anvil/site_preview.gd")

var _made: Dictionary = {}


func _hubs() -> Array:
	# By site number, which is the hub_index the game builds with (planet.json lists them in story order).
	var list: Array = (AnvilEnv.planet_entry().get("hubs", []) as Array).duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["site"]) < int(b["site"]))
	return list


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
		"stats": PREVIEW.stats(built, 12.0, SitePrefab.yard_for(SiteBuilders.find("anvil", prefab)).origin)}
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


## [anvil-old] The ground the player builds on (12 m round the yard's middle, which three bases keep
## off the site's origin: yard_frame) and the spot where the landmark is woken, for every base at
## every stage: nothing solid stands on either, and the spot is outside the building ground.
func test_core_and_landmark_spot_are_free_at_every_base_and_stage() -> void:
	var hubs: Array = _hubs()
	for i: int in hubs.size():
		var hub: Dictionary = hubs[i]
		var prefab: String = str(hub["prefab"])
		var core: Vector3 = SitePrefab.yard_for(SiteBuilders.find("anvil", prefab)).origin
		for stage: int in [1, 2, 3, 4, 5]:
			var made: Dictionary = _build(prefab, hub, i, stage)
			var s: Dictionary = made["stats"]
			assert_eq(int(s["core_hits"]), 0, "%s stage %d: something stands in the 12 m core: %s" % [hub["id"], stage, str(s["core_where"])])
			if i == 0:
				continue  # the home base has no landmark to wake
			var lm: Dictionary = made["landmark"]
			assert_true(lm.has("pos"), "%s stage %d: the base places its own landmark spot" % [hub["id"], stage])
			if not lm.has("pos"):
				continue
			var pos: Vector3 = lm["pos"]
			assert_eq(int(made["lm_hits"]), 0, "%s stage %d: something solid stands on the landmark spot" % [hub["id"], stage])
			assert_gt(Vector2(pos.x - core.x, pos.z - core.z).length(), 13.0, "%s: the landmark spot is outside the core" % hub["id"])
			assert_gt((lm["top"] as Vector3).y, 11.5, "%s: the landmark stands tall" % hub["id"])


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
		assert_gt((lm["top"] as Vector3).y, 11.5, id + ": the landmark stands tall (round 2: bolder centrepieces)")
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


## [anvil-old] No base costs more to draw than Cinder Gate restored.
func test_cost_stays_under_cinder_gate() -> void:
	var hubs: Array = _hubs()
	var top: Dictionary = _build(str(hubs[0]["prefab"]), hubs[0], 0, 5)["stats"]
	for i: int in hubs.size():
		var hub: Dictionary = hubs[i]
		for stage: int in [1, 5]:
			var s: Dictionary = _build(str(hub["prefab"]), hub, i, stage)["stats"]
			print("[anvil-hubs] %-16s stage %d tris %6d mm_tris %7d surfaces %3d meshes %3d lights %2d" % [hub["id"], stage, s["tris"], s["mm_tris"], s["surfaces"], s["meshes"], s["lights"]])
			for k: String in ["tris", "surfaces", "lights"]:
				assert_lte(int(s[k]), int(top[k]), "%s stage %d: %s over Cinder Gate's" % [hub["id"], stage, k])


## [anvil-old] Bases 2 to 10 keep their place in the story but each reads as its own: its own paint,
## and the landmark its entry names standing in it.
func test_bases_two_to_seven_have_their_own_paint() -> void:
	var seen: Dictionary = {}
	for id: String in AnvilHubs.IDS:
		var a: String = AnvilHubs.variation(id, {"hub_index": 1, "seed": 5}).accent
		assert_eq(a, AnvilHubs.variation(id, {"hub_index": 4, "seed": 99}).accent, id + " keeps one paint on every map")
		assert_false(seen.has(a), id + ": paint used twice")
		seen[a] = true


func test_ten_designs_build_at_every_stage() -> void:
	var hubs: Array = _hubs()
	for i: int in range(10, 20):
		var hub: Dictionary = hubs[i]
		for stage: int in [2, 3, 4]:
			var built: Dictionary = _build(str(hub["prefab"]), hub, i, stage)
			assert_true(bool(built["ok"]) and int(built["stage"]) == stage, "%s stage %d builds" % [hub["id"], stage])
			assert_eq(int(built["stats"]["core_hits"]), 0, "%s stage %d: the core is clear: %s" % [hub["id"], stage, str(built["stats"]["core_where"])])
			assert_eq(int(built["lm_hits"]), 0, "%s stage %d: the landmark spot is free" % [hub["id"], stage])


## [anvil-bases2] Every house's back yard keeps its way out: no wall or privy stands in the gap
## between the back wall and the side wall (Furnace Row had four yards walled shut; Kiln Street
## and Lantern Court are built from the same row).
func test_back_yards_keep_their_gap() -> void:
	for st: int in [1, 5]:
		var b := KitMesh.Builder.new(7, AnvilKit.FOUNDRY, AnvilKit.kit_state(st))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		AnvilHubs.terrace_row(b, Transform3D.IDENTITY, 6, 6.0, rng, -1)
		var holder := Node3D.new()
		add_child_autofree(holder)
		var mi: MeshInstance3D = AnvilHubs.node(b, holder, "Row", false)
		var f: PackedVector3Array = mi.mesh.get_faces()
		for k: int in 6:
			var cx: float = -18.0 + (k + 0.5) * 6.0
			var hits: int = 0
			for i: int in range(0, f.size(), 3):
				for p: Vector3 in [f[i], f[i + 1], f[i + 2], (f[i] + f[i + 1] + f[i + 2]) / 3.0]:
					# the gap: 0.6 to 2.4 m right of the house's middle, across the back wall's line
					if p.y > 0.3 and p.y < 2.0 and p.x > cx + 0.6 and p.x < cx + 2.4 and p.z < -3.75 - 3.0 and p.z > -3.75 - 5.2:
						hits += 1
			assert_eq(hits, 0, "stage %d house %d: its back yard's gap is open" % [st, k])


## [anvil-bases2] The themed floors (cinder, cobbles, tree pits) are flat: SitePrefab only makes
## walls of meshes 0.9 m tall or more, so a floor must stay under that, and every one of the ten
## designs that has a floor keeps it out of the 12 m core.
func test_floors_are_flat() -> void:
	var hubs: Array = _hubs()
	var found: int = 0
	for i: int in range(10, 20):
		var site_root := Node3D.new()
		add_child_autofree(site_root)
		var built: Node3D = AnvilSites.build(site_root, str(hubs[i]["prefab"]), 5, 1.0, {"hub_index": i, "seed": 4471 + i * 7919, "hub": hubs[i]})
		for nm: String in ["Ballast", "BrickYard", "MillFloor", "GlassFloor", "AshRoad", "TreePits", "Street", "Court"]:
			var mi: MeshInstance3D = built.get_node_or_null(nm) as MeshInstance3D
			if mi == null:
				continue
			found += 1
			var bb: AABB = mi.mesh.get_aabb()
			assert_lt(bb.size.y, 0.9, "%s %s is flat (never a wall)" % [hubs[i]["id"], nm])
			assert_lt(bb.position.y + bb.size.y, 0.3, "%s %s lies on the ground" % [hubs[i]["id"], nm])
		site_root.free()
	assert_gt(found, 6, "the designs have their themed floors")


## [anvil-bases2] Ruined paint and rust wear dark (soot over iron, oxide red), not the kit's pale
## plate: the copies AnvilHubs.node puts on a ruined base.
func test_ruined_paint_is_not_pale() -> void:
	var rusty: ShaderMaterial = AnvilHubs.weathered("rusty", "broken", KitMat.rusty("broken")) as ShaderMaterial
	assert_not_null(rusty)
	var c: Color = rusty.get_shader_parameter("paint_color")
	assert_lt(c.get_luminance(), 0.25, "rust is a dark oxide")
	assert_gt(c.r, c.b * 2.0, "and red")
	assert_lt(float(rusty.get_shader_parameter("rust")), 0.3, "the kit's pale rust texture is held back")
	assert_ne(rusty, KitMat.rusty("broken"), "the kit's own material is left alone")
	assert_eq(float(KitMat.rusty("broken").get_shader_parameter("paint_amount")), 0.0, "the kit's rust is unchanged")
	var paint: ShaderMaterial = AnvilHubs.weathered("paint", "broken", KitMat.paint_vc("broken")) as ShaderMaterial
	assert_lt(float(paint.get_shader_parameter("fade")), 0.3, "ruined paint keeps its colour")
	assert_lt((paint.get_shader_parameter("base_tint") as Color).get_luminance(), 0.4, "and chips to dark iron")
