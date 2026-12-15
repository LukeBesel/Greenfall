extends GutTest
## F029: a worker switched between its visible body and the far simulation in
## the middle of a priority job keeps its place, its load, its job, the hex's
## progress and its pay. Real SphereCrew, real pieces (SphereField), a focus
## node moved away and back (tools/fable/f029/switch_probe.gd).

const Probe := preload("res://tools/fable/f029/switch_probe.gd")

static var _grid: SphereGrid
static var _terrain: SphereTerrain
var p: Probe


func before_all() -> void:
	if _grid == null:
		_grid = Probe.new_grid()
		_terrain = SphereTerrain.new(_grid, 7)


func _make() -> void:
	p = Probe.new()
	add_child_autofree(p.build(_grid, _terrain))
	p.start()


## One Scoopie on an ordered hex. `plan`: "near" / "far", then the share of
## the hex removed at which to switch, and so on.
func _ordered_hex(plan: Array) -> Dictionary:
	_make()
	var c: int = _grid.cells_around(Probe.HUB, 2)[9]
	p.field.materialize(c)
	var u: Dictionary = p.crew.spawn("scoopie", 0, Probe.HUB)
	p.crew.order(u, c)
	var worst := [0.0]
	var i := 0
	while i < plan.size():
		if plan[i] == "near":
			p.come_back()
		else:
			p.go_away()
		var stop: float = plan[i + 1] if i + 1 < plan.size() else 2.0
		p.step(1500.0, func() -> bool:
			# While the pieces are the account, every unit gone was credited.
			if u["bot"] != null and int(u["job"]) == c and str(u["mode"]) == "work" and not p.crew._left.has(c) and p.cells.is_dirty(c):
				worst[0] = maxf(worst[0], absf(p.removed(c) - p.credited(u)))
			return int(u["job"]) != c or p.removed(c) >= stop * p.crew.units_per(c))
		i += 2
	return {"cell": c, "unit": u, "worst": worst[0]}


func test_one_ordered_hex_through_every_switch() -> void:
	var paid := {}
	var took := {}
	for plan: Array in [["near"], ["far"], ["near", 0.3, "far", 0.6, "near"], ["far", 0.3, "near", 0.6, "far"],
			["near", 0.2, "far", 0.4, "near", 0.6, "far", 0.8, "near"], ["far", 0.15, "near", 0.3, "far", 0.45, "near", 0.6, "far", 0.75, "near"]]:
		var run := _ordered_hex(plan)
		var u: Dictionary = run["unit"]
		var c: int = run["cell"]
		var label := str(plan)
		paid[label] = p.credited(u)
		took[label] = p.t
		gut.p("%s: clean after %.0f s, credited %.2f of %.2f units, %d switches, books off by at most %.3f while visible" % [label, p.t, p.credited(u), p.removed(c), p.switches.size(), run["worst"]])
		assert_false(p.cells.is_dirty(c), "%s: the hex is finished" % label)
		assert_eq(p.switches.size(), (plan.size() - 1) / 2, "%s: each move of Lumi switched the robot once" % label)
		for s: Dictionary in p.switches:
			assert_lt(float(s["moved_m"]), 1.5, "%s: it stays where it was (%s)" % [label, s["to"]])
			assert_almost_eq(float(s["hopper"][1]), float(s["hopper"][0]), 0.3, "%s: the hopper comes along" % label)
			assert_eq(s["job"][1], s["job"][0], "%s: it keeps its order" % label)
			assert_eq(s["mode"][1], s["mode"][0], "%s: and goes on working" % label)
		assert_lt(float(run["worst"]), 0.1, "%s: a piece taken while far is credited when the robot becomes visible" % label)
	var lo: float = paid.values().min()
	var hi: float = paid.values().max()
	gut.p("pay for the same hex: %.2f to %.2f units; time %.0f to %.0f s" % [lo, hi, took.values().min(), took.values().max()])
	assert_lt(hi - lo, 1.0, "the pay for one hex does not depend on who watched (63 units: within 1)")
	assert_lt(float(took.values().max()) - float(took.values().min()), 30.0)


