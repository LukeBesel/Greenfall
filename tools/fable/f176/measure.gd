extends GutTest
## F176 numbers. Not part of the suite:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f176/measure.gd -gexit
## One [f176] line per layout and rule: seconds from the first patch finishing to the distant
## painted order finishing, when the two rings beside the first patch were clean, unpainted
## tiles taken before the distant order was done, and metres driven by the whole crew.

const Probe := preload("res://systems/fable/f176/order_probe.gd")
const LIMIT_S := 12000.0
const RULES := [["base", 0], ["stay", 0], ["preempt", 0], ["bounded", 1], ["bounded", 3], ["sized", 0]]


## [label, cleaners, far rings, island tiles, junk on each first-patch tile]
const LAYOUTS := [
	["1 cleaner, order 8 rings away", 1, 8, 2, [1.0]],
	["2 cleaners together, 8 rings", 2, 8, 2, [1.0, 1.0]],
	["2 cleaners staggered, 8 rings", 2, 8, 2, [0.3, 1.0]],
	["3 cleaners staggered, 8 rings", 3, 8, 2, [0.2, 0.6, 1.0]],
	["4 cleaners staggered, 8 rings", 4, 8, 2, [0.2, 0.4, 0.7, 1.0]],
	["2 cleaners together, 12 rings, 6 tiles", 2, 12, 6, [1.0, 1.0]],
	["4 cleaners staggered, 12 rings, 6 tiles", 4, 12, 6, [0.2, 0.4, 0.7, 1.0]],
]


static func run(g: SphereGrid, host: Node, layout: Array, policy: String, budget: int, rng_seed: int = 176, stop_at_far: bool = false) -> Dictionary:
	var p := Probe.new()
	var crew := p.build(g, policy, budget, rng_seed)
	host.add_child(crew)
	var n: int = layout[1]
	var patch: Array = [Probe.HUB]
	for nb: int in g.neighbors(Probe.HUB):
		if patch.size() < n:
			patch.append(nb)
	var far: int = g.cells_around(Probe.HUB, int(layout[2]))[-1]
	var island: Array = [far]
	var i := 0
	while island.size() < int(layout[3]):
		for nb: int in g.neighbors(island[i]):
			if island.size() < int(layout[3]) and not nb in island:
				island.append(nb)
		i += 1
	p.paint(patch + island)
	for k: int in n:
		crew.cells.set_junk(patch[k], float(layout[4][k]))
		crew.spawn("scoopie", 0, patch[k], Probe.HUB)
	var area := p.around(patch)
	p.step(LIMIT_S, func() -> bool: return not p.finished.is_empty())
	var done_t := p.t
	var far_t := -1.0
	var area_t := -1.0
	var metres_at_far := 0.0
	while p.t < LIMIT_S and (far_t < 0.0 or (area_t < 0.0 and not stop_at_far)):
		p.step(1.0)
		if area_t < 0.0 and p.open_in(area) == 0:
			area_t = p.t
		if far_t < 0.0 and not p.dirty_any(island):
			far_t = p.t
			metres_at_far = p.metres
	var keep := area.duplicate()
	keep.merge(p.around(island, 0))
	var local_first := 0
	var elsewhere_first := 0
	for j: Dictionary in p.jobs:
		if float(j["t"]) >= done_t and (far_t < 0.0 or float(j["t"]) < far_t) and not bool(j["painted"]):
			if area.has(int(j["cell"])):
				local_first += 1
			else:
				elsewhere_first += 1
	host.remove_child(crew)
	crew.free()
	return {"patch_done": done_t, "far_wait": far_t - done_t if far_t >= 0.0 else -1.0, "area_wait": area_t - done_t if area_t >= 0.0 else -1.0,
		"local_first": local_first, "elsewhere_first": elsewhere_first, "metres": metres_at_far}


func test_measure() -> void:
	var g := Probe.new_grid()
	var only := OS.get_environment("F176_RULE")
	for layout: Array in LAYOUTS:
		for rule: Array in RULES:
			if only != "" and str(rule[0]) != only:
				continue
			var r := run(g, self, layout, str(rule[0]), int(rule[1]))
			print("[f176] %-40s %-9s far order done %s after the patch, rings beside clean after %s, unpainted first: %d beside + %d elsewhere, %.0f m driven" % [
				layout[0], str(rule[0]) + (" %d" % int(rule[1]) if rule[0] == "bounded" else ""),
				("%5.0f s" % r.far_wait) if r.far_wait >= 0.0 else "never", ("%5.0f s" % r.area_wait) if r.area_wait >= 0.0 else "never",
				r.local_first, r.elsewhere_first, r.metres])
	pass_test("measured")
