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


## The snow round a base lies over the globe's ground: animals stand on it, not in it.
func test_they_stand_on_a_bases_snow() -> void:
	var site: RimeHubSite = RimeHubSite.new()
	add_child_autofree(site)
	site._make("hub_camp", 5, 44.0)
	var fa: Fauna = autofree(Fauna.new())
	var s := RIME.Snow.new()
	fa._snow = s
	add_child_autofree(Node3D.new())
	assert_true(site.is_in_group("snow_ground"))
	s.site = site
	s.r = site.radius - 0.6
	s.n = int(ceilf(s.r / RIME.Snow.STEP)) * 2 + 3
	s.h.resize(s.n * s.n)
	s.h.fill(INF)
	var off: float = 0.0
	var top: float = 0.0
	for k: int in 200:
		var p := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (2.0 + 0.2 * k)
		var y: float = RIME.on_snow(fa, p, 0.0)
		off += absf(y - maxf(site.ground_y(p.x, p.z), 0.0))
		top = maxf(top, y)
	assert_lt(off / 200.0, 0.06, "close to the drawn snow")
	assert_gt(top, 0.5, "there are drifts to stand on")
	assert_eq(RIME.on_snow(fa, Vector3(60, 0, 0), 0.25), 0.25, "past the snow: the ground")


func test_the_ice_blocks_of_a_base_are_in_the_way() -> void:
	var site: RimeHubSite = RimeHubSite.new()
	add_child_autofree(site)
	site._make("hub_camp", 5, 44.0)
	var fa: Fauna = autofree(Fauna.new())
	var s := RIME.Snow.new()
	s.site = site
	fa._snow = s
	var space := FaunaSpace.new()
	RIME.add_ice(fa, space)
	assert_gt(site.ice_spots.size(), 20)
	var c: Vector3 = site.ice_spots[0]
	assert_true(space.blocked(Vector3(c.x, 0, c.y), 0.2))
	assert_lt(space.cells.size(), 5000, "room is left to walk")


## Rime's colour lay so thick over the arctic fox that by day on the snow its face was as pale as its body.
## The look is laid over the coat as in fauna_fur.gdshader (linear brightness; the coat: arctic_fox_skin_col.png).
func test_the_arctic_foxs_face_shows_on_the_snow() -> void:
	var lk: Dictionary = FaunaRules.look("arctic_fox", "rime")
	var tint: float = pow(FaunaRules.look_color(lk).y, 2.2)
	var drawn: Callable = func(l: float) -> float: return lerpf(l, tint * clampf(l * 3.0 + 0.12, 0.0, 1.25), float(lk.get("amount", 0.0)))
	var fur: float = drawn.call(0.26)
	assert_lt(float(drawn.call(0.005)), 0.035, "a black nose and dark eyes")
	assert_lt(float(drawn.call(0.16)), fur * 0.72, "ears darker than the body")
	assert_gt(fur, 0.3, "and still a white fox")
