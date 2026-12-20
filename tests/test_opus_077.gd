extends GutTest
## O077 · A saved custom pin beyond signal, re-entered from another planet.
## Fixture evidence on production calls only: Waypoint.set_personal/personal_point,
## SphereCommand._set_pin/_clear_pin/pin_cell with a real SignalMask, SaveManager
## save_game/load_game in an isolated save dir, Homeward.travel_to_planet,
## CradleMode.switch_world/select_world/launch_new_world, USBClues and the compass
## Navigator. No UI is edited or rendered. The profile is never written.

const USBClues := preload("res://systems/usb_clues.gd")

var _keep: Array
var _profile: Dictionary
var _dir: String
var _slot: int
var _enabled: bool


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world,
		GameState.districts, GameState.current_hub, Economy.planet.get("name", "Verdance")]
	_profile = CradleMode.profile.duplicate(true)
	_dir = SaveManager.dev_dir
	_slot = SaveManager.slot
	_enabled = SaveManager.enabled
	SaveManager.dev_dir = "o077_test"
	SaveManager.enabled = true
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())
	for s: int in 12:
		SaveManager.delete_save(s)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	SaveManager.slot = 0


func after_each() -> void:
	for s: int in 12:
		SaveManager.delete_save(s)
	SaveManager.dev_dir = _dir
	SaveManager.slot = _slot
	SaveManager.enabled = _enabled
	CradleMode.profile = _profile
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.current_hub = _keep[5]
	Economy.planet["name"] = _keep[6]
	GameState.reload_in_memory = false


# --- helpers ---------------------------------------------------------------------------------

func _command(level: int, radius: float) -> SphereCommand:
	var cmd := SphereCommand.new()
	autofree(cmd)
	cmd.grid = SphereGrid.new()
	cmd.grid.generate(level)
	cmd.surface = SphereSurface.new(radius)
	cmd.crew = autofree(SphereCrew.new())
	return cmd


## Juno's signal reaches only `near` (one block around it).
func _signal_only(cmd: SphereCommand, near: int) -> void:
	cmd.coverage = SphereCommand.SignalMask.new(cmd.grid)
	cmd.coverage.add_source(cmd.grid.centers[near], 1.0, near)


func _far_cell(cmd: SphereCommand, from: int) -> int:
	var best := -1
	var low := 2.0
	for c: int in cmd.grid.cell_count():
		var d: float = cmd.grid.centers[c].dot(cmd.grid.centers[from])
		if d < low:
			low = d
			best = c
	return best


## Production save then a production load (what Continue and switch_world read).
func _save_reload() -> void:
	assert_true(SaveManager.save_game(false), "save_game wrote slot %d" % SaveManager.slot)
	GameState.flags = {"scratch": true}
	assert_true(SaveManager.load_game(), "load_game read slot %d" % SaveManager.slot)


func _slot_flags(s: int) -> Dictionary:
	var d := SaveManager.read_world(SaveManager.slot_path(s))
	return d.get("flags", {}) if d.get("flags") is Dictionary else {}


# --- 1. A pin beyond signal survives save and Continue, keeps its block, still clears -------

