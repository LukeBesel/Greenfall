extends GutTest
## [extras] Radio unlocks and playback, retirement rules, garden bonuses, album
## milestones and access to Keepsakes.

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _districts: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_world = GameState.world
	_districts = GameState.districts
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	GameState.districts = _districts
	Audio.stop_track()


# --- Radio ----------------------------------------------------------------------------------

func test_every_song_is_a_track_the_score_knows() -> void:
	var ids: Array[String] = Audio.music_track_ids()
	assert_gte(Radio.songs().size(), 10)
	for s: Dictionary in Radio.songs():
		assert_has(ids, str(s["id"]))
		assert_ne(Radio.title(str(s["id"])), str(s["id"]), "has a title")


func test_songs_unlock_with_progress() -> void:
	assert_true(Radio.is_unlocked("verdance_sprout"), "starter song is on from the start")
	assert_false(Radio.is_unlocked("verdance_sweep"))
	assert_false(Radio.play("verdance_sweep"), "locked songs don't play")
	GameState.stats["hexes_cleaned"] = 12.0
	assert_has(Radio.check_unlocks(), "verdance_sweep")
	assert_true(Radio.check_unlocks().is_empty(), "each song unlocks once")
	Radio.note_planet("ochre", 1)
	var got: Array[String] = Radio.check_unlocks()
	assert_has(got, "ochre_sunbaked", "landing on a planet unlocks its first track")
	assert_false(got.has("ochre_caravan"))
	Radio.note_planet("ochre", 5)
	got = Radio.check_unlocks()
	assert_has(got, "ochre_caravan")
	assert_has(got, "ochre_mirage", "restoring a base there unlocks the rest")
	Radio.note_planet("ochre", 2)
	assert_eq(int(Radio.planets()["ochre"]), 5, "the best level is kept")


func test_playing_a_song_holds_until_reset() -> void:
	assert_true(Radio.play("verdance_sprout"))
	assert_eq(Radio.playing(), "verdance_sprout")
	Radio.play("")
	assert_eq(Radio.playing(), "")


# --- Nursery --------------------------------------------------------------------------------

func test_garden_bonus_is_small_and_capped() -> void:
	assert_almost_eq(Nursery.stat_mult("plant_growth"), 1.0, 0.0001)
	for i: int in 3:
		Nursery.list().append({"name": "Bot-%d" % i})
	assert_almost_eq(Nursery.stat_mult("plant_growth"), 1.03, 0.0001)
	assert_almost_eq(Nursery.stat_mult("scoop_rate"), 1.0, 0.0001, "only plant growth")
	for i: int in 20:
		Nursery.list().append({"name": "More-%d" % i})
	assert_almost_eq(Nursery.stat_mult("plant_growth"), 1.0 + Nursery.BONUS_CAP, 0.0001)


func test_only_old_or_low_tier_robots_retire() -> void:
	var r := Robot.new()
	r.robot_name = "Test-01"
	r.tier = 0
	assert_ne(Nursery.retire_block_reason(r), "", "[camp] no nursery built here yet")
	YardBuilds.mark_built("nursery")
	assert_eq(Nursery.retire_block_reason(r), "", "Mk I can retire")
	r.tier = 3
	GameState.stats["time_played"] = 100.0
	Nursery.service()["Test-01"] = 50.0
	assert_ne(Nursery.retire_block_reason(r), "", "a new Mk IV can't")
	GameState.stats["time_played"] = 50.0 + Nursery.OLD_S + 1.0
	assert_eq(Nursery.retire_block_reason(r), "", "after an hour in service it can")
	assert_gt(Nursery.refund_for(3), Nursery.refund_for(0))
	r.free()


# --- Album ----------------------------------------------------------------------------------

