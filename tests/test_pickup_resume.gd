extends GutTest
## The globe records the missing scrap at the scoop. The hopper, materials
## and XP happen at arrival, which can be on the other side of a save.


class Yard extends Node3D:
	var field: SphereField
	var patch: Patch
	var events: Node
	var view: Node
	var takes := 0
	var paid: Array[String] = []

	func apply_bale_bonus(info: Dictionary) -> Dictionary:
		return info

	func add_cube(cube: JunkCube) -> void:
		add_child(cube)

	func piece_transform(_id: int) -> Transform3D:
		return Transform3D.IDENTITY

	func piece_mesh(_id: int) -> Mesh:
		return null

	func on_patch_take(_id: int, _vol: float) -> void:
		takes += 1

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
	# Count the chance rolls without depending on a random second payout.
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
	GameState.upgrades = {"baler": 1}
	_yard = Yard.new()
	_yard.view = _yard
	_yard.events = _yard
	add_child_autofree(_yard)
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


func test_quit_with_a_partial_bite_and_a_whole_piece_restores_both_once() -> void:
	var p := _player()
	p.compartment.add("paper", 3.0)
	p._take_piece(0)
	p._take_piece(1)
	var incoming := SphereField.FLAT_BITE_VOL + 0.5
	assert_almost_eq(_yard.field.cells.junk[0], 1.0 - incoming / 10.0, 0.0001)
	assert_eq(_yard.field.piece_alive[1], 0)
	get_tree().paused = true
	var path := "user://pickup_resume_%d.save" % get_instance_id()
	assert_true(SaveManager.write_dict(path, p.to_dict()))
	var saved := SaveManager.read_dict(path)
	DirAccess.remove_absolute(path)
	p.free()
	var again := _player()
	again.restore_cargo(saved)
	# Another quit before the first frame must retain both bites. Even
	# restoring onto the same player cannot deliver the old timers too.
	again.restore_cargo(again.to_dict())
	await get_tree().process_frame
	await get_tree().process_frame
	assert_almost_eq(again.compartment.pending, incoming, 0.0001)
	assert_eq(again.compartment.fill, 3.0)
	assert_eq(LumiLevel.state().total, 0)
	assert_true(_yard.paid.is_empty())
	get_tree().paused = false
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(again.compartment.pending, 0.0)
	assert_almost_eq(again.compartment.fill, 3.0 + incoming, 0.0001)
	assert_eq(again.compartment.contents, {"paper": 3.0, "metal": SphereField.FLAT_BITE_VOL, "plastic": 0.5})
	assert_eq(GameState.stats.junk_removed, {"metal": SphereField.FLAT_BITE_VOL, "plastic": 0.5})
	assert_eq(_yard.takes, 2, "no extra streak")
	assert_eq(_yard.paid, ["metal", "plastic"] as Array[String])
	assert_eq(again.rolls, 2)
	assert_eq(LumiLevel.state().total, 2 * LumiLevel.xp_for("scoop"))
	assert_almost_eq(GameState.get_currency("parts").to_float(), 1.0, 0.0001)
	assert_almost_eq(float(GameState.flags.whole_carry.parts), incoming - 1.0, 0.0001)
	assert_false(again.to_dict().has("incoming"))


func test_autosaves_during_a_press_leave_the_live_pickup_and_arrival_time_alone() -> void:
	var p := _player()
	p._take_piece(0)
	p.start_cube()
	assert_eq(p._cubing, Patch.CUBE_TIME)
	var snap := p.to_dict()
	assert_eq(p.to_dict(), snap)
	assert_eq(p.compartment.fill, 0.0)
	assert_almost_eq(p.compartment.pending, SphereField.FLAT_BITE_VOL, 0.0001)
	assert_eq(LumiLevel.state().total, 0)
	assert_true(_yard.paid.is_empty())
	await get_tree().create_timer(0.58).timeout
	assert_eq(p.compartment.pending, 0.0)
	assert_almost_eq(p.compartment.fill, SphereField.FLAT_BITE_VOL, 0.0001)
	assert_eq(_yard.paid.size(), 1)
	assert_eq(LumiLevel.state().total, LumiLevel.xp_for("scoop"))
	assert_false(p.to_dict().has("incoming"))
	assert_eq(snap.get("incoming", []).size(), 1, "the worker snapshot stayed independent")


