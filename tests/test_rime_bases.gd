extends GutTest
## [rime-bases] The seven Rime bases that used to repeat another base's prefab: each hub id gets
## its own site, with the standard yard, and marks the landmark its data names.


func test_each_once_repeated_hub_gets_its_own_site() -> void:
	var seen: Dictionary = {}
	for hub_id: String in RimeBases.BY_HUB:
		var pair: Array = RimeBases.BY_HUB[hub_id]
		var got: String = RimeBases.resolve(str(pair[0]), {"id": hub_id})
		assert_eq(got, str(pair[1]), hub_id)
		assert_true(RimeHubSite.SITES.has(got), "%s is a site" % got)
		assert_true(RimeBases.FLATS.has(got), "%s has flattened ground" % got)
		assert_false(seen.has(got), "%s is used once" % got)
		seen[got] = true
	assert_eq(seen.size(), 7)
	assert_eq(RimeBases.resolve("hub_melt", {"id": "melt_works"}), "hub_melt", "the first base keeps its prefab")
	assert_eq(RimeBases.resolve("hub_coldstore", {"id": "cold_store"}), "hub_coldstore", "data that names the new prefab is left alone")


func test_the_new_sites_keep_the_yard_and_mark_the_named_landmark() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	for hub_id: String in RimeBases.BY_HUB:
		var pair: Array = RimeBases.BY_HUB[hub_id]
		var s: RimeHubSite = RimeHubSite.place(str(pair[0]), root, 0, 0.0, {"hub": {"id": hub_id, "variant": 1, "landmark": {"kind": "lighthouse"}}})
		assert_eq(s.site_id, str(pair[1]))
		var an: Dictionary = s.anchors()
		for nm: String in ["rocket_pad", "bench", "locker", "depot", "bot_bay", "door"]:
			assert_true(an.has(nm), "%s: %s" % [hub_id, nm])
		assert_gt((an["bench"][0] as Vector3).x, 0.0, "%s: the mirrored yard (bench east)" % hub_id)
		var lm: Dictionary = s.landmark_info()
		assert_eq(str(lm.get("kind", "")), "lighthouse", "%s: the landmark kind the data names" % hub_id)
		assert_gt((lm["top"] as Vector3).y, (lm["pos"] as Vector3).y + 8.0, "%s: the landmark stands tall" % hub_id)
		for nm: String in an:
			var p: Vector3 = an[nm][0]
			assert_lt(absf(s.ground_y(p.x, p.z)), 0.8, "%s: %s on the flat yard" % [hub_id, nm])
		s.free()
