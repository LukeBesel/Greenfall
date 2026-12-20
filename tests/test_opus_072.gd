extends GutTest
## [O072] Broken Wend Bridge, Lumi on either bank, a goal on the far side. On the real opening
## ground (systems/opus/o072/journey_fixture.gd, copied from Fable F146), every sampled dry bank
## cell asks Bellford where to head for the home side: the compass bend (home badge, compass
## needles) and the crossing objective's target (the beam and Juno). An aim is WET when the
## straight line from Lumi to it crosses a water cell (Bellford._dry_line, the game's own test).
##
## On base 6762a034 the east bank is aimed straight over the river while the bridge is down
## (docs/opus/O072.md, defect 1). These tests record that. With the proposed diff applied
## (Bellford.broken_leg exists) the same tests require zero wet aims instead.

const Fixture := preload("res://systems/opus/o072/journey_fixture.gd")
const STRIDE := 9

var fx: Fixture
var fixed_in := false


func before_all() -> void:
	fx = Fixture.new()
	fx.build(self)
	fixed_in = fx.town.has_method("broken_leg")


func after_all() -> void:
	fx.restore()


func _starts(key: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cells: PackedInt32Array = fx.bank_cells()[key]
	for i: int in range(0, cells.size(), STRIDE):
		out.append(fx.ground(cells[i]))
	return out


func _wet(at: Vector3, aim: Vector3) -> bool:
	return not fx.town._dry_line(at, aim, fx.globe.grid.cell_at_exact(at))


func _home() -> Vector3:
	return fx.town.world_at(Vector2.ZERO)


func _crossing_aim(at: Vector3) -> Variant:
	var t: Dictionary = fx.town.crossing_target({"bank": "west"}, at)
	# "hex" sends the beam to a block on the west bank: from the east that is over the water.
	return t.get("pos", null)


func test_fixture_has_both_banks_and_a_bridge() -> void:
	assert_gt(_starts("west").size(), 10)
	assert_gt(_starts("east").size(), 5)
	fx.open_bridge(false)
	assert_ne(Bellford.repair_spot(), Vector3.ZERO, "the repair controls exist")
	assert_false(Bellford.on_east(Bellford.repair_spot()), "the controls stand on the west bank")


func test_bridge_down_east_bank_compass_home() -> void:
	fx.open_bridge(false)
	var wet := 0
	var starts := _starts("east")
	for at: Vector3 in starts:
		if _wet(at, fx.town.compass_turn(at, _home())):
			wet += 1
	if fixed_in:
		assert_eq(wet, 0, "bridge down: the home bearing from the east bank never crosses the Wend")
	else:
		assert_gt(wet, starts.size() / 2, "base reproduces O072 defect 1: %d of %d east starts aim home over water" % [wet, starts.size()])


func test_bridge_down_east_bank_crossing_objective() -> void:
	fx.open_bridge(false)
	var wet := 0
	var starts := _starts("east")
	for at: Vector3 in starts:
		var aim: Variant = _crossing_aim(at)
		if not aim is Vector3 or _wet(at, aim):
			wet += 1
	if fixed_in:
		assert_eq(wet, 0, "bridge down: the west-bank card leads round over dry ground")
	else:
		assert_gt(wet, starts.size() / 2, "base reproduces O072 defect 1: %d of %d east starts get a west block over water" % [wet, starts.size()])


func test_west_bank_never_wet_either_state() -> void:
	for open: bool in [false, true]:
		fx.open_bridge(open)
		var wet := 0
		for at: Vector3 in _starts("west"):
			if _wet(at, fx.town.compass_turn(at, _home())):
				wet += 1
		assert_eq(wet, 0, "west bank, bridge %s: home bearing stays dry" % ("up" if open else "down"))


func test_bridge_up_east_bank_heads_for_the_deck() -> void:
	fx.open_bridge(true)
	var wet := 0
	var starts := _starts("east")
	for at: Vector3 in starts:
		var aim: Variant = _crossing_aim(at)
		if aim is Vector3 and _wet(at, aim):
			wet += 1
	assert_eq(wet, 0, "bridge up: the crossing objective's aim from the east bank is dry (the ramp line-up)")


func test_break_and_repair_restores_the_same_aims() -> void:
	var starts := _starts("east")
	starts.append_array(_starts("west").slice(0, 20))
	var first: Array = []
	fx.open_bridge(true)
	for at: Vector3 in starts:
		first.append([fx.town.compass_turn(at, _home()), _crossing_aim(at)])
	fx.open_bridge(false)
	for at: Vector3 in starts:
		fx.town.compass_turn(at, _home())
		_crossing_aim(at)
	fx.open_bridge(true)
	var moved := 0
	for i: int in starts.size():
		var again := [fx.town.compass_turn(starts[i], _home()), _crossing_aim(starts[i])]
		for k: int in 2:
			var a: Variant = first[i][k]
			var b: Variant = again[k]
			if (a is Vector3) != (b is Vector3) or (a is Vector3 and (a as Vector3).distance_to(b) > 0.5):
				moved += 1
	assert_eq(moved, 0, "after down and up again every aim is back where it was")