func test_deck_salvage_and_old_cargo_do_not_create_duplicate_pickups() -> void:
	var p := _player()
	p._reserve_piece(0.5)
	p._fly_piece("metal", 0.5, null, Transform3D.IDENTITY, func() -> void: pass)
	assert_false(p.to_dict().has("incoming"), "the deck owns its interrupted scrap")
	p.free()
	var again := _player()
	var old := {"compartment": {"contents": {"paper": 1.0}, "fill": 1.0}}
	again.restore_cargo(old)
	assert_eq(again.compartment.fill, 1.0)
	old["incoming"] = [null, ["none", 4.0], ["metal", -1.0], ["metal", "bad"]]
	again.restore_cargo(old)
	assert_eq(again.compartment.pending, 0.0)
	assert_false(again.to_dict().has("incoming"))
	assert_true(_yard.paid.is_empty())


func test_several_saved_bites_wait_for_the_loader_and_then_for_play() -> void:
	var p := _player()
	p.restore_cargo({"incoming": [["metal", 0.5], ["metal", 0.5]]})
	Loader.active = true
	for ticket: int in p._incoming:
		p._deliver_field_bite(ticket)
	Loader.active = false
	assert_true(Loader.done.is_connected(p._deliver_held_bites))
	Loader.done.disconnect(p._deliver_held_bites)
	get_tree().paused = true
	p._deliver_held_bites()
	assert_true(_yard.paid.is_empty())
	get_tree().paused = false
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_yard.paid.size(), 2)
	assert_eq(p.compartment.fill, 1.0)
	assert_eq(p.compartment.pending, 0.0)


func test_departing_pilot_cannot_collect_the_same_bite_before_and_after_a_planet_change() -> void:
	var p := _player()
	p._take_piece(0)
	var checkpoint := p.to_dict()
	p.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().create_timer(0.6).timeout
	assert_eq(p.to_dict().get("incoming"), checkpoint.get("incoming"))
	assert_eq(p.compartment.fill, 0.0)
	assert_eq(p.rolls, 0, "no temporary reward during ascent")
	assert_true(_yard.paid.is_empty())
	assert_eq(LumiLevel.state().total, 0)
	p.free()
	var back := _player()
	back.restore_cargo(checkpoint)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(back.rolls, 1)
	assert_eq(_yard.paid, ["metal"] as Array[String])
	assert_eq(LumiLevel.state().total, LumiLevel.xp_for("scoop"))
	assert_eq(back.compartment.fill, SphereField.FLAT_BITE_VOL)
	assert_false(back.to_dict().has("incoming"))


func test_full_load_waits_for_both_the_ramp_and_the_pause_menu() -> void:
	var p := _player()
	var cap := p.capacity()
	Loader.active = true
	p.restore_cargo({"compartment": {"contents": {"paper": cap - 0.5}, "fill": cap - 0.5},
			"incoming": [["metal", 0.5]]})
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(Loader.done.is_connected(p._deliver_held_bites))
	Loader.done.disconnect(p._deliver_held_bites)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	Loader.active = false
	p._deliver_held_bites()
	assert_eq(p.model._fill_ratio, 1.0, "the gauge previews reserved volume")
	assert_eq(p.compartment.pending, 0.5)
	assert_eq(p.rolls, 0)
	get_tree().paused = true
	p.process_mode = Node.PROCESS_MODE_INHERIT
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_yard.paid.is_empty())
	assert_eq(p.compartment.pending, 0.5)
	get_tree().paused = false
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(p.compartment.fill, cap)
	assert_eq(p.compartment.pending, 0.0)
	assert_eq(p.rolls, 1)
	assert_eq(_yard.paid, ["metal"] as Array[String])


