extends RefCounted
## X024: per world, which counted cells no robot can ever clean, and why; the crew-only ceiling of
## the planet % against the 15% departure gate, the O001 exit gates and exact 100%.
## Built on tools/opus/o062/island_ledger.gd (O062) and O039's ring finding.
##
## Counted cells: union of cells_around(site, SiteManager.REGION_RINGS), not water, not F_HUB (the
## planet % rule, own implementation as O031/O062).
## Robot finishers modelled (production predicates, every base woken):
##   live  - SphereCrew._free_target's area: distance < region_m() (plus Verdance's 18-ring survey on
##           a woken far base, _survey_for) and joined to the base's scale (haul_land, full flood).
##   away  - OrbitCrews._region_lists: SphereWork.region(hub, _land_rings) filtered by haul_land
##           (the catch-up while Lumi is on another planet).
##   keep  - BaseKeepers: any cell of a woken FAR hub's regions[i] (18 rings, no reach check), only
##           while Lumi is on the planet at another hub; never the home region (keep.home false).
## "Diff B" columns: O039's diff B (every base's survey is 18 rings on worlds whose crew rings < 18).
## Lumi volume: cells.junk[c] * SphereField.FLAT_HEX_VOL (407 per full land cell).

const WATER := 5

var so: Node
var w: Node
var g: OrbitPlanet
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var crew: SphereCrew
var pid: String
var owner: Dictionary = {}  # cell -> first site index (as SiteManager._region_of)
var counted := PackedInt32Array()


func _init(p_so: Node) -> void:
	so = p_so
	w = so.get("w")
	g = so.get("globe")
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	crew = (w.get("fleet") as SphereFleet).crew
	pid = str(g.get("planet_id"))
	for i: int in g.sites.size():
		for c: int in grid.cells_around(int(g.sites[i]["cell"]), SiteManager.REGION_RINGS):
			if not owner.has(c):
				owner[c] = i
	for c: int in owner:
		if cells.state[c] != WATER and (cells.flags[c] & SphereCells.F_HUB) == 0:
			counted.append(c)


func _kind(i: int) -> String:
	if i == 0:
		return "home"
	return "main" if HubPlan.is_main(pid, i) else "optional"


func _rank(k: String) -> int:
	return {"home": 0, "main": 1, "optional": 2}.get(k, 3)