func test_pin_beyond_signal_survives_save_and_clears_only_by_its_own_block() -> void:
	var cmd := _command(5, 1500.0)
	var home := 0
	var far := _far_cell(cmd, home)
	# Legal placement: the far block was in signal when the player marked it.
	_signal_only(cmd, far)
	cmd._set_pin(far)
	assert_eq(cmd.pin_cell(), far, "pin set inside signal")
	var placed := Waypoint.personal_point()
	# Coverage now reaches only the home block: the saved pin is beyond signal.
	_signal_only(cmd, home)
	assert_false(cmd.in_signal(far), "pin block is beyond signal")
	_save_reload()
	var back := Waypoint.personal_point()
	assert_ne(back, Vector3.ZERO, "pin survives save + load")
	assert_lt(back.distance_to(placed), 0.01, "pin position survives the JSON round trip (%s vs %s)" % [back, placed])
	assert_eq(cmd.pin_cell(), far, "reloaded pin maps to the same block")
	# Priority: a remote, uncovered block cannot overwrite the saved pin.
	var other := _far_cell(cmd, far)  # == home side
	var uncovered := -1
	for c: int in cmd.grid.cell_count():
		if c != far and not cmd.in_signal(c) and c != other:
			uncovered = c
			break
	cmd._set_pin(uncovered)
	assert_eq(cmd.pin_cell(), far, "uncovered new destination refused, saved pin kept")
	cmd._set_pin(-1)
	assert_eq(cmd.pin_cell(), far, "sky is not a waypoint")
	# Clearing: marking the same block works beyond signal.
	cmd._set_pin(far)
	assert_eq(cmd.pin_cell(), -1, "same block clears beyond signal")
	_save_reload()
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "a cleared pin stays cleared after Continue")
	# Shift+key path (_clear_pin) clears a reloaded beyond-signal pin too.
	_signal_only(cmd, far)
	cmd._set_pin(far)
	_signal_only(cmd, home)
	_save_reload()
	cmd._clear_pin()
	assert_eq(cmd.pin_cell(), -1, "Shift clear works beyond signal after reload")


# --- 2. Two planets: fly, pin, clear, return, Continue ---------------------------------------

func test_pins_are_isolated_per_planet_through_flights_and_continue() -> void:
	var a := Vector3(1210.25, -402.5, 813.125)
	var b := Vector3(-55.5, 930.75, -620.0)
	assert_eq(Homeward.current_planet(), 0)
	Waypoint.set_personal(a, "Biscuit")
	assert_true(SaveManager.save_game(false))
	# The rocket path production uses for a first flight (tree null: no scene change).
	assert_true(Homeward.travel_to_planet(1, null), "first flight to Ochre")
	assert_eq(Homeward.current_planet(), 1)
	assert_ne(SaveManager.slot, 0, "Ochre has its own slot")
	var ochre_slot := SaveManager.slot
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "Verdance pin never guides on Ochre")
	assert_eq(Waypoint.personal_pet(), "", "no stale pet tag on Ochre")
	assert_eq(Waypoint.personal_label(), "", "no stale label on Ochre")
	assert_false(GameState.flags.has("map_pin_0"), "Verdance's pin is not carried in memory")
	Waypoint.set_personal(b)
	assert_true(SaveManager.save_game(false))
	# Back to Verdance.
	assert_true(CradleMode.switch_world(0))
	assert_eq(Homeward.current_planet(), 0)
	assert_eq(Waypoint.personal_point(), a, "Verdance pin intact after the round trip")
	assert_eq(Waypoint.personal_pet(), "Biscuit")
	assert_false(GameState.flags.has("map_pin_1"), "Ochre's pin is not in Verdance's state")
	# Clear on Verdance only.
	Waypoint.set_personal(Vector3.ZERO)
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.switch_world(1))
	assert_eq(Waypoint.personal_point(), b, "clearing Verdance left Ochre's pin alone")
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.switch_world(0))
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "cleared pin is not resurrected by a second round trip")
	assert_eq(Waypoint.personal_pet(), "", "cleared pet tag stays cleared")
	# Continue on another planet: title world picker then the load the slice performs.
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.select_world(1))
	assert_true(SaveManager.load_game())
	assert_eq(Homeward.current_planet(), 1)
	assert_eq(Waypoint.personal_point(), b, "Continue on Ochre restores Ochre's pin")
	# Clear on Ochre; Verdance (already clear) and Ochre both stay clear on disk.
	Waypoint.set_personal(Vector3.ZERO)
	assert_true(SaveManager.save_game(false))
	assert_false(_slot_flags(ochre_slot).has("map_pin_1"), "Ochre slot no longer holds a pin")
	assert_false(_slot_flags(0).has("map_pin_0"), "Verdance slot holds no pin")
	for k: String in _slot_flags(0):
		assert_false(k.begins_with("map_pin_") and k != "map_pin_0", "Verdance slot holds no foreign pin key %s" % k)
	GameState.reload_in_memory = false