func test_earned_bale_bonus_stays_with_cargo_while_the_live_combo_stops() -> void:
	var events: WorldEvents = autofree(WorldEvents.new())
	events.streak = Streak.new({"bonus_per_tier": 0.03})
	_yard.events = events
	var p := _player()
	events.streak.add_scoop(120)
	p._take_piece(0)
	assert_eq(events.streak.bale_peak, 4)
	var save: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	p.free()
	events.streak = Streak.new({"bonus_per_tier": 0.03})
	var other := _player()
	other.restore_cargo(save)
	assert_eq(events.streak.points, 0.0)
	assert_eq(events.streak.bale_peak, 4)
	assert_eq(int(other.to_dict().get("bale_peak", -1)), 4, "a second quit before arrival keeps the same tier")
	await get_tree().process_frame
	await get_tree().process_frame
	var value := {"value": BigNum.from_float(100.0)}
	var first := events.apply_bale_bonus(value)
	assert_almost_eq(first.value.to_float(), 112.0, 0.001)
	assert_eq(events.apply_bale_bonus(value).value.to_float(), 100.0)
	assert_false(other.to_dict().has("bale_peak"))
	other.restore_cargo({"bale_peak": 5})
	assert_eq(events.streak.bale_peak, 0, "no reward without cargo")
	save.erase("bale_peak")
	other.restore_cargo(save)
	assert_eq(events.streak.bale_peak, 0, "old saves have no extra tier")
	save["bale_peak"] = "unknown"
	other.restore_cargo(save)
	assert_eq(events.streak.bale_peak, 0)


## Three scraps in one cone. The two metal pieces have plastic between
## them, so normal multi-lock and the single-material press must diverge.
func _sort_yard() -> Collector:
	var f := _yard.field
	var p := _player()
	var frame := SphereGrid.frame(f.grid.centers[0])
	p.global_transform = Transform3D(frame, f.terrain.ground(f.grid.centers[0]))
	p.input = FeelProbe.FeelInput.new()
	GameState.upgrades["multi_lock"] = 1
	GameState.flags["bench_tier"] = BenchTiers.tier_for_tab("contracts")
	f._add_piece(0, f.grid.centers[0], frame, 0.1, Economy.junk_ids.find("metal"), "", 0, 0.75, 1.0, 0.0)
	f.hex_pieces[0] = PackedInt32Array([0, 1, 2])
	for i in 3:
		f.piece_pos[i] = p.scoop_origin() + p.forward() * (0.3 + 0.35 * i)
		f.piece_size[i] = Pace.SIZE_SMALL
	f.piece_vol[0] = 1.0
	return p


func test_empty_press_after_board_selects_one_material_and_makes_one_real_bale() -> void:
	var p := _sort_yard()
	var controls := p.input as FeelProbe.FeelInput
	controls.cube = true
	p._handle_cubing(0.01)
	assert_eq(p._cubing, Patch.CUBE_TIME)
	assert_eq(_yard.takes, 2)
	assert_eq(p.compartment.pending, 1.75)
	assert_eq(_yard.field.piece_alive.slice(0, 3), PackedByteArray([0, 1, 0]))
	assert_eq(GameState.stats.get("pure_cubes", 0), 0, "No credit before ejection")
	controls.cube = true
	p._handle_cubing(0.01)
	assert_eq(_yard.takes, 2, "The busy ram consumes a second press")
	for ticket: int in p._incoming.keys():
		p._deliver_field_bite(ticket)
	assert_eq(_yard.paid, ["metal", "metal"])
	p._crunched = true
	p._handle_cubing(1.2)
	assert_true(p._ejected_bale.info.pure)
	assert_eq(p._ejected_bale.info.dominant, "metal")
	assert_eq(p._ejected_bale.info.volume, 1.75)
	assert_eq(int(GameState.stats.get("pure_cubes", 0)), 1)
	assert_eq(int(GameState.stats.get("cubes_cashed", 0)), 0)


func _scanner(p: Patch) -> GlimDirector:
	Glim.set_found()
	_yard.patch = p
	var juno := GlimDirector.new()
	juno.name = "GlimDirector"
	juno.world = _yard
	juno.bot = autofree(GlimBot.new())
	juno.scan = GlimScan.new()
	juno.scan.field = _yard.field
	_yard.add_child(juno)
	_yard.add_child(juno.scan)
	juno.set_process(false)
	juno.scan.set_process(false)
	return juno


