class_name OrbitMigrate
extends RefCounted
## [orbB] Old (flat) saves onto the walkable globe. A flat save keeps its whole-planet survey in
## GameState.planet_state: PlanetData at level 6 (40,962 cells), where every district hex wrote
## its junk left to its planet cell (slice.gd slice_cells / collect_piece). The globe is level 7
## (Verdance, f = 128) and the grid is hierarchical: a level-6 id is the same level-7 id, and
## every other level-7 cell is the midpoint of a level-6 edge, so its parent is the nearer of its
## two level-6 neighbours. Each changed level-6 cell's junk fraction is spread over the level-7
## cells it covers; base levels and robots move to the nearest globe hub; Lumi starts on the start
## site with the cargo he had.
## Only planets whose globe is level 7 can take a level-6 survey (the other sizes start fresh).

const FROM_LEVEL: int = 6
const HUB_MATCH_M: float = 450.0  # an old base this close to a globe hub keeps its level there


## True when GameState holds a flat game this globe can take (and no globe save yet).
static func can_migrate(globe_freq: int) -> bool:
	var ps: Dictionary = GameState.planet_state
	return GameState.orbit.is_empty() and not ps.is_empty() and int(ps.get("level", -1)) == FROM_LEVEL \
		and globe_freq == (1 << (FROM_LEVEL + 1))


## Level-6 parent of every level-7 cell (exact, from the hierarchy).
static func parents(grid: SphereGrid) -> PackedInt32Array:
	var n6: int = SphereGrid.cells_at_level(FROM_LEVEL)
	var n: int = grid.cell_count()
	var out := PackedInt32Array()
	out.resize(n)
	for i: int in n:
		if i < n6:
			out[i] = i
			continue
		var best: int = -1
		var best_d: float = -2.0
		for k: int in grid.nbr_count[i]:
			var j: int = grid.nbr[i * SphereGrid.MAX_N + k]
			if j < n6:
				var d: float = grid.centers[i].dot(grid.centers[j])
				if d > best_d:
					best_d = d
					best = j
		out[i] = best if best >= 0 else grid.walk(grid.centers[i], 0)
	return out


## Applies the flat survey to the globe's cells (call after the sites are reserved, before the
## field is made). Returns a report {cells, changed6, hubs, ...} for the log and tests.
static func apply(globe: OrbitPlanet) -> Dictionary:
	var ps: Dictionary = GameState.planet_state
	var seed6: int = int(ps.get("seed", globe.seed_value))
	var base := PlanetData.new(seed6, FROM_LEVEL, 10.0)  # what the flat survey started from
	base.mix = CradleMode.planet_mix()
	base.generate()
	var was := PlanetData.new(seed6, FROM_LEVEL, 10.0)
	was.mix = base.mix
	was.generate()
	var ok: bool = was.apply_dict(ps)
	var report: Dictionary = {"ok": ok, "changed6": 0, "cells": 0, "cleaned": 0, "hubs": {}}
	if not ok:
		return report
	# Fraction of junk left per level-6 cell (1 = untouched), and what it became.
	var left6 := PackedFloat32Array()
	left6.resize(was.cell_count())
	left6.fill(1.0)
	var clean6 := PackedByteArray()
	clean6.resize(was.cell_count())
	for c: int in was.cell_count():
		if was.state[c] == PlanetData.State.WATER:
			continue
		var b: float = base.junk[c]
		if was.state[c] != base.state[c] and was.state[c] != PlanetData.State.JUNK:
			clean6[c] = was.state[c]
			left6[c] = 0.0
			report["changed6"] = int(report["changed6"]) + 1
		elif was.junk[c] < b - 0.001:
			left6[c] = clampf(was.junk[c] / maxf(b, 0.001), 0.0, 1.0)
			report["changed6"] = int(report["changed6"]) + 1
	var cells: SphereCells = globe.cells
	var par: PackedInt32Array = parents(globe.grid)
	for i: int in cells.n:
		var p: int = par[i]
		if left6[p] >= 1.0 or cells.state[i] == PlanetData.State.WATER:
			continue
		report["cells"] = int(report["cells"]) + 1
		if clean6[p] != 0:
			cells.junk[i] = 0.0
			cells.state[i] = clean6[p]
			report["cleaned"] = int(report["cleaned"]) + 1
		else:
			cells.junk[i] = cells.junk[i] * left6[p]
			if SphereCells.clean_left(cells.junk[i]) and cells.state[i] == 0:  # [v2feel]
				cells.state[i] = 1
				report["cleaned"] = int(report["cleaned"]) + 1
	cells.refresh_all()
	report["hubs"] = hub_levels(globe, base)
	report["crew"] = crew(globe, base)
	return report


