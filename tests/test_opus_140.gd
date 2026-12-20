extends GutTest
## [O140] Does crossing the last fraction during Continue lose, delay or double completion rewards?
## Continue's settlement is RemoteProgress.arrive (scenes/slice_orbit.gd restore_world): the crews'
## away play time cleans real cells behind the loading screen. Every reward then reads the planet %
## by polling (HomewardDirector.record_survey every CHECK_S, Goals/Achievements polls), so this
## suite checks (a) the real arrive() crossing is credited exactly once, (b) which parts of the
## finish moment survive a quit between the profile write and the queued beat, (c) no relic / pick
## / tech / meter is paid twice when the slot is older than the profile (landing claim retry).
## Fixtures: a small SphereGrid globe (level 3) with all cells in one built region; cell counts are
## set directly, not reached by play (O031: ~1% of base cells cannot be cleaned on real globes).

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

var _state: Dictionary
var _previous: Array


class World extends Node3D:
	var launching := false


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_140_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_use(1)


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _use(profile: int) -> void:
	SaveManager.set_profile(profile)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game())


## Continue: the profile and the slot are read back from disk (as the title screen's Continue does).
func _continue() -> void:
	SaveManager.finish_write()
	_use(1)


## Real flight Verdance -> Ochre (k = 1): Ochre becomes the current world with its own slot.
func _to_ochre() -> void:
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	assert_eq(Homeward.current_planet(), 1)
	_all_tools()
	assert_true(SaveManager.save_game(false))


## The later-planet tools lift needs_tech caps (Ochre is capped at 75% without the Tide Pump).
func _all_tools() -> void:
	for t: Dictionary in Homeward.tech_defs():
		if not Homeward.has_tech(str(t.id)):
			Homeward.techs().append(str(t.id))
	Homeward.save()


func _director() -> HomewardDirector:
	var world: World = autofree(World.new())
	add_child(world)
	var d := HomewardDirector.new()
	d.name = "HomewardDirector"
	d.world = world
	world.add_child(d)
	return d


## A globe whose single built region is every cell; the crew's hub region (cell 100, 2 rings)
## holds the only dirty cells, `dirty` of them. The SiteManager shares the globe's cells, as live.
func _globe_one_short(dirty: int) -> OrbitCrews:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = SphereGrid.for_hex_size(3, 10.0)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	var crews: OrbitCrews = autofree(OrbitCrews.new())
	crews.setup(globe)
	crews.crew = autofree(SphereCrew.new())
	var prior := SphereCrew.active
	crews.crew.visuals = false
	crews.crew.setup(globe.grid, globe.cells, null, SphereSurface.new(globe.grid.radius_m))
	SphereCrew.active = prior
	crews.crew.hub_cell = 100
	crews.crew.depot_cell = 100
	crews.crew.rings = 2
	var sm: SiteManager = autofree(SiteManager.new())
	sm.planet_id = "ochre"
	sm.cells = globe.cells
	sm.built = PackedByteArray([1])
	for c: int in globe.cells.n:
		sm._region_of[c] = 0
	globe.site_manager = sm
	var keep: Array = Array(crews._region_lists(100)[0]).slice(0, dirty)
	for c: int in globe.cells.n:
		if not (c in keep):
			globe.cells.set_junk(c, 0.0)
	return crews


func _counts(crews: OrbitCrews) -> Vector2i:
	return crews.globe.site_manager.planet_counts()


# --- 1. The real arrive() crossing ------------------------------------------------------------

func test_continue_settlement_crosses_100_and_the_next_survey_pays_once() -> void:
	_to_ochre()
	var relics0 := Homeward.relics().size()
	var picks0 := Homeward.picks()
	var crews := _globe_one_short(2)
	crews.crew.spawn("scoopie", 2, 100, 100)
	crews.crew.spawn("haulbug", 2, 100, 100)
	var c0 := _counts(crews)
	assert_eq(c0.y - c0.x, 2, "fixture: two counted cells short of 100%")
	Homeward.store_current(float(c0.x) / c0.y)  # the profile's survey as saved before the trip
	assert_lt(Homeward.stored_pct(1), 1.0)
	RemoteProgress.add_away(CradleMode.current_world(), 3600.0)  # e.g. killed in the landing load
	assert_true(SaveManager.save_game(false))
	_continue()
	var res := RemoteProgress.arrive(crews)
	assert_false(res.is_empty(), "Continue pays the stay")
	assert_eq(_counts(crews).x, _counts(crews).y, "the crews' away work cleaned the last cells")
	assert_almost_eq(float(res.pct_gain), 2.0 / c0.y, 1e-9)
	var d := _director()
	Homeward.hud_override = crews.globe.site_manager.planet_fraction()
	d._process(HomewardDirector.CHECK_S)  # check_soon(): the next frame's survey
	assert_eq(Homeward.stored_pct(1), 1.0, "100% is stored by the first survey after the load")
	assert_eq(Homeward.relics().size(), relics0 + 1, "relic once")
	assert_eq(Homeward.picks(), picks0 + 1, "heirloom pick once")
	assert_true("restored:1" in d._queue or Homeward.beat_done("ochre_restored"), "finish moment queued")
	assert_true(StoryArc.given(1), "fuel/power meter counts Ochre (derived from restored)")
	# A second survey / another Continue cannot pay again.
	d._process(HomewardDirector.CHECK_S)
	assert_eq(Homeward.picks(), picks0 + 1)
	assert_eq(Homeward.relics().size(), relics0 + 1)


# --- 2. Quit after the profile write, before the quiet moment ---------------------------------

