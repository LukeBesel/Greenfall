extends GutTest
## O037 (docs/opus/O037.md): one remaining dirty cell outside signal. The real-game reproduction is
## tools/opus/o037/probe.gd (boots Anvil, leaves one counted cell dirty, asks every locator). These
## tests pin the production facts the defect is made of, with production classes only:
## - the only step that needs EVERY counted cell is Anvil's "Finish cleaning Anvil";
## - a counted base region (SiteManager.REGION_RINGS) reaches past the guide's beam search
##   (Objectives.HEX_FAR_RINGS), so standing at the base can leave the last cell unmarked;
## - Juno's signal (F056 network + F051 mask) does not cover a base region's outer rings at low tiers;
## - the survey hologram dilutes a single dirty cell to a few colour steps.
## test_full_clean_step_has_a_planet_wide_marker FAILS on base 6762a034 (the defect) and passes with
## the diff in docs/opus/O037.md applied.

const SignalNetwork := preload("res://systems/fable/f056/signal_network.gd")
const ROUTES: Array[String] = ["res://data/ochre_route.json", "res://data/rime_route.json", "res://data/anvil_route.json",
	"res://data/chains/tidewell.json", "res://data/goals.json"]


func _full_steps() -> Array[String]:
	var out: Array[String] = []
	for path: String in ROUTES:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (d is Dictionary):
			continue
		for key: String in ["objectives", "chain", "goals"]:
			var list: Variant = (d as Dictionary).get(key, [])
			if not (list is Array):
				continue
			for e: Variant in list:
				if e is Dictionary and str(e.get("type", "")) == "planet_pct" and float(e.get("target", 0.0)) >= 1.0:
					out.append(str(e.get("id", "")))
	return out


func test_only_anvil_restore_needs_every_counted_cell() -> void:
	assert_eq(_full_steps(), ["anvil_restore"] as Array[String], "a 100% planet step is where one last cell blocks progress")


func test_counted_region_reaches_past_the_beam_search() -> void:
	var grid := SphereGrid.for_freq(32, GlobeSpec.HEX_M)
	var hub := 0
	var region := grid.cells_around(hub, SiteManager.REGION_RINGS)
	var beam := {}
	for c: int in grid.cells_around(hub, Objectives.HEX_FAR_RINGS):
		beam[c] = true
	var beyond := 0
	var far_m := 0.0
	for c: int in region:
		if not beam.has(c):
			beyond += 1
			far_m = maxf(far_m, grid.distance_m(hub, c))
	assert_gt(SiteManager.REGION_RINGS, Objectives.HEX_FAR_RINGS)
	assert_gt(beyond, 0, "region cells a beam search from the base never reaches")
	gut.p("O037: %d of %d region cells lie past the %d-ring beam search from the base (farthest %.0f m)" % [beyond, region.size(), Objectives.HEX_FAR_RINGS, far_m])


func test_outer_region_rings_are_outside_signal_at_low_tiers() -> void:
	var grid := SphereGrid.for_freq(32, GlobeSpec.HEX_M)
	var hub := 0
	var bases := [{"id": "base:0", "dir": grid.centers[hub], "cell": hub, "restored": true, "level": 1, "home": true}]
	var region := grid.cells_around(hub, SiteManager.REGION_RINGS)
	var dark: Array[int] = []
	for tier: int in 5:
		var mask: Variant = SignalNetwork.new(grid).mask(bases, grid.centers[hub], tier)
		var n := 0
		for c: int in region:
			if not mask.covers(c):
				n += 1
		dark.append(n)
	gut.p("O037: region cells outside signal with Lumi at a level-1 base, tiers 0..4: %s of %d" % [str(dark), region.size()])
	assert_gt(dark[0], 0)
	assert_gt(dark[2], 0, "tier 2 (190 m) still leaves the outer rings dark from the base")
	assert_eq(dark[4], 0, "tier 4 (520 m) covers the whole region from its base")


func test_hologram_dilutes_one_dirty_cell() -> void:
	var one := SphereMapMesh.survey_color(Color(1.0 / 17.0, 16.0 / 17.0, 0.0, 0.0))
	var none := SphereMapMesh.survey_color(Color(0.0, 1.0, 0.0, 0.0))
	var steps := Vector3(one.r - none.r, one.g - none.g, one.b - none.b).length() * 255.0
	gut.p("O037: one dirty cell in a big hex of 17 shifts the survey colour by %.1f 8-bit steps" % steps)
	assert_lt(steps, 16.0, "a single cell is close to invisible on the survey hologram")


func test_full_clean_step_has_a_planet_wide_marker() -> void:
	# Base 6762a034: story/survey_route.gd only routes Verdance's home_restore / verdance_return_*;
	# a 100% step elsewhere (anvil_restore) falls back to the 14-ring beam search.
	var route: Object = load("res://story/survey_route.gd").new()
	assert_true(route.has_method("finishes_planet"), "O037 defect: no planet-wide marker for a 100% step off Verdance (apply the O037 diff)")
	if route.has_method("finishes_planet"):
		assert_true(bool(route.call("finishes_planet", {"id": "anvil_restore", "type": "planet_pct", "target": 1.0})))
		assert_false(bool(route.call("finishes_planet", {"id": "anvil_power", "type": "planet_pct", "target": 0.5})))
