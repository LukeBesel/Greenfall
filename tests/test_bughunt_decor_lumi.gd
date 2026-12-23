extends GutTest
## Bug hunt: Garden Mode put a decoration down on Lumi himself (Decor._solid_at looks at the static
## world and props, never at Lumi's own physics layer): a statue or fountain closed round him.
## Real world, home base, Decor and the real placer.

var _world: Node3D
var _was_enabled: bool
var _args: Dictionary
var _toasts: Array[String] = []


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
	EventBus.toast.connect(_on_toast)


func after_all() -> void:
	EventBus.toast.disconnect(_on_toast)
	InputGuard.release_all()
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	DevHooks.args = _args
	SaveManager.enabled = _was_enabled
	GameState.new_game()


func _on_toast(text: String, _kind: String) -> void:
	_toasts.append(text)


func _so() -> SliceOrbit:
	return _world.get("orbit") as SliceOrbit


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _decor() -> Decor:
	return _so().hub_frame.node("Decor") as Decor


func _taken() -> String:
	return TranslationServer.translate("Something is already here")


## Stands Lumi on the frame-local point (x, z).
func _stand(d: Decor, x: float, z: float) -> void:
	var lumi: Patch = _world.get("patch") as Patch
	var p := Vector3(x, 0.0, z)
	p.y = d.ground_y(p) + 0.05
	lumi.global_position = d.to_global(p)
	lumi.velocity = Vector3.ZERO


func test_no_decoration_goes_down_on_lumi() -> void:
	var d: Decor = _decor()
	assert_not_null(d, "the home base has its decor")
	if d == null:
		return
	# Ground a statue (2 x 2) can stand on, with the four cells round it free for small items too.
	var cell := Vector2i(9999, 0)
	for x: int in range(-30, 31):
		for z: int in range(-30, 31):
			var c := Vector2i(x, z)
			if cell.x == 9999 and d.place_block_reason("statue", c, 0) == "" and d.place_block_reason("fountain", c, 0) == "" \
					and d.place_block_reason("bench", c, 0) == "" and d.place_block_reason("path", c, 0) == "" and d.place_block_reason("lamp", c + Vector2i(1, 1), 0) == "" \
					and d.place_block_reason("path", c + Vector2i(4, 0), 0) == "":
				cell = c
	assert_ne(cell.x, 9999, "open ground for a statue near the home base")
	if cell.x == 9999:
		return
	var home: Vector3 = (_world.get("patch") as Patch).global_position
	# Lumi on the middle of that ground: every kind is refused there, as on any taken spot.
	_stand(d, cell.x + 1.0, cell.y + 1.0)
	for pass_no: int in 2:
		for t: String in ["statue", "fountain", "lumi_sculpture"]:
			assert_eq(d.place_block_reason(t, cell, 0), _taken(), "%s round Lumi (pass %d)" % [t, pass_no])
		assert_eq(d.place_block_reason("bench", cell, 0), _taken(), "a bench on Lumi (pass %d)" % pass_no)
		assert_eq(d.place_block_reason("path", cell, 0), _taken(), "a path stone under Lumi (pass %d)" % pass_no)
		assert_eq(d.place_block_reason("lamp", cell + Vector2i(1, 1), 0), _taken(), "a lamp on Lumi (pass %d)" % pass_no)
		assert_eq(d.place_block_reason("path", cell + Vector2i(4, 0), 0), "", "a path stone 3 m from Lumi still goes down (pass %d)" % pass_no)
		_stand(d, cell.x + 1.0, cell.y + 1.0)
		await _ticks(2)
		_stand(d, cell.x + 1.0, cell.y + 1.0)
	var n0: int = d.items.size()
	assert_false(d.place("statue", cell, 0, false, false), "placing a statue round Lumi is refused")
	assert_eq(d.items.size(), n0, "and nothing was put down")
	# The real placer says why, as for any blocked spot.
	var placer: GardenPlacer = LateDirector.of(_world).placer
	assert_true(placer.open(), "Garden Mode opens")
	_stand(d, cell.x + 1.0, cell.y + 1.0)
	placer.select("statue")
	placer.rot = 0
	placer.move_to(cell)
	_toasts.clear()
	assert_false(placer.try_place(), "the placer refuses a statue round Lumi")
	assert_true(_toasts.has(_taken()), "and says so (%s)" % str(_toasts))
	assert_eq(d.items.size(), n0, "nothing was put down or paid for")
	placer.close()
	# With Lumi gone from it the same ground takes the statue.
	(_world.get("patch") as Patch).global_position = home
	assert_eq(d.place_block_reason("statue", cell, 0), "", "the ground is free again once Lumi has left it")
	assert_true(d.place("statue", cell, 0, false, false), "and takes the statue")
	d.remove(d.item_at(cell), false)
