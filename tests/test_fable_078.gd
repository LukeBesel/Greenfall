extends GutTest
## F078: a long absence with emptied lakes, a finished base and a distant unbuilt base.
## See docs/fable/F078.md. Real game and crew (tools/fable/f078/absence.gd).

const Absence := preload("res://tools/fable/f078/absence.gd")

const SAME_PLANET_S := 3600.0
const OTHER_PLANET_S := 24.0 * 3600.0


func test_long_absence_respects_prerequisites_and_idle_bases_take_nothing() -> void:
	var s := Absence.new(self)
	s.begin()
	await s.new_game(1, "Away")
	s.stage()
	await s.leave()
	var crew := s.crew()
	var g := s.orbit().globe
	var sm: SiteManager = g.site_manager
	assert_eq(crew.units.size(), 12)
	assert_eq(crew.units.filter(func(u: Dictionary) -> bool: return u["bot"] != null).size(), 0, "every robot is a record")
	assert_false(Bellford.bridge_fixed(), "the bridge is not repaired")
	assert_eq(int(sm.built[3]) + int(sm.built[4]), 0, "the two far bases are not built")
	assert_false(HubPlan.woken(3) or HubPlan.woken(4), "nor woken")
	assert_eq(s.disc_units(s.full), [0.0, 0.0], "the full base has nothing left")
	assert_eq(s.disc_units(s.home)[1], 0.0, "home's lakes are empty")

	# --- Lumi elsewhere on Verdance for an hour ---------------------------------------
	var before := s.dirty_set()
	var disc0 := {}
	for hub: int in [s.home, s.busy]:
		disc0[hub] = s.disc_units(hub)
	crew.run_far(SAME_PLANET_S)
	var after := s.dirty_set()
	var done := s.cleaned_between(before, after)
	gut.p("one hour on the same planet cleaned %s" % str(done))
	assert_eq(done["east"], 0, "nothing beyond the unrepaired bridge")
	assert_eq(done["outside"], 0, "nothing beyond a staffed base's own reach")
	assert_eq(int(done.get("full/land", 0)) + int(done.get("full/water", 0)), 0, "nothing at the full base")
	assert_eq(int(done.get("home/water", 0)), 0, "no lake work at home")
	assert_gt(int(done.get("home/land", 0)), 20)
	assert_gt(int(done.get("busy/land", 0)), 20)
	assert_gt(int(done.get("busy/water", 0)), 20)
	for u: Dictionary in s.robots_of(s.full):
		assert_almost_eq(float(u["log"]["idle_s"]), SAME_PLANET_S, 1.0, "%s waited the whole hour" % u["name"])
		assert_eq(float(u["log"]["junk"]) + float(u["log"]["hauled"]) + float(u["log"]["cells"]), 0.0, "%s did no work" % u["name"])
		assert_lt(crew.unit_dir(u).angle_to(g.grid.centers[s.full]) * g.grid.radius_m, 1.0, "%s stayed at its base" % u["name"])
	assert_eq(float(crew.hub_log[s.full]["cubes"]) + float(crew.hub_log[s.full]["bales"]), 0.0, "the full base sold nothing")
	assert_eq(s.log_sum(s.home, "skimmer", "junk") + s.log_sum(s.home, "skimmer", "cells"), 0.0, "home's Skimmer took nothing, land included")
	for hub: int in [s.home, s.busy]:
		var now := s.disc_units(hub)
		var lost_land: float = disc0[hub][0] - now[0]
		var lost_water: float = disc0[hub][1] - now[1]
		var took_land := s.log_sum(hub, "scoopie", "junk")
		var took_water := s.log_sum(hub, "skimmer", "junk")
		gut.p("%s: ground lost %.1f land, %.1f lake; Scoopies logged %.1f, Skimmer %.1f; Haul Bug carried %d bales, base sold for %.0f" % [s.tag_of(hub), lost_land, lost_water, took_land, took_water, int(s.log_sum(hub, "haulbug", "hauled")), float(crew.hub_log[hub]["cubes"])])
		assert_lt(took_land, lost_land + 0.01, "%s: no more logged than the land lost" % s.tag_of(hub))
		assert_gt(took_land, lost_land * 0.93, "%s: all but the 5%% crumbs logged" % s.tag_of(hub))
		assert_lt(took_water, lost_water + 0.01, "%s: no more logged than the lakes lost" % s.tag_of(hub))
	assert_gt(float(crew.hub_log[s.busy]["cubes"]), 0.0, "OBSERVED: the crew of an unbuilt, unwoken base works and sells")

	# --- Lumi on another planet for the capped 24 hours --------------------------------
	var od := {"planet_id": "verdance", "robots": s.orbit().crews.save_crew(), "crew_regions": s.orbit().crews.region_summary(sm)}
	var snap := RemoteProgress.globe_snapshot({}, JSON.parse_string(JSON.stringify(od)), {})
	var est := SphereWork.estimate(snap["hubs"], OTHER_PLANET_S, 1.0)
	var ring0 := {}
	for hub: int in [s.home, s.busy, s.full]:
		ring0[hub] = s.units_round(hub)
	var counted0 := sm.planet_counts().x
	before = s.dirty_set()
	var res: Dictionary = s.orbit().crews.catch_up(OTHER_PLANET_S, 1.0)
	after = s.dirty_set()
	done = s.cleaned_between(before, after)
	gut.p("24 hours on another planet cleaned %s; units %.1f, cubes %.1f (estimate %.1f, %.1f); counted hexes +%d (estimate %d)" % [str(done), res["units"], res["cubes"], est["units"], est["cubes"], sm.planet_counts().x - counted0, int(est["cells"])])
	assert_eq(done["east"], 0, "away: nothing beyond the unrepaired bridge")
	assert_eq(int(done.get("full/land", 0)) + int(done.get("full/water", 0)), 0, "away: nothing at the full base")
	assert_eq(int(done.get("home/water", 0)), 0, "away: no lake work at home")
	assert_almost_eq(float(est["units"]), float(res["units"]), 0.01 + float(res["units"]) * 1e-6, "the telescope's estimate is what landing does (units)")
	assert_almost_eq(float(est["cubes"]) + float(est["waiting_value"]), float(res["cubes"]) + float(res["waiting_value"]), 0.01 + float(res["cubes"]) * 1e-6, "and what it pays")
	for h: Dictionary in res["hubs"]:
		var hub := int(h["hub"])
		var had: float = float(ring0[hub][0]) + float(ring0[hub][1])
		assert_lt(float(h["units"]), had + 0.001, "%s: never more than its own region held" % s.tag_of(hub))
		if hub == s.full:
			assert_eq(float(h["units"]) + float(h["cubes"]) + float(h["waiting_value"]) + float(h["cells"]), 0.0, "the full base takes and earns nothing")
		if hub == s.busy:
			assert_almost_eq(float(h["units"]), had, 0.01, "the busy base ran out: exactly what was there")
			assert_eq(s.units_round(hub), [0.0, 0.0])
		if hub == s.home:
			var scoops: Array = [{"type": "scoopie", "tier": 0}, {"type": "scoopie", "tier": 0}, {"type": "haulbug", "tier": 0}]
			var alone := CrewRate.fleet_work(scoops, OTHER_PLANET_S, float(ring0[hub][0]), 1.0)
			assert_almost_eq(float(h["cubes"]), float(alone["cubes"]), 0.01, "home: the idle Skimmer adds nothing and the Haul Bug is counted once")

	# --- Back on Verdance, far away, after the busy base ran out ------------------------
	var logs0 := {}
	for u: Dictionary in crew.units:
		logs0[u["name"]] = float(u["log"]["junk"])
	before = s.dirty_set()
	var busy_left := s.disc_units(s.busy)
	var reach := s.disc(s.busy).size()
	var region: Array = s.orbit().crews._region_lists(s.busy)
	gut.p("busy base: the catch-up's region is %d land and %d lake hexes; a live crew's reach (%.0f m) is %d hexes" % [region[0].size(), region[1].size(), crew.region_m(), reach])
	crew.run_far(1800.0)
	done = s.cleaned_between(before, s.dirty_set())
	gut.p("after the catch-up the busy base's reach still held %.1f land and %.1f lake units the catch-up cannot see; half an hour more cleaned %s" % [busy_left[0], busy_left[1], str(done)])
	assert_eq(done["east"] + done["outside"], 0, "afterwards: still inside each base's own reach")
	assert_eq(int(done.get("full/land", 0)) + int(done.get("full/water", 0)), 0)
	for u: Dictionary in crew.units:
		assert_true(float(u["log"]["junk"]) >= float(logs0[u["name"]]), "%s: no log runs backwards" % u["name"])
	var busy_more := s.log_sum(s.busy, "scoopie", "junk") + s.log_sum(s.busy, "skimmer", "junk")
	var busy_before := 0.0
	for u: Dictionary in s.robots_of(s.busy):
		if str(u["type"]) != "haulbug":
			busy_before += float(logs0[u["name"]])
	assert_lt(busy_more - busy_before, busy_left[0] + busy_left[1] + 30.0, "the busy crew takes only what was left (plus the hoppers it carried)")
	await s.end()
