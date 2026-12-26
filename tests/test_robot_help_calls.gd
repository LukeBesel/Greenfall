extends GutTest
## Use actual crew records. A name can occur twice and an idle reason can outlast a job.

const Board := preload("res://ui/crew_board.gd")
const HOME := 100
const AWAY := 240

class Yard extends Node:
	var fleet: SphereFleet


class SmallFleet extends SphereFleet:
	func planet_cap() -> int:
		return 2


var grid: SphereGrid
var crew: SphereCrew
var fleet: SphereFleet
var cmd: SphereCommand
var _keep: Array


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)


func before_each() -> void:
	_keep = [GameState.flags, GameState.world, GameState.upgrades, GameState.orbit, SphereCrew.active]
	GameState.flags = {}
	GameState.world = {"hub_level": 1}
	GameState.upgrades = {}
	GameState.orbit = {}
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.set_process(false)
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, SphereSurface.new(grid.radius_m))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])
	crew.rings = 3
	crew.cells.state.fill(1)
	crew.cells.junk.fill(0.0)
	fleet = autofree(SphereFleet.new())
	fleet.crew = crew
	cmd = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.grid = grid
	cmd.surface = crew.surface


func after_each() -> void:
	GameState.flags = _keep[0]
	GameState.world = _keep[1]
	GameState.upgrades = _keep[2]
	GameState.orbit = _keep[3]
	SphereCrew.active = _keep[4]


func test_hiccups_replace_the_old_idle_reason_on_the_robot_and_on_command() -> void:
	var bot := crew.spawn("multibot", 0, HOME, HOME, "Tin")
	bot.idle = "islands"
	crew.start_hiccup(bot)
	var fix := Tutorial.glyphs(tr("Hiccups! Come close and press {interact}."))
	assert_eq(CrewTalk.state(crew, bot), CrewTalk.HELP)
	assert_eq(CrewTalk.line(crew, bot), fix)
	assert_eq(BotCharacter.card(crew, bot), CrewTalk.look_text(crew, bot))
	assert_false(fix.contains("{interact}"))
	assert_false(CommandOverlay.card_lines(cmd).any(func(row: Dictionary) -> bool:
		return row.text == tr("Use Hover Jets to clean the islands.")))
	cmd.drag_worker = bot
	assert_eq(CommandOverlay.hint_lines(cmd)[1], fix)
	cmd.drag_worker = {}
	cmd.next_job(bot)
	assert_eq(cmd.dispatch_hint, fix)
	cmd.dispatch_hint = ""
	cmd._dispatch(grid.neighbors(HOME)[0], bot)
	assert_eq(cmd.dispatch_hint, fix)
	assert_eq(bot.role, "clean")
	assert_eq(bot.job, -1)
	crew.end_hiccup()
	assert_eq(CrewTalk.line(crew, bot), tr("Use Hover Jets to clean the islands."))


func test_send_cannot_move_the_repair_marker_and_reopens_after_help() -> void:
	var bot := crew.spawn("multibot", 0, HOME, HOME, "Tin")
	var twin := crew.spawn("multibot", 0, HOME, HOME, "Tin")
	crew.start_hiccup(bot)
	var board := Board.new()
	board.fleet = fleet
	board.hub = HOME
	add_child_autofree(board)
	var job: Button = board._lines[0].job
	var fix := CrewTalk.line(crew, bot)
	assert_eq(job.tooltip_text, fix)
	assert_eq(Board.send_block(fleet, bot, AWAY), fix)
	assert_eq(Board.switch_block(fleet, bot), fix)
	assert_false(Board.send(fleet, bot, AWAY))
	assert_false(Board.switch_job(fleet, bot))
	assert_eq(int(bot.hub), HOME)
	assert_eq(Board.send_block(fleet, twin, AWAY), "")
	assert_eq(CrewTalk.state(crew, twin), CrewTalk.IDLE)
	crew.end_hiccup()
	board._refresh()
	assert_eq(job.tooltip_text, tr("Press to change its job."))
	assert_true(Board.send(fleet, bot, AWAY))
	assert_eq(int(bot.hub), AWAY)


