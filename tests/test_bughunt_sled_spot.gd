extends GutTest
## Bug hunt, 23 Dec: the parked hover-sled's place is saved (site_state.sled_at). Only a well-formed
## spot is used on load; anything else leaves the sled at the start pad as before.
## The whole round trip in the real game: tools/bughunt/sled_probe.gd.


func test_only_a_whole_saved_spot_moves_the_sled() -> void:
	assert_true(OrbitSites.sled_spot_ok([0.64, 0.22, -0.73, 0.0, 1, 0, 0, 0, 1, 0, 0, 0, 1]))
	assert_true(OrbitSites.sled_spot_ok([0.0, 1.0, 0.0, 0.5]), "a spot without its basis still places the sled")
	assert_false(OrbitSites.sled_spot_ok(null), "an old save has no spot")
	assert_false(OrbitSites.sled_spot_ok([0.0, 1.0, 0.0]))
	assert_false(OrbitSites.sled_spot_ok([0.0, 0.0, 0.0, 0.0]), "no direction")
	assert_false(OrbitSites.sled_spot_ok([0.0, "x", 0.0, 0.0]))
	assert_false(OrbitSites.sled_spot_ok([0.0, 1.0, 0.0, null]), "NaN is saved as null")
	assert_false(OrbitSites.sled_spot_ok({"at": 1}))


class Spot extends Node3D:
	var interactables: Interactables


## Parked by the rocket on Ochre, the sled took every E while the screen said "Rocket: choose where to fly".
func test_the_sled_leaves_e_to_a_nearer_rocket_and_to_the_rocket_after_the_ride() -> void:
	HoverSled.register_upgrade()
	var had: bool = GameState.upgrades.has(HoverSled.UPGRADE_ID)
	var saved: Variant = GameState.upgrades.get(HoverSled.UPGRADE_ID, 0)
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	var w := Spot.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	var rocket := Node3D.new()
	w.add_child(rocket)
	var entry := w.interactables.register(rocket, 6.0, "E   Rocket", func() -> void: pass)
	entry["over_sled"] = true
	var p := Patch.new()
	p.sphere_motor = SphereMotor.new()
	p.world = w
	w.add_child(p)
	var s := HoverSled.new()
	s.lumi = p
	w.add_child(s)
	rocket.global_position = Vector3(1, 0, 0)
	s.global_position = Vector3(0, 0, 2)
	assert_false(s.takes_e(), "the rocket is nearer")
	rocket.global_position = Vector3(4, 0, 0)
	assert_true(s.takes_e(), "the sled is nearer")
	assert_ne(s.prompt(), "")
	s.mount()
	s.dismount()
	assert_false(s.takes_e(), "he rode up to the rocket: the rocket has E")
	assert_eq(s.prompt(), "")
	p.global_position = Vector3(-8, 0, 0)
	s._process(0.1)
	p.global_position = s.global_position + Vector3(-1, 0, 0)
	assert_true(s.takes_e(), "back at the sled, he rides again")
	entry.erase("over_sled")
	rocket.global_position = p.global_position
	assert_true(s.takes_e(), "any other machine leaves E to the sled, and the screen says so")
	if had:
		GameState.upgrades[HoverSled.UPGRADE_ID] = saved
	else:
		GameState.upgrades.erase(HoverSled.UPGRADE_ID)
