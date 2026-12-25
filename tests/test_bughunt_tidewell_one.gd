extends GutTest
## Bug hunt, 25 Dec: Tidewell's chapters (planet/planets/tidewell/, a to l).

const Play := preload("res://planet/planets/tidewell/outer_play.gd")
const AT := Vector3(0, 1840, 0)

var _upgrades: Dictionary


class Island extends Node3D:
	var interactables: Interactables


func before_each() -> void:
	HoverSled.register_upgrade()
	_upgrades = GameState.upgrades
	GameState.upgrades = {HoverSled.UPGRADE_ID: 1}


func after_each() -> void:
	GameState.upgrades = _upgrades


## He rode the sled up to the crane's lever and got off: the next E put him on the sled again.
func test_ridden_up_to_a_jobs_spot_the_sled_leaves_e_to_it() -> void:
	var w := Island.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	var lever := Node3D.new()
	w.add_child(lever)
	lever.global_position = AT
	var play: Node3D = Play.new()
	play.world = w
	w.add_child(play)
	var job := {"open": true}
	play.usable(lever, 2.4, func() -> String: return "E   lever", func() -> void: pass, func() -> bool: return job["open"])
	var lumi := Patch.new()
	lumi.sphere_motor = SphereMotor.new()
	lumi.world = w
	w.add_child(lumi)
	var sled := HoverSled.new()
	sled.lumi = lumi
	w.add_child(sled)
	lumi.global_position = AT + Vector3(0.2, 0, 0)
	sled.mount()
	sled.dismount()
	var him: Vector3 = lumi.global_position
	assert_false(w.interactables.nearest(him).is_empty(), "the lever is in reach")
	assert_lt(sled.global_position.distance_to(him), lever.global_position.distance_to(him), "the sled is nearer")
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
