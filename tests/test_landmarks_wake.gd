extends GutTest
## A hub landmark woken in play comes back to life over a short wake (lamps up one after another,
## the turning part spins up from rest); one built already awake (a loaded save) is lit at once.


func test_woken_in_play_lights_come_up_and_spin_ramps() -> void:
	var n: HubLandmarkNode = HubLandmarks.create("windpump", 1, 3, "verdance")
	add_child_autofree(n)
	assert_false(n.waking(), "asleep: nothing to wake")
	n.set_level(2)
	assert_true(n.waking(), "restored in play: the wake runs")
	assert_true(n.is_processing())
	var lights: Array[Node] = n.find_children("*", "OmniLight3D", true, false)
	assert_gt(lights.size(), 0)
	for l: Node in lights:
		assert_eq((l as OmniLight3D).light_energy, 0.0, "lamps start dark")
	var a0: Basis = (n.get_node("Spin") as Node3D).basis
	n._process(0.2)
	var a1: Basis = (n.get_node("Spin") as Node3D).basis
	n._process(0.2)
	var a2: Basis = (n.get_node("Spin") as Node3D).basis
	assert_false(a1.is_equal_approx(a0), "the rotor starts to turn")
	assert_gt(a1.get_rotation_quaternion().angle_to(a2.get_rotation_quaternion()), a0.get_rotation_quaternion().angle_to(a1.get_rotation_quaternion()), "and speeds up")
	for i: int in 40:
		n._process(0.1)
	assert_false(n.waking(), "the wake ends")
	assert_true(n.is_processing(), "an awake windpump keeps turning")
	var want: Dictionary = {}
	for ld: Dictionary in n.data.lights:
		want[ld["pos"]] = float(ld["energy"])
	for l: Node in lights:
		var o := l as OmniLight3D
		assert_almost_eq(o.light_energy, float(want[o.position]), 0.001, "every lamp at full")


func test_loaded_awake_is_lit_at_once() -> void:
	var n: HubLandmarkNode = HubLandmarks.create("water_tower", 3, 1, "verdance")
	add_child_autofree(n)
	assert_false(n.waking(), "a loaded save does not replay the wake")
	for l: Node in n.find_children("*", "OmniLight3D", true, false):
		assert_gt((l as OmniLight3D).light_energy, 0.0)


func test_still_landmark_stops_processing_after_wake() -> void:
	var n: HubLandmarkNode = HubLandmarks.create("water_tower", 1, 1, "verdance")
	add_child_autofree(n)
	n.set_level(2)
	assert_true(n.is_processing())
	for i: int in 30:
		n._process(0.1)
	assert_false(n.is_processing(), "nothing turns on a water tower: no per-frame work once awake")


func test_back_to_sleep_has_no_wake() -> void:
	var n: HubLandmarkNode = HubLandmarks.create("windpump", 2, 1, "verdance")
	add_child_autofree(n)
	n.set_level(1)
	assert_false(n.waking())
	assert_false(n.is_processing())


func test_asleep_look_fades_off_then_goes() -> void:
	var n: HubLandmarkNode = HubLandmarks.create("windpump", 1, 1, "verdance")
	add_child_autofree(n)
	n.set_level(2)
	var ghosts: Array[Node] = n.find_children("Asleep*", "MeshInstance3D", true, false)
	assert_eq(ghosts.size(), 2, "the old body and the old rotor stay for the fade")
	assert_eq((ghosts[0] as GeometryInstance3D).transparency, 0.0, "fully there at first")
	n._process(HubLandmarkNode.FADE_S * 0.5)
	assert_between((ghosts[0] as GeometryInstance3D).transparency, 0.05, 0.95, "half way it is fading")
	n._process(HubLandmarkNode.FADE_S)
	await get_tree().process_frame
	assert_eq(n.find_children("Asleep*", "MeshInstance3D", true, false).size(), 0, "gone once faded")