func test_only_a_visible_metal_request_marker_changes_the_first_lock(example: String = use_parameters(
		["straight", "off axis", "pending", "faded", "job done", "auto"])) -> void:
	var p := _sort_yard()
	var juno := _scanner(p)
	var job := Contracts.make_offer(Contracts.template("metal_bales"), 0)
	Contracts.accept_slot(job, 0.0)
	Contracts.slots().append(job)
	var f := _yard.field
	var off := 0 if example == "off axis" else 1
	var direct := 1 - off
	f.piece_pos[off] = p.scoop_origin() + p.forward() * 0.2 + p.global_basis.x * 0.42
	f.piece_pos[direct] = p.scoop_origin() + p.forward() * 0.8
	assert_eq(Pace.find_scoop_target(f, p.scoop_origin(), p.forward(), p.stat("scoop_reach"),
		p.stat("scoop_width"), Pace.lift_class()), off, "the wide scoop takes the nearer scrap first")
	assert_eq(juno.do_scan(example != "auto"), 3)
	if example != "pending":
		for tick: int in (72 if example == "faded" else 8):
			juno.scan._process(0.1)
	if example == "job done":
		GameState.stats["ev_metal_bales"] = job.n
	var wanted := direct if example in ["straight", "off axis"] else off
	assert_true(p._take_sorted_batch())
	assert_eq(f.piece_alive[wanted], 0, "aim can select either material while a diamond is visible")
	assert_eq(f.piece_alive[1 - wanted], 1, "the other material stays in the block")


func test_metal_request_counts_every_sorted_bale_only_on_ejection() -> void:
	var p := _sort_yard()
	var juno := _scanner(p)
	var f := _yard.field
	var controls := p.input as FeelProbe.FeelInput
	var events: WorldEvents = autofree(WorldEvents.new())
	EventBus.cube_made.connect(events._on_cube_made)
	var board: Contracts = autofree(Contracts.new())
	var job := Contracts.make_offer(Contracts.template("metal_bales"), Contracts.tier_for(1200))
	var prior := 9
	GameState.stats["ev_metal_bales"] = prior
	Contracts.accept_slot(job, board.live_value(job))
	Contracts.slots().append_array([job, Contracts.wait_slot(60), Contracts.wait_slot(60)])
	# Aim past nearer plastic for the first bale, then sort on sight.
	f.piece_pos[0] = p.scoop_origin() + p.forward() * 0.8
	f.piece_pos[1] = p.scoop_origin() + p.forward() * 0.2 + p.global_basis.x * 0.42
	assert_eq(juno.do_scan(false), 3)
	assert_eq(juno.scan._metal.count(1), 0, "an automatic sweep keeps ordinary markers")
	assert_eq(juno.do_scan(), 3)
	assert_eq(juno.scan._metal, PackedByteArray([1, 0, 1]))
	for tick: int in 8:
		juno.scan._process(0.1)
	# The same mixed row in separate blocks on a finite globe. Leave the
	# last row intact to check the next scan before the board refreshes.
	for cell: int in range(int(job.n) + 1):
		if cell > 0:
			var up := f.grid.centers[cell]
			var frame := SphereGrid.frame(up)
			p.global_transform = Transform3D(frame, f.terrain.ground(up))
			var row := PackedInt32Array()
			for k: int in 3:
				var kind := Economy.junk_ids.find("plastic" if k == 1 else "metal")
				var pid := f._add_piece(cell, up, frame, 0.1, kind, "", 0, 0.75, 1.0, 0.0)
				row.append(pid)
				f.piece_pos[pid] = p.scoop_origin() + p.forward() * (0.3 + 0.35 * k)
				f.piece_size[pid] = Pace.SIZE_SMALL
			f.hex_pieces[cell] = row
			f.hex_total[cell] = 2.25
			f.hex_left[cell] = 2.25
		if cell == int(job.n):
			break
		assert_true(Contracts.metal_request_active())
		controls.cube = true
		p._handle_cubing(0.01)
		for ticket: int in p._incoming.keys():
			p._deliver_field_bite(ticket)
		assert_eq(int(board.live_value(job)), prior + cell, "no advance for aiming or filling the chest")
		p._crunched = true
		p._handle_cubing(1.2)
		assert_eq(int(board.live_value(job)), prior + cell + 1, "one credit for both bites")
		assert_eq(f.piece_alive[f.hex_pieces[cell][1]], 1, "the intervening plastic stays put")
		p._handle_cubing(0.6)
	assert_false(Contracts.metal_request_active(), "the last ejection retires the tip immediately")
	assert_eq(juno.do_scan(), 3)
	assert_eq(juno.scan._metal.count(1), 0)
	assert_eq(int(GameState.stats.get("pure_cubes", 0)), int(job.n))
	assert_eq(int(GameState.stats.get("cubes_cashed", 0)), 0)
	Contracts.step(Contracts.state(), 0.51, board.live_value, board.new_offer)
	assert_eq(job.state, "done")
	assert_eq(Contracts.done_total(), 0, "the player still claims the reward")