## The globe site an old base stands for: the start site for the first one, else the site near it (-1: none).
static func site_of(globe: OrbitPlanet, base: PlanetData, hi: int) -> int:
	if hi < 0 or hi >= base.hubs.size():
		return -1
	if hi == 0:
		return 0
	var dir: Vector3 = base.grid.centers[base.hubs[hi]]
	var best: int = -1
	var best_m: float = HUB_MATCH_M
	for s: Dictionary in globe.sites:
		var m: float = globe.grid.great_circle_m(dir, globe.grid.centers[int(s["cell"])])
		if m < best_m:
			best_m = m
			best = int(s["index"])
	return best


## Old bases (GameState.districts by hub index) -> {globe site index: {level}} for the bases that
## sit near a globe hub (the start district always maps to the start site).
static func hub_levels(globe: OrbitPlanet, base: PlanetData) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in GameState.districts:
		var best: int = site_of(globe, base, int(str(k)))
		if best < 0:
			continue
		var lvl: int = int((GameState.districts[k] as Dictionary).get("hub_level", 1))
		var key: String = str(best)
		var cur: int = int((out.get(key, {"level": 1}) as Dictionary)["level"])
		out[key] = {"level": maxi(cur, lvl)}
	return out


## [oldsaves] The robots of every flat district as the globe crew saves them (SphereCrew.from_dict), each at the
## site its base stands for; those of a base with no site near it join the start site. Their places in the
## district mean nothing here, so they wait in rings round the base ("placed" false: moved clear of its machines).
static func crew(globe: OrbitPlanet, base: PlanetData) -> Dictionary:
	var districts: Dictionary = {}
	for k: Variant in GameState.districts:
		districts[int(str(k))] = GameState.districts[k]
	var here: Dictionary = GameState.world if GameState.flat_world == null else GameState.flat_world
	if here.has("robots"):
		districts[GameState.current_hub] = here
	var out: Array = []
	var at_site: Dictionary = {}
	for hi: int in districts:
		var list: Variant = (districts[hi] as Dictionary).get("robots")
		if not (list is Array):
			continue
		var cell: int = int(globe.sites[maxi(site_of(globe, base, hi), 0)]["cell"])
		for r: Variant in list:
			if not (r is Dictionary) or not (r as Dictionary).has("type"):
				continue
			var n: int = int(at_site.get(cell, 0))
			at_site[cell] = n + 1
			var up: Vector3 = globe.grid.centers[cell]
			var side: Vector3 = SphereMath.any_perpendicular(up).rotated(up, float(n) * 2.4)
			var dir: Vector3 = SphereMath.advance(up, side, (9.0 + 1.6 * sqrt(float(n))) / globe.grid.radius_m)[0]
			out.append({"name": str(r.get("name", "")), "type": str(r["type"]), "tier": int(r.get("tier", 0)), "role": str(r.get("job", "")),
				"hub": cell, "dir": [dir.x, dir.y, dir.z], "placed": false})
	return {} if out.is_empty() else {"robots": out}


## The start site's per-hub dict (GameState.world on the globe) from the flat district's: only
## the keys that hold no flat positions or hex ids come over.
const HUB_WORLD_KEYS: Array[String] = ["hub_level", "hub_scrubbers", "camp", "trash_bin", "composter_level", "telescope"]


static func hub_world() -> Dictionary:
	var src: Dictionary = GameState.world if GameState.flat_world == null else GameState.flat_world
	var out: Dictionary = {}
	for k: String in HUB_WORLD_KEYS:
		if src.has(k):
			out[k] = (src[k] as Variant)
	out = out.duplicate(true)
	# Every yard had its trash bin then. The played ground that shows it ("field") stays behind.
	if src.has("field"):
		var camp: Dictionary = out.get_or_add("camp", {})
		if not camp.has("bin"):
			camp["bin"] = true
	return out


## Lumi's cargo from the flat district he was in ({compartment, carried}); his position is not
## kept (he starts on the start site).
static func lumi_cargo() -> Dictionary:
	var src: Dictionary = GameState.world if GameState.flat_world == null else GameState.flat_world
	var pd: Dictionary = src.get("patch", {})
	return {"compartment": pd.get("compartment", {}), "carried": pd.get("carried", [])}
