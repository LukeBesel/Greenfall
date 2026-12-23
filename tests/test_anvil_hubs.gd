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
	var out: Dictionary = {"ok": built != null, "children": built.get_child_count(), "stage": int(built.get_meta("stage")),
		"look": str(built.get_meta("look", "")), "landmark": built.get_meta("landmark", {}), "names": names,
		"stats": PREVIEW.stats(built)}
	site_root.free()
	_made[key] = out
	return out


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
