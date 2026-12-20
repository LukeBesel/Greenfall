extends RefCounted
## O178 driver (loaded at runtime by tools/opus/o178/probe.gd once the globe is up).
## Lumi has Lift I (lift_strength 1: the missing upgrade is Lift II) and no later-planet tech
## (Verdance capped at Homeward.cap_for(0) until deep_drill). A crew of three works each of the
## planet's hub sites (all far bases woken, so a Verdance yard's crew covers its whole planet-%
## region, OrbitCrews._land_rings). Each crew region is laid (SphereField.materialize) and every
## dirty cell classed with Pace.hex_clearable(field, c, Lift I).
## Then day-long stays (RemoteProgress.CAP_S) one after another: the telescope's forecast from the
## real save (snapshot_from_save + pending / estimate gain) against the real landing
## (RemoteProgress.arrive), which cells it cleaned (Lift-II-only or not), and the real survey credit
## (HomewardDirector.record_survey -> Homeward.store_current). Last: the tech arrives (deep_drill
## into Homeward.techs) and the survey runs again: the cells the crews cleaned past the cap must
## be credited then, none lost.

var g: Node
var so: Node
var fails: int = 0


func _init(p_globe: Node, p_so: Node) -> void:
	g = p_globe
	so = p_so


func _fail(msg: String) -> void:
	fails += 1
	print("[o178] FAIL " + msg)


func run(tree: SceneTree) -> int:
	var waited: int = 0
	while (SaveManager.loading() or SaveManager.in_flight()) and waited < 3000:
		await tree.process_frame
		waited += 1
	var crews: OrbitCrews = so.get("crews")
	var crew: SphereCrew = crews.crew
	var sm: SiteManager = g.get("site_manager")
	var field: SphereField = g.get("field")
	var cells: SphereCells = g.get("cells")
	var purpose: Object = (so.get("sites") as Object).get("purpose")
	CradleMode.persist = true
	GameState.upgrades["lift_strength"] = 1
	Homeward.techs().clear()
	if "--o178-bridge" in OS.get_cmdline_user_args():  # the Wend bridge repaired before the crews start
		GameState.flags[Bellford.FLAG_FIXED] = true
	print("[o178] bridge_fixed=%s" % Bellford.bridge_fixed())
	for i: int in range(1, sm.sites.size()):
		purpose.call("wake", i, true)
	Hub.invalidate_trade_cache()
	var hubs: Array[int] = []
	for i: int in sm.sites.size():
		var hc: int = int(sm.sites[i]["cell"])
		hubs.append(hc)
		for spec: Array in [["scoopie", 1], ["scoopie", 0], ["haulbug", 0]]:
			crew.spawn(spec[0], spec[1], hc, hc)
	var all_r: bool = sm.all_regions_count()
	print("[o178] planet=%s sites=%d robots=%d lift_class=%d cap_for(0)=%.3f blocking=%s all_regions=%s" % [
		sm.planet_id, sm.sites.size(), crew.robots().size(), Pace.lift_class(), Homeward.cap_for(0), Homeward.blocking_tech(0), all_r])
	# Class every dirty cell of every crew region, laid for real.
	var t0: int = Time.get_ticks_msec()
	var region: Dictionary = {}  # cell -> true
	var heavy: Dictionary = {}  # dirty cell not clearable at Lift I
	var n_dirty: int = 0
	var n_counted: int = 0
	var n_heavy_counted: int = 0
	var n_large_pieces: int = 0
	var fast: bool = "--o178-fast" in OS.get_cmdline_user_args()  # skip laying and classing the regions
	for hc: int in hubs:
		for c: int in (crews._region_lists(hc)[0] as PackedInt32Array):
			if fast:
				region[c] = true
				continue
			if region.has(c):
				continue
			region[c] = true
			if not cells.is_dirty(c):
				continue
			if field.materialized[c] == 0:
				field.materialize(c)
			n_dirty += 1
			var counted: bool = sm.counts_for_pct(c, all_r)
			n_counted += 1 if counted else 0
			for pid: int in field.pieces_in(c):
				if field.piece_alive[pid] == 1 and Pace.piece_size(field, pid) > 1:
					n_large_pieces += 1
			if not Pace.hex_clearable(field, c, 1):
				heavy[c] = true
				n_heavy_counted += 1 if counted else 0
	var pc: Vector2i = sm.planet_counts()
	print("[o178] crew regions: %d cells, %d dirty (%d count for the planet %%), %d not clearable at Lift I (%d counted), %d Lift-II pieces; planet %d/%d; laid in %d ms" % [
		region.size(), n_dirty, n_counted, heavy.size(), n_heavy_counted, n_large_pieces, pc.x, pc.y, Time.get_ticks_msec() - t0])
	# Day-long stays.
	var w: Dictionary = CradleMode.current_world()
	var director: HomewardDirector = HomewardDirector.of(so.get("w"))
	var heavy_cleaned: int = 0
	for day: int in 8:
		await tree.process_frame
		if not SaveManager.save_game():
			_fail("save refused on day %d" % day)
			return fails
		var snap: Dictionary = RemoteProgress.snapshot_from_save(SaveManager.read_world(SaveManager.slot_path()), w)
		var wt: Dictionary = {"away_s": RemoteProgress.CAP_S}
		var fc: Dictionary = RemoteProgress.pending(snap, wt)
		var f_gain: float = float(fc.get("gain", 0.0))
		var share0: float = sm.planet_fraction()
		w.erase("landing_claim")
		w["away_s"] = RemoteProgress.CAP_S
		var c0: float = GameState.get_currency("cubes").to_float()
		var res: Dictionary = RemoteProgress.arrive(crews)
		var paid: float = GameState.get_currency("cubes").to_float() - c0
		var share1: float = sm.planet_fraction()
		var hc_now: int = 0
		for c: int in (res.get("cleaned_land", PackedInt32Array()) as PackedInt32Array):
			if heavy.has(c):
				hc_now += 1
		heavy_cleaned += hc_now
		var stored0: float = Homeward.stored_pct(0)
		if director:
			director.record_survey(share1)
		else:
			Homeward.store_current(share1)
		var stored1: float = Homeward.stored_pct(0)
		var cap: float = Homeward.cap_for(0)
		print("[o178] day %d: forecast gain %.5f cells %d money %.1f | landed gain %.5f cells %d (Lift-II-only %d) paid %.1f | planet %.5f -> %.5f | stored %.5f -> %.5f (cap %.2f) | clean_share %.5f" % [
			day, f_gain, int(fc.get("cells", 0)), float(fc["cubes"]) + float(fc["waiting_value"]), float(res.get("pct_gain", 0.0)), int(res.get("cells", 0)), hc_now, paid,
			share0, share1, stored0, stored1, cap, Homeward.clean_share(0)])
		if absf(f_gain - float(res.get("pct_gain", 0.0))) > 0.002:
			_fail("day %d: telescope forecast gain %.5f, landing added %.5f" % [day, f_gain, float(res.get("pct_gain", 0.0))])
		if stored1 > cap + 1e-9:
			_fail("day %d: stored %.5f past the cap %.2f" % [day, stored1, cap])
		if stored1 + 1e-6 < minf(cap, share1):
			_fail("day %d: survey credited %.5f, live %.5f under cap %.2f" % [day, stored1, share1, cap])
		if float(res.get("units", 0.0)) <= 0.0:
			print("[o178] day %d: crews out of reachable junk" % day)
			break
	# What is left in the crew regions, and whether any of it is the Lift-II-only class.
	var left: int = 0
	var left_heavy: int = 0
	for c: int in region:
		if cells.is_dirty(c):
			left += 1
			left_heavy += 1 if heavy.has(c) else 0
	print("[o178] after the stays: %d of %d Lift-II-only cells cleaned remotely; %d region cells still dirty (%d of them Lift-II-only)" % [heavy_cleaned, heavy.size(), left, left_heavy])
	var live: float = sm.planet_fraction()
	var pc2: Vector2i = sm.planet_counts()
	print("[o178] planet %d/%d = %.5f, stored %.5f, cap %.2f, clean_share %.5f, leave_pct %.2f" % [pc2.x, pc2.y, live, Homeward.stored_pct(0), Homeward.cap_for(0), Homeward.clean_share(0), Homeward.leave_pct(0)])
	_leftovers(crews, sm, field, cells, hubs, region, all_r)
	# The missing tech arrives: the cells the crews already cleaned past the cap count now.
	Homeward.techs().append("deep_drill")
	var cap2: float = Homeward.cap_for(0)
	if director:
		director.record_survey(sm.planet_fraction())
	else:
		Homeward.store_current(sm.planet_fraction())
	print("[o178] deep_drill in: cap %.2f, stored %.5f, live %.5f, clean_share %.5f" % [cap2, Homeward.stored_pct(0), sm.planet_fraction(), Homeward.clean_share(0)])
	if Homeward.stored_pct(0) + 1e-6 < minf(cap2, sm.planet_fraction()):
		_fail("after the tech: stored %.5f under min(cap %.2f, live %.5f)" % [Homeward.stored_pct(0), cap2, sm.planet_fraction()])
	return fails


