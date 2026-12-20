extends RefCounted
## O039: census of the administrative sections (hub regions) on one live world, and of who can
## finish each counted cell. Every count is made from the raw packed arrays with its own rule
## (BFS rings per site, own multiplicity map), then compared with what production reads
## (SiteManager.regions / _region_of / _extra_regions / region_at / region_counts / planet_counts,
## HubPlan entries and chains, SphereWork.rings_for, SphereCrew.region_m, BaseKeepers regions).

const WATER := 5
const RINGS := SiteManager.REGION_RINGS

var g: OrbitPlanet
var so: Node
var sm: SiteManager
var cells: SphereCells
var grid: SphereGrid
var field: SphereField
var pid: String
var ring_of: Array[Dictionary] = []   # per site: cell -> ring index (own BFS, 0..RINGS)
var mult: Dictionary = {}             # cell -> number of site regions containing it
var first_owner: Dictionary = {}      # cell -> first site whose region holds it
var crew_rings: int = 0
var crew_lim: float = 0.0


func _init(p_g: OrbitPlanet, p_so: Node) -> void:
	g = p_g
	so = p_so
	sm = g.site_manager
	cells = g.cells
	grid = g.grid
	field = g.field
	pid = sm.planet_id
	crew_rings = SphereWork.rings_for(grid, pid)
	crew_lim = (crew_rings + 0.5) * 17.35  # SphereCrew.region_m()


func _bfs(start: int, rings: int) -> Dictionary:
	var out: Dictionary = {start: 0}
	var front := PackedInt32Array([start])
	for r: int in range(1, rings + 1):
		var nxt := PackedInt32Array()
		for c: int in front:
			for nb: int in grid.neighbors(c):
				if not out.has(nb):
					out[nb] = r
					nxt.append(nb)
		front = nxt
	return out


func _counts(c: int) -> bool:
	return cells.state[c] != WATER and not cells.has_flag(c, SphereCells.F_HUB)


static func _v(v: Vector2i) -> String:
	return "%d/%d" % [v.x, v.y]


