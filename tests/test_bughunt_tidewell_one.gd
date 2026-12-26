extends GutTest
## Bug hunt, 25 Dec: Tidewell's chapters (planet/planets/tidewell/, a to l).

const Play := preload("res://planet/planets/tidewell/outer_play.gd")
const AT := Vector3(0, 1840, 0)

var _upgrades: Dictionary


class Island extends Node3D:
	var interactables: Interactables
	var spot: Node3D
	var lumi: Patch
	var sled: HoverSled


func before_each() -> void:
	HoverSled.register_upgrade()
	_upgrades = GameState.upgrades
	GameState.upgrades = {HoverSled.UPGRADE_ID: 1}


func after_each() -> void:
	GameState.upgrades = _upgrades


## A spot at AT (each test says what it is), Lumi 20 cm beside it and his sled.
func _island() -> Island:
	var w := Island.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	w.spot = Node3D.new()
	w.add_child(w.spot)
	w.spot.global_position = AT
	w.lumi = Patch.new()
	w.lumi.sphere_motor = SphereMotor.new()
	w.lumi.world = w
	w.add_child(w.lumi)
	w.sled = HoverSled.new()
	w.sled.lumi = w.lumi
	w.add_child(w.sled)
	w.lumi.global_position = AT + Vector3(0.2, 0, 0)
	return w


## He rode the sled up to the crane's lever and got off: the next E put him on the sled again.
func test_ridden_up_to_a_jobs_spot_the_sled_leaves_e_to_it() -> void:
	var w := _island()
	var lumi: Patch = w.lumi
	var sled: HoverSled = w.sled
	var play := Play.new()
	play.world = w
	w.add_child(play)
	var job := {"open": true}
	play.usable(w.spot, 2.4, func() -> String: return "E   lever", func() -> void: pass, func() -> bool: return bool(job["open"]))
	sled.mount()
	sled.dismount()
	var him: Vector3 = lumi.global_position
	assert_false(w.interactables.nearest(him).is_empty(), "the lever is in reach")
	assert_lt(sled.global_position.distance_to(him), w.spot.global_position.distance_to(him), "the sled is nearer")
	assert_false(sled.takes_e(), "he came for the lever: E is the lever's")
	assert_eq(sled.prompt(), "", "and the screen says so")
	job["open"] = false
	assert_true(sled.takes_e(), "nothing to do here: he rides on")
	job["open"] = true
	lumi.global_position = AT + Vector3(9, 0, 0)
	sled._process(0.1)
	lumi.global_position = sled.global_position + Vector3(1, 0, 0)
	assert_true(sled.takes_e(), "back at the sled, he rides again")
	lumi.global_position = AT + Vector3(-0.5, 0, 0)
	assert_false(sled.takes_e(), "beside the lever E is the lever's")


## The spot stays registered. Ochre's bell oven goes quiet with no sand, and Anvil's magnet shows
## a note while its ball is missing. A change in either direction takes effect without walking away.
func test_an_empty_or_read_only_prompt_gives_the_sled_back() -> void:
	var w := _island()
	var job := {"words": "E   tip the sand in"}
	var words: Callable = func() -> String: return str(job["words"])
	var entry := w.interactables.register(w.spot, 3.4, words, func() -> void: pass)
	w.interactables.mark_build(entry, true)
	w.sled.mount()
	w.sled.dismount()
	var off := w.lumi.global_position
	assert_false(w.sled.takes_e(), "the oven has sand")
	for quiet: String in ["", "~ The magnet has no ball."]:
		job["words"] = quiet
		assert_eq(w.interactables.prompt(off), quiet, "the job keeps its own text")
		assert_true(w.sled.takes_e(), "the sled has E as soon as the job goes quiet")
		assert_ne(w.sled.prompt(), "", "the screen offers the ride")
		job["words"] = "E   tip the sand in"
		assert_false(w.sled.takes_e(), "sand in the tray again")
		assert_eq(w.sled.prompt(), "")
	w.lumi.global_position = AT + Vector3(9, 0, 0)
	w.sled._process(0.1)
	w.lumi.global_position = AT
	assert_false(w.sled.takes_e(), "on foot the nearer spot wins")
	job["words"] = ""
	assert_true(w.sled.use(), "even the nearer spot gives E back when empty")
	assert_true(w.sled.mounted)


## After dismounting, a press on the pad goes to the lever. A read-only spot lets Lumi ride on.
func test_a_controller_can_ride_on_beside_a_note() -> void:
	var w := _island()
	var entry := w.interactables.register(w.spot, 2.4, "E   lever", func() -> void: pass)
	w.interactables.mark_build(entry, true)
	w.sled.mount()
	var binding := Settings._joy(JOY_BUTTON_A)
	var temporary := not InputMap.action_has_event("interact", binding)
	if temporary:
		InputMap.action_add_event("interact", binding)
	var press := InputEventJoypadButton.new()
	press.button_index = JOY_BUTTON_A
	press.pressed = true
	w.sled._unhandled_input(press)
	assert_false(w.sled.mounted, "the first press gets him off")
	w.sled._unhandled_input(press)
	assert_false(w.sled.mounted, "the lever keeps the second press")
	entry["prompt"] = "~ The ball is on its way"
	entry["over_sled"] = true
	assert_false(w.sled.takes_e(), "an explicit override still wins, as at the grounded rocket")
	entry.erase("over_sled")
	w.sled._unhandled_input(press)
	assert_true(w.sled.mounted, "the note has no action, so he rides")
	if temporary:
		InputMap.action_erase_event("interact", binding)
