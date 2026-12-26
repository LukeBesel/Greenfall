extends GutTest
## [v5text] Map leftovers: the survey's glyphs don't cover each other on the start hub, the survey
## card shows the HUD's planet %, and a world carries one system map.

const HUB := Vector3(0, 0, 1)


func test_lumi_keeps_his_place_on_the_start_hub_and_the_rest_gives_way() -> void:
	for zoom: float in [GlobeView.ZOOM_MIN, 1.4, 1.8]:
		var lay: Dictionary = GlobeView.glyph_layout(HUB, [Vector3(1, 0, 0), HUB], HUB, zoom)
		assert_eq(int(lay["under"]), 1, "zoom %.1f: the hub under him draws no icon of its own" % zoom)
		assert_true(bool(lay["plume_visible"]), "zoom %.1f: the plume shows" % zoom)
		var px: float = GlobeView.GLYPH_PX * GlobeView.ICON_K
		assert_gt((float(lay["plume_px"]) - 30.0) * px, 30.0 * px, "zoom %.1f: clear of the middle" % zoom)


func test_far_zoom_hides_the_plume_on_a_crowded_hub() -> void:
	for zoom: float in [GlobeView.ZOOM_HOME, 6.0]:
		assert_false(bool(GlobeView.glyph_layout(HUB, [HUB], HUB, zoom)["plume_visible"]), "zoomed out nothing stands in a row")
	# A pod with nothing near it stays on the map at any zoom, and nothing is nudged.
	var alone: Dictionary = GlobeView.glyph_layout(Vector3(1, 0, 0), [Vector3(0, 1, 0)], HUB, 6.0)
	assert_true(bool(alone["plume_visible"]))
	assert_eq(float(alone["plume_px"]), 0.0)
	assert_eq(int(alone["under"]), -1)
	# No pod at all.
	assert_false(bool(GlobeView.glyph_layout(HUB, [HUB], Vector3.ZERO, 1.4)["plume_visible"]))


func test_the_hub_shows_again_when_lumi_leaves_it() -> void:
	var away: Vector3 = HUB.rotated(Vector3.UP, 0.6)  # ~1.1 km on Verdance
	assert_eq(int(GlobeView.glyph_layout(away, [HUB], HUB, 3.2)["under"]), -1)


func test_zoomed_out_the_places_are_points() -> void:  # Lucas, 26 Dec: "even when zoomed out are way to big"
	assert_eq(GlobeView.nearness(GlobeView.ZOOM_HOME), 0.0)
	assert_eq(GlobeView.nearness(GlobeView.ZOOM_MAX), 0.0)
	assert_eq(GlobeView.nearness(GlobeView.ZOOM_MIN), 1.0)
	assert_lte(LumiMark.R_FAR, 7.5, "half of what he saw, or less")
	assert_lt(LumiMark.R, 15.0)
	assert_lt(GlobeView.DOT_R, LumiMark.R_FAR, "Lumi stands out among the bases")
	assert_gte(GlobeView.POINT_AT_PX, 24.0, "a small point is as easy to point at as the icon was")


func test_glyphs_keep_their_screen_size_within_limits() -> void:
	assert_almost_eq(GlobeView.glyph_scale(3.2), 1.0, 0.001)
	for held: bool in [false, true]:
		var last: float = 0.0
		for zoom: float in [GlobeView.ZOOM_MIN, 1.2, 1.4, 2.0, 2.6, 3.2]:
			var gap: float = GlobeView.hand_dist(zoom) * GlobeView.HAND_SLANT - GlobeView.HAND_R if held else zoom * GlobeView.FULL_BACK - 1.0
			var on_screen: float = GlobeView.glyph_scale(zoom, held) / gap
			if last > 0.0:
				assert_almost_eq(on_screen, last, last * 0.001, "zoom %.1f: as big on screen as a step closer (Lucas, 26 Dec: super big close by)" % zoom)
			last = on_screen
	assert_almost_eq(GlobeView.glyph_scale(6.0), 1.3, 0.001, "capped zoomed out")
	assert_almost_eq(GlobeView.glyph_scale(3.2, true), 1.0, 0.001, "hand-held: the same at the default zoom")


func test_zoom_comes_down_to_the_ground_in_even_steps() -> void:
	var zoom: float = GlobeView.ZOOM_HOME
	var steps: int = 0
	while zoom > GlobeView.ZOOM_MIN and steps < 60:
		var next: float = GlobeView.zoom_step(zoom, 0.9)
		var ground: float = 1.0 / GlobeView.FULL_BACK
		assert_lt(next, zoom)
		assert_gt((next - ground) / (zoom - ground), 0.75, "no step takes away more than a quarter of the height left (%.2f)" % zoom)
		assert_almost_eq(GlobeView.zoom_step(next, 1.0 / 0.9), zoom, 0.12, "and a step back undoes it")
		zoom = next
		steps += 1
	assert_between(steps, 8, 24, "from the opening view to the near end")
	assert_lt(GlobeView.hand_dist(GlobeView.ZOOM_MIN) * GlobeView.HAND_SLANT - GlobeView.HAND_R, 0.15, "the camera ends close over the hologram")
	assert_almost_eq(GlobeView.hand_dist(1.4), 1.0, 0.001, "one line, no jump")


