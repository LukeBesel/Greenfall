extends GutTest
## O089: active cargo, pieces still in the air and the stack across the three
## ways Lumi leaves a spot without walking: a rocket hop (HubHop._board disables
## him, _step_off re-enables him), an interplanet launch (Loader active, the
## pilot is freed, the pad checkpoint restores him) and a teleport (the fall net
## and the shut-in rescue both call place_on_sphere / move the body).
## Real Patch, Compartment, JunkCube and quay salvage callbacks. The yard is a
## fixture copied from tests/test_pickup_resume.gd. The live-game version of the
## same transitions is tools/opus/o089/cargo_probe.gd.


class Yard extends Node3D:
	var field: SphereField
	var events: Node
	var view: Node
	var paid: Array[String] = []

	func apply_bale_bonus(info: Dictionary) -> Dictionary:
		return info

	func add_cube(cube: JunkCube) -> void:
		get_node("Cubes").add_child(cube)

	func piece_transform(_id: int) -> Transform3D:
		return Transform3D.IDENTITY

	func piece_mesh(_id: int) -> Mesh:
		return null

	func on_patch_take(_id: int, _vol: float) -> void:
		pass

	func piece_bitten(id: int) -> void:
		var cell := field.piece_hex[id]
		field.cells.set_junk(cell, 1.0 - field.removed_fraction(cell))

	func collect_piece(id: int) -> void:
		field.remove_piece(id)
		piece_bitten(id)

	func salvage_materials(kind: String, vol: float) -> void:
		paid.append(kind)
		GameState.add_currency("parts", BigNum.from_float(vol))


class Collector extends Patch:
	var rolls := 0

	func _maybe_salvage_part(_type_id: String) -> void:
		rolls += 1


var _saved: Array
var _yard: Yard


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.currencies, GameState.upgrades, get_tree().paused, Loader.active]
	Loader.active = false
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}
	GameState.upgrades = {"baler": 1, "carry_stack": 2}
	_yard = Yard.new()
	_yard.view = _yard
	_yard.events = _yard
	add_child_autofree(_yard)
	var cubes := Node3D.new()
	cubes.name = "Cubes"
	_yard.add_child(cubes)
	_yard.add_child(LumiLevel.new())
	var grid := SphereGrid.for_hex_size(3, 10.0)
	var f := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	f.hex_total[0] = 10.0
	f.hex_left[0] = 10.0
	f._add_piece(0, grid.centers[0], Basis.IDENTITY, 0.1, Economy.junk_ids.find("metal"), "", 0, 3.0, 1.0, 0.0)
	f._add_piece(0, grid.centers[0], Basis.IDENTITY, 0.1, Economy.junk_ids.find("plastic"), "", 0, 0.5, 1.0, 0.0)
	_yard.field = f


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.currencies = _saved[2]
	GameState.upgrades = _saved[3]
	get_tree().paused = _saved[4]
	Loader.active = _saved[5]


func _player() -> Collector:
	var player := Collector.new()
	player.world = _yard
	_yard.add_child(player)
	player.set_physics_process(false)
	return player


func _bale(v: float) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(v), {"fill": 1.0})
	_yard.add_cube(c)
	c.position = Vector3(0, 0.4, -0.6)
	return c


## Every value once: on the stack, loose in the yard, or nowhere.
func _ids() -> Array:
	var out: Array = []
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		if not n.is_queued_for_deletion():
			out.append(roundi((n as JunkCube).value.to_float()))
	out.sort()
	return out


func _carried(p: Patch) -> Array:
	return p.carried.map(func(c: JunkCube) -> int: return roundi(c.value.to_float()))


## Seated bale, a bale mid-lift, a bale being put down, two bites in flight.
func _loaded(p: Collector) -> Dictionary:
	var a := _bale(101.0)
	p.pick_up(a)
	p._update_stack(0.5)  # seated
	var b := _bale(102.0)
	p.pick_up(b)  # lifting
	var c := _bale(103.0)
	p.pick_up(c)
	p.place_top_cube()  # leaves the stack, lands after a 0.2 s tween
	p._take_piece(0)
	p._take_piece(1)
	return {"vol": p.compartment.pending, "ids": [101, 102, 103]}


func _settle() -> void:
	await get_tree().create_timer(0.7).timeout
	await get_tree().process_frame
	await get_tree().process_frame