func test_mud_still_needs_only_a_visit_and_hiccups_need_an_action() -> void:
	var mud := crew.spawn("scoopie", 0, HOME)
	var sick := crew.spawn("haulbug", 0, HOME)
	crew.rescue = mud
	crew.start_hiccup(sick)
	for bot: Dictionary in [mud, sick]:
		assert_eq(CrewTalk.state(crew, bot), CrewTalk.HELP)
		assert_eq(BotBadge.look(CrewTalk.state(crew, bot), bot.role)[1], "!")
		assert_false(Board.send(fleet, bot, AWAY))
	assert_eq(Board.send_block(fleet, mud, AWAY), tr("Stuck! Walk up to free me."))
	assert_ne(CrewTalk.line(crew, mud), CrewTalk.line(crew, sick))
	cmd.drag_worker = mud
	assert_eq(CommandOverlay.hint_lines(cmd)[1], tr("Release to mark my spot. Walk up to free me."))
	crew.end_hiccup()
	assert_eq(CrewTalk.state(crew, sick), CrewTalk.IDLE)
	assert_eq(CrewTalk.state(crew, mud), CrewTalk.HELP)


func test_a_held_robot_shows_help_even_while_its_work_tick_is_skipped() -> void:
	crew.visuals = true
	var u := crew.spawn("drip", 0, HOME)
	crew._promote(u)
	var body: SphereBot = u.bot
	var badge := body.get_node("Badge") as BotBadge
	var life := body.get_node("Life") as BotLife
	badge.set_state(CrewTalk.WORK)
	badge.set_spray(true)
	crew.start_hiccup(u)
	life._process(0.05)
	assert_eq(badge.state, CrewTalk.HELP)
	assert_false(badge._spray.emitting)
	life._process(0.05)
	assert_eq(badge.state, CrewTalk.HELP)
	crew.end_hiccup()
	life._process(0.05)
	assert_eq(badge.state, CrewTalk.IDLE)
	u.mode = "refill"
	life._process(0.05)
	assert_eq(badge.state, CrewTalk.IDLE, "regular work updates belong to the crew")
	crew._think(u, 0.05)
	assert_eq(badge.state, CrewTalk.WORK)


func test_a_home_driver_cut_off_by_the_wend_needs_the_bridge_not_another_route() -> void:
	var town := Bellford.new()
	autofree(town)
	town.bridge = BellfordBridge.new()
	add_child_autofree(town.bridge)
	var d := grid.centers[HOME]
	town.bridge.global_transform = Transform3D(SphereGrid.frame(d), crew.surface.ground(d))
	town.east_cells = PackedInt32Array([AWAY])
	town.west_cells = PackedInt32Array([HOME])
	crew.set_banks(5, town)
	var driver := crew.spawn("haulbug", 0, AWAY, HOME)
	driver.carry = [7.0]
	assert_false(crew._find_job(driver))
	assert_eq(driver.idle, "no path")
	assert_eq(CrewTalk.state(crew, driver), CrewTalk.HELP)
	assert_eq(CrewTalk.line(crew, driver), tr("Repair the Wend Bridge"))
	assert_eq(Board.send_block(fleet, driver, AWAY), CrewTalk.line(crew, driver))
	assert_eq(driver.carry, [7.0])
	var local := crew.spawn("haulbug", 0, AWAY, AWAY)
	local.idle = "no path"
	var retry := tr("I can't find a way there. Trying another spot.")
	assert_eq(CrewTalk.line(crew, local), retry)
	GameState.flags[Bellford.FLAG_FIXED] = true
	assert_eq(CrewTalk.state(crew, driver), CrewTalk.IDLE)
	assert_eq(CrewTalk.line(crew, driver), retry)