func test_album_milestones() -> void:
	assert_eq(PhotoAlbum.reached(0.2, 0.0, 1), [] as Array[String])
	assert_eq(PhotoAlbum.reached(0.6, 0.3, 5), ["m50", "thriving", "base5"] as Array[String])
	var e: Dictionary = PhotoAlbum.entry(3)
	e["before"] = "user://x_before.jpg"
	assert_eq(PhotoAlbum.districts(), [3] as Array[int])
	assert_eq(PhotoAlbum.latest_after(3), "")
	e["m50"] = "user://x_m50.jpg"
	e["base5"] = "user://x_b5.jpg"
	assert_eq(PhotoAlbum.latest_after(3), "base5")
	assert_eq(PhotoAlbum.shots_taken(), 3)
	e["m50_unix"] = 200.0
	e["base5_unix"] = 100.0
	assert_eq(PhotoAlbum.latest_after(3), "m50", "the newest picture, not the last in the list")
	assert_true(PhotoAlbum.dir().begins_with("user://"))


class AlbumWorld extends Node3D:
	var orbit: SliceOrbit
	var field: HexField


## A player at 99% on the map got "Half clean": the album counted the trash outside the bases too.
func test_album_half_clean_is_half_of_what_the_map_counts() -> void:
	var sm: SiteManager = autofree(SiteManager.new())
	sm.cells = SphereCells.new(100)
	sm.built = PackedByteArray([1])
	for i: int in 100:
		sm.cells.set_junk(i, 1.0)
		if i < 40:
			sm._region_of[i] = 0  # the other 60 lie outside the bases
	var w: AlbumWorld = autofree(AlbumWorld.new())
	w.orbit = autofree(SliceOrbit.new())
	w.orbit.sites = autofree(OrbitSites.new())
	w.orbit.sites.sm = sm
	var album: PhotoAlbum = autofree(PhotoAlbum.new())
	album.world = w
	for i: int in 19:
		sm.cells.set_junk(i, 0.0)
	assert_eq(album._clean_share(), sm.planet_fraction())
	assert_false("m50" in PhotoAlbum.reached(album._clean_share(), 0.0, 1))
	sm.cells.set_junk(19, 0.0)
	assert_true("m50" in PhotoAlbum.reached(album._clean_share(), 0.0, 1), "20 of the 40 that count")


# --- Keepsakes ------------------------------------------------------------------------------

func test_empty_keepsakes_stays_out_of_pause_and_its_focus_chain() -> void:
	assert_true(ExtrasPanel.open_tabs().is_empty(), "a fresh game has no Keepsakes tab at all")
	var pm := PauseMenu.new()
	add_child_autofree(pm)
	pm.open_menu()
	var kb: Button = pm.find_child("KeepsakesBtn", true, false) as Button
	assert_not_null(kb)
	assert_false(kb.visible, "Pause hides Keepsakes while it has nothing to show")
	for c: Node in kb.get_parent().get_children():
		if c is Button and (c as Button).visible:
			var up: Control = c.get_node_or_null((c as Button).focus_neighbor_top) as Control
			assert_true(up != null and up.visible, "focus chain skips hidden buttons: " + (c as Button).text)
	pm.close_menu()
	var ep := ExtrasPanel.new()
	add_child_autofree(ep)
	ep.open_panel()
	assert_false(ep.is_open, "the panel does not open on an empty tab list")
	assert_false(get_tree().paused)


func test_calendar_run_is_not_shipped_as_a_hidden_mode() -> void:
	for path: String in ["data/weekly.json", "systems/extras/weekly.gd", "systems/extras/weekly_run.gd", "systems/extras/weekly_props.gd"]:
		assert_false(FileAccess.file_exists("res://" + path), path)


