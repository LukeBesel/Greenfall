extends GutTest
## O048 trace of one seed (same timeline as measure.gd). Not part of the suite.
##   O048_SEED=58 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o048/trace_one.gd -gexit
## Env: O048_SEED, O048_OPS (16), O048_SPAN_S (900), O048_LIMIT_S (1500), O048_EVERY (60 s: crew dump period).

const Probe := preload("res://tools/opus/o048/goal_probe.gd")
const Measure := preload("res://tools/opus/o048/measure.gd")


func _dump(p: Probe) -> void:
	var crew := p.crew
	print("[o048] t=%.1f zones %s zone_n %s claimed %d bales %d" % [p.t, str((crew.zones.get("clean", {}) as Dictionary).keys()), str(crew.zone_n), crew._claimed.size(), crew.bales.size()])
	for u: Dictionary in crew.units:
		var flags := []
		for k: String in ["called", "sweep_near", "stay_at", "return_to_orders", "last_local", "sweep_area"]:
			if u.has(k) and not (k == "called" and not bool(u[k])):
				flags.append(k)
		print("[o048]   %s %s %s hub %d mode %s job %d bale %d carry %d hopper %.1f idle '%s' at %d %s" % [u.name, u.type, u.role, int(u.hub), u.mode, int(u.job), int(u.bale), (u.carry as Array).size(), float(u.hopper), str(u.idle), crew.unit_cell(u), str(flags)])
	for c: int in p.open_goals:
		var g: Dictionary = p.open_goals[c]
		print("[o048]   goal %d %s since %.1f starve %.1f dirty %s claimed '%s' painted %s skip %.1f dist-to-hub %.0f m" % [c, g.kind, float(g.t), float(g.starve), crew.cells.is_dirty(c), str(crew._claimed.get(c, "")),
			(crew.zones.get("clean", {}) as Dictionary).has(c), float(crew._skip.get(c, -1.0)), p.grid.distance_m(c, crew.nearest_hub(p.grid.centers[c]))])


func test_trace() -> void:
	var g := Probe.new_grid()
	var s := int(Measure.env("O048_SEED", "58"))
	var r := RandomNumberGenerator.new()
	r.seed = s * 7919 + 48
	var p := Probe.new()
	p.verbose = true
	var team := Probe.random_team(r)
	print("[o048] seed %d team %s" % [s, str(team)])
	add_child_autofree(p.build(g, s * 131 + 7, team))
	p.plan(int(Measure.env("O048_OPS", "16")), float(Measure.env("O048_SPAN_S", "900")), Probe.STATES, Probe.GOALS)
	var every := float(Measure.env("O048_EVERY", "60"))
	var limit := float(Measure.env("O048_LIMIT_S", "1500"))
	var nxt := every
	while p.t < limit:
		p.run(minf(nxt, limit))
		_dump(p)
		nxt += every
	for f: String in p.faults:
		print("[o048] fault ", f)
	print("[o048] ", JSON.stringify(p.summary()))
	assert_true(true)