## Sections: membership, ownership, double counting, unassigned land, crew and keeper reach,
## and the goals that read a section. Returns the number of FAIL lines.
func census() -> int:
	var fails := 0
	var n_sites := g.sites.size()
	var spec_hubs := int(GlobeSpec.of(pid)["hub_count"])
	var bad_index := 0
	for k: int in n_sites:
		if int(g.sites[k].get("index", k)) != k:
			bad_index += 1
	print("[o039] sites=%d globe_spec.hub_count=%d planet.hubs=%d sm.regions=%d sm.sites_is_globe_sites=%s index_mismatch=%d" % [
		n_sites, spec_hubs, (g.get("planet") as PlanetData).hubs.size() if g.get("planet") is PlanetData else -1,
		sm.regions.size(), str(sm.sites == g.sites), bad_index])
	if bad_index > 0 or sm.regions.size() != n_sites:
		fails += 1
		print("[o039] FAIL site list and region list disagree")
	# Own rings per site, compare with production regions.
	ring_of.clear()
	mult.clear()
	first_owner.clear()
	var region_mismatch := 0
	for i: int in n_sites:
		var r := _bfs(int(g.sites[i]["cell"]), RINGS)
		ring_of.append(r)
		var prod: PackedInt32Array = sm.regions[i]
		var dup_in_region := prod.size() - _uniq(prod)
		if prod.size() != r.size() or dup_in_region != 0:
			region_mismatch += 1
			print("[o039] FAIL hub%d production region %d cells (%d repeated) vs own BFS %d" % [i, prod.size(), dup_in_region, r.size()])
		for c: int in r:
			mult[c] = int(mult.get(c, 0)) + 1
			if not first_owner.has(c):
				first_owner[c] = i
	fails += region_mismatch
	# Ownership tables.
	var own_bad := 0
	var extra_missing := 0
	var region_at_bad := 0
	for c: int in first_owner:
		if int(sm._region_of.get(c, -1)) != int(first_owner[c]):
			own_bad += 1
	if sm._region_of.size() != first_owner.size():
		own_bad += absi(sm._region_of.size() - first_owner.size())
	var overlap := 0
	var overlap_counted := 0
	var pairs: Dictionary = {}
	for i: int in n_sites:
		for c: int in ring_of[i]:
			if int(first_owner[c]) == i:
				continue
			overlap += 1
			if _counts(c):
				overlap_counted += 1
			var key := "%d-%d" % [int(first_owner[c]), i]
			pairs[key] = int(pairs.get(key, 0)) + 1
			if not sm._extra_regions.has(Vector2i(c, i)):
				extra_missing += 1
			if sm.region_at(c, i) != i:
				region_at_bad += 1
	print("[o039] ownership: _region_of=%d own_union=%d owner_mismatch=%d overlap_pairs=%d (counted %d) by_pair=%s extra_missing=%d region_at_bad=%d" % [
		sm._region_of.size(), first_owner.size(), own_bad, overlap, overlap_counted, JSON.stringify(pairs), extra_missing, region_at_bad])
	if own_bad > 0 or extra_missing > 0 or region_at_bad > 0:
		fails += 1
		print("[o039] FAIL ownership tables disagree with the region rings")
	# Double counting: sum of per-section counts vs the planet count.
	var sum := Vector2i.ZERO
	for i: int in n_sites:
		sum += sm.region_counts(i)
	var pc := sm.planet_counts()
	var own_pc := Vector2i.ZERO
	for c: int in first_owner:
		if _counts(c):
			own_pc.y += 1
			if not cells.is_dirty(c):
				own_pc.x += 1
	print("[o039] counts: sum(region_counts)=%s planet_counts=%s own=%s double_counted=%d all_regions=%s" % [_v(sum), _v(pc), _v(own_pc), sum.y - pc.y, str(sm.all_regions_count())])
	if pc != own_pc:
		fails += 1
		print("[o039] FAIL planet_counts disagrees with the own union")
	# Unassigned land: land, not hub ground, in no section.
	var un := 0
	var un_dirty := 0
	var un_grow := 0
	var un_dirty_beyond := 0
	var land := 0
	var cut: Array[float] = []
	var origins: Array[Vector3] = []
	for i: int in n_sites:
		origins.append(grid.centers[int(g.sites[i]["cell"])])
	var reach_r := float(RINGS) * 17.3 + SiteManager.GROW_MAX_M
	var cutoff := cos(minf(PI, reach_r / grid.radius_m))
	for c: int in cells.n:
		if not _counts(c):
			continue
		land += 1
		if first_owner.has(c):
			continue
		un += 1
		var dirty := cells.is_dirty(c)
		if dirty:
			un_dirty += 1
		var grows := false
		for o: Vector3 in origins:
			if grid.centers[c].dot(o) >= cutoff:
				grows = true
				break
		if grows:
			un_grow += 1
		elif dirty:
			un_dirty_beyond += 1
	print("[o039] unassigned land: %d of %d non-hub land cells in no section (dirty %d); inside a hub's growth reach %d; dirty and beyond every growth reach %d" % [un, land, un_dirty, un_grow, un_dirty_beyond])
	# Ring histogram of counted cells against the crew section.
	var outer := 0
	var out_disc := 0
	var out_disc_home := 0
	var in_disc_uncounted := 0
	var by_hub_out: Dictionary = {}
	var outer_by: Dictionary = {}
	for c: int in first_owner:
		if not _counts(c):
			continue
		var o := int(first_owner[c])
		if int(ring_of[o][c]) > crew_rings:
			outer += 1
			outer_by[o] = int(outer_by.get(o, 0)) + 1
		if not _in_any_disc(c, false):
			out_disc += 1
			by_hub_out[o] = int(by_hub_out.get(o, 0)) + 1
			if o == 0:
				out_disc_home += 1
	for i: int in n_sites:
		for c: int in grid.cells_around(int(g.sites[i]["cell"]), crew_rings + 3):
			if _counts(c) and not first_owner.has(c) and grid.distance_m(c, int(g.sites[i]["cell"])) < crew_lim:
				in_disc_uncounted += 1
	print("[o039] counted cells past crew ring %d by owner (OrbitCrews.catch_up's hex region misses them while away): %s" % [crew_rings, JSON.stringify(outer_by)])
	print("[o039] crew section: SphereWork.rings_for=%d (crew disc %.1f m) vs counted REGION_RINGS=%d; counted cells past ring %d of owner=%d; counted cells outside every crew disc=%d (home %d) by_hub=%s; uncounted land inside a crew disc=%d" % [
		crew_rings, crew_lim, RINGS, crew_rings, outer, out_disc, out_disc_home, JSON.stringify(by_hub_out), in_disc_uncounted])
	fails += _goals()
	return fails