func test_finder_only_reports_an_empty_search_after_it_has_looked() -> void:
	var bot := crew.spawn("finder", 0, HOME)
	assert_eq(CrewTalk.line(crew, bot), tr("Looking for work."))
	assert_false(crew._find_job(bot))
	assert_eq(CrewTalk.line(crew, bot), tr("No new trash to search here."))
	assert_eq(CrewTalk.state(crew, bot), CrewTalk.IDLE)
	var goal := grid.neighbors(HOME)[0]
	crew.cells.set_state(goal, 0)
	crew.cells.set_junk(goal, 1.0)
	assert_true(crew.wants("find", goal))
	crew.order(bot, goal)
	assert_eq(bot.job, goal)
	assert_eq(CrewTalk.line(crew, bot), tr("On my way to work."))


func test_loaded_multibot_can_change_jobs_after_unloading() -> void:
	var bot := crew.spawn("multibot", 0, HOME, HOME, "Tin", "haul")
	bot.carry = [2.0]
	bot.mode = "to_depot"
	var hold := tr("Let me unload first.")
	assert_eq(Board.switch_block(fleet, bot), hold)
	assert_eq(Board.send_block(fleet, bot, AWAY), hold)
	cmd.next_job(bot)
	assert_eq(cmd.dispatch_hint, hold)
	assert_eq(bot.carry, [2.0])
	assert_eq(bot.role, "haul")
	bot.carry.clear()
	bot.mode = "idle"
	assert_true(Board.switch_job(fleet, bot))
	assert_ne(bot.role, "haul")
	var specialist := crew.spawn("haulbug", 0, HOME)
	specialist.carry = [2.0]
	cmd.next_job(specialist)
	assert_eq(cmd.dispatch_hint, tr("%s has one job. A Multibot can change jobs.") % tr("Haul Bug"))


func test_the_planet_limit_overrides_local_vacancies_but_allows_a_wake_hire() -> void:
	var yard: Yard = autofree(Yard.new())
	var limited: SmallFleet = autofree(SmallFleet.new())
	limited.crew = crew
	yard.fleet = limited
	crew.world = yard
	var build := tr("Bales are piling up. Build a Haul Bug.")
	crew.spawn("scoopie", 0, HOME)
	assert_eq(CrewTalk.pile_line(crew, HOME), build)
	crew.spawn("scoopie", 0, HOME)
	var limit := tr("Robot limit reached. Take bales to the scale.")
	assert_eq(CrewTalk.pile_line(crew, HOME), limit)
	GameState.orbit = {"hub_plan": {"1": {"woken": false}}}
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = crew.surface.ground(grid.centers[AWAY])
	crew.focus = lumi
	assert_true(limited.base_wants("haulbug"))
	assert_eq(CrewTalk.pile_line(crew, AWAY), build)
	assert_eq(CrewTalk.pile_line(crew, HOME), limit, "a different base keeps the cap")


func test_a_full_crew_or_a_full_bank_has_a_way_out_without_hiring() -> void:
	var yard: Yard = autofree(Yard.new())
	yard.fleet = fleet
	crew.world = yard
	for i: int in fleet.crew_cap():
		crew.spawn("haulbug", 0, HOME)
	assert_eq(CrewTalk.pile_line(crew, HOME), tr("Hauler crew full. Take bales to the scale."))
	assert_eq(CrewTalk.pile_line(crew, AWAY), tr("Bales are piling up. Build a Haul Bug."))
	var boat := crew.spawn("skimmer", 0, HOME)
	boat.idle = "bank full"
	boat.hopper = crew._capacity(boat)
	assert_eq(CrewTalk.line(crew, boat), tr("Shore full. Take a bale to the scale."))
	assert_eq(CrewTalk.state(crew, boat), CrewTalk.HELP)
	assert_eq(boat.hopper, crew._capacity(boat))