func test_on_disk_slots_hold_only_their_own_planet_key() -> void:
	Waypoint.set_personal(Vector3(10, 20, 30))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	Waypoint.set_personal(Vector3(40, 50, 60))
	assert_true(SaveManager.save_game(false))
	var ochre := SaveManager.slot
	var v := _slot_flags(0)
	var o := _slot_flags(ochre)
	assert_true(v.has("map_pin_0") and not v.has("map_pin_1"), "Verdance slot: %s" % str(v.keys()))
	assert_true(o.has("map_pin_1") and not o.has("map_pin_0"), "Ochre slot: %s" % str(o.keys()))


# --- 3. A foreign key in a save (hand-edited, migrated or future) never guides --------------

func test_foreign_planet_key_is_ignored_and_left_untouched() -> void:
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	GameState.flags["map_pin_0"] = [1.0, 2.0, 3.0]
	GameState.flags["map_pet_0"] = "Biscuit"
	GameState.flags["verdance_usb_pin"] = {"id": "x", "at": [1.0, 2.0, 3.0]}
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "Verdance key never read on Ochre")
	assert_eq(Waypoint.personal_label(), "", "USB tag never labels an Ochre pin")
	Waypoint.set_personal(Vector3(7, 8, 9))
	Waypoint.set_personal(Vector3.ZERO)
	assert_eq(GameState.flags["map_pin_0"], [1.0, 2.0, 3.0], "Ochre clear leaves the foreign key alone")
	assert_true(GameState.flags.has("verdance_usb_pin"), "Ochre set/clear does not release Verdance's USB ownership")


# --- 4. Beyond-the-system worlds share key -1 but never a slot --------------------------------

func test_beyond_system_worlds_share_a_key_but_not_a_pin() -> void:
	assert_true(SaveManager.save_game(false))
	CradleMode.launch_new_world()
	assert_eq(Homeward.current_planet(), -1)
	var first := CradleMode.current_index()
	Waypoint.set_personal(Vector3(1, 2, 3))
	assert_true(SaveManager.save_game(false))
	CradleMode.launch_new_world()
	assert_eq(Homeward.current_planet(), -1)
	assert_eq(Waypoint.personal_point(), Vector3.ZERO, "a second -1 world starts with no pin")
	Waypoint.set_personal(Vector3(4, 5, 6))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.switch_world(first))
	assert_eq(Waypoint.personal_point(), Vector3(1, 2, 3), "first -1 world keeps its own pin")
	GameState.reload_in_memory = false


# --- 5. Priority: the player's pin wins -------------------------------------------------------

func test_player_pin_wins_over_usb_and_pet_and_compass_slots_after_reload() -> void:
	var own := Vector3(300, 400, 500)
	Waypoint.set_personal(own)
	_save_reload()
	# A later CD discovery never replaces a reloaded player pin.
	assert_true(USBClues.remember("o077_song", Vector3(9, 9, 9)))
	assert_eq(Waypoint.personal_point(), own, "USB discovery does not replace the pin")
	assert_false(GameState.flags.has(USBClues.PIN), "USB does not claim the player's pin")
	# A pet tracker never replaces it either.
	var pets := preload("res://fauna/pet_friends.gd").new()
	autofree(pets)
	pets.spots = {0: Vector3(1, 1, 1)}
	pets.toggle_route(0)
	assert_eq(Waypoint.personal_point(), own, "pet Track does not replace the pin")
	# Compass: the pin keeps the first label slot over home and goal at every width.
	var nav := Waypoint.Badge.Navigator.new()
	add_child_autofree(nav)
	var font := nav.get_theme_default_font()
	nav.destination = "Garden Row  1.8 km"
	nav.home = "25 m"
	nav.goal_m = 1800
	nav.home_m = 25
	nav.personal = "2.7 km"
	for width: float in [184.0, 275.0, 620.0]:
		nav.size = Vector2(width, 106)
		for i in range(-180, 181, 15):
			nav.route_angle = i
			nav.home_angle = -i
			nav.personal_angle = i
			var pins := nav.layout_pins(font)
			assert_eq(pins[0].kind, "pin", "pin first at width %d angle %d" % [width, i])