## The counted cells no crew region holds: why (water, hub ground, outside every region's rings,
## dropped by the crew's land filter: river / bridge side) and whether Lumi at Lift I can clear them.
func _leftovers(crews: OrbitCrews, sm: SiteManager, field: SphereField, cells: SphereCells, hubs: Array[int], region: Dictionary, all_r: bool) -> void:
	var grid: SphereGrid = g.get("grid")
	var raw: Dictionary = {}
	for hc: int in hubs:
		for c: int in SphereWork.region(grid, cells, hc, SiteManager.REGION_RINGS):
			raw[c] = true
	var n: int = 0
	var why: Dictionary = {}
	var lift1_no: int = 0
	var lift2_no: int = 0
	var sample: Array = []
	for c: int in cells.junk.size():
		if not sm.counts_for_pct(c, all_r) or not cells.is_dirty(c):
			continue
		n += 1
		if field.materialized[c] == 0:
			field.materialize(c)
		var k: String = "in_region" if region.has(c) else ("filtered_from_raw_region" if raw.has(c) else "outside_every_region")
		if field.hex_water[c] == 1:
			k += "+water"
		why[k] = int(why.get(k, 0)) + 1
		var l1: bool = Pace.hex_clearable(field, c, 1)
		var l2: bool = Pace.hex_clearable(field, c, 2)
		lift1_no += 0 if l1 else 1
		lift2_no += 0 if l2 else 1
		if sample.size() < 12:
			var best: float = INF
			var bi: int = -1
			for i: int in hubs.size():
				var d: float = grid.centers[c].angle_to(grid.centers[hubs[i]]) * float(grid.radius_m)
				if d < best:
					best = d
					bi = i
			sample.append("c%d site%d %.0fm junk%.2f lift1=%s lift2=%s pieces=%d" % [c, bi, best, cells.junk[c], l1, l2, field.pieces_in(c).size()])
	print("[o178] leftover counted dirty cells: %d, by reason %s, not clearable at Lift I: %d, at Lift II: %d" % [n, JSON.stringify(why), lift1_no, lift2_no])
	for s_: String in sample:
		print("[o178]   " + s_)