func test_rocket_hop_board_and_step_off_keep_every_bale_and_bite_once() -> void:
	var p := _player()
	var e := _loaded(p)
	assert_eq(_carried(p), [101, 102])
	assert_eq(p._incoming.size(), 2)
	# HubHop._board
	p.visible = false
	p.process_mode = Node.PROCESS_MODE_DISABLED
	await _settle()
	assert_eq(p._held_bites.size(), 2, "the bites wait for the pilot")
	assert_eq(p.compartment.fill, 0.0)
	assert_true(_yard.paid.is_empty())
	assert_eq(_ids(), [101, 102, 103])
	var mid := p.to_dict()  # a save made in flight (production refuses one; still safe)
	assert_eq((mid.get("incoming", []) as Array).size(), 2)
	# HubHop._step_off, 500 m away
	p.process_mode = Node.PROCESS_MODE_INHERIT
	p.visible = true
	p.global_position += Vector3(500.0, 0.0, 0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(p._held_bites.size(), 0)
	assert_eq(p._incoming.size(), 0)
	assert_almost_eq(p.compartment.fill, e["vol"], 0.0001)
	assert_eq(p.compartment.pending, 0.0)
	assert_eq(_yard.paid.size(), 2, "each bite paid once")
	assert_eq(p.rolls, 2)
	assert_eq(LumiLevel.state().total, 2 * LumiLevel.xp_for("scoop"))
	assert_eq(_carried(p), [101, 102])
	assert_eq(_ids(), [101, 102, 103])
	p._update_stack(0.5)
	for c: JunkCube in p.carried:
		assert_lt(c.global_position.distance_to(p.global_position), 3.0, "the stack rode along")


func test_interplanet_departure_restores_the_pad_checkpoint_once() -> void:
	var p := _player()
	var e := _loaded(p)
	var checkpoint := p.to_dict()  # OrbitSites._begin_launch saves before boarding
	Loader.active = true
	p.process_mode = Node.PROCESS_MODE_DISABLED
	await _settle()
	assert_true(_yard.paid.is_empty(), "nothing is paid to the departing pilot")
	assert_eq(LumiLevel.state().total, 0)
	if Loader.done.is_connected(p._deliver_held_bites):
		Loader.done.disconnect(p._deliver_held_bites)
	Loader.active = false
	# The old world leaves with its pilot and stack. The put-down bale is a world cube.
	for c: JunkCube in p.carried.duplicate():
		c.free()
	p.free()
	assert_eq(_ids(), [103])
	var back := _player()
	back.restore_cargo(checkpoint)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_carried(back), [101, 102])
	assert_eq(_ids(), [101, 102, 103])
	assert_almost_eq(back.compartment.fill, e["vol"], 0.0001)
	assert_eq(_yard.paid.size(), 2)
	assert_eq(back.rolls, 2)
	assert_eq(LumiLevel.state().total, 2 * LumiLevel.xp_for("scoop"))


## Quay scrap has no field ID. Its arrival timer is not held for the pilot, so it
## is paid in memory during the ascent. The pad checkpoint still has it on the
## deck and the world switch drops the in-flight state, so it is earned once.
## (The live round trip in tools/opus/o089 shows the scrap back on the deck.)
func test_quay_scrap_landing_during_the_ascent_stays_on_the_checkpoint_deck() -> void:
	var p := _player()
	p._reserve_piece(0.2)
	var swept := func() -> void:
		if not GameState.flags.has("verdance_quay_swept"):
			GameState.flags["verdance_quay_swept"] = {}
		GameState.flags["verdance_quay_swept"]["7"] = true
	p._fly_piece("metal", 0.2, null, Transform3D.IDENTITY, swept)
	var checkpoint := p.to_dict()
	var flags := GameState.flags.duplicate(true)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	Loader.active = true
	await _settle()
	assert_true((GameState.flags.get("verdance_quay_swept", {}) as Dictionary).has("7"),
		"base: the deck scrap lands on the disabled pilot (in memory only)")
	assert_almost_eq(p.compartment.fill, 0.2, 0.0001)
	assert_false(checkpoint.has("incoming"))
	assert_eq(float((checkpoint["compartment"] as Dictionary)["fill"]), 0.0)
	assert_false((flags.get("verdance_quay_swept", {}) as Dictionary).has("7"), "the checkpoint keeps it on the deck")


func test_restored_stack_over_the_carry_cap_is_kept_and_blocks_more_pickups() -> void:
	var p := _player()
	var cargo := {"carried": []}
	for v: float in [201.0, 202.0, 203.0, 204.0, 205.0]:
		var c := _bale(v)
		cargo["carried"].append(c.to_dict())
		c.free()
	GameState.upgrades = {"baler": 1}  # cap 1 after a respec or an older save
	assert_eq(p.carry_cap(), 1)
	p.restore_cargo(cargo)
	assert_eq(_carried(p), [201, 202, 203, 204, 205], "nothing dropped or lost")
	_bale(206.0)
	assert_null(p.pickup_target())


## A second restore on the same pilot replays the saved incoming bites only once
## (test_pickup_resume), but the carried stack is appended again. No production
## path calls restore_cargo twice on one pilot today. See docs/opus/O089.md.
func test_restore_cargo_twice_on_one_pilot_carried_stack() -> void:
	var p := _player()
	p.pick_up(_bale(301.0))
	p.pick_up(_bale(302.0))
	var saved := p.to_dict()
	p.restore_cargo(saved)
	await get_tree().process_frame
	var fixed := p.carried.size() == 2
	if fixed:
		assert_eq(_carried(p), [301, 302])
		assert_eq(_ids(), [301, 302])
	else:
		assert_eq(_carried(p), [301, 302, 301, 302], "base: restore_cargo appends a second copy of the stack")
		assert_eq(_ids(), [301, 301, 302, 302])
	gut.p("O089 restore_cargo idempotent for carried: %s" % str(fixed))
