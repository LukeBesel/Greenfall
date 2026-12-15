extends GutTest
## F206. The heading tape judged by a packing oracle (systems/fable/f206/strip_oracle.gd,
## tools/fable/f206/strip_probe.gd, strip_cases.gd; docs/fable/F206.md).

const Probe := preload("res://tools/fable/f206/strip_probe.gd")
const Cases := preload("res://tools/fable/f206/strip_cases.gd")
const Oracle := preload("res://systems/fable/f206/strip_oracle.gd")

var nav: Control
var _locale: String


func before_each() -> void:
	_locale = TranslationServer.get_locale()
	nav = Probe.new()
	add_child_autofree(nav)


func after_each() -> void:
	TranslationServer.set_locale(_locale)


func _draw_case(c: Dictionary, turn: float = 0.0) -> void:
	Cases.load_into(nav, c, turn)
	var before: int = nav.draws
	nav.queue_redraw()
	while nav.draws == before:
		await get_tree().process_frame


func test_the_copy_of_the_dot_rule_is_current() -> void:
	assert_eq(hash(Probe.source_of("_draw_contacts")), Probe.CONTACTS_HASH,
		"the game's _draw_contacts changed: update Probe.dots() and the hash")


func test_the_real_tape_draws_headless_and_reports_its_boxes() -> void:
	var c := {"size": Vector2(620, 106), "heading": 358.0, "robots": [], "pins": [
		{"kind": "goal", "angle": 3.0, "label": "Garden Row  1.8 km", "metres": 1840.0},
		{"kind": "home", "angle": 5.0, "label": "320 m", "metres": 320.0},
		{"kind": "pin", "angle": -179.0, "label": "96 m", "metres": 96.0}]}
	await _draw_case(c)
	assert_eq(nav.pins.size(), 3)
	assert_eq(nav.pins[0].row, 0)
	assert_eq(nav.pins[1].row, 1, "the house label drops a row under the goal label")
	assert_true(nav.pins[1].joined)
	assert_almost_eq(float(nav.pins[2].x), 16.0, 0.01, "a flag behind Lumi rests on the left end")


## Seeded adversarial cases in every language. Half the headings sit on north.
func test_adversarial_cases(locale: String = use_parameters(["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"])) -> void:
	TranslationServer.set_locale(locale)
	var font := nav.get_theme_default_font()
	var n := {"cases": 0, "faults": {}, "first": {}, "robots": 0, "shown": 0, "dropped": 0, "dropped_groups": 0, "cap": 0, "kept": 0,
		"side": 0.0, "oside": 0.0, "worst": 0.0, "cross": 0, "ocross": 0, "unconserved": 0, "wrap": 0, "groups": 0, "named": 0, "widest": 0.0, "ms": 0.0}
	for s: int in 400:
		var c: Dictionary = Cases.make(20600 + s, font)
		await _draw_case(c)
		var j: Dictionary = Cases.judge(nav, c)
		var boxes: Array = []
		for p: Dictionary in nav.pins:
			boxes.append([p.kind, p.box, p.joined])
			n.widest = maxf(n.widest, (p.box as Rect2).size.x)
			if p.kind == "goal" and str(p.label).contains("  "):
				n.named += 1
		var dots: Dictionary = nav.dots()
		# Across north: the same scene with the camera heading moved a full turn, and by the
		# amount that puts north on the other side of the midpoint, must draw the same strip.
		for turn: float in [360.0, -360.0, -2.0 * float(c.heading)]:
			if turn != 0.0 and absf(turn) < 360.0 and absf(float(c.heading)) > 6.0:
				continue
			await _draw_case(c, turn)
			var again: Array = []
			for p: Dictionary in nav.pins:
				again.append([p.kind, p.box, p.joined])
			var d2: Dictionary = nav.dots()
			var same: bool = again == boxes and d2.shown.size() == dots.shown.size()
			for k: int in (dots.shown.size() if same else 0):
				if absf(float(d2.shown[k].x) - float(dots.shown[k].x)) > 0.02 or d2.shown[k].n != dots.shown[k].n:
					same = false
			if not same:
				n.wrap += 1
		n.cases += 1
		for f: String in j.faults:
			n.faults[f] = int(n.faults.get(f, 0)) + 1
			if not n.first.has(f):
				n.first[f] = c
		n.robots += j.in_arc
		n.shown += j.shown_n
		n.dropped += j.dropped_n
		n.dropped_groups += j.dropped_groups
		n.cap += j.cap_groups
		n.kept += j.kept_by_oracle
		n.side += j.sidestep_px
		n.oside += j.oracle_sidestep_px
		n.worst = maxf(n.worst, j.worst_deg)
		n.cross += j.crossings
		n.ocross += j.oracle_crossings
		n.groups += j.groups
		n.ms = maxf(n.ms, j.oracle_ms)
		if not j.conserved:
			n.unconserved += 1
	print("[f206] %s: %d cases, %d named goals, widest label %d px; %d robots in the arc in %d groups: %d counted on the tape, %d left out (%d groups, %d by the cap of 10); the oracle keeps %d of those groups" % [
		locale, n.cases, n.named, n.widest, n.robots, n.groups, n.shown, n.dropped, n.dropped_groups, n.cap, n.kept])
	print("[f206]   sidestep %d px (oracle %d px), worst %.1f deg off its bearing; dots in swapped order %d (oracle %d); north wrap differences %d; oracle search at most %.2f ms" % [
		n.side, n.oside, n.worst, n.cross, n.ocross, n.wrap, n.ms])
	var keys: Array = n.faults.keys()
	keys.sort()
	for f: String in keys:
		print("[f206]   %s x%d  first: seed %d" % [f, n.faults[f], n.first[f].seed])
	assert_eq(n.unconserved, 0, "every robot in the arc is counted on a dot or in a dropped group")
	assert_eq(n.wrap, 0, "the strip is the same on both sides of north")
	for f: String in ["label off the strip sideways", "label below the strip", "labels overlap", "label not under its own mark"]:
		assert_false(n.faults.has(f), f)
	assert_gte(n.kept, 0, "the oracle never keeps fewer groups")
	assert_lt(n.ms, 100.0, "the oracle is a test tool: bounded, not frame-cheap")
