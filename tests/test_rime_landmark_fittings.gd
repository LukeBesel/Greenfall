extends GutTest
## The last seven sites still name earlier prefabs in planet.json. Exercise
## the same resolution as RimeHubSite.place, without building 16 whole yards.
const Fittings := preload("res://planet/sites/hub_landmarks_rime.gd")


func test_every_named_landmark_dresses_all_phases_without_moving_the_wake() -> void:
	var planet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/rime/planet.json"))
	var seen: Dictionary = {}
	for hub: Dictionary in planet["hubs"]:
		var site := RimeHubSite.new()
		site.hub = hub
		site.site_id = RimeBases.resolve(str(hub["prefab"]), hub)
		site.variant = int(hub["variant"])
		site.pad_r = 32.0  # level test pad
		site.mark_landmark(str(hub["landmark"]["kind"]), Vector3(12, 0, -8), 14.0, 3.0)
		var before: Dictionary = site.landmark_info().duplicate(true)
		assert_false(seen.has(site.site_id), site.site_id)
		seen[site.site_id] = true
		var fixed := TideProps.builder(site, "always")
		var frozen := TideProps.builder(site, "ruin")
		var awake := TideProps.builder(site, "green")
		var future := TideProps.builder(site, "future")
		var sequence: int = site._rng.state
		Fittings.dress(site, fixed, frozen, awake, future)
		assert_eq(site.landmark_info(), before, site.site_id)
		assert_eq(site._rng.state, sequence, site.site_id)
		assert_eq(site.get_child_count(), 0, site.site_id)
		for part: KitMesh.Builder in [fixed, frozen, awake, future]:
			assert_gt(part.surface_count(), 0, site.site_id)
			assert_true(part.lights.is_empty(), site.site_id)
		assert_false(fixed.surf.has("trim"), site.site_id)
		assert_false(frozen.surf.has("trim"), site.site_id)
		site.free()
	assert_eq(seen.size(), 16)


func test_unnamed_anchor_is_left_alone() -> void:
	var site := RimeHubSite.new()
	site.site_id = "hub_camp"
	var empty := KitMesh.Builder.new()
	Fittings.dress(site, empty, empty, empty, empty)
	assert_eq(empty.surface_count(), 0)
	assert_true(site.landmark_info().is_empty())
	site.free()
