extends GutTest
## Rime's animals (data/planets/rime/fauna.json, fauna/planets/rime_life.gd).

const RIME := preload("res://fauna/planets/rime_life.gd")
const OWN: Array[String] = ["snow_hare", "ptarmigan", "penguin", "reindeer"]


func _ctx(level: int, area: float) -> Dictionary:
	return {"hex": 1, "level": level, "clean": true, "area": area, "locked": true}


func _coming(level: int, area: float) -> Array[String]:
	var regs: Array = FaunaRules.planet_regions("rime", 0) + [FaunaRules.planet_tag("rime")]
	var out: Array[String] = []
	for d: Dictionary in FaunaRules.defs():
		if FaunaRules.suits(d, _ctx(level, area), regs, false):
			out.append(str(d["id"]))
	return out


func test_they_come_in_steps_also_on_ice() -> void:
	assert_eq(_coming(1, 0.3), ["gull", "snow_hare"] as Array[String], "a clean patch")
	assert_has(_coming(2, 0.4), "ptarmigan")
	assert_false("penguin" in _coming(2, 0.4))
	assert_has(_coming(2, 0.5), "penguin")
	assert_false("reindeer" in _coming(2, 1.0))
	assert_has(_coming(3, 0.8), "reindeer")


func test_they_live_on_rime_only() -> void:
	for planet: String in ["verdance", "ochre", "tidewell", "anvil"]:
		var regs: Array = FaunaRules.planet_regions(planet, 0)
		for id: String in OWN:
			assert_false(FaunaRules.in_region(FaunaRules.def(id), regs), "%s on %s" % [id, planet])


func test_every_third_penguin_is_a_chick_and_has_its_model() -> void:
	var a := Fauna.Animal.new()
	a.sp = "penguin"
	var chicks: int = 0
	for k: int in 6:
		a.key = "penguin|7|%d" % k
		assert_true(FaunaModels.has(RIME.model(a)), RIME.model(a))
		chicks += 1 if RIME.is_chick(a) else 0
	assert_eq(chicks, 2)


func test_the_reindeer_has_its_own_actions() -> void:
	var r: FaunaRig = FaunaRig.make("reindeer")
	for one: String in ["Idle", "Walk", "Gallop", "Eating", "Lie"]:
		assert_true(r.anim.has_animation(one), one)
	assert_gt(FaunaRig.gait_speed("reindeer", "Walk"), 0.1, "its feet do not slide")
	r.free()
