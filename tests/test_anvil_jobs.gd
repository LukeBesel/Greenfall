extends GutTest
## The work only one of Anvil's bases has: chain step "job" (planet/planets/anvil/foundry_jobs.gd
## on Tidewell's island_jobs.gd). The bases themselves are walked by tools/tw_jobs_preview.gd.

const FoundryJobs := preload("res://planet/planets/anvil/foundry_jobs.gd")
const Props := preload("res://planet/planets/anvil/foundry_job_props.gd")
const JOBS: Dictionary = {3: "chairs", 4: "clocks", 5: "turf", 6: "valves", 7: "moorings", 8: "buckets", 9: "funnels", 10: "bricks", 11: "points", 12: "wheels", 13: "pots", 14: "orchard", 15: "beams", 16: "stands", 17: "logbooks", 18: "lanterns", 19: "gates"}


static func _jobs() -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in HubPlan.entries("anvil"):
		for step: Dictionary in HubPlan.chain("anvil", int(e["site"])):
			if step["do"] == "job":
				out[int(e["order"])] = step
	return out


func test_these_bases_each_have_a_job_of_their_own() -> void:
	var found: Dictionary = {}
	for order: int in _jobs():
		found[order] = str(_jobs()[order]["id"])
	assert_eq(found, JOBS)


## A player meets these three early on, so each is short and none asks for the same doing as the next.
func test_the_early_jobs_are_short_and_differ() -> void:
	var ways: Dictionary = {}
	for e: Dictionary in HubPlan.entries("anvil"):
		if int(e["order"]) not in [5, 6, 7]:
			continue
		var steps: Array = HubPlan.chain("anvil", int(e["site"]))
		var step: Dictionary = steps[-2]
		assert_eq(step["do"], "job", "the last work before the wake")
		assert_between(int(step["count"]), 4, 7, str(step["id"]))
		ways[[step.get("carry", ""), step.get("clear", false), step.get("in_order", false)]] = true
	assert_eq(ways.size(), 3)


func test_every_job_has_the_lines_its_card_and_keys_need() -> void:
	for step: Dictionary in _jobs().values():
		var id: String = step["id"]
		assert_ne(str(step["text"]) % [1, 2], str(step["text"]), id + " counts on the card")
		assert_true(str(step.get("prompt", "")) != "" and str(step.get("done", "")) != "", id)
		if step.get("clear", false):
			assert_ne(str(step.get("clear_text", "")), "", id + " says why a hex is cleared")
		if step.has("carry"):
			var key: String = "carry_text" if step["carry"] == "bring" else "fetch_text"
			assert_ne(str(step[key]) % [1, 2], str(step[key]), id)
			assert_ne(str(step.get("take_prompt", "")), "", id)


func test_every_spot_looks_different_once_its_work_is_done() -> void:
	for id: String in JOBS.values():
		for index: int in 3:
			var before: Node3D = Props.spot(id, index, false)
			var after: Node3D = Props.spot(id, index, true)
			assert_gt(before.get_child_count(), 0, id)
			assert_gt(after.get_child_count(), 0, id)
			assert_ne(_bytes(before), _bytes(after), "%s %d changes" % [id, index])
			before.free()
			after.free()


func test_what_is_carried_has_a_look_and_a_place_to_go() -> void:
	for id: String in ["chairs", "logbooks", "orchard", "buckets", "beams", "turf"]:
		for made: Node3D in [Props.dock(id, 0), Props.dock(id, 6), Props.load_of(id, 1), Props.load_of(id, 3)]:
			assert_gt(made.get_child_count(), 0, id)
			made.free()


func test_the_first_two_jobs_are_short_and_ask_for_different_things() -> void:
	var chairs: Dictionary = _jobs()[3]
	var clocks: Dictionary = _jobs()[4]
	assert_eq([str(chairs.get("carry", "")), chairs.has("in_order"), str(clocks.get("carry", "")), clocks.get("in_order", false)], ["bring", false, "", true])
	for order: int in [3, 4]:
		var chain: Array = HubPlan.chain("anvil", order - 1)
		assert_eq(str(chain[-2]["do"]), "job", "the last step before the landmark wakes")
		assert_between(int(_jobs()[order]["count"]), 4, 6)
		assert_false(_jobs()[order].has("clear"), "nothing to clear first")


func test_the_canteen_table_fills_chair_by_chair() -> void:
	assert_eq(int(_jobs()[3]["count"]), Props.Row.PLACES.size(), "a place for every chair")
	var seen: Dictionary = {}
	for brought: int in 6:
		var made: Node3D = Props.dock("chairs", brought)
		seen[_bytes(made)] = true
		made.free()
	assert_eq(seen.size(), 6)


func test_the_stopped_clocks_disagree() -> void:
	var seen: Dictionary = {}
	for index: int in 4:
		var made: Node3D = Props.spot("clocks", index, false)
		seen[_bytes(made)] = true
		made.free()
	assert_eq(seen.size(), 4)


## Slagback's grass lay behind its quarry wall: the wall turns with the base, the pad does not.
func test_in_front_is_measured_on_the_turned_base() -> void:
	var base := SitePrefab.new()
	add_child_autofree(base)
	base.position = Vector3(5, 0, 0)
	base.content = Node3D.new()
	base.add_child(base.content)
	assert_eq(FoundryJobs.heading_xf(base), base.global_transform, "a base that is not turned")
	var made := Node3D.new()
	base.content.add_child(made)
	AnvilSites._vary(made, "slag_quarry", {"hub_index": 4})
	assert_ne(made.rotation.y, 0.0)
	var wall: Vector3 = made.global_transform * Vector3(0, 0, -22)
	assert_almost_eq((FoundryJobs.heading_xf(base).affine_inverse() * wall).z, -22.0, 0.01, "the wall is behind")


static func _bytes(root: Node3D) -> int:
	for n: Node in root.get_children():
		if n is MeshInstance3D:
			var all: Array = []
			for k: int in (n as MeshInstance3D).mesh.get_surface_count():
				all.append((n as MeshInstance3D).mesh.surface_get_arrays(k))
			return hash(all)
	return 0