func _uniq(a: PackedInt32Array) -> int:
	var d: Dictionary = {}
	for c: int in a:
		d[c] = true
	return d.size()


## Whether some hub's crew can claim c: the distance disc (SphereCrew._local_cell), plus on
## Verdance a woken far yard's 18-ring survey (SphereCrew._survey_for) when far_survey.
func _in_any_disc(c: int, far_survey: bool) -> bool:
	for i: int in g.sites.size():
		var h := int(g.sites[i]["cell"])
		if grid.distance_m(c, h) < crew_lim:
			return true
		if far_survey and pid == "verdance" and i > 0 and crew_rings < RINGS and ring_of[i].has(c):
			return true
	return false


## Section-reading goals: HubPlan clean steps vs their section, planet_pct targets vs the count.
func _goals() -> int:
	var fails := 0
	var pc := sm.planet_counts()
	var lines: PackedStringArray = []
	for e: Dictionary in HubPlan.entries(pid):
		var s := int(e.get("site", -1))
		if s < 0 or s >= g.sites.size():
			fails += 1
			print("[o039] FAIL HubPlan entry %s names site %d, planet has %d" % [JSON.stringify(e).left(80), s, g.sites.size()])
			continue
		for st: Dictionary in HubPlan.chain(pid, s):
			if str(st.get("do", "")) != "clean":
				continue
			var need := int(st.get("hexes", 8))
			var rc := sm.region_counts(s)
			var dirty := rc.y - rc.x
			lines.append("hub%d need %d of %s (dirty %d)" % [s, need, _v(rc), dirty])
			if dirty < need:
				print("[o039] note hub%d clean step asks %d, section has %d dirty (card clamps need to new clears + dirty)" % [s, need, dirty])
	print("[o039] hub clean steps: %s" % "; ".join(lines))
	var tg: PackedStringArray = []
	for f: String in ["res://data/objectives.json", "res://data/goals.json"]:
		_collect_pct(JSON.parse_string(FileAccess.get_file_as_string(f)), tg)
	var k := Homeward.current_planet()
	print("[o039] planet_pct targets in data: %s | leave_pct=%.3f cap_for=%.3f -> need %d of %d counted cells for 100%%" % [
		" ".join(tg), Homeward.leave_pct(k) if k >= 0 else -1.0, Homeward.cap_for(k) if k >= 0 else -1.0, pc.y, pc.y])
	return fails


func _collect_pct(v: Variant, out: PackedStringArray) -> void:
	if v is Dictionary:
		var d: Dictionary = v
		if str(d.get("type", "")) == "planet_pct":
			out.append("%s:%s%s" % [str(d.get("id", "?")), str(d.get("target", "?")), ("@" + str(d.get("_planet", d.get("planet", "")))) if d.has("planet") or d.has("_planet") else ""])
		for k: Variant in d:
			_collect_pct(d[k], out)
	elif v is Array:
		for x: Variant in v:
			_collect_pct(x, out)