func test_quit_before_the_beat_keeps_rewards_but_loses_the_ochre_finish_moment() -> void:
	_to_ochre()
	var picks0 := Homeward.picks()
	var d := _director()
	Homeward.store_current(0.999)
	Loader.active = true  # Continue: the loading screen is still up when check_soon fires
	Homeward.hud_override = 1.0
	d._process(HomewardDirector.CHECK_S)
	assert_eq(Homeward.stored_pct(1), 1.0)
	assert_true("restored:1" in d._queue, "the moment waits for a quiet frame")
	assert_false(Homeward.beat_done("ochre_restored"))
	# Profile is on disk now (store_current -> save()). Quit here: the queue is memory only.
	d.queue_free()
	_continue()
	assert_eq(Homeward.stored_pct(1), 1.0, "the survey survived the quit")
	assert_eq(Homeward.picks(), picks0 + 1, "the pick survived the quit")
	Loader.active = false
	var d2 := _director()
	d2._restore_records()
	assert_true(Codex.is_unlocked("homeward:ochre_restored"), "the Codex page is recovered on load")
	d2._process(HomewardDirector.CHECK_S)
	# Observed on base 6762a034: nothing re-queues the restored beat for k > 0.
	assert_false("restored:1" in d2._queue, "BASE: no restored beat after Continue")
	assert_false(Homeward.beat_done("ochre_restored"), "BASE: the WREN report / letter / fanfare never play")
	assert_eq(Homeward.picks(), picks0 + 1, "no duplicate pick")


func test_verdance_finish_moment_is_recovered_after_the_same_quit() -> void:
	# k = 0 keeps GREEN_LOG in the profile at the crossing; _restore_records re-queues restored:0.
	if Homeward.ends_here():
		pending("Verdance ends the release here: no restored beat")
		return
	_all_tools()
	var d := _director()
	Homeward.store_current(0.999)
	Loader.active = true
	Homeward.hud_override = 1.0
	d._process(HomewardDirector.CHECK_S)
	assert_true(Homeward.beat_done(Homeward.GREEN_LOG))
	d.queue_free()
	_continue()
	Loader.active = false
	var d2 := _director()
	d2._restore_records()
	assert_true("restored:0" in d2._queue, "Verdance's moment is owed again after Continue")


func test_half_beat_on_ochre_is_also_memory_only() -> void:
	_to_ochre()
	var d := _director()
	Homeward.store_current(0.49)
	Loader.active = true
	Homeward.hud_override = 0.5
	d._process(HomewardDirector.CHECK_S)
	assert_true("half" in d._queue)
	d.queue_free()
	_continue()
	Loader.active = false
	var d2 := _director()
	d2._restore_records()
	assert_true(Codex.is_unlocked("homeward:ochre_half"), "Codex page recovered")
	d2._process(HomewardDirector.CHECK_S)
	assert_false("half" in d2._queue, "BASE: the half-way reply is lost")
	assert_false(Homeward.beat_done("ochre_half"))


func test_exit_beat_and_meter_survive_the_same_quit() -> void:
	_to_ochre()
	var d := _director()
	Homeward.store_current(Homeward.leave_pct(1) - 0.001)
	Loader.active = true
	Homeward.hud_override = Homeward.leave_pct(1)
	d._process(HomewardDirector.CHECK_S)
	assert_true("exit" in d._queue)
	d.queue_free()
	_continue()
	Loader.active = false
	var d2 := _director()
	Homeward.hud_override = Homeward.leave_pct(1)
	d2._process(HomewardDirector.CHECK_S)
	assert_true("exit" in d2._queue or Homeward.beat_done(StoryArc.exit_beat(1)), "the exit beat is owed again")


# --- 3. Slot older than profile: the landing claim is paid again ---------------------------

func test_claim_retry_after_a_lost_slot_does_not_double_relic_pick_or_meter() -> void:
	_to_ochre()
	var crews := _globe_one_short(2)
	crews.crew.spawn("scoopie", 2, 100, 100)
	var c0 := _counts(crews)
	Homeward.store_current(float(c0.x) / c0.y)
	RemoteProgress.add_away(CradleMode.current_world(), 3600.0)
	assert_true(SaveManager.save_game(false))
	_continue()
	var cubes0 := GameState.get_currency("cubes").to_float()
	var res := RemoteProgress.arrive(crews)
	var pay := float(res.cubes) + float(res.waiting_value)
	var d := _director()
	Homeward.hud_override = crews.globe.site_manager.planet_fraction()
	d._process(HomewardDirector.CHECK_S)
	var picks1 := Homeward.picks()
	var relics1 := Homeward.relics().size()
	var meter1 := StoryArc.meter()
	# Killed before any slot save: the slot still has the old cells, cubes and claim id.
	d.queue_free()
	_continue()
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cubes0, 0.0001, "slot is the older checkpoint")
	crews = _globe_one_short(2)  # the slot's cells, as Continue rebuilds them
	crews.crew.spawn("scoopie", 2, 100, 100)
	var res2 := RemoteProgress.arrive(crews)
	assert_false(res2.is_empty(), "the unsaved claim is paid again (slot never had it)")
	assert_almost_eq(float(res2.cubes) + float(res2.waiting_value), pay, 0.0001, "same pay, not more")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cubes0 + pay, 0.0001, "paid once relative to the slot")
	var d2 := _director()
	Homeward.hud_override = crews.globe.site_manager.planet_fraction()
	d2._process(HomewardDirector.CHECK_S)
	assert_eq(Homeward.picks(), picks1, "no second pick")
	assert_eq(Homeward.relics().size(), relics1, "no second relic")
	assert_eq(StoryArc.meter(), meter1, "no second fuel/power")
	assert_true(SaveManager.save_game(false))
	_continue()
	assert_true(RemoteProgress.arrive(crews).is_empty(), "a saved claim is never paid a third time")
