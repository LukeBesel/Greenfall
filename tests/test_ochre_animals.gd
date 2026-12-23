extends GutTest
## Ochre's own animals (data/planets/ochre/fauna.json, fauna/planets/ochre_life.gd).

const GROUND: Array = ["wild", "wild_dust", "ochre_ground", "planet:ochre"]
const OWN: Array[String] = ["jerboa", "sandgrouse", "tortoise", "gazelle", "kite"]


func _who(level: int, night: bool, planet: float) -> Array[String]:
	FaunaRules.planet_clean = planet
	var ctx: Dictionary = {"hex": 1, "level": level, "clean": level > 0, "area": 1.0, "removed": 0.5, "edge": true}
	var out: Array[String] = []
	for d: Dictionary in FaunaRules.defs():
		if FaunaRules.suits(d, ctx, GROUND, night):
			out.append(str(d["id"]))
	FaunaRules.planet_clean = 1.0
	out.sort()
	return out


func test_the_ground_has_ochres_regions() -> void:
	var regs: Array = FaunaRules.regions("dust_dunes")
	regs.append_array(FaunaRules.planet_regions("ochre", 0))
	regs.append(FaunaRules.planet_tag("ochre"))
	assert_eq(regs, GROUND)


func test_who_comes_in_which_order() -> void:
	assert_eq(_who(1, false, 0.05), ["lizard"] as Array[String])
	assert_eq(_who(1, true, 0.05), ["jerboa"] as Array[String])
	assert_eq(_who(2, false, 0.05), ["fennec", "lizard", "sandgrouse", "tortoise"] as Array[String])
	assert_eq(_who(3, false, 0.05), ["fennec", "gazelle", "lizard", "sandgrouse", "tortoise"] as Array[String])
	assert_eq(_who(5, false, 0.05), ["bee", "fennec", "gazelle", "lizard", "sandgrouse", "tortoise"] as Array[String])
	assert_eq(_who(5, false, 0.3), ["bee", "fennec", "gazelle", "kite", "lizard", "sandgrouse", "tortoise"] as Array[String])
	assert_eq(_who(5, true, 1.0), ["fennec", "gazelle", "jerboa", "sandgrouse", "tortoise"] as Array[String])


func test_ochre_animals_stay_on_ochre_and_never_look_for_water() -> void:
	for id: String in OWN:
		var d: Dictionary = FaunaRules.def(id)
		assert_false(FaunaRules.in_region(d, ["city", "wild", "wild_dust", "dust_flats", "coast"]), id)
		assert_false((d.get("life", {}) as Dictionary).has("drink"), id + ": Ochre has no lakes")


func test_the_heat_is_the_middle_of_the_day() -> void:
	assert_eq(OchreLife.heat(0.5), 1.0)
	for t: float in [0.0, 0.25, 0.34, 0.66, 0.75, 1.0]:
		assert_eq(OchreLife.heat(t), 0.0, str(t))
	assert_true(FaunaLife.bedtime({"sleep": "heat"}, 1.0, false))
	assert_false(FaunaLife.bedtime({"sleep": "heat"}, 0.0, true))


func test_one_gazelle_in_four_keeps_watch() -> void:
	var up: int = 0
	for k: int in 4:
		up += 1 if OchreLife.keeps_watch("gazelle|812|%d" % k) else 0
	assert_eq(up, 1)


func test_the_gazelle_can_lie_down() -> void:
	var r: FaunaRig = FaunaRig.make("gazelle")
	add_child_autofree(r)
	for a: String in ["Idle", "Walk", "Gallop", "Eating", "Rest"]:
		assert_true(r.anim.has_animation(a), a)
	assert_gt(FaunaRig.gait_speed("gazelle", "Walk"), 0.3)
	# Lying, its hips are near the ground.
	var hips: int = r.skel.find_bone("hips")
	r.play("Idle", 1.0, 0.0)
	r.advance(0.1)
	var up: float = r.skel.get_bone_global_pose(hips).origin.y
	r.play("Rest", 1.0, 0.0)
	r.advance(0.1)
	var down: float = r.skel.get_bone_global_pose(hips).origin.y
	assert_lt(down, up - 0.3, "%.2f standing, %.2f lying" % [up, down])
