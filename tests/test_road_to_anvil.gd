extends GutTest
## One campaign walked through all five planets on the real save files: the gates, both drives, a
## Continue after every step, the way back, and what 100% owes on each planet and at the end.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const LAST := 4

var _state: Dictionary
var _previous: Array
var _stamp: float = Time.get_unix_time_from_system()


class Yard extends Node3D:
	var launching := false
	var patch: Node3D
	var wren: Wren


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_road_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = 0.0
	SaveManager.set_profile(1)
	_continue()


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	SaveManager.remove_tree(root)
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


## Quit and Continue: only what the files hold survives.
func _continue() -> void:
	SaveManager.finish_write()
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	CradleMode.read_continue_save()
	GameState.new_game()
	if SaveManager.has_save():
		assert_true(SaveManager.load_game())


## Saves here come faster than the one second each new stamp is ahead of the last: keep them in order.
func _save() -> void:
	_stamp += 100.0
	GameState.saved_unix = _stamp
	assert_true(SaveManager.save_game(false))


func _director() -> HomewardDirector:
	var yard: Yard = add_child_autofree(Yard.new())
	var show := HomewardDirector.new()
	show.world = yard
	yard.add_child(show)
	show.set_process(false)
	return show


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


## Lands on planet k from here and checks the planet is a place Lumi can leave again.
func _fly(k: int) -> void:
	assert_eq(SystemMap.launch_blocker(null, k), "", "%s can be flown to" % Homeward.planet_name(k))
	_save()
	assert_true(Homeward.travel_to_planet(k, null))
	OrbitSites.prepare_arrival()
	assert_eq(Homeward.current_planet(), k)
	Homeward.hud_override = Homeward.stored_pct(k)
	_every_visited_world_is_open()


func _every_visited_world_is_open() -> void:
	for j: int in Homeward.planets().size():
		if j != Homeward.current_planet() and Homeward.world_of(j) >= 0:
			assert_eq(SystemMap.launch_blocker(null, j), "", "from %s back to %s" % [Homeward.planet_name(Homeward.current_planet()), Homeward.planet_name(j)])


## The least a player can have done on Verdance: the five workshops, nothing optional.
func _workshops() -> void:
	GameState.flags["verdance_repair_route"] = true
	GameState.flags["rocket_tier"] = 3
	GameState.orbit["rocket_owned"] = true
	for e: Dictionary in HubPlan.entries("verdance"):
		if e.has("piece"):
			HubPlan.state(int(e["site"]))["woken"] = true
			GameState.flags["rocket_piece_" + str(e["piece"]["id"])] = true


func _buy_drive(tier: int) -> void:
	var cost: Dictionary = Homeward.next_drive()["cost"]
	assert_eq(int(Homeward.next_drive()["tier"]), tier)
	GameState.add_currency("cubes", BigNum.from_float(float(cost.cubes)))
	GameState.add_currency("parts", BigNum.from_float(float(cost.parts)))
	var had := [_cubes(), _parts()]
	assert_eq(Homeward.drive_blocker(), "")
	assert_true(Homeward.buy_drive())
	assert_eq([_cubes(), _parts()], [had[0] - float(cost.cubes), had[1] - float(cost.parts)])


