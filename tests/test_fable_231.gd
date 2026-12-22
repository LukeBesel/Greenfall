extends GutTest
## [F231] Synthetic input traces on the real Patch, SphereInput and InputGuard
## (systems/fable/f231). Faster with: godot --headless --fixed-fps 60 ... (see docs/fable/F231.md).

const Model := preload("res://systems/fable/f231/trace_model.gd")
const Runner := preload("res://systems/fable/f231/trace_runner.gd")
const Gate := preload("res://systems/fable/f231/input_gate.gd")
const Candidate := preload("res://systems/fable/f231/sphere_input_candidate.gd")
const Probe := preload("res://tools/input_probe.gd")

var lumi: Patch
var lumi_c: Patch
var cam: SphereCam
var live: Runner
var cand: Runner


func before_all() -> void:
	lumi = await Probe.make_lumi(get_tree())
	lumi_c = Patch.new()
	lumi_c.input = Candidate.new()
	lumi_c.enable_sphere(SphereSurface.new(Probe.R), null)
	get_tree().root.add_child(lumi_c)
	lumi_c.place_on_sphere(Vector3(0, Probe.R, 0), Vector3(0, 0, -1))
	await Probe.ticks(get_tree(), 4)
	cam = Probe._cam(get_tree())
	live = Runner.new().setup(get_tree(), lumi, cam, false)
	cand = Runner.new().setup(get_tree(), lumi_c, cam, true)


func after_all() -> void:
	Probe.all_up()
	get_tree().paused = false
	if is_instance_valid(cam):
		if is_instance_valid(cam.target):
			cam.target.free()
		cam.free()
	for l: Patch in [lumi, lumi_c]:
		if is_instance_valid(l):
			l.free()


func _t(text: String) -> Array:
	return Array(text.split(" "))


func test_generator_is_seeded_and_every_trace_ends_back_in_play() -> void:
	for seed_n: int in 40:
		var a: Array[String] = Model.generate(seed_n, 12, seed_n % 2 == 0)
		assert_eq(a, Model.generate(seed_n, 12, seed_n % 2 == 0))
		var s := Model.State.new()
		s.hold_mode = seed_n % 2 == 0
		for ev: String in a:
			assert_true(Model.apply(s, ev), "every generated event can happen")
		assert_true(s.play() and s.pad and not s.hold, "seed %d ends in play" % seed_n)
	assert_ne(Model.generate(1, 12, true), Model.generate(2, 12, true))


func test_reducer_finds_the_fewest_events() -> void:
	var big: Array = _t("W+ SHIFT+ SCREEN+ W- STICK+ FILM+ TRIG+ FILM- SHIFT- SCREEN-")
	var small: Array = await Model.reduce(big, func(t: Array) -> bool:
		return t.has("SCREEN+") and t.has("FILM-") and t.find("SCREEN+") < t.find("FILM-"))
	assert_eq(small, ["SCREEN+", "FILM-"])


func test_zero_and_plain_traces_are_clean_on_the_live_code() -> void:
	assert_eq((await live.run([], true)).faults, {})
	assert_eq((await live.run(_t("W+ W- STICK+ STICK- SHIFT+ SHIFT- MOUSE+ MOUSE- TRIG+ TRIG-"), true)).faults, {})
	assert_eq((await live.run(_t("TAPM TAPM TAPT TAPT"), false)).faults, {})
	# One screen at a time, focus loss with keys only, and the pause menu in hold mode: all clean.
	assert_eq((await live.run(_t("W+ SCREEN+ SCREEN- W- FILM+ SHIFT+ FILM- SHIFT- CMD+ CMD-"), true)).faults, {})
	assert_eq((await live.run(_t("W+ FOCUS- W- FOCUS+ SHIFT+ FOCUS- FOCUS+ SHIFT-"), true)).faults, {})
	assert_eq((await live.run(_t("W+ PAUSE+ W- PAUSE- MOUSE+ PAUSE+ PAUSE- MOUSE-"), true)).faults, {})