func test_retired_weekly_links_do_not_fall_back_to_an_available_tab() -> void:
	YardBuilds.mark_built("radio")
	var host := Node.new()
	add_child_autofree(host)
	var panel := ExtrasPanel.new()
	panel.name = "ExtrasPanel"
	panel.world = host
	host.add_child(panel)
	assert_has(ExtrasPanel.open_tabs(), "radio")
	assert_false(ExtrasPanel.tab_open("weekly"))
	assert_false("weekly" in ExtrasPanel.open_tabs())
	assert_false(panel._tab_btns.has("weekly"))
	assert_false(ExtrasPanel.TAB_NAMES.has("weekly"))

	var slot: int = SaveManager.slot
	var stats: Dictionary = GameState.stats.duplicate(true)
	var flags: Dictionary = GameState.flags.duplicate(true)
	var currencies: Dictionary = GameState.currencies.duplicate(true)
	ExtrasPanel.open_for(host, "weekly")
	assert_false(panel.is_open)
	assert_false(panel._root.visible)
	assert_false(get_tree().paused)
	assert_eq(SaveManager.slot, slot)
	assert_eq(GameState.stats, stats, "no Keepsakes visit or reward")
	assert_eq(GameState.flags, flags)
	assert_eq(GameState.currencies, currencies)

	ExtrasPanel.open_for(host, "")
	assert_true(panel.is_open, "Pause can still open the CD player")
	assert_eq(panel.tab, "radio")
	panel._set_tab("weekly")
	assert_eq(panel.tab, "radio", "a stale button cannot replace the active tab")
	panel.close_panel()


func test_retired_weekly_progress_grants_no_decor_or_achievements() -> void:
	GameState.stats["weekly_chips"] = 4.0
	for id: String in ["weekly_pennant", "weekly_arch"]:
		assert_false(id in Decor.type_ids())
		assert_ne(Decor.buy_block_reason(id), "")
	var earned: Array[String] = Achievements.check_all(100.0)
	for id: String in ["extras_weekly_1", "extras_weekly_4"]:
		assert_true(Achievements.def(id).is_empty())
		assert_false(id in earned)
	assert_eq(Achievements.shown_defs().size(), Achievements.defs().size() - _closed_hidden())


## [v7play] Achievements the Codex hides while the next planet is closed (data/homeward.json closed),
## [planets] and the ones the round world has nothing for yet (homeward.json later.achievements), and
## those of a planet Lumi has not been to.
func _closed_hidden() -> int:
	var hide: Dictionary = {}
	if Homeward.next_closed():
		for id: Variant in Homeward.closed_cfg().get("hide_achievements", []):
			hide[str(id)] = true
	for id: Variant in Homeward.later_cfg().get("achievements", []):
		hide[str(id)] = true
	for a: Dictionary in Achievements.defs():
		if a.has("planet") and (OnePlanet.planet_closed(a["planet"]) or not Achievements.been_to(a["planet"])):
			hide[str(a["id"])] = true
	return hide.size()


func test_album_pose_follows_the_yard_on_a_rotated_planet() -> void:
	for site: Transform3D in [Transform3D.IDENTITY, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(510, 620, -1400))]:
		var pose := PhotoAlbum.camera_pose(site)
		assert_true(pose.origin.is_equal_approx(site * PhotoAlbum.CAM_POS))
		assert_true((-pose.basis.z).is_equal_approx(pose.origin.direction_to(site * PhotoAlbum.CAM_AT)))


func test_blank_old_district_never_offers_a_dead_slider() -> void:
	var panel := ExtrasPanel.new()
	add_child_autofree(panel)
	panel.tab = "album"
	panel._album_hub = 0
	var entry := PhotoAlbum.entry(0)
	var img := Image.create(48, 27, false, Image.FORMAT_RGB8)
	img.fill(Color.BEIGE)
	var path := "user://album_blank_test.png"
	assert_eq(img.save_png(path), OK)
	entry["before"] = path
	panel._rebuild()
	assert_null(panel._view.before)
	assert_null(panel._slider)
	assert_not_null(panel._tex(path), "A personal photo is never filtered")
	img.fill_rect(Rect2i(4, 4, 16, 12), Color.GREEN)
	assert_eq(img.save_png(path), OK)
	panel._rebuild()
	assert_not_null(panel._view.before)
	assert_null(panel._slider)
	entry["m50"] = path
	panel._rebuild()
	assert_not_null(panel._slider)
	panel._slider.value = 0.72
	assert_almost_eq(panel._view.split, 0.72, 0.001)
	entry["before"] = path + ".missing"
	panel._rebuild()
	assert_null(panel._slider)
	assert_not_null(panel._view.after)
	DirAccess.remove_absolute(path)