func test_lumis_mark_goes_once_he_can_be_seen() -> void:
	assert_eq(LumiMark.fade(10.0), 1.0, "from high up the mark says where he is")
	assert_eq(LumiMark.fade(80.0), 0.0, "close by there he is himself")
	var cam: Camera3D = autofree(Camera3D.new())
	add_child(cam)
	cam.fov = 62.0
	cam.position = Vector3(0, 70, 0)
	assert_eq(LumiMark.fade(CommandOverlay.lumi_px(cam, Vector3.ZERO, 1080.0)), 1.0, "at the height the view opens")
	cam.position = Vector3(0, 9, 0)
	assert_eq(LumiMark.fade(CommandOverlay.lumi_px(cam, Vector3.ZERO, 1080.0)), 0.0, "and gone at the lowest")
	assert_lte(LumiMark.face().get_width(), 128)


func test_glyphs_hide_on_the_far_side_only() -> void:
	var to_cam := Vector3(0, 0, 1)
	assert_true(GlobeView.faces_camera(Vector3(0, 0, 1.006), to_cam), "facing the camera")
	assert_true(GlobeView.faces_camera(Vector3(0.9, 0, 0.44), to_cam), "near the limb, still in view")
	assert_false(GlobeView.faces_camera(Vector3(1, 0, 0), to_cam), "on the limb")
	assert_false(GlobeView.faces_camera(Vector3(0, 0, -1), to_cam), "behind the globe")
	assert_false(GlobeView.faces_camera(Vector3(0.9, 0, 0.44), to_cam, 0.8), "from close by, over the horizon")


func test_survey_card_shows_the_hud_planet_percent() -> void:
	var g := GlobeView.new()
	autofree(g)
	# Flat survey (no provider): its own whole-planet count.
	var flat: Array = g.headline(250, 1000)
	assert_eq(str(flat[0]), "25.000 %")
	assert_almost_eq(float(flat[2]), 0.25, 0.0001)
	# Round game: the HUD's number, digit for digit, and a line that says what it measures.
	for f: float in [0.0, 0.00002, 0.00261, 0.0421, 0.5]:
		g.planet_fraction_fn = func() -> float: return f
		var head: Array = g.headline(250, 1000)
		assert_eq(str(head[0]), "%s %%" % HUD.fmt_small_pct(f * 100.0), "same digits as the HUD at %f" % f)
		assert_almost_eq(float(head[2]), f, 0.000001, "the bar follows the same number")
		assert_ne(str(head[1]), str(flat[1]), "the line under it names the HUD's meaning")
	assert_eq(HUD.fmt_small_pct(0.261), "0.261")
	assert_eq(HUD.fmt_small_pct(0.0), "0")
	assert_eq(HUD.fmt_small_pct(0.01), "0.010")
	assert_eq(HUD.fmt_small_pct(15.0), "15.00")
	assert_eq(HUD.fmt_small_pct(100.0), "100.00")


func test_survey_map_and_goal_card_agree_one_cell_before_the_gate() -> void:
	var g: GlobeView = autofree(GlobeView.new())
	for counts: Vector2i in [Vector2i(437, 8726), Vector2i(1310, 8734), Vector2i(15, 100), Vector2i(29, 100), Vector2i(100, 100)]:
		g.planet_fraction_fn = func() -> float: return float(counts.x) / counts.y
		var shown := str(g.headline(0, 0)[0]).trim_suffix(" %")
		var card := str(Objectives.survey_progress(counts, 1.0, false)[1])
		assert_eq(shown, card.get_slice("%", 0))
		if counts.x == 1310:
			assert_eq(shown, "14.99")


