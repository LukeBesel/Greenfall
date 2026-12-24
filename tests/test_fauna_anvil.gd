extends GutTest
## Anvil's own animals (data/planets/anvil/fauna.json, fauna/planets/anvil_life.gd): where they come, that
## each finds the thing it lives by, and that molten slag is no place to stand.

const NEW: Array[String] = ["jackdaw", "lantern_moth", "works_bat", "slag_toad", "anvil_hare", "kestrel", "anvil_goat"]


func _regs() -> Array[String]:
	return FaunaRules.planet_regions("anvil", 0)


func _ctx(level: int, area: float, more: Dictionary = {}) -> Dictionary:
	var c := {"hex": 5, "clean": true, "level": level, "near_level": level, "area": area}
	c.merge(more, true)
	return c


func _came(level: int, area: float, night: bool, more: Dictionary = {}) -> Array:
	return NEW.filter(func(id: String) -> bool: return FaunaRules.suits(FaunaRules.def(id), _ctx(level, area, more), _regs(), night))


func test_they_come_back_in_steps() -> void:
	var was: float = FaunaRules.planet_clean
	FaunaRules.planet_clean = 0.05
	assert_eq(_came(1, 0.3, false), ["jackdaw"], "just clean, by day")
	assert_eq(_came(1, 0.3, true), [], "just clean, by night")
	assert_eq(_came(3, 0.45, true), ["lantern_moth", "works_bat"], "grass, by night")
	assert_eq(_came(3, 0.65, false), ["jackdaw", "anvil_hare", "kestrel"], "grass, by day")
	assert_does_not_have(_came(5, 1.0, false), "anvil_goat", "the goats wait for the planet")
	FaunaRules.planet_clean = 0.3
	assert_has(_came(5, 1.0, false), "anvil_goat")
	assert_has(_came(2, 0.5, false, {"shore": true, "lake_shore": true}), "slag_toad")
	FaunaRules.planet_clean = was


func test_nowhere_else() -> void:
	for pid: String in ["verdance", "tidewell", "rime", "ochre"]:
		for id: String in NEW:
			assert_false(FaunaRules.in_region(FaunaRules.def(id), FaunaRules.planet_regions(pid, 0)), "%s on %s" % [id, pid])


func _colony(n: int) -> Fauna.Animal:
	var a := Fauna.Animal.new()
	a.sp = "works_bat"
	a.home = Vector3(0, 7, 0)
	a.target = Vector3(30, 38, 0)
	for i: int in n:
		a.members.append([Vector3.ZERO, i * 1.1])
	return a


func test_bats_leave_the_chimney_and_go_back() -> void:
	var a: Fauna.Animal = _colony(12)
	assert_eq(AnvilFauna.bat_at(a, 0, 0.0), Vector3.INF, "still inside")
	assert_lt(AnvilFauna.bat_at(a, 0, 0.1).distance_to(a.target), 2.0, "the first one comes out of the mouth")
	assert_eq(AnvilFauna.bat_at(a, 11, 1.0), Vector3.INF, "they come one by one")
	for i: int in 12:
		var last: Vector3 = AnvilFauna.bat_at(a, i, 60.0)
		for k: int in 400:
			var p: Vector3 = AnvilFauna.bat_at(a, i, 60.0 + k * 0.05)
			assert_true(p.distance_to(a.home) < 11.0 and p.y > 3.0, "bat %d keeps to its air: %s" % [i, p]) if p.distance_to(a.home) >= 11.0 or p.y <= 3.0 else null
			assert_true(p.distance_to(last) < 1.2, "bat %d jumps" % i) if p.distance_to(last) >= 1.2 else null
			last = p
	a.state = Fauna.St.LEAVE
	a.t = 60.0
	assert_eq(AnvilFauna.bat_at(a, 11, 200.0), Vector3.INF, "back inside")


func test_molten_slag_is_no_ground() -> void:
	var s := FaunaSpace.new()
	s.reach = 100.0
	var m := PlaneMesh.new()
	m.size = Vector2(6, 3)
	s._stamp_flat(m, Transform3D(Basis.IDENTITY, Vector3(10, 0.1, 0)))
	for p: Vector3 in [Vector3(10, 0, 0), Vector3(7.4, 0, 1.2), Vector3(12.6, 0, -1.2)]:
		assert_true(s.blocked(p, 0.2), "on it: %s" % p)
	assert_false(s.blocked(Vector3(10, 0, 5), 0.2), "beside it")


func test_chimneys_are_marked() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	AnvilSites.build(root, "foundry_yard", 5, 1.0)
	var lips: int = 0
	for n: Node in get_tree().get_nodes_in_group("anvil_chimneys"):
		for p: Vector3 in n.get_meta("lips"):
			lips += 1
			assert_gt(p.y, 5.0, "a chimney's mouth is high up")
	assert_gt(lips, 0, "the home base's stacks")
	assert_gt(get_tree().get_nodes_in_group("anvil_lamps").size(), 0, "a repaired base has lamps")
