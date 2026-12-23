extends GutTest
## Buying several levels at once, the goal the player pins, the Bot Bay's crew page and the
## survey map's base states.

const PinnedGoal := preload("res://ui/pinned_goal.gd")
const BenchAmount := preload("res://ui/bench_amount.gd")
const CrewBoard := preload("res://ui/crew_board.gd")
const ID := "compartment_size"


const KEPT: Array[String] = ["flags", "stats", "upgrades", "currencies"]

var _kept: Dictionary = {}


func before_each() -> void:
	for key: String in KEPT:
		_kept[key] = GameState.get(key)
	_clean()
	BenchLists.amount = 1


func after_each() -> void:
	BenchLists.amount = 1
	for key: String in KEPT:
		GameState.set(key, _kept[key])


func _clean() -> void:
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}


func _row() -> Dictionary:
	return BenchLists._upgrade_item(ID, "lumi")


func test_ten_levels_quote_and_charge_the_same_price() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1.0e9))
	BenchLists.amount = 10
	var row := _row()
	var bill := Economy.cost_for_n(ID, 10).to_float()
	assert_eq(row.count, 10)
	assert_almost_eq(float(row.price.cubes), bill, 0.01)
	assert_eq(row.table[0][1], "0 → 10 / %d" % Economy.upgrade_max(ID))
	assert_eq(row.table[2][1], BenchLists._num(Economy.stat_with_upgrade_level(ID, 10)) + TranslationServer.translate(str(Economy.upgrade_defs[ID].get("unit", ""))))
	assert_true(row.act.call())
	assert_eq(GameState.level_of(ID), 10)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 1.0e9 - bill, 1.0)


func test_ten_and_max_never_ask_for_more_than_the_player_has() -> void:
	GameState.add_currency("cubes", Economy.cost_for_n(ID, 3))
	for amount: int in [10, 0]:
		BenchLists.amount = amount
		assert_eq(_row().count, 3)
		assert_eq(_row().state, "ready")
	_clean()
	BenchLists.amount = 0
	assert_eq(_row().count, 1, "too dear: the next level's price")
	assert_eq(_row().state, "short")


func test_max_stops_at_the_last_level() -> void:
	GameState.add_currency("cubes", BigNum.from_float(1.0e30))
	BenchLists.amount = 0
	assert_true(_row().act.call())
	assert_true(Economy.is_maxed(ID) or GameState.level_of(ID) == Economy.available_levels(ID))


func test_a_pin_from_the_old_build_tab_finds_its_row() -> void:
	var world := GameState.world
	GameState.world = {"camp": {"bench": true, "built": {}}}
	GameState.flags[PinnedGoal.FLAG] = {"tab": "build", "id": "generator", "level": 0}
	assert_true(PinnedGoal.is_pinned("patch", "generator"))
	assert_eq(str(PinnedGoal.find_row(null).get("id", "")), "generator")
	PinnedGoal.clear()
	GameState.world = world


func test_a_pin_finds_its_row_for_one_level_and_ends_when_bought() -> void:
	assert_true(PinnedGoal.current().is_empty())
	PinnedGoal.pin("patch", ID)
	assert_true(PinnedGoal.is_pinned("patch", ID))
	assert_false(PinnedGoal.is_pinned("research", ID))
	GameState.add_currency("cubes", BigNum.from_float(1.0e9))
	BenchLists.amount = 10
	var row := PinnedGoal.find_row(null)
	assert_eq(str(row.id), ID)
	assert_eq(row.count, 1)
	assert_eq(BenchLists.amount, 10, "the bench keeps its own amount")
	assert_false(PinnedGoal.reached(row))
	Economy.buy_upgrade(ID)
	assert_true(PinnedGoal.reached(PinnedGoal.find_row(null)))


func test_a_pin_survives_the_save_and_ignores_broken_data() -> void:
	PinnedGoal.pin("patch", ID)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_true(PinnedGoal.is_pinned("patch", ID))
	assert_false(PinnedGoal.reached(PinnedGoal.find_row(null)))
	for bad: Variant in [true, "x", {}, {"tab": 3, "id": ID}]:
		GameState.flags[PinnedGoal.FLAG] = bad
		assert_true(PinnedGoal.current().is_empty())


func test_the_pinned_card_shows_progress_then_ready_then_goes() -> void:
	var card: PanelContainer = PinnedGoal.new()
	add_child_autofree(card)
	card.call("tick", 0.1)
	assert_false(card.visible)
	PinnedGoal.pin("patch", ID)
	card.call("tick", 0.1)
	assert_true(card.visible)
	assert_almost_eq(float(card.get("_share")), 0.0, 0.001)
	GameState.add_currency("cubes", Economy.upgrade_cost(ID))
	card.call("tick", 0.1)
	assert_almost_eq(float(card.get("_share")), 1.0, 0.001)
	Economy.buy_upgrade(ID)
	card.call("tick", 0.1)
	assert_false(card.visible)
	assert_true(PinnedGoal.current().is_empty())


func test_the_strip_steps_the_amount_and_pins() -> void:
	var strip := BenchAmount.make("patch", ID, true)
	add_child_autofree(strip)
	watch_signals(strip)
	strip.call("set_amount", 10)
	assert_eq(BenchLists.amount, 10)
	assert_signal_emit_count(strip, "refresh_requested", 1)
	BenchLists.amount = 1  # the next visit
	strip.call("_process", 0.0)
	assert_eq(strip.get("_shown"), [1, false])
	strip.call("toggle_pin")
	assert_true(PinnedGoal.is_pinned("patch", ID))
	strip.call("toggle_pin")
	assert_false(PinnedGoal.is_pinned("patch", ID))