## Lays every dirty counted cell and asks who can finish the ones with nothing to scoop.
## Lumi needs a piece (O031); a crew needs the cell inside some hub's claim disc (or a woken
## Verdance yard's survey, or the home crew's Bellford banks); a keeper needs a far section
## (BaseKeepers skips hub 0 unless data says home: true).
func finishers() -> int:
	var t0 := Time.get_ticks_msec()
	var keep_home := bool(BaseKeepers.cfg().get("home", false))
	var crossing: Object = null
	var crews: Variant = so.get("crews")
	if crews is OrbitCrews and (crews as OrbitCrews).crew != null:
		crossing = (crews as OrbitCrews).crew.get("crossing")
	var dirty := 0
	var empty: Array[int] = []
	for c: int in first_owner:
		if not _counts(c) or not cells.is_dirty(c):
			continue
		dirty += 1
		field.materialize(c)
		field.relocate_blocked(c)
		var alive := 0
		for p: int in field.pieces_in(c):
			if field.piece_alive[p] == 1:
				alive += 1
		if alive == 0:
			empty.append(c)
	print("[o039] laid %d dirty counted cells in %d ms: %d hold junk on the ledger with no piece (keep_home=%s, crossing=%s)" % [dirty, Time.get_ticks_msec() - t0, empty.size(), str(keep_home), str(crossing != null)])
	var stuck: Array[int] = []
	var by: Dictionary = {}
	for c: int in empty:
		var o := int(first_owner[c])
		var who: PackedStringArray = []
		if _in_any_disc(c, true):
			who.append("crew")
		if crossing and bool(crossing.call("includes", c)):
			who.append("bellford")
		for i: int in g.sites.size():
			if (i > 0 or keep_home) and ring_of[i].has(c):
				who.append("keeper%d" % i)
				break
		var live := ""
		if crews is OrbitCrews and (crews as OrbitCrews).crew != null and o == 0:
			# The home crew's own claim rule and land graph (SphereCrew._local_cell, haul_land).
			var cr: SphereCrew = (crews as OrbitCrews).crew
			var bank := "west" if crossing and (crossing.get("west") as Dictionary).has(c) else ("east" if crossing and (crossing.get("east") as Dictionary).has(c) else "none")
			live = " live_home_crew: local=%s land=%s bank=%s" % [str(cr._local_cell(cr.hub_cell, c, cr.region_m(), {})), str(cr.haul_land(cr.hub_cell, c).has(c)), bank]
			# The same question once the Bellford bridge is repaired (flag only, restored after).
			var was: Variant = GameState.flags.get(Bellford.FLAG_FIXED, null)
			GameState.flags[Bellford.FLAG_FIXED] = true
			live += " land_after_bridge=%s" % str(cr.haul_land(cr.hub_cell, c).has(c))
			if was == null:
				GameState.flags.erase(Bellford.FLAG_FIXED)
			else:
				GameState.flags[Bellford.FLAG_FIXED] = was
			cr.haul_land(cr.hub_cell, -1)  # re-key the road cache to the real flag
		var key := "+".join(who) if not who.is_empty() else "NOBODY"
		by[key] = int(by.get(key, 0)) + 1
		var h := int(g.sites[o]["cell"])
		var line := "[o039]   empty cell %d owner hub%d ring %d d=%.1fm (crew disc %.1fm) finishers=%s%s" % [c, o, int(ring_of[o][c]), grid.distance_m(c, h), crew_lim, key, live]
		if who.is_empty():
			stuck.append(c)
			print(line)
		elif empty.size() <= 120:
			print(line)
	print("[o039] empty cells by finisher: %s" % JSON.stringify(by))
	if not stuck.is_empty():
		print("[o039] FAIL %d counted cells can be finished by nobody (no piece for Lumi, outside every crew disc, home section has no keeper): planet %% cannot reach 100%%" % stuck.size())
		return 1
	return 0


