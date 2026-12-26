extends GutTest
## A page or a question that came up over another screen. The last treasure's letter opened 2.5 s
## after the pickup over whatever was up by then (the map, the workbench), a scratched disc asked over
## the map, and closing either gave the camera the pointer under the screen that was still open.
## Builds the real world once (scenes/slice.tscn, fresh, no film) and presses real keys.

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	# The screen test starts with a completed set and the briefing behind Lumi.
	GameState.flags["onboard_brief"] = true
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or (_world.get("orbit") as SliceOrbit).layers == null or _world.get("codex") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for k: int in 30:
		await get_tree().physics_frame


func after_all() -> void:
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


func _doc() -> DocumentView:
	return _world.get("doc_view") as DocumentView


func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _tap(action: String) -> void:
	for down: bool in [true, false]:
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var e: InputEventKey = ev.duplicate()
				e.keycode = e.physical_keycode
				e.pressed = down
				Input.parse_input_event(e)
				Input.flush_buffered_events()
				break
		await _wait(0.12)


func _last_treasure() -> Treasures:
	for d: Dictionary in Treasures.list("verdance"):
		Treasures.keep(str(d["id"]))
	GameState.flags.erase("treasures_set_verdance")
	for n: Node in _world.find_children("*", "Node3D", true, false):
		if n is Treasures and (n as Treasures).planet == "verdance":
			return n as Treasures
	return null


func test_the_last_treasures_letter_waits_for_the_open_screen() -> void:
	assert_true(bool(GameState.flags.get("onboard_brief", false)), "the briefing was already heard")
	var t := _last_treasure()
	assert_not_null(t)
	if t == null:
		return
	var screens: Dictionary[String, Callable] = {
		"the map": func() -> bool: return _so().layers.survey.is_open,
		"the workbench": func() -> bool: return (_world.get("upgrades") as UpgradesScreen).is_open,
	}
	for what: String in screens:
		GameState.flags.erase("treasures_set_verdance")
		t.call("_open_set_letter")
		await _wait(0.3)
		if what == "the map":
			await _tap("open_globe")
		else:
			_so().set_input(false)
			(_world.get("upgrades") as UpgradesScreen).open_screen()
		await _wait(3.0)
		assert_true(screens[what].call(), "%s is open" % what)
		assert_false(_doc().is_open, "the letter does not open over %s" % what)
		assert_false(get_tree().paused)
		if _doc().is_open:
			await _tap("pause")
		await _tap("pause")
		assert_false(screens[what].call(), "Esc shuts %s" % what)
		await _wait(1.0)
		assert_true(_doc().is_open, "and then the letter comes")
		await _tap("interact")
		assert_false(_doc().is_open or get_tree().paused, "E closes it")
		assert_true((_world.get("patch") as Patch).input.enabled, "Lumi has the keys")
		await _wait(0.3)


## Lumi still slides a little after the map key: the question about a disc under him paused the map.
## The same for the last thing the robots turn up, which has a letter of its own (story/crew_finds.gd).
func test_the_last_crew_finds_letter_waits_for_the_open_screen() -> void:
	for d: Dictionary in Treasures.crew("rime"):
		Treasures.keep(str(d["id"]))
	GameState.flags.erase("crew_finds_set_rime")
	assert_false(CrewFinds.letter("rime").is_empty(), "Rime's finds have a letter")
	var finds := CrewFinds.new()
	finds.world = _world
	_world.add_child(finds)
	finds.planet = "rime"
	finds.set_process(false)
	finds.call("_open_letter")
	await _wait(0.3)
	await _tap("open_globe")
	await get_tree().create_timer(5.5).timeout  # game time like the letter's own four seconds, which slow frames stretch, but it goes on in a pause
	assert_true(_so().layers.survey.is_open, "the map is open")
	assert_false(_doc().is_open, "the letter does not open over the map")
	assert_false(bool(GameState.flags.get("crew_finds_set_rime", false)), "and does not count as read")
	if _doc().is_open:
		await _tap("pause")
	await _tap("pause")
	assert_false(_so().layers.survey.is_open, "Esc shuts the map")
	await get_tree().create_timer(2.0).timeout
	assert_true(_doc().is_open, "and then the letter comes")
	await _tap("interact")
	assert_false(_doc().is_open or get_tree().paused, "E closes it")
	assert_true((_world.get("patch") as Patch).input.enabled, "Lumi has the keys")
	finds.queue_free()
	await _wait(0.3)


func test_a_scratched_disc_does_not_ask_over_the_map() -> void:
	var finds: CdFinds = null
	for n: Node in _world.find_children("*", "", true, false):
		if n is CdFinds:
			finds = n
	var ui: Node = _world.get_node_or_null("ScratchedCdUI")
	assert_not_null(finds)
	assert_not_null(ui)
	if finds == null or ui == null:
		return
	var id: String = ""
	for s: Variant in Tunes.listed():
		if not Tunes.is_found(str(s)):
			id = str(s)
			break
	var disc := Node3D.new()
	_world.add_child(disc)
	disc.global_position = (_world.get("patch") as Patch).global_position
	await _tap("open_globe")
	CdFinds.pending()["s:" + id] = {"hub": 0, "hex": 0, "planet": "verdance", "scratched": true}
	(finds.get("_discs") as Dictionary)["s:" + id] = disc
	await _wait(0.6)
	assert_eq(str(ui.get("_ask_id")), "", "no question over the map")
	assert_false(get_tree().paused)
	if str(ui.get("_ask_id")) != "":
		ui.call("_answer", "leave")
	await _tap("pause")
	assert_false(_so().layers.survey.is_open)
	await _wait(0.6)
	assert_eq(str(ui.get("_ask_id")), id, "it asks once the map is shut")
	ui.call("_answer", "leave")
	await _wait(0.3)
	assert_false(get_tree().paused)