func report(_lumi: bool) -> int:
	var t0 := Time.get_ticks_msec()
	var n := counted.size()
	var lim := crew.region_m()
	var rings := crew.rings
	var survey18 := pid == "verdance" and rings < SiteManager.REGION_RINGS
	print("[x024] planet=%s counted=%d sites=%d crew rings=%d region_m=%.1f crossing=%s" % [pid, n, g.sites.size(), rings, lim, str(crew.crossing != null)])
	var land_of: Array[Dictionary] = []
	var ring_live: Array[Dictionary] = []   # cells_around(hc, 18) for the survey/diff B
	var ring_away: Array[Dictionary] = []   # away region (rings per _land_rings)
	var ring_away_b: Array[Dictionary] = []
	for i: int in g.sites.size():
		var hc := int(g.sites[i]["cell"])
		var full := crew.haul_land(hc, -2)
		while crew._frontiers.has(hc):
			full = crew.haul_land(hc, -2)
		land_of.append(full)
		var r18 := {}
		for c: int in grid.cells_around(hc, SiteManager.REGION_RINGS):
			r18[c] = true
		ring_live.append(r18)
		var ra := {}
		var ar := SiteManager.REGION_RINGS if (survey18 and i > 0) else rings
		for c: int in grid.cells_around(hc, ar):
			ra[c] = true
		ring_away.append(ra)
		var rb := {}
		for c: int in grid.cells_around(hc, maxi(rings, SiteManager.REGION_RINGS) if rings < SiteManager.REGION_RINGS else rings):
			rb[c] = true
		ring_away_b.append(rb)
	# Land components (no horizon) and which have a base.
	var comp := PackedInt32Array()
	comp.resize(grid.cell_count())
	comp.fill(-1)
	var nc := 0
	for c: int in counted:
		if comp[c] >= 0:
			continue
		var st := PackedInt32Array([c])
		comp[c] = nc
		while not st.is_empty():
			var x: int = st[st.size() - 1]
			st.resize(st.size() - 1)
			for nb: int in grid.neighbors(x):
				if comp[nb] < 0 and cells.state[nb] != WATER:
					comp[nb] = nc
					st.append(nb)
		nc += 1
	var based := {}
	for i: int in g.sites.size():
		var lc := crew.land_cell(int(g.sites[i]["cell"]))
		if lc >= 0 and comp[lc] >= 0:
			based[comp[lc]] = true
	# Per cell classification.
	var live := {"home": 0, "main": 0, "optional": 0, "none": 0}
	var live_b := {"home": 0, "main": 0, "optional": 0, "none": 0}
	var away := {"home": 0, "main": 0, "optional": 0, "none": 0}
	var away_b := {"home": 0, "main": 0, "optional": 0, "none": 0}
	var why := {"ring_reach": 0, "water_cut": 0, "islet": 0}
	var why_away := {"ring_reach": 0, "water_cut": 0, "islet": 0}
	var none_owner := {"home_region": 0, "main_region": 0, "optional_region": 0}
	var none_vol := 0.0
	var none_vol_home := 0.0
	var none_away_owner := {"home_region": 0, "main_region": 0, "optional_region": 0}
	var none_away_vol := 0.0
	var none_away_vol_home := 0.0
	var none_cells: Array[int] = []
	var owners_n := {"home": 0, "main": 0, "optional": 0}
	for c: int in counted:
		owners_n[_kind(int(owner[c]))] += 1
		var best := 3
		var best_b := 3
		var best_a := 3
		var best_ab := 3
		var in_any_radius := false
		var in_any_ring := false
		for i: int in g.sites.size():
			var hc := int(g.sites[i]["cell"])
			var joined: bool = land_of[i].has(c)
			var k := _rank(_kind(i))
			var disc: bool = grid.distance_m(c, hc) < lim or (survey18 and i > 0 and ring_live[i].has(c))
			var disc_b: bool = disc or (rings < SiteManager.REGION_RINGS and ring_live[i].has(c))
			if disc:
				in_any_radius = true
			if ring_away[i].has(c):
				in_any_ring = true
			if joined:
				if disc:
					best = mini(best, k)
				if disc_b:
					best_b = mini(best_b, k)
				if ring_away[i].has(c):
					best_a = mini(best_a, k)
				if ring_away_b[i].has(c):
					best_ab = mini(best_ab, k)
		var names := ["home", "main", "optional", "none"]
		live[names[best]] += 1
		live_b[names[best_b]] += 1
		away[names[best_a]] += 1
		away_b[names[best_ab]] += 1
		var vol := float(cells.junk[c]) * SphereField.FLAT_HEX_VOL
		var ok: String = _kind(int(owner[c])) + "_region"
		if best == 3:
			none_cells.append(c)
			var r: String = "islet" if not based.has(comp[c]) else ("water_cut" if in_any_radius else "ring_reach")
			why[r] += 1
			none_owner[ok] += 1
			none_vol += vol
			if int(owner[c]) == 0:
				none_vol_home += vol
		if best_a == 3:
			var r2: String = "islet" if not based.has(comp[c]) else ("water_cut" if in_any_ring else "ring_reach")
			why_away[r2] += 1
			none_away_owner[ok] += 1
			none_away_vol += vol
			if int(owner[c]) == 0:
				none_away_vol_home += vol
	print("[x024] owners (cells by region): %s" % JSON.stringify(owners_n))
	print("[x024] LIVE best finisher: %s" % JSON.stringify(live))
	print("[x024] LIVE diffB best finisher: %s" % JSON.stringify(live_b))
	print("[x024] AWAY best finisher: %s" % JSON.stringify(away))
	print("[x024] AWAY diffB best finisher: %s" % JSON.stringify(away_b))
	print("[x024] LIVE none why: %s by region: %s vol=%.0f (home region %.0f)" % [JSON.stringify(why), JSON.stringify(none_owner), none_vol, none_vol_home])
	print("[x024] AWAY none why: %s by region: %s vol=%.0f (home region %.0f)" % [JSON.stringify(why_away), JSON.stringify(none_away_owner), none_away_vol, none_away_vol_home])
	# Shares: crew-only ceilings (cumulative).
	var f := func(d: Dictionary, keys: Array) -> float:
		var s := 0
		for k: String in keys:
			s += int(d[k])
		return 100.0 * float(s) / float(maxi(n, 1))
	print("[x024] SHARE live: home %.2f%% | +main %.2f%% | +optional %.2f%% || away: home %.2f%% | +main %.2f%% | +optional %.2f%%" % [
		f.call(live, ["home"]), f.call(live, ["home", "main"]), f.call(live, ["home", "main", "optional"]),
		f.call(away, ["home"]), f.call(away, ["home", "main"]), f.call(away, ["home", "main", "optional"])])
	print("[x024] SHARE diffB live: home %.2f%% | +main %.2f%% | +optional %.2f%% || away: home %.2f%% | +main %.2f%% | +optional %.2f%%" % [
		f.call(live_b, ["home"]), f.call(live_b, ["home", "main"]), f.call(live_b, ["home", "main", "optional"]),
		f.call(away_b, ["home"]), f.call(away_b, ["home", "main"]), f.call(away_b, ["home", "main", "optional"])])
	# Keepers add whole far regions (Lumi on planet): ceiling = crew live + far-region none cells.
	var keep_ceiling: float = f.call(live, ["home", "main", "optional"]) + 100.0 * float(int(none_owner["main_region"]) + int(none_owner["optional_region"])) / float(maxi(n, 1))
	print("[x024] SHARE live crews + keepers (Lumi on planet, all far bases woken): %.2f%%" % keep_ceiling)
	# Lumi travel: farthest none cell from home / nearest main base, and cluster count (8-neighbour flood within none set).
	var nset := {}
	for c: int in none_cells:
		nset[c] = true
	var seen := {}
	var clusters: Array = []
	for c: int in none_cells:
		if seen.has(c):
			continue
		var st2: Array[int] = [c]
		seen[c] = true
		var sz := 0
		var dmin := INF
		while not st2.is_empty():
			var x: int = st2.pop_back()
			sz += 1
			dmin = minf(dmin, grid.distance_m(x, int(g.sites[0]["cell"])))
			for nb: int in grid.neighbors(x):
				if nset.has(nb) and not seen.has(nb):
					seen[nb] = true
					st2.append(nb)
		clusters.append([sz, int(dmin), int(owner[c])])
	clusters.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("[x024] none clusters (size, m from home pad, region): %d %s" % [clusters.size(), JSON.stringify(clusters.slice(0, 12))])
	print("[x024] ledger in %d ms" % (Time.get_ticks_msec() - t0))
	return 0