func test_live_map_counts_optional_ground_once_and_names_only_a_known_side_stop() -> void:
	var saved := GameState.orbit
	var cfg: Dictionary = Hub._hub_cfg()["far_hub"]
	var old_over: Variant = cfg.get("pct_over", "built_regions")
	GameState.orbit = {"schema": 1}
	cfg["pct_over"] = "all_regions"
	var layers: OrbitLayers = autofree(OrbitLayers.new())
	layers.so = autofree(SliceOrbit.new())
	layers.so.globe = autofree(OrbitPlanet.new())
	layers.so.sites = autofree(OrbitSites.new())
	layers.so.sites.purpose = autofree(HubPurpose.new())
	var sm: SiteManager = autofree(SiteManager.new())
	layers.so.globe.site_manager = sm
	layers.so.sites.sm = sm
	layers.so.sites.purpose.sm = sm
	sm.cells = SphereCells.new(9)
	sm.sites.resize(10)
	sm.built.resize(10)
	sm.built[0] = 1
	sm.regions.resize(10)
	sm.regions[0] = PackedInt32Array([0, 1, 2, 3])
	sm.regions[9] = PackedInt32Array([3, 4])  # 3 overlaps the home region.
	sm.regions[5] = PackedInt32Array([5, 6, 7, 8])
	sm._region_of = {0: 0, 1: 0, 2: 0, 3: 0, 4: 9, 5: 5, 6: 5, 7: 5, 8: 5}
	sm.cells.flags[7] = SphereCells.F_HUB
	sm.cells.set_state(8, 5)
	for i: int in [3, 4, 5]:
		sm.cells.set_junk(i, 0.0)
	var g := GlobeView.new()
	g.areas_fn = layers.map_areas
	g.survey_fn = layers.map_survey
	g.planet = PlanetData.new()
	add_child_autofree(g)
	sm.nearest = 5
	g._refresh_text()
	var rd := g.read_progress()
	assert_eq(rd.shown_rows, 6)
	assert_eq(rd.rows[1].name, "?")
	assert_eq(rd.done, 0, "a clean locked region is not yet a completed base")
	assert_eq(rd.here, "", "an unvisited nearest stop does not reveal its name")
	assert_eq(rd.ok, 3)
	assert_eq(rd.n, 7)
	assert_eq(rd.pct, 42, "three of seven, even though the main rows sum to three of six")
	assert_string_contains(rd.big, "42.85%", "without a named yard the headline shows the planet")
	HubPlan.state(5)["seen"] = true
	sm.nearest = 0
	layers.so.sites.purpose.site = 5
	g._refresh_text()
	rd = g.read_progress()
	assert_eq(rd.title, HubPlan.hub_name("verdance", 5), "the current side stop takes priority")
	assert_eq(rd.here_pct, 50)
	assert_string_contains(rd.big, "50%")
	assert_string_contains(rd.planet, "42.85%")
	sm.cells.set_junk(6, 0.0)
	HubPlan.state(9)["seen"] = true
	g._refresh_text()
	rd = g.read_progress()
	assert_eq(rd.here_pct, 100)
	assert_eq(rd.ok, 4)
	assert_eq(rd.n, 7)
	assert_eq(rd.done, 1, "only the visited clean main row earns its tick")
	var profile := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	for entry: Dictionary in HubPlan.entries("verdance"):
		if HubPlan.is_main("verdance", entry.site) and entry.site != 0:
			HubPlan.state(entry.site)["woken"] = true
	assert_eq(g.survey_progress().total, 6, "the first flight still has six bases")
	CradleMode.worlds().append({"index": 1, "planet": "ochre"})
	g._refresh_text()
	rd = g.read_progress()
	assert_eq(rd.total, 10)
	assert_eq(rd.done, 2, "one main yard and the current side town are clean")
	assert_eq(rd.shown_rows, 6, "the extra towns do not extend the card")
	assert_eq(rd.here_pct, 100)
	assert_eq(rd.ok, 4, "the local headline does not count the same ground twice")
	assert_eq(rd.n, 7)
	for entry: Dictionary in HubPlan.entries("verdance"):
		if not HubPlan.is_main("verdance", entry.site):
			HubPlan.state(entry.site)["woken"] = true
	layers.so.sites.purpose.site = 0
	rd = g.survey_progress()
	assert_eq(rd.total, 10)
	assert_eq(rd.done, 2, "the clean side town still counts from Home and empty regions do not")
	cfg["pct_over"] = "built_regions"
	g._refresh_text()
	rd = g.read_progress()
	assert_eq(rd.ok, 1)
	assert_eq(rd.n, 4)
	assert_eq(rd.done, 0, "legacy unbuilt ground cannot earn a completion tick")
	assert_false(rd.rows[1].done)
	CradleMode.profile = profile
	cfg["pct_over"] = old_over
	GameState.orbit = saved
	# Replacing the area rows calls queue_free on the old controls.
	await get_tree().process_frame


func test_a_world_has_one_system_map() -> void:
	var w := Node.new()
	add_child_autofree(w)
	var a: SystemMap = SystemMap.shared(w)
	var b: SystemMap = SystemMap.shared(w)
	assert_same(a, b, "the orbit set-up and the Homeward campaign get the same node")
	assert_eq(a.world, w)
	var n: int = 0
	for c: Node in w.get_children():
		if c is SystemMap:
			n += 1
	assert_eq(n, 1)
	# The Homeward director joins a world that already has the orbit set-up's map.
	var d: HomewardDirector = HomewardDirector.new()
	autofree(d)
	d.world = w
	d.map = SystemMap.shared(w)
	assert_same(d.map, a)
