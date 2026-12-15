extends GutTest
## The end of this release's road on Verdance: the "to be continued" card (ui/to_be_continued.gd,
## shown by HomewardDirector.maybe_show_tbc once the drive is built). The map (M) and the rocket's
## list do not pause the game, so the card could come up over them; a key closed the card and gave
## Lumi's controls back while the map or the list was still open underneath (Lumi walked off under
## the map). The card waits until those screens are closed, and closing it never hands the controls
## back under another screen.
## Builds the real world once (scenes/slice.tscn, fresh, no film).

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary
var _flags: Dictionary


func before_all() -> void:
	# Keep the args as they were BEFORE close-planets: after_all puts these back, and a copy taken
	# after it left every planet shut for the rest of the run (the late-game card tests then
	# found no "Restore all five planets" route).
	_args = DevHooks.args.duplicate()
	DevHooks.args["close-planets"] = true  # [planets] these checks are the one-planet release's: every planet after Verdance shut
	_was_enabled = SaveManager.enabled
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or (_world.get("orbit") as SliceOrbit).layers == null or HomewardDirector.of(_world) == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k: int in 30:
		await get_tree().physics_frame


func after_all() -> void:
	DevHooks.args.erase("close-planets")
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _input_on() -> bool:
	return ((_world.get("patch") as Patch).input as PlayerInput).enabled


## The state in which the end card is still owed: the six bases awake and called home, and a save
## that saw the old finale but not the ending film (story/verdance_ending.gd). After the film no
## card comes (it ends on its own title and credits); the card is what such an older save gets, and
## the fallback. Every beat before it said, the card not seen yet.
func _ready_for_card() -> void:
	var tbc: ToBeContinued = HomewardDirector.of(_world).tbc
	if tbc.is_open:
		tbc.close_card()
	GameState.flags.erase(ToBeContinued.seen_flag())
	GameState.flags.erase(VerdanceEnding.FLAG)
	for k: int in range(1, 7):
		GameState.districts[k] = {"hub_level": 2}
	GameState.flags["ending_called"] = true
	GameState.flags["bloom_finale_seen"] = true
	var subs: Subtitles = Subtitles.current
	if subs and is_instance_valid(subs):
		subs.clear()
	var wr: Wren = _world.get("wren") as Wren
	if wr != null and wr.has_method("clear_queue"):
		wr.call("clear_queue")


func _close_all() -> void:
	var so: SliceOrbit = _so()
	var tbc: ToBeContinued = HomewardDirector.of(_world).tbc
	if tbc.is_open:
		tbc.close_card()
	if so.layers.survey.is_open:
		so.layers.survey.close_view()
	if so.sites and so.sites.picker and so.sites.picker.is_open:
		so.sites.picker.close()
	get_tree().paused = false
	so.set_input(true)
	for k: int in 4:
		await get_tree().physics_frame


func test_the_card_shows_in_play() -> void:
	await _close_all()
	_ready_for_card()
	var hd: HomewardDirector = HomewardDirector.of(_world)
	assert_true(Homeward.next_closed(), "the next planet is closed in this release")
	assert_true(Homeward.ending_open(), "the ending is owed: six bases awake, the card not closed yet")
	assert_true(hd.maybe_show_tbc(), "with nothing else on screen the card comes")
	assert_true(hd.tbc.is_open and get_tree().paused, "the card is up and holds the game")
	hd.tbc.close_card()
	await get_tree().physics_frame
	assert_false(get_tree().paused, "closing the card lets the game run")
	assert_true(_input_on(), "and gives Lumi's controls back")
	await _close_all()


func test_the_card_waits_for_the_map() -> void:
	await _close_all()
	_ready_for_card()
	var so: SliceOrbit = _so()
	var hd: HomewardDirector = HomewardDirector.of(_world)
	so.layers.open_survey()
	await get_tree().physics_frame
	assert_true(so.layers.survey.is_open, "the map is open")
	var shown: bool = hd.maybe_show_tbc()
	assert_false(shown, "the card does not come up over the map")
	if hd.tbc.is_open:
		hd.tbc.close_card()
		await get_tree().physics_frame
		assert_false(_input_on() and so.layers.survey.is_open, "closing the card did not give Lumi's controls back under the map")
	so.layers.survey.close_view()
	await get_tree().physics_frame
	assert_true(_input_on(), "closing the map gives the controls back")
	assert_true(hd.maybe_show_tbc(), "the card comes once the map is closed")
	await _close_all()


func test_the_card_waits_for_the_rocket_list() -> void:
	await _close_all()
	_ready_for_card()
	var so: SliceOrbit = _so()
	if so.sites == null or so.sites.picker == null:
		pass_test("no rocket list on this globe")
		return
	var hd: HomewardDirector = HomewardDirector.of(_world)
	so.sites.open_rocket()
	await get_tree().physics_frame
	assert_true(so.sites.picker.is_open, "the rocket's list is open")
	var shown: bool = hd.maybe_show_tbc()
	assert_false(shown, "the card does not come up over the rocket's list")
	if hd.tbc.is_open:
		hd.tbc.close_card()
		await get_tree().physics_frame
		assert_false(_input_on() and so.sites.picker.is_open, "closing the card did not give Lumi's controls back under the rocket's list")
	await _close_all()