func test_sorting_respects_board_lift_and_locked_streets() -> void:
	var p := _sort_yard()
	var controls := p.input as FeelProbe.FeelInput
	GameState.flags["bench_tier"] = 3
	controls.cube = true
	p._handle_cubing(0.01)
	assert_eq(_yard.takes, 0)
	GameState.flags["bench_tier"] = BenchTiers.tier_for_tab("contracts")
	_yard.field.locked[0] = true
	controls.cube = true
	p._handle_cubing(0.01)
	assert_eq(_yard.takes, 0)
	_yard.field.locked.clear()
	_yard.field.piece_size[0] = Pace.SIZE_LARGE
	controls.cube = true
	p._handle_cubing(0.01)
	assert_eq(_yard.takes, 1)
	assert_eq(_yard.field.piece_alive.slice(0, 3), PackedByteArray([1, 0, 1]))
	assert_eq(p.compartment.pending, 0.5)


func test_board_leaves_ordinary_held_scoop_and_loaded_press_alone() -> void:
	var p := _sort_yard()
	var controls := p.input as FeelProbe.FeelInput
	controls.scoop = true
	p._handle_scoop(0.01)
	assert_eq(_yard.field.piece_alive.slice(0, 3), PackedByteArray([0, 0, 1]))
	assert_eq(p.compartment.pending, 1.5)
	controls.cube = true
	p._handle_cubing(0.01)
	assert_eq(_yard.takes, 2)
	assert_eq(p._cubing, Patch.CUBE_TIME)


func test_emptying_loose_scrap_does_not_bank_a_peak_for_a_future_bale() -> void:
	var events: WorldEvents = autofree(WorldEvents.new())
	events.streak = Streak.new({"bonus_per_tier": 0.03})
	_yard.events = events
	var p := _player()
	GameState.upgrades = {}
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	p.compartment.add("metal", 8.0)
	events.streak.add_scoop(33)
	p.compartment.reserve(1.0)
	assert_eq(Pace.dump_compartment(p, Vector3.ZERO), 0.0)
	assert_eq(events.streak.bale_peak, 1, "a refused handoff keeps the load")
	p.compartment.add("metal", 1.0)
	assert_gt(Pace.dump_compartment(p, Vector3.ZERO), 0.0)
	assert_eq(events.streak.bale_peak, 0)
	assert_eq(events.streak.points, 33.0, "the next scoop can continue a real chain")
	events.streak.tick(15.0)
	GameState.upgrades["baler"] = 1
	events.on_patch_take(0, 0.5)
	var bale := events.apply_bale_bonus({"value": BigNum.from_float(1.0)})
	assert_false(bale.has("streak_bonus"))


func test_auto_collect_respects_input_lock_and_bales_only_on_arrival() -> void:
	var profile := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	GameState.upgrades = {"baler": 1, "auto_compactor": 1, "auto_collect": 1, "magnet_arm": 1}
	var p := _player()
	p.input = PlayerInput.new()
	var f := _yard.field
	f.hex_pieces[0] = PackedInt32Array([1])
	f.piece_alive[0] = 0
	p.position = f.piece_pos[1]
	p.position += p.position - p.scoop_origin()
	p.compartment.add("paper", p.capacity() - 0.5)
	(p.input as PlayerInput).enabled = false
	p._handle_scoop(0.1)
	assert_eq(f.piece_alive[1], 1)
	(p.input as PlayerInput).enabled = true
	p._handle_scoop(0.1)
	assert_eq(f.piece_alive[1], 0)
	assert_eq(p._incoming.size(), 1)
	assert_eq(p._cubing, 0.0)
	if not p._incoming.is_empty():
		p._deliver_field_bite(p._incoming.keys()[0])
		assert_gt(p._cubing, 0.0)
		assert_eq(p.rolls, 1)
	CradleMode.profile = profile
