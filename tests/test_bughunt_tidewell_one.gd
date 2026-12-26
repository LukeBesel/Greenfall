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
	var w: Island = _island()
	var lumi: Patch = w.lumi
	var sled: HoverSled = w.sled
	var play: Node3D = Play.new()
	play.world = w
	w.add_child(play)
	var job := {"open": true}
	play.usable(w.spot, 2.4, func() -> String: return "E   lever", func() -> void: pass, func() -> bool: return job["open"])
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


## Some spots stay while E does nothing there: no words at all (Ochre's bell oven with no sand in it), or
## only a line to read (the magnet of Anvil's ball run without its ball). The sled in reach has E then.
func test_a_spot_with_no_use_for_e_leaves_it_to_the_sled() -> void:
	var w: Island = _island()
	var says := {"words": "E   tip the sand in"}
	w.interactables.mark_build(w.interactables.register(w.spot, 3.4, func() -> String: return says["words"], func() -> void: pass), true)
	w.sled.mount()
	w.sled.dismount()
	var off: Vector3 = w.lumi.global_position
	assert_false(w.sled.takes_e(), "(set-up) he rode up to it and it wants E")
	for nothing: String in ["", "~ The magnet has no ball."]:
		says["words"] = nothing
		assert_true(w.sled.takes_e(), "right after getting off, words \"%s\": E rides on" % nothing)
		assert_ne(w.sled.prompt(), "", "and the screen says so")
		w.lumi.global_position = AT
		assert_true(w.sled.takes_e(), "also where the spot is the nearer of the two")
		w.lumi.global_position = off
	says["words"] = "E   tip the sand in"
	assert_false(w.sled.takes_e(), "it has a use for E again: he came for it")


## On a controller A is E: the first press gets him off, the second is the lever's, not the sled's.
func test_the_controllers_button_keeps_to_the_same_rule() -> void:
	var w: Island = _island()
	w.interactables.mark_build(w.interactables.register(w.spot, 2.4, "E   lever", func() -> void: pass), true)
	w.sled.mount()
	var a := InputEventJoypadButton.new()
	for e: InputEvent in InputMap.action_get_events("interact"):
		if e is InputEventJoypadButton:
			a = e.duplicate()
	a.pressed = true
	w.sled._unhandled_input(a)
	assert_false(w.sled.mounted, "the first press gets him off")
	w.sled._unhandled_input(a)
	assert_false(w.sled.mounted, "the second is the lever's")
