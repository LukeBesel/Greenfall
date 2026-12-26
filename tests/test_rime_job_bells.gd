extends GutTest
## North Shaft's signal bells (planet/planets/rime/jobs/bells.gd): the code can be read or worked out,
## a signal is judged by its strokes alone, the hint comes, and a save comes back as it was.

const Rules := preload("res://planet/planets/rime/jobs/bells_rules.gd")
const Props := preload("res://planet/planets/rime/jobs/bells_props.gd")
const Job := preload("res://planet/planets/rime/jobs/bells.gd")

var step: Dictionary


class FakeJobs extends Node:
	var patch: Node3D
	var saved: Dictionary = {}

	func _state() -> Dictionary:
		return saved

	func _is_due() -> bool:
		return true

	func _is_done(k: int) -> bool:
		return (saved.get("done", []) as Array).any(func(v: Variant) -> bool: return int(v) == k)


class GoneYard extends Node:
	func _base() -> RimeHubSite:
		return null


func before_all() -> void:
	for s: Dictionary in HubPlan.chain("rime", 12):
		if s["do"] == "job":
			step = s


func test_every_round_can_be_read_told_or_heard() -> void:
	var told: Dictionary = Rules.told_by(step)
	for k: int in int(step["count"]):
		if Rules.from_below(step, k):
			continue
		for id: String in Rules.want(step, k):
			assert_true(not Rules.worn(step, id) or told.has(id), "round %d: %s" % [k, id])
	for id: String in step["worn"]:
		assert_true(told.has(id), id + " is on the wall")


func test_only_the_third_round_needs_the_wall() -> void:
	for k: int in int(step["count"]):
		var needs: bool = Rules.want(step, k).any(func(id: String) -> bool: return Rules.worn(step, id))
		assert_eq(needs, k == 2)


func test_the_wall_tells_a_worn_sign_in_one_way_only() -> void:
	# Taking the known signs out of a row leaves exactly the worn one's strokes, at its place.
	for id: String in step["worn"]:
		var row: Array = step["tally"][Rules.told_by(step)[id]]["signs"]
		var before: String = Rules.strokes(step, row.slice(0, row.find(id)))
		var after: String = Rules.strokes(step, row.slice(row.find(id) + 1))
		var all: String = Rules.strokes(step, row)
		assert_eq(all.substr(before.length(), all.length() - before.length() - after.length()), Rules.code(step, id))
		assert_gt(before.length() + after.length(), 0)


func test_no_two_signs_are_rung_alike_and_the_slate_holds_every_signal() -> void:
	var seen: Dictionary = {}
	for s: Dictionary in step["signs"]:
		assert_false(seen.has(s["code"]), str(s["id"]))
		seen[s["code"]] = true
		assert_true(Props.CELLS.has(s["id"]), str(s["id"]) + " has a drawing")
		for c: String in s["code"]:
			assert_true(c in Rules.BELLS)
	for k: int in int(step["count"]):
		var lay: Dictionary = Rules.layout(step, Rules.want(step, k), Job.SLOT, Job.SLOT_GAP)
		assert_eq((lay["slots"] as Array).size(), Rules.strokes(step, Rules.want(step, k)).length())
		assert_eq((lay["signs"] as Array).size(), Rules.want(step, k).size())
		assert_almost_eq(float(lay["slots"][0]), -float(lay["slots"][-1]), 0.001)
		assert_lt(float(lay["slots"][-1]) + 0.13, Props.SLATE.x * 0.5)


func test_the_last_signal_is_five_strokes() -> void:
	assert_eq(Rules.strokes(step, Rules.want(step, 3)).length(), 5)
	assert_true(Rules.from_below(step, 3))


func test_words() -> void:
	assert_eq((step["rounds"] as Array).size(), int(step["count"]))
	for key: String in ["text", "desc", "prompt", "label", "hint", "done"]:
		assert_ne(str(step.get(key, "")), "", key)
	for r: Dictionary in step["rounds"]:
		for key: String in ["text", "hint", "title", "prompt"]:
			assert_ne(str(r.get(key, "")), "", key)
		assert_false(str(r["prompt"]).begins_with("E "), "usable() puts the key before it")
		assert_eq((r["lines"] as Array).size(), 2)
		for l: String in r["lines"]:
			assert_lt(l.length(), 90, l)


func test_a_saved_load_waits_in_the_cage() -> void:
	var jobs := FakeJobs.new()
	add_child_autofree(jobs)
	jobs.saved = JSON.parse_string(JSON.stringify({"spots": [], "done": [0], "up": 1}))
	var job: Node3D = Job.new()
	autofree(job)
	job.call("setup", jobs, jobs, step)
	assert_eq(job.call("_round"), 1)
	assert_eq(job.call("_up"), 1)
	assert_true(job.call("_can_unload"))
	assert_false(job.call("_can_ring"))
	jobs.saved = JSON.parse_string(JSON.stringify({"done": [0, 1], "up": 1}))
	assert_eq(job.call("_up"), -1, "a load taken off is not up any more")
	assert_eq(job.call("_wanted"), ["men", "slow", "raise"])
	assert_true(job.call("_can_ring"))
	jobs.saved = JSON.parse_string(JSON.stringify({"done": [0, 1, 2, 3]}))
	assert_eq(job.call("_round"), -1)
	assert_false(job.call("_can_unload"))
	assert_true(job.call("_can_ring"), "for fun, when the work is done")


func test_the_note_is_soft_and_ends_in_silence() -> void:
	var b := PackedFloat32Array()
	b.resize(4000)
	for k: int in Props.PARTIALS.size():
		b = Props.partial(b, k, 0, 2000)
		b = Props.partial(b, k, 2000, 4000)
	var whole := PackedFloat32Array()
	whole.resize(4000)
	for k: int in Props.PARTIALS.size():
		whole = Props.partial(whole, k, 0, 4000)
	var off: float = 0.0
	var most: float = 0.0
	for i: int in 4000:
		off = maxf(off, absf(b[i] - whole[i]))
		most = maxf(most, absf(whole[i]))
	assert_lt(off, 0.01, "in stretches as in one go")
	assert_lt(most * 0.26, 1.0, "never clips")


func test_the_yard_may_be_gone_before_the_job_is() -> void:
	var job: Node3D = autofree(Job.new())
	job.set("jobs", autofree(GoneYard.new()))
	job.set("_near", true)
	job.call("_look_round")
	assert_false(job.get("_near"), "no ground to ask, nothing to hear")