func test_one_save_walks_out_to_anvil_and_home_again(quick_exit: bool = use_parameters([false, true])) -> void:
	var local := {}
	_workshops()
	_save()
	for k: int in LAST + 1:
		var show := _director()
		# Local things stay with their planet.
		GameState.orbit["road_marker"] = k
		GameState.add_currency("cubes", BigNum.from_float(1000.0 + k))
		if k < LAST:
			var share := Homeward.leave_pct(k)
			Homeward.hud_override = share - 0.0001
			show.record_survey(share - 0.0001)
			if k == 2:
				assert_ne(Homeward.drive_blocker(), "", "Mk VI waits for Tidewell's gate")
			assert_ne(SystemMap.launch_blocker(null, k + 1), "", "%s stays shut below its share" % Homeward.planet_name(k + 1))
			show.world.launching = quick_exit
			Homeward.hud_override = share
			Homeward.mark_beat(Homeward.leave_story_beat(k))
			show.record_survey(share)
			if k == 0:
				_buy_drive(5)
			elif k == 2:
				assert_ne(SystemMap.launch_blocker(null, 3), "", "Rime needs the Mk VI")
				_buy_drive(6)
		_save()
		_continue()
		assert_eq(Homeward.current_planet(), k)
		assert_eq(int(GameState.orbit.get("road_marker", -1)), k)
		assert_eq(Homeward.drive(), 5 if k < 2 else 6)
		local[k] = _cubes()
		if k == LAST:
			break
		var shared := _parts()
		# A first landing cut before its checkpoint: Continue is back on the old planet, one can fly again.
		_fly(k + 1)
		_continue()
		assert_eq(Homeward.current_planet(), k, "a cut landing resumes where it was saved")
		assert_eq(_parts(), shared, "the kit of a landing that never happened is not in the wallet")
		_fly(k + 1)
		assert_eq(_parts(), shared + float(Homeward.arrival_kit(k + 1).get("parts", 0.0)), "the kit's Parts once")
		assert_eq(_cubes(), float(Homeward.arrival_kit(k + 1).get("cubes", 0.0)), "its own money only")
		assert_false(GameState.orbit.has("road_marker"))
		_save()
		_continue()
		assert_eq(Homeward.current_planet(), k + 1)
		_every_visited_world_is_open()
	# Anvil: the Heat Core at 25%, its gift at half, then the finish.
	var end := _director()
	for share: float in [0.15, 0.25, 0.5]:
		Homeward.hud_override = share
		end.record_survey(share)
		assert_eq(Homeward.has_tech("heat_core"), share >= 0.25)
		assert_eq(StoryArc.given(LAST), share >= 0.5)
	end.record_survey(1.0)
	end.record_survey(1.0)
	assert_true(Homeward.restored(LAST))
	assert_eq(Homeward.picks(), 1)
	_save()
	_continue()
	# Back out through every world, each keeping its own money and marker.
	for k: int in range(LAST - 1, -1, -1):
		var parts := _parts()
		_fly(k)
		assert_eq(int(GameState.orbit.get("road_marker", -1)), k)
		assert_eq(_cubes(), local[k], "%s kept its own money" % Homeward.planet_name(k))
		assert_eq(_parts(), parts, "one Parts wallet, no second kit")
		var show := _director()
		Homeward.hud_override = 1.0
		show.record_survey(1.0)
		show.record_survey(1.0)
		_save()
		_continue()
		if k > 0:
			assert_almost_eq(Homeward.stored_pct(k), Homeward.cap_for(k), 0.0001)
	var missing: Array = []
	for k: int in LAST + 1:
		if not Homeward.restored(k):
			missing.append("%s %.2f" % [Homeward.planet_name(k), Homeward.stored_pct(k)])
	gut.p("short of 100%% after one way back: %s" % str(missing))
	assert_true(Homeward.all_restored(), str(missing))
	assert_true(StoryArc.full(), StoryArc.meter_text())
	assert_eq(Homeward.picks(), 4, "one pick for each later planet")
	assert_eq(Homeward.relics().size(), 4)
	assert_eq(Homeward.state()["beats"].count(Homeward.SYSTEM_VOICE_DUE) + int(Homeward.done()), 1)
	assert_eq(StoryArc.route_hint(), tr("Build the Homeward rocket at Landing Yard on Verdance."))
	assert_eq(Homeward.drive_blocker(true), "")
	assert_true(Homeward.buy_drive(true))
	_save()
	_continue()
	assert_eq(Homeward.drive(), 7)
	assert_false(Homeward.done(), "the ending is owed until it has played")
	assert_true(Homeward.next_drive().is_empty(), "and only once")


## A planet finished by its crews while Lumi is elsewhere: the moment waits, then plays once there.
func test_a_finish_reached_on_another_planet_plays_once_on_the_return(k: int = use_parameters([1, 2, 3, 4])) -> void:
	Homeward.state()["drive"] = 6
	Homeward.state()["techs"] = ["deep_drill", "tide_pump", "cryo_beacon", "heat_core"]
	_save()
	for j: int in range(1, LAST + 1):
		Homeward.make_planet_world(j)
	var show := _director()
	var here := 0 if k != 1 else 2
	CradleMode.profile["current"] = here
	CradleMode.apply_current()
	Homeward.hud_override = 0.4
	show.record_survey(0.4)
	assert_false(Homeward.restored(k))
	assert_eq(show._queue.filter(func(b: String) -> bool: return b.begins_with("restored")), [])
	CradleMode.profile["current"] = k
	CradleMode.apply_current()
	Homeward.hud_override = 1.0
	show.world.launching = true  # landing: the moment has to wait
	show.record_survey(1.0)
	assert_has(show._queue, "restored:%d" % k)
	# Quit before it could play, then Continue.
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	CradleMode.profile["current"] = k
	var said: Array[String] = []
	var hear := func(text: String, _kind: String) -> void: said.append(text)
	EventBus.toast.connect(hear)
	for visit: int in 2:
		var again := _director()
		again._restore_records()
		for i: int in 6:
			again._busy = false if again._finishing < 0 else again._busy
			again.record_survey(1.0)
			if again._finishing >= 0:
				again._finish_over(again._finishing)
	EventBus.toast.disconnect(hear)
	var line := tr("%s is restored. System: %d%%.").get_slice(".", 0) % Homeward.planet_name(k)
	assert_eq(said.filter(func(t: String) -> bool: return t.begins_with(line)).size(), 1, str(said))
	assert_eq(Homeward.picks(), 1)
