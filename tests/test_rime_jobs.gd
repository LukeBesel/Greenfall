extends GutTest
## Every base of Rime has work only it has (planet/planets/rime/jobs/). The jobs are played by
## --rime-jobs (jobs_walk.gd) and by the picture stage's --play; each has a test of its own rules
## (test_rime_job_*.gd).

const DIR := "res://planet/planets/rime/jobs/"


static func _jobs() -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in HubPlan.entries("rime"):
		for step: Dictionary in HubPlan.chain("rime", int(e["site"])):
			if step["do"] == "job":
				out[int(e["site"])] = step
	return out


func test_every_base_beside_home_has_one_job_and_no_two_are_alike() -> void:
	var ids: Dictionary = {}
	for site: int in range(1, 16):
		assert_true(_jobs().has(site), "base %d has a job" % site)
		ids[str(_jobs()[site]["id"])] = site
	assert_eq(ids.size(), 15)


func test_every_job_is_there_and_has_its_words() -> void:
	for step: Dictionary in _jobs().values():
		var id: String = step["id"]
		assert_true(ResourceLoader.exists(DIR + id + ".gd"), id + " has its script")
		assert_ne(str(step["text"]) % [1, 2], str(step["text"]), id + " counts on the card")
		assert_gt(int(step["count"]), 1, id)
		assert_ne(str(step.get("done", "")), "", id)


func test_every_base_has_a_robot_before_its_job() -> void:
	for e: Dictionary in HubPlan.entries("rime"):
		if int(e["site"]) == 0:
			continue
		var order: Array = HubPlan.chain("rime", int(e["site"])).map(func(s: Dictionary) -> String: return str(s["do"]))
		assert_true(order.has("robot") and order.find("robot") < order.find("job"), str(e["id"]))
		assert_eq(order[-1], "wake")
