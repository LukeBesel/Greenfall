extends GutTest
## F021 numbers for the report. Not part of the suite. Run on any commit:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f021/measure.gd -gexit
## Prints one [f021] line per layout: how many cleaners stayed beside the
## finished patch, trips away while free work remained beside it, unpainted
## cells taken before the far order, and when the far order was finished.

const Probe := preload("res://tools/fable/f021/dispatch_probe.gd")
const LIMIT_S := 9000.0


func test_measure() -> void:
	var g := Probe.new_grid()
	for layout: Array in [["2 cleaners, staggered", 2, [0.3, 1.0]], ["2 cleaners, together", 2, [1.0, 1.0]],
			["3 cleaners, staggered", 3, [0.2, 0.6, 1.0]], ["4 cleaners, staggered", 4, [0.2, 0.4, 0.7, 1.0]]]:
		var p := Probe.new()
		add_child_autofree(p.build(g))
		var n: int = layout[1]
		var patch: Array = [Probe.HUB]
		for nb: int in g.neighbors(Probe.HUB):
			if patch.size() < n:
				patch.append(nb)
		var far: int = g.cells_around(Probe.HUB, Probe.FAR_RINGS)[-1]
		var island: Array = [far, g.neighbors(far)[0]]
		p.paint(patch + island)
		for i: int in n:
			p.crew.cells.set_junk(patch[i], float(layout[2][i]))
			p.crew.spawn("scoopie", 0, patch[i], Probe.HUB)
		var area := p.around(patch)
		p.step(LIMIT_S, func() -> bool: return not p.finished.is_empty())
		var done_t := p.t
		var free_log: Array = []
		var far_t := -1.0
		var area_t := -1.0
		while p.t < LIMIT_S and (far_t < 0.0 or area_t < 0.0):
			p.step(Probe.STEP_S)
			free_log.append([p.t, p.free_in(area)])
			if area_t < 0.0 and p.open_in(area) == 0:
				area_t = p.t
			if far_t < 0.0 and not (p.crew.cells.is_dirty(island[0]) or p.crew.cells.is_dirty(island[1])):
				far_t = p.t
		var stayed := 0
		for u: Dictionary in p.crew.units:
			var after := p.jobs_of(str(u["name"]), done_t)
			if not after.is_empty() and area.has(after[0]):
				stayed += 1
		var unpainted_first := 0
		var keep := area.duplicate()
		keep.merge(p.around(island))
		for j: Dictionary in p.jobs:
			if float(j["t"]) >= done_t and (far_t < 0.0 or float(j["t"]) < far_t) and not keep.has(int(j["cell"])):
				unpainted_first += 1
		print("[f021] %s: patch done %.0f s, stayed %d/%d, stray trips %d, beside-patch clean at %s, far order done at %s, unpainted cells elsewhere first %d" % [
			layout[0], done_t, stayed, n, p.strays(area, done_t, free_log),
			("%.0f s" % area_t) if area_t >= 0.0 else "never (%.0f s)" % LIMIT_S,
			("%.0f s" % far_t) if far_t >= 0.0 else "never (%.0f s)" % LIMIT_S, unpainted_first])
	pass_test("measured")
