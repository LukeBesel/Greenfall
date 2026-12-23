extends GutTest
## The work only one of Tidewell's islands has: chain step "job" (planet/planets/tidewell/island_jobs.gd,
## counted by HubPlan / HubPurpose). The islands themselves are walked by tools/tw_jobs_preview.gd.

const Props := preload("res://planet/planets/tidewell/island_job_props.gd")

var _orbit: Dictionary


func before_each() -> void:
	_orbit = GameState.orbit.duplicate(true)
	GameState.orbit.erase("hub_plan")


func after_each() -> void:
	GameState.orbit = _orbit


static func _jobs() -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in HubPlan.entries("tidewell"):
		for step: Dictionary in HubPlan.chain("tidewell", int(e["site"])):
			if step["do"] == "job" and not step.has("play"):  # those: test_tidewell_outer.gd
				out[int(e["order"])] = [int(e["site"]), step]
	return out


func test_islands_5_to_9_each_have_a_job_of_their_own() -> void:
	var jobs := _jobs()
	assert_eq(jobs.keys().size(), 5)
	var ids: Dictionary = {}
	for order: int in range(5, 10):
		assert_true(jobs.has(order), "base %d has a job" % order)
		ids[jobs[order][1]["id"]] = true
	assert_eq(ids.size(), 5, "no two islands share one")


func test_every_job_has_the_lines_its_card_and_keys_need() -> void:
	for found: Array in _jobs().values():
		var step: Dictionary = found[1]
		var id: String = step["id"]
		assert_ne(str(step["text"]) % [1, 2], str(step["text"]), id + " counts on the card")
		assert_true(str(step.get("prompt", "")) != "" and str(step.get("done", "")) != "", id)
		if step.get("clear", false):
			assert_true(str(step.get("clear_text", "")) != "", id + " says why a hex is cleared")
		if step.has("carry"):
			var key: String = "carry_text" if step["carry"] == "bring" else "fetch_text"
			assert_ne(str(step[key]) % [1, 2], str(step[key]), id)
			assert_true(str(step.get("take_prompt", "")) != "", id)
		if step.has("pages"):
			assert_eq((step["pages"] as Array).size(), int(step["count"]), "one page a bottle")
			assert_eq(str(step["page_title"]) % [1, 5], "Pim's letter, page 1 of 5")


func test_a_job_counts_its_finished_spots() -> void:
	var site: int = _jobs()[5][0]
	var step: Dictionary = _jobs()[5][1]
	assert_eq(HubPlan.job_count(site, step), Vector2i(0, int(step["count"])))
	assert_true(GameState.orbit.get("hub_plan") == null, "looking makes nothing in the save")
	HubPlan.job_state(site, step["id"])["done"] = [2.0, 5.0]  # a loaded save has floats
	assert_eq(HubPlan.job_count(site, step).x, 2)
	HubPlan.finish_job(site, step)
	assert_eq(HubPlan.job_count(site, step), Vector2i(int(step["count"]), int(step["count"])))


func test_an_island_with_less_room_asks_for_less() -> void:
	var site: int = _jobs()[6][0]
	var step: Dictionary = _jobs()[6][1]
	HubPlan.job_state(site, step["id"])["spots"] = [[0, 1, 0, 3], [1, 0, 0, 4]]
	assert_eq(HubPlan.job_count(site, step), Vector2i(0, 2))
	HubPlan.finish_job(site, step)
	assert_eq(HubPlan.job_count(site, step), Vector2i(2, 2))


func test_every_spot_looks_different_once_its_work_is_done() -> void:
	for found: Array in _jobs().values():
		var id: String = found[1]["id"]
		var before: Node3D = Props.spot(id, 0, false)
		var after: Node3D = Props.spot(id, 0, true)
		assert_gt(before.get_child_count(), 0, id)
		assert_eq(before.get_node_or_null("Net") != null, id == "nets")
		assert_true(after.get_node_or_null("Net") == null)
		if id != "freight":  # a crate taken away leaves nothing
			assert_gt(after.get_child_count(), 0, id)
		before.free()
		after.free()


func test_a_base_woken_before_it_had_its_job_shows_the_work_as_done() -> void:
	var jobs: Node3D = autofree((load("res://planet/planets/tidewell/island_jobs.gd") as GDScript).new())
	jobs.set("_site", _jobs()[5][0])
	jobs.set("_step", _jobs()[5][1])
	assert_false(jobs.call("_is_done", 0), "nothing done yet")
	HubPlan.state(_jobs()[5][0])["woken"] = true
	assert_true(jobs.call("_is_done", 0), "an older save woke it without the job")