func _shift(mode: String, every: float) -> Dictionary:
	_make()
	var patch := _grid.cells_around(_grid.cells_around(Probe.HUB, 3)[5], 1)
	for c: int in _grid.cells_around(Probe.HUB, 5):
		p.field.materialize(c)
	for c: int in patch:
		p.crew.set_zone_cell("clean", c, true)
	for i: int in 3:
		p.crew.spawn("scoopie", 1, Probe.HUB)
	for i: int in 2:
		p.crew.spawn("haulbug", 0, Probe.HUB)
	if mode == "far":
		p.go_away()
	var next := [every]
	var away := [false]
	p.step(720.0, func() -> bool:
		if mode == "flip" and p.t >= next[0]:
			next[0] += every
			away[0] = not away[0]
			if away[0]:
				p.go_away()
			else:
				p.come_back()
		return false)
	var out := {"junk": 0.0, "stall": 0.0, "hauled": 0.0, "cells": 0.0, "removed": 0.0, "patch_left": 0}
	for u: Dictionary in p.crew.units:
		out["junk"] += float(u["log"]["junk"])
		out["stall"] += float(u["log"]["stall_s"])
		out["hauled"] += float(u["log"]["hauled"])
		out["cells"] += float(u["log"]["cells"])
	for c: int in _grid.cells_around(Probe.HUB, 12):
		out["removed"] += p.removed(c) if p.field.materialized[c] == 1 else (1.0 - p.cells.junk[c]) * p.crew.units_per(c)
	for c: int in patch:
		out["patch_left"] += int(p.cells.is_dirty(c))
	out["free"] = (float(out["removed"]) - float(out["junk"])) / float(out["removed"])
	out["switches"] = p.switches.size()
	return out


func test_a_painted_shift_flipped_every_few_seconds() -> void:
	var near := _shift("near", 0.0)
	var far := _shift("far", 0.0)
	gut.p("12 min, 3 Scoopies + 2 Haul Bugs on a painted patch")
	gut.p("  always visible: %d hexes, %d bales sold, %.2f%% of the junk swept free" % [near["cells"], near["hauled"], 100.0 * float(near["free"])])
	gut.p("  always far:     %d hexes, %d bales sold, %.2f%% swept free" % [far["cells"], far["hauled"], 100.0 * float(far["free"])])
	for every: float in [7.0, 20.0, 61.0]:
		var flip := _shift("flip", every)
		gut.p("  flipped every %2.0f s (%d switches): %d hexes, %d bales sold, %.2f%% swept free, stalled %.0f s" % [every, flip["switches"], flip["cells"], flip["hauled"], 100.0 * float(flip["free"]), flip["stall"]])
		var worst_jump := 0.0
		for s: Dictionary in p.switches:
			worst_jump = maxf(worst_jump, float(s["moved_m"]))
			assert_eq(s["carry"][1] >= s["carry"][0], true, "no bale leaves the forks in a switch")
		assert_lt(worst_jump, 1.5, "no robot jumps")
		assert_eq(flip["patch_left"], 0, "the painted patch is finished")
		assert_eq(flip["stall"], 0.0)
		assert_between(float(flip["cells"]), minf(near["cells"], far["cells"]) - 1.0, maxf(near["cells"], far["cells"]) + 1.0)
		assert_between(float(flip["hauled"]), minf(near["hauled"], far["hauled"]) - 3.0, maxf(near["hauled"], far["hauled"]) + 3.0)
		assert_lt(float(flip["free"]), maxf(near["free"], far["free"]) + 0.003, "nothing goes unpaid in the switches (it was 6.4% at 7 s before the fix)")


func test_a_new_route_does_not_inherit_the_last_waypoint_clock() -> void:
	# The orbit breaker passes a waypoint that got no closer for 3 s. Its
	# clock (wp_best, wp_t) used to survive a dropped job and a far spell.
	for how: String in ["new route", "far and back"]:
		_make()
		var u: Dictionary = p.crew.spawn("haulbug", 0, Probe.HUB)
		assert_not_null(u["bot"], "visible at the hub")
		var out := _grid.cells_around(Probe.HUB, 6)
		# As an abandoned route leaves it: 5 m from a waypoint, 2.9 s without progress.
		u["wp_best"] = 5.0
		u["wp_t"] = 2.9
		if how == "new route":
			p.crew._go(u, p.crew.route(Probe.HUB, out[out.size() - 1], "haul"))
			u["mode"] = "go"
		else:
			p.crew._go(u, p.crew.route(Probe.HUB, out[out.size() - 1], "haul"))
			u["mode"] = "go"
			u["wp_best"] = 5.0
			u["wp_t"] = 2.9
			p.go_away()
			p.step(0.5)
			assert_null(u["bot"], "far")
			p.come_back()
			p.step(0.5)
			assert_not_null(u["bot"], "visible again")
		var b: SphereBot = u["bot"]
		# A second point, so the waypoint rule is in play on open ground too.
		b.path.append(_grid.centers[out[out.size() / 2]])
		var first_goal := b.goal
		var far_m := b.dir.angle_to(first_goal) * _grid.radius_m
		p.step(0.5)
		gut.p("%s: first waypoint %.0f m off, clock at %.1f s after half a second" % [how, far_m, float(u["wp_t"])])
		assert_gt(far_m, 20.0)
		assert_eq(b.goal, first_goal, "%s: the first point is not skipped by the old route's clock" % how)
		assert_lt(float(u["wp_t"]), 1.0)
