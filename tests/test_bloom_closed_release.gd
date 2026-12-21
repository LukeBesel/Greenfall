extends GutTest
## Verdance is the whole game in this release (the next planet is closed, data/homeward.json
## "closed"). The "Verdance Bloom" milestone (data/bloom.json: the Cradle Returns pad, or 2% of the
## planet reclaimed) is met on the globe in long play: woken bases green the land round them
## (SiteManager.grow marks the planet's cells clean). It then played "The Cradle Answers" (WREN:
## "So we fix all of it. Ochre, Tidewell, Rime, Anvil", a toast to build the Mk V drive to reach
## Ochre: after the end card, with the drive built and Ochre closed), opened the Seed Ark (whose
## goals and achievements are hidden in this release) and announced "the Cradle comes home" with
## Lumi's core capped below full. While the next planet is closed the milestone waits, and an old
## save that has it already plays no off-planet film.
## Builds the real world once (scenes/slice.tscn, fresh, no film).

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	DevHooks.args["close-planets"] = true  # [planets] these checks are the one-planet release's: every planet after Verdance shut
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _world.get_node_or_null("Bloom") == null or _world.get("planet") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k: int in 30:
		await get_tree().physics_frame


func after_all() -> void:
	DevHooks.args.erase("close-planets")
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	CradleAnswers.playing = false
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func _green_planet(pct: float) -> void:
	var pd: PlanetData = _world.get("planet") as PlanetData
	for i: int in pd.cell_count():
		if pd.restored_fraction() * 100.0 >= pct:
			break
		if pd.state[i] == PlanetData.State.JUNK:
			pd.mark_clean(i)


func _cradle_film() -> CradleAnswers:
	for n: Node in _world.get_children():
		if n is CradleAnswers:
			return n
	return null


func test_the_milestone_waits_while_the_next_planet_is_closed() -> void:
	assert_true(Homeward.next_closed() and Homeward.current_planet() == 0, "on Verdance, the next planet closed")
	_green_planet(2.2)
	var bl: Bloom = _world.get_node_or_null("Bloom") as Bloom
	bl.set("_t", 999.0)
	for k: int in 10:
		await get_tree().process_frame
	assert_false(Bloom.is_done("verdance_bloom"), "the Verdance Bloom milestone does not complete in this release")
	assert_false(Bloom.ark_unlocked(), "the Seed Ark stays closed")
	assert_true(Bloom.is_done("first_meadow") or Bloom.is_done("green_shoots"), "the other milestones still count (Green Shoots at 0.25%)")
	assert_null(_cradle_film(), "The Cradle Answers does not play")
	assert_false(CradleAnswers.playing, "no Cradle film running")
	assert_false(Homeward.answered(), "the Cradle's answer is not marked heard")
	for id: String in ["first_meadow", "thriving_district", "green_shoots"]:
		if not Bloom.is_done(id):
			Bloom.done_list().append(id)
	assert_false(Bloom.globe_line().ends_with(TranslationServer.translate("Verdance Bloom")),
		"the map's line does not name the held milestone as next ('%s')" % Bloom.globe_line())


func test_an_old_save_with_the_milestone_plays_no_off_planet_film() -> void:
	if not Bloom.is_done("verdance_bloom"):
		Bloom.done_list().append("verdance_bloom")
	GameState.flags.erase("bloom_finale_seen")
	# The planet greened by the test before crosses the core's 25% beat; on a slow runner its film
	# (which holds Lumi's controls while it plays) came in this test. Let it end, and count every
	# beat reached as played, so this test sees the finale alone.
	var cc: Variant = _world.get("core_charge")
	var t0: int = Time.get_ticks_msec()
	while cc is CoreCharge and bool((cc as CoreCharge).get("_busy")) and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	if cc is CoreCharge:
		CoreCharge.store((cc as CoreCharge).measure())  # reach now what the greening earned (it is checked every few s)
	for b: int in CoreCharge.owed():
		CoreCharge.mark_played(b)
	if cc is CoreCharge:
		((cc as CoreCharge).get("_pending") as Array).clear()
	var bl: Bloom = _world.get_node_or_null("Bloom") as Bloom
	bl.play_finale()
	for k: int in 10:
		await get_tree().process_frame
	assert_null(_cradle_film(), "The Cradle Answers does not play on Verdance in this release")
	assert_false(CradleAnswers.playing, "no Cradle film running")
	assert_false(BloomFinale.playing, "nor the ark finale")
	assert_true(((_world.get("patch") as Patch).input as PlayerInput).enabled, "Lumi keeps her controls")
	Bloom.done_list().erase("verdance_bloom")