## Build every hub town (as visiting each base does), the O031 way.
func build_towns(tree: SceneTree) -> void:
	sm.set_process(false)
	for i: int in range(1, g.sites.size()):
		if sm.prefabs[i] != null:
			continue
		var p: SitePrefab = sm.build_hub(i, true)
		for k: int in 900:
			if not is_instance_valid(p) or p.is_built:
				break
			await tree.process_frame
		for k: int in 3:
			await tree.process_frame
		print("[o039] town hub%d built=%s planet_counts=%s" % [i, str(is_instance_valid(p) and p.is_built), _v(sm.planet_counts())])
		if is_instance_valid(p):
			sm.free_hub(i)
			await tree.process_frame
	sm.set_process(true)


## Live claim check: with every far yard woken (HubPlan state, in memory only), how many counted
## cells outside every crew disc does the real SphereCrew accept as its own work
## (SphereCrew._local_cell with SphereCrew._survey_for, as _free_target asks)?
func claim_check() -> int:
	var crews: Variant = so.get("crews")
	if not (crews is OrbitCrews) or (crews as OrbitCrews).crew == null:
		print("[o039] claim_check: no live crew")
		return 0
	var cr: SphereCrew = (crews as OrbitCrews).crew
	var saved: Dictionary = {}
	for i: int in range(1, g.sites.size()):
		saved[i] = HubPlan.state(i).get("woken", null)
		HubPlan.state(i)["woken"] = true
	cr._surveys.clear()
	var out_disc := 0
	var claimable := 0
	var by: Dictionary = {}
	for c: int in first_owner:
		if not _counts(c) or _in_any_disc(c, false):
			continue
		out_disc += 1
		var o := int(first_owner[c])
		var h := int(g.sites[o]["cell"])
		var ok := cr.hubs.has(h) and cr._local_cell(h, c, cr.region_m(), cr._survey_for(h))
		if ok:
			claimable += 1
		else:
			by[o] = int(by.get(o, 0)) + 1
	for i: int in saved:
		if saved[i] == null:
			HubPlan.state(i).erase("woken")
		else:
			HubPlan.state(i)["woken"] = saved[i]
	cr._surveys.clear()
	print("[o039] claim_check (all far yards woken): counted cells outside every crew disc=%d, claimed by their own yard's crew=%d, unclaimed by_hub=%s" % [out_disc, claimable, JSON.stringify(by)])
	return 0


## Away experiment: one scoopie per hub (SphereCrew.spawn, as HubPurpose._dev_chain does), every
## far yard woken (in memory), then OrbitCrews.catch_up for a very long absence: the real
## "your robots keep working while we're away" path. Reports what is left of the planet %.
func away_check() -> int:
	var crews: Variant = so.get("crews")
	if not (crews is OrbitCrews) or (crews as OrbitCrews).crew == null:
		print("[o039] away_check: no live crew")
		return 0
	var oc: OrbitCrews = crews
	var cr: SphereCrew = oc.crew
	for i: int in range(1, g.sites.size()):
		HubPlan.state(i)["woken"] = true
	cr._surveys.clear()
	oc._regions.clear()
	for i: int in g.sites.size():
		var hc := int(g.sites[i]["cell"])
		if cr.hub_robots(hc).is_empty():
			cr.spawn("scoopie", 0, cr.depot_of(hc), hc)
	var before := sm.planet_counts()
	var res: Dictionary = {}
	for k: int in 6:
		res = oc.catch_up(1.0e7)
	var after := sm.planet_counts()
	var left_by: Dictionary = {}
	var left_ring_ok := 0
	for c: int in first_owner:
		if _counts(c) and cells.is_dirty(c):
			var o := int(first_owner[c])
			left_by[o] = int(left_by.get(o, 0)) + 1
			if int(ring_of[o][c]) <= crew_rings:
				left_ring_ok += 1
	print("[o039] away_check: robots=%d, planet_counts %s -> %s (%.2f%%), counted dirty left by owner=%s, of which inside the crew rings=%d" % [
		cr.robots().size(), _v(before), _v(after), 100.0 * after.x / maxf(1.0, after.y), JSON.stringify(left_by), left_ring_ok])
	return 0