func test_a_controller_that_goes_and_comes_back_latches_nothing() -> void:
	for text: String in ["STICK+ PAD- PAD+ STICK-", "STICK+ PAD- STICK- PAD+", "TRIG+ PAD- TRIG- PAD+", "STICK+ TRIG+ PAD- PAD+ TRIG- STICK-",
			"PAD- STICK+ PAD+ STICK-", "W+ STICK+ PAD- W- PAD+ STICK-"]:
		assert_eq((await live.run(_t(text), true)).faults, {}, text)
	assert_eq((await live.run(_t("TAPT PAD- PAD+ TAPT"), false)).faults, {})


func test_finding_two_screens_overlapping_hand_the_keys_back_early() -> void:
	for text: String in ["SCREEN+ FILM+ FILM-", "FILM+ CMD+ FILM-", "CMD+ SCREEN+ CMD-"]:
		var r: Dictionary = await live.run(_t(text), true)
		assert_true(r.faults.has("LEAK_ENABLED"), "live: %s gives the keys back with one still open" % text)
		assert_eq((await cand.run(_t(text), true)).faults, {}, "candidate: " + text)
	var walk: Dictionary = await live.run(_t("STICK+ SCREEN+ CMD+ CMD-"), true)
	assert_true(walk.faults.has("LEAK_WALK"), "Lumi walks under the screen that is still open")
	assert_eq((await cand.run(_t("STICK+ SCREEN+ CMD+ CMD-"), true)).faults, {})


func test_finding_the_controller_still_plays_while_the_window_is_away() -> void:
	assert_true((await live.run(_t("FOCUS- STICK+"), true)).faults.has("LEAK_WALK"))
	assert_true((await live.run(_t("FOCUS- TRIG+"), true)).faults.has("LEAK_SCOOP"))
	assert_true((await live.run(_t("FOCUS- TAPT FOCUS+"), false)).faults.has("GHOST_SCOOP"), "a tap made unseen leaves the scoop on")
	for text: String in ["FOCUS- STICK+", "FOCUS- TRIG+"]:
		assert_eq((await cand.run(_t(text), true)).faults, {}, "candidate: " + text)
	assert_eq((await cand.run(_t("FOCUS- TAPT FOCUS+"), false)).faults, {})
	# Not weaker: back in the window, a stick still held works again on its next report.
	var r: Dictionary = await cand.run(_t("STICK+ FOCUS- FOCUS+ STICK- STICK+"), true)
	assert_eq(r.faults, {})


func test_toggled_scoop_through_the_pause_menu_and_a_hold() -> void:
	for text: String in ["TAPM PAUSE+ PAUSE-", "HOLD+ TAPM HOLD-", "TAPT HOLD+ HOLD-"]:
		assert_true((await live.run(_t(text), false)).faults.has("GHOST_SCOOP"), "live (as F096 found): " + text)
		assert_eq((await cand.run(_t(text), false)).faults, {}, "candidate: " + text)
	# A toggle set with the mouse survives the controller going away.
	assert_eq((await cand.run(_t("TAPM PAD- PAD+"), false)).faults, {})


func test_candidate_passes_generated_traces() -> void:
	var bad: Array = []
	for i: int in 16:
		var mode: bool = i % 2 == 0
		var r: Dictionary = await cand.run(Model.generate(500 + i, 10, mode), mode)
		if not r.faults.is_empty():
			bad.append([500 + i, r.faults])
	assert_eq(bad, [])


func test_gate_order_and_repeats_do_not_matter() -> void:
	var inp := PlayerInput.new()
	var g: Gate = Gate.new().attach(inp)
	g.take("a")
	g.take("b")
	g.take("a")
	g.give("a")
	assert_false(inp.enabled, "b still has the keys")
	g.give("a")
	g.give("b")
	assert_true(inp.enabled)
	g.give("b")
	assert_true(inp.enabled, "a second give changes nothing")
	g.take("cut short")
	assert_eq(g.held_by(), ["cut short"], "a screen that never closed can be seen and named")
	g.clear()
	assert_true(inp.enabled)
