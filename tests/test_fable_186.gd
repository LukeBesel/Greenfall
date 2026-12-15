extends GutTest
## [F186] The beetle's tossed tin is free: it is not cargo, cannot be sold and
## pays only the encounter's 5 Parts, once. Runs the game's own beetle node
## (planet/sites/scrap_beetles.gd) and Lumi's real chest in every order of the
## events that can share a tick. The same events in the live game are driven by
## tools/fable/f186/beetle_probe.gd.

const Beetles := preload("res://planet/sites/scrap_beetles.gd")
const CELL: int = 4300

var _save: Dictionary
var _income: Array[Vector2]
var _bugs: Node3D
var _lumi: Patch


func before_each() -> void:
	_save = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	GameState.new_game()
	_bugs = Beetles.new()
	add_child_autofree(_bugs)
	_bugs.set_physics_process(false)
	_bugs._model()
	_lumi = Patch.new()
	add_child_autofree(_lumi)
	_lumi.set_physics_process(false)
	_lumi.set_process(false)
	_bugs.lumi = _lumi


func after_each() -> void:
	GameState.from_dict(_save)
	GameState._income_log = _income


func _ledger() -> Dictionary:
	return {
		"fill": _lumi.compartment.fill,
		"contents": _lumi.compartment.contents.duplicate(),
		"cubes": GameState.get_currency("cubes").to_float(),
		"parts": GameState.get_currency("parts").to_float(),
		"earned": str(GameState.stats.get("cubes_earned_total", "")),
		"produced": str(GameState.stats.get("cubes_produced_total", "")),
		"income": GameState._income_log.duplicate(),
		"claimed": GameState.flags.has("scrap_beetle_%d" % CELL),
	}


## One event of a tick. "hit" is a tin landing; the others are what Lumi's own
## scoop and bale press do to the chest.
func _do(ev: String, bales: Array) -> void:
	match ev:
		"hit":
			if _bugs.cell < 0:
				_bugs.cell = CELL  # (a later approach to the same cell)
			_bugs._flight = 0.5
			_bugs._impact(Vector3.ZERO)
		"scoop":
			_lumi.compartment.add("metal", 1.5)
		"scoop2":
			_lumi.compartment.add("glass", 0.75)
		"bale":
			bales.append(_lumi.compartment.take_all())


func _run(order: Array, with_hits: bool) -> Dictionary:
	GameState.new_game()
	_lumi.compartment.take_all()
	_lumi.compartment.add("plastic", 2.0)  # held cargo before the encounter
	_bugs._clear()
	_bugs.cell = CELL
	var bales: Array = []
	for ev: String in order:
		if with_hits or ev != "hit":
			_do(ev, bales)
	var out := _ledger()
	out["bales"] = bales
	return out


func _orders(items: Array) -> Array:
	if items.size() <= 1:
		return [items]
	var out: Array = []
	for i: int in items.size():
		var rest := items.duplicate()
		var head: Variant = rest.pop_at(i)
		for tail: Array in _orders(rest):
			out.append([head] + tail)
	return out


func test_the_tin_is_not_cargo_and_nothing_can_sell_it() -> void:
	var tin: Node3D = _bugs._tin
	assert_false(tin is JunkCube, "the tin is not a bale")
	assert_false(tin is PhysicsBody3D, "the tin is not a body the scale or a robot can take")
	assert_eq(tin.find_children("*", "CollisionObject3D", true, false).size(), 0, "nothing in it collides")
	assert_eq(tin.find_children("*", "JunkCube", true, false).size(), 0)
	assert_eq(tin.get_groups().size(), 0, "no group finds it")
	assert_eq(_bugs.find_children("*", "CollisionObject3D", true, false).size(), 0, "the beetle cannot block or be hauled either")


func test_every_order_of_two_hits_scoops_and_a_bale_leaves_cargo_and_cubes_alone() -> void:
	var events: Array = ["hit", "hit", "scoop", "scoop2", "bale"]
	var seen := 0
	for order: Array in _orders(events):
		seen += 1
		var with := _run(order, true)
		var without := _run(order, false)
		var label := " ".join(PackedStringArray(order))
		assert_eq(with.fill, without.fill, label + ": chest fill is what scooping and baling made it")
		assert_eq(with.contents, without.contents, label + ": chest contents")
		assert_eq(with.bales, without.bales, label + ": the bale holds the same junk")
		assert_eq(with.cubes, without.cubes, label + ": no cubes from the tins")
		assert_eq(with.earned, without.earned, label + ": no sale is recorded")
		assert_eq(with.produced, without.produced, label + ": nothing counts as produced")
		assert_eq(with.income, without.income, label + ": the income log is untouched")
		assert_eq(with.parts - without.parts, 5.0, label + ": exactly the encounter's 5 Parts")
		assert_true(with.claimed)
	assert_eq(seen, 120)
	gut.p("[f186] %d orders of [hit, hit, scoop, scoop, bale]: chest, bales, cubes and income identical with and without the tins; Parts differ by exactly 5" % seen)


func test_extra_hits_and_a_second_approach_pay_nothing_more() -> void:
	var one := _run(["hit", "hit"], true)
	var many := _run(["hit", "hit", "hit", "hit", "scoop", "hit", "hit", "hit", "hit"], true)
	assert_eq(one.parts, 5.0)
	assert_eq(many.parts, 5.0, "four more landings on the same cell add nothing")
	assert_eq(many.cubes, one.cubes)


func test_one_hit_pays_nothing_and_a_cleared_encounter_forgets_it() -> void:
	var res := _run(["hit"], true)
	assert_eq(res.parts, 0.0)
	assert_false(res.claimed)
	assert_eq(_bugs.hits, 1)
	_bugs._clear()  # the cell came clean, or Lumi left: the game's own reset
	assert_eq(_bugs.hits, 0)
	assert_false(_bugs._tin.visible, "a tin in the air is withdrawn")
	_bugs.cell = CELL
	_do("hit", [])
	assert_eq(GameState.get_currency("parts").to_float(), 0.0, "a single later hit does not combine with the forgotten one")