func test_only_a_multibot_can_change_its_job() -> void:
	var role := "clean"
	for next: String in ["haul", "plant", "water", "clean"]:
		role = CrewBoard.other_job({"type": "multibot", "role": role})
		assert_eq(role, next)
		assert_ne(CrewBoard.job_name(role), "")
	assert_eq(CrewBoard.other_job({"type": "scoopie", "role": "clean"}), "")


func test_map_states_differ() -> void:
	assert_eq(GlobeView.area_state({"kind": "locked", "ok": 0, "n": 10}), "locked")
	assert_eq(GlobeView.area_state({"kind": "home", "ok": 0, "n": 10}), "dirty")
	assert_eq(GlobeView.area_state({"kind": "awake", "ok": 4, "n": 10}), "progress")
	assert_eq(GlobeView.area_state({"kind": "awake", "ok": 10, "n": 10}), "restored")


## Two bases on a small globe, with a fleet but no site manager.
func _fleet() -> SphereFleet:
	var grid := SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	var terrain := SphereTerrain.new(grid, 7)
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.hubs = PackedInt32Array([100, 5000])
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(grid.centers[100])
	crew.focus = lumi
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	return fleet


func test_a_robot_is_sent_to_a_base_with_room_only() -> void:
	var fleet := _fleet()
	var robot := fleet.crew.spawn("scoopie", 0, 100, 100)
	assert_true(CrewBoard.send(fleet, robot, 5000))
	assert_eq(int(robot.hub), 5000)
	assert_false(CrewBoard.send(fleet, robot, 5000), "already there")
	for i: int in fleet.crew_cap():
		fleet.crew.spawn("scoopie", 0, 100, 100)
	assert_ne(CrewBoard.send_block(fleet, robot, 100), "", "the crew there is full")
	assert_false(CrewBoard.send(fleet, robot, 100))
	assert_eq(int(robot.hub), 5000)


func test_the_board_lists_each_robot_and_switches_a_multibot() -> void:
	var fleet := _fleet()
	var cleaner := fleet.crew.spawn("scoopie", 0, 100, 100)
	var multi := fleet.crew.spawn("multibot", 0, 100, 100)
	var was := str(multi.role)
	var board: VBoxContainer = CrewBoard.new()
	board.set("fleet", fleet)
	board.set("hub", 100)
	add_child_autofree(board)
	var lines: Array = board.get("_lines")
	assert_eq(lines.size(), 2)
	assert_same(lines[0].unit, cleaner)
	assert_null(lines[0].job)
	assert_ne((lines[0].doing as Label).text, "")
	(lines[1].job as Button).pressed.emit()
	assert_ne(str(multi.role), was)
	assert_eq(((board.get("_lines") as Array)[1].job as Button).text, CrewBoard.job_name(str(multi.role)))


func test_the_pad_steps_into_the_board_and_back_to_the_row() -> void:
	var fleet := _fleet()
	fleet.crew.spawn("multibot", 0, 100, 100)
	var row := Button.new()
	add_child_autofree(row)
	var board: VBoxContainer = CrewBoard.new()
	board.set("fleet", fleet)
	board.set("hub", 100)
	add_child_autofree(board)
	row.grab_focus()
	board.call("focus_controls", row)
	var job: Button = (board.get("_lines") as Array)[0].job
	assert_true(job.has_focus())
	var back := InputEventAction.new()
	back.action = "ui_cancel"
	back.pressed = true
	board.call("_back", back)
	assert_true(row.has_focus())


func test_a_multibot_steps_through_the_jobs_and_skips_a_full_one() -> void:
	var fleet := _fleet()
	var multi := fleet.crew.spawn("multibot", 0, 100, 100, "Multi", "clean")
	for i: int in fleet.crew_cap():
		fleet.crew.spawn("haulbug", 0, 100, 100)
	for next: String in ["plant", "water", "clean"]:
		assert_true(CrewBoard.switch_job(fleet, multi))
		assert_eq(str(multi.role), next)
	multi.carry = [1]
	assert_false(CrewBoard.switch_job(fleet, multi), "bales on the forks")
	assert_eq(str(multi.role), "clean")


func test_shift_and_g_or_the_pads_x_drive_the_strip() -> void:
	var strip := BenchAmount.make("patch", ID, true)
	add_child_autofree(strip)
	var step := InputEventAction.new()
	step.action = "buy_max"
	step.pressed = true
	for next: int in [10, 0, 1]:
		strip.call("_input", step)
		assert_eq(BenchLists.amount, next)
	var x := InputEventJoypadButton.new()
	x.button_index = JOY_BUTTON_X
	x.pressed = true
	strip.call("_input", x)
	assert_true(PinnedGoal.is_pinned("patch", ID))
	var g := InputMap.action_get_events("toggle_goals").filter(func(e: InputEvent) -> bool: return e is InputEventKey)[0].duplicate() as InputEventKey
	g.pressed = true
	strip.call("_input", g)
	assert_false(PinnedGoal.is_pinned("patch", ID))
