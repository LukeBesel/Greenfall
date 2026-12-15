extends RefCounted
## F216: for every water cell of the home region, where the crew's rule and
## the prototype put a load, checked against real routes.

const Fixture := preload("res://tools/fable/f216/wend_fixture.gd")
const Handoff := preload("res://systems/fable/f216/handoff.gd")


## Metres of a real hauler route from the scale to `cell`; -1 without one.
static func road_m(crew: SphereCrew, hub: int, cell: int) -> float:
	var from := crew.land_cell(crew.depot_of(hub))
	if from == cell:
		return 0.0
	var p := crew.route(from, cell, "haul")
	if p.is_empty() or p[-1] != cell:
		return -1.0
	var m := 0.0
	for i: int in range(1, p.size()):
		m += crew.grid.distance_m(p[i - 1], p[i])
	return m


## Metres through water cells from `from` to the water beside bank cell `bank`, plus the last
## step ashore; -1 when that bank is not on this water.
static func water_m(crew: SphereCrew, from: int, bank: int) -> float:
	var g := crew.grid
	var goal := {}
	for nb: int in g.neighbors(bank):
		if crew.cells.state[nb] == 5:
			goal[nb] = true
	var dist := {from: 0.0}
	var heap: Array = [[0.0, from]]
	while not heap.is_empty():
		var top: Array = Handoff._pop(heap)
		var c: int = top[1]
		if float(top[0]) > float(dist[c]) + 0.001:
			continue
		if goal.has(c):
			return float(top[0]) + g.distance_m(c, bank)
		if float(top[0]) > 2000.0:
			break
		for nb: int in g.neighbors(c):
			if crew.cells.state[nb] != 5:
				continue
			var nd := float(top[0]) + g.distance_m(c, nb)
			if nd < float(dist.get(nb, INF)) - 0.001:
				dist[nb] = nd
				Handoff._push(heap, [nd, nb])
	return -1.0


static func run(fx: Fixture, crew: SphereCrew, h: Handoff) -> Dictionary:
	var g := crew.grid
	var hub := fx.home
	var out := {"water": 0, "base_unreach": 0, "new_unreach": 0, "no_point": 0, "differ": 0,
		"base_water": 0.0, "base_land": 0.0, "new_water": 0.0, "new_land": 0.0, "base_over_land": 0,
		"worst_gain": 0.0, "worst_cell": -1, "worse": 0, "base_wet": 0, "new_wet": 0, "rows": []}
	h.build()
	var road_cache := {}
	for c: int in fx.waters(crew):
		out["water"] += 1
		var base := g.cell_at(crew._shore_of(c, hub))
		var k := h.point(c)
		if k < 0:
			out["no_point"] += 1
			k = base
		for cell: int in [base, k]:
			if not road_cache.has(cell):
				road_cache[cell] = road_m(crew, hub, cell)
		var bl: float = road_cache[base]
		var nl: float = road_cache[k]
		if bl < 0.0 or crew.cells.state[base] == 5:
			out["base_unreach"] += 1
		if nl < 0.0 or crew.cells.state[k] == 5:
			out["new_unreach"] += 1
		if crew.cells.state[base] == 5:
			out["base_wet"] += 1
		if crew.cells.state[k] == 5:
			out["new_wet"] += 1
		var bw := water_m(crew, c, base)
		if bw < 0.0:
			out["base_over_land"] += 1
			bw = g.distance_m(c, base)
		var nw: float = float(h.field[c]["water_m"]) if h.field.has(c) else bw
		out["base_water"] += bw
		out["new_water"] += nw
		out["base_land"] += maxf(bl, 0.0)
		out["new_land"] += maxf(nl, 0.0)
		if base != k:
			out["differ"] += 1
		var gain := (bw + bl) - (nw + nl)
		if gain < -0.5:
			out["worse"] += 1
		if gain > float(out["worst_gain"]):
			out["worst_gain"] = gain
			out["worst_cell"] = c
		(out["rows"] as Array).append([c, base, k, bw, bl, nw, nl])
	return out


static func line(a: Dictionary) -> String:
	var n := maxf(float(a["water"]), 1.0)
	return "%d water cells | unreachable: crew rule %d, prototype %d (no bank on the roads %d) | different bank %d | mean metres through water: crew %.1f, prototype %.1f | mean road m to the scale: crew %.1f, prototype %.1f | crew's bank not on the boat's water %d | prototype longer in total on %d cells | biggest saving %.0f m at cell %d" % [
		a["water"], a["base_unreach"], a["new_unreach"], a["no_point"], a["differ"], a["base_water"] / n, a["new_water"] / n,
		a["base_land"] / n, a["new_land"] / n, a["base_over_land"], a["worse"], a["worst_gain"], a["worst_cell"]]
