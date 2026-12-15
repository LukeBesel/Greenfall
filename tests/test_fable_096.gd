extends GutTest
## F096: the reference trace for inputs held across focus loss, a screen or the Command view, the
## pause menu, a film and a landing (systems/fable/f096/hold_trace.gd). Real Patch, SphereInput,
## SphereMotor, SphereCam and InputGuard; engine input events only.

const Trace := preload("res://systems/fable/f096/hold_trace.gd")
const Probe := preload("res://tools/input_probe.gd")
const Candidate := preload("res://systems/fable/f096/sphere_input_candidate.gd")

var lumi: Patch
var cam: SphereCam


func before_all() -> void:
	lumi = await Probe.make_lumi(get_tree())
	cam = Probe._cam(get_tree())


func after_all() -> void:
	Probe.all_up()
	get_tree().paused = false
	if is_instance_valid(cam):
		if is_instance_valid(cam.target):
			cam.target.free()
		cam.free()
	if is_instance_valid(lumi):
		lumi.free()


func test_verdict_table() -> void:
	assert_eq(Trace.verdict(true, true, true, true), Trace.V_HELD)
	assert_eq(Trace.verdict(false, true, true, true), Trace.V_GHOST_LOST)
	assert_eq(Trace.verdict(false, true, false, true), Trace.V_GHOST_ORPHAN)
	assert_eq(Trace.verdict(false, false, false, true), Trace.V_GHOST_STATE)
	assert_eq(Trace.verdict(true, false, true, false), Trace.V_REPRESS)
	assert_eq(Trace.verdict(false, false, true, false), Trace.V_STALE_TABLE)
	assert_eq(Trace.verdict(false, false, false, false), Trace.V_IDLE)


func _trace(who: Patch, tag: String) -> Array:
	var out: Array = []
	for transition: String in Trace.TRANSITIONS:
		for hold: String in Trace.HOLDS:
			for hand: String in Trace.HANDS:
				if hold == "scoop (toggle)" and hand != "holds":
					continue
				out.append(await Trace.run(get_tree(), who, cam, hold, transition, hand))
		out.append(await Trace.run(get_tree(), who, cam, "scoop (toggle)", transition, "holds", true))
	var tally := {}
	for r: Dictionary in out:
		print(tag + Trace.line(r))
		tally[r.verdict] = int(tally.get(r.verdict, 0)) + 1
	print("[f096-tally] %s%d cells: %s" % [tag, out.size(), JSON.stringify(tally)])
	return out


func _cells(rows: Array, verdict: String, hand: String = "") -> Array:
	return rows.filter(func(r: Dictionary) -> bool: return r.verdict == verdict and (hand == "" or r.hand == hand)) \
		.map(func(r: Dictionary) -> String: return "%s / %s / %s" % [r.hold, r.transition, r.hand])


func test_reference_trace_and_candidate() -> void:
	var live: Array = await _trace(lumi, "")
	assert_eq(live.size(), 6 * (7 * 3 + 2))
	for r: Dictionary in live:
		if r.hand != "taps while away":
			assert_true(r.before, "%s acts before %s" % [r.hold, r.transition])
	# 1. Focus loss is covered: nothing acts afterwards, whatever the hand did.
	for r: Dictionary in live:
		if r.transition == "window loses focus" and r.hand != "taps while away":
			assert_false(r.acts, "after focus loss %s does not act (hand %s)" % [r.hold, r.hand])
	# 2. A key really held through a screen, a film, the pause menu or a landing is still held.
	for r: Dictionary in live:
		if r.transition != "window loses focus" and r.hand == "holds":
			assert_eq(r.verdict, Trace.V_HELD, "%s held through %s" % [r.hold, r.transition])
	# 3. A release that arrives while away is honoured everywhere.
	for r: Dictionary in live:
		if r.hand == "lets go":
			assert_eq(r.verdict, Trace.V_IDLE, "%s let go during %s" % [r.hold, r.transition])
	# 4. Persisted gameplay state: the toggled scoop, and only there.
	var persisted: Array = _cells(live, Trace.V_GHOST_STATE)
	print("[f096-persisted] live: %s" % [persisted])
	for c: String in persisted:
		assert_true(c.begins_with("scoop (toggle)"), "only the toggle persists: " + c)
	assert_has(persisted, "scoop (toggle) / pause menu / tapped on before")
	assert_has(persisted, "scoop (toggle) / Lumi held only (cine_hold) / tapped on before")
	assert_has(persisted, "scoop (toggle) / Lumi held only (cine_hold) / taps while away")
	assert_does_not_have(persisted, "scoop (toggle) / screen or Command view / tapped on before")
	assert_does_not_have(persisted, "scoop (toggle) / film / tapped on before")
	# The candidate clears those and changes no other cell.
	var other := Patch.new()
	other.input = Candidate.new()
	other.enable_sphere(SphereSurface.new(Probe.R), null)
	get_tree().root.add_child(other)
	other.place_on_sphere(Vector3(0, Probe.R, 0), Vector3(0, 0, -1))
	lumi.process_mode = Node.PROCESS_MODE_DISABLED
	await Probe.ticks(get_tree(), 4)
	var cand: Array = await _trace(other, "candidate ")
	other.free()
	lumi.process_mode = Node.PROCESS_MODE_INHERIT
	var left: Array = _cells(cand, Trace.V_GHOST_STATE)
	print("[f096-persisted] candidate: %s" % [left])
	assert_eq(left, ["scoop (toggle) / window loses focus / taps while away"], "only the click that brings the window back is left")
	var changed: Array = []
	for i: int in live.size():
		if live[i].verdict != cand[i].verdict:
			changed.append("%s / %s / %s" % [live[i].hold, live[i].transition, live[i].hand])
	print("[f096-diff] cells the candidate changes: %s" % [changed])
	assert_eq(changed.size(), persisted.size() - 1, "the candidate changes exactly the persisted cells it targets")
