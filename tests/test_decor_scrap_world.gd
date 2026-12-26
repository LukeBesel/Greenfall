extends GutTest
## The decorations made of scrap on the real home base, with the real Garden Mode: each is bought, turned,
## put down, picked up and put down elsewhere for nothing more, stands in the robots' way as it should, is
## refused on the base's machines and on the rocket's pad, and is where it was after a save and a load.

const MACHINES: Array[String] = ["bench", "depot", "bin", "signal_tower", "telescope", "rocket_pad", "bot_bay"]

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	_args = DevHooks.args.duplicate()
	SaveManager.enabled = false
	for k: String in ["fresh", "orbit", "no-intro", "garden"]:
		DevHooks.args[k] = "1"
	GameState.new_game()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _so().layers == null or _so().hub_frame == null or _world.get("codex") == null or LateDirector.of(_world) == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	await _ticks(60)
	# A fresh world is junk all round the yard: clean the ground near home, as a late garden has it.
	var d: Decor = _decor()
	var f: SphereField = _world.field
	for x: int in range(-48, 49, 6):
		for z: int in range(-48, 49, 6):
			var h: int = f.hex_at(d.to_global(Vector3(x, 0, z)))
			if f.force_clean(h):
				_so().globe.write_cell(h)
	await _ticks(30)


func after_all() -> void:
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _decor() -> Decor:
	return _so().hub_frame.node("Decor") as Decor


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


## The next cell, from `from` on, where `id` fits with a free metre round it.
func _spot(d: Decor, id: String, rot: int, from: int) -> int:
	for i: int in range(from, 676):
		var c: Vector2i = _cell(i)
		var free: bool = d.place_block_reason(id, c, rot) == ""
		for off: Vector2i in [Vector2i(-2, 0), Vector2i(3, 0), Vector2i(0, -2), Vector2i(0, 3)]:
			free = free and d.item_at(c + off) < 0
		if free:
			return i
	return -1


func _cell(i: int) -> Vector2i:
	return Vector2i(-39 + (i % 26) * 3, -39 + floori(i / 26.0) * 3)


func test_each_goes_through_garden_mode_a_save_and_a_load() -> void:
	var d: Decor = _decor()
	assert_not_null(d, "the home base has its decor")
	if d == null:
		return
	var found: Array = []
	for t: Dictionary in Collection.defs().slice(0, 4):
		found.append(str(t["id"]))
	GameState.flags["trinkets"] = found
	GameState.currencies = {}
	GameState.add_currency("cubes", BigNum.from_float(200000.0))
	var n0: int = d.items.size()
	var placer: GardenPlacer = LateDirector.of(_world).placer
	assert_true(placer.open(), "Garden Mode opens")
	var stands: Dictionary = {}
	for k: int in DecorScrap.KINDS.size():
		var id: String = DecorScrap.KINDS[k]
		var first: int = _spot(d, id, 1, 0)
		assert_gt(first, -1, "%s: a place for it near the home base" % id)
		if first < 0:
			continue
		var before: float = _cubes()
		placer.select(id)
		placer.rot = 0
		placer._turn()
		placer.move_to(_cell(first))
		assert_true(placer.try_place(), "%s: bought and put down" % id)
		assert_almost_eq(before - _cubes(), float(Decor.cost(id)["cubes"]), 0.5, "%s: for its price" % id)
		var i: int = d.item_at(_cell(first))
		assert_eq(int(d.items[i]["r"]), 1, "%s: turned" % id)
		assert_gt(d.nodes[i].basis.x.normalized().dot(Vector3.FORWARD), 0.95, "%s: its front faces where it was turned to" % id)
		assert_gt(d._robot_circles(_so().crews.crew, id, _cell(first), 1).size(), 0, "%s: robots drive round it" % id)
		assert_ne(d.place_block_reason("path", _cell(first), 0), "", "%s: nothing goes down on it" % id)
		assert_true(placer.pick_up(), "%s: picked up" % id)
		assert_almost_eq(_cubes(), before, 0.5, "%s: everything back" % id)
		var second: int = _spot(d, id, k % 4, first + 1)
		assert_gt(second, first, "%s: another place for it" % id)
		if second < 0:
			continue
		placer.rot = k % 4
		placer.move_to(_cell(second))
		assert_true(placer.try_place(), "%s: put down elsewhere" % id)
		assert_almost_eq(before - _cubes(), float(Decor.cost(id)["cubes"]), 0.5, "%s: moving it cost nothing" % id)
		stands[id] = [_cell(second), k % 4]
	placer.close()
	assert_eq(d.items.size() - n0, DecorScrap.KINDS.size(), "all of them stand")
	get_tree().call_group("persist", "persist_save")
	var saved: Variant = JSON.parse_string(JSON.stringify(GameState.world.get("decor")))  # as a save file does
	var kept: Variant = GameState.world.get("decor")
	GameState.world["decor"] = saved
	var again := Decor.new()
	_so().hub_frame.add_child(again)
	again.setup(_world)
	for id: String in stands:
		var i: int = again.item_at(stands[id][0])
		assert_eq(str(again.items[i]["t"]) if i >= 0 else "nothing", id, "%s: there after a load" % id)
		if i >= 0:
			assert_eq(int(again.items[i]["r"]), stands[id][1], "%s: turned as it was" % id)
			var was: Node3D = d.nodes[d.item_at(stands[id][0])]
			assert_lt(again.nodes[i].global_position.distance_to(was.global_position), 0.01, "%s: on the same spot" % id)
	again.free()
	GameState.world["decor"] = kept
	for id: String in stands:
		d.remove(d.item_at(stands[id][0]), false)


func test_none_goes_down_on_a_machine_or_the_rockets_pad() -> void:
	var d: Decor = _decor()
	if d == null:
		return
	var no: String = TranslationServer.translate("Too close to the base machines")
	for id: String in DecorScrap.KINDS:
		for nm: String in MACHINES:
			var c: Vector2i = Decor.cell_at(d.to_local(_so().yard_point(nm)))
			for rot: int in 2:
				assert_eq(d.place_block_reason(id, c, rot), no, "%s on %s" % [id, nm])
		var pad: Transform3D = _so().sites.sm.pad_xf(0)
		for off: Vector3 in [Vector3.ZERO, Vector3(1.6, 0, 2.3), Vector3(-2.0, 0, -2.4)]:
			assert_eq(d.place_block_reason(id, Decor.cell_at(d.to_local(pad * off)), 0), no, "%s under the rocket" % id)
