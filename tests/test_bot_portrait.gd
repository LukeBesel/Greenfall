extends GutTest
## [machines2] The Bot Bay's robot picture (ui/robot_portrait.gd, ui/bench_bots.gd BuildPlate /
## TierPlate): one SubViewport for the whole screen, handed from row to row, rebuilt only when the
## robot it shows changes, freed when the screen hides; a locked type is a silhouette.

var _flags: Dictionary
var _world: Dictionary
var _cur: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_world = GameState.world
	_cur = GameState.currencies.duplicate()
	GameState.world = {"hub_level": 1}


func after_each() -> void:
	GameState.flags = _flags
	GameState.world = _world
	GameState.currencies = _cur


func _viewports(n: Node) -> int:
	return n.find_children("*", "SubViewport", true, false).size()


func _bay() -> Array:
	Research.grant("salvage_logic")
	var f := Fleet.new()
	add_child_autofree(f)
	var ld := ListDetail.new()
	ld.provider = func() -> Array: return BenchBots.rows(f, Callable())
	ld.categories = BenchBots.CATS
	ld.modules = true
	add_child_autofree(ld)
	return [f, ld]


func test_one_viewport_moves_with_the_selection() -> void:
	var b: Array = _bay()
	var ld: ListDetail = b[1]
	assert_true(ld.select_id("build_scoopie"))
	await wait_process_frames(2)
	var p: RobotPortrait = ld.find_children("*", "RobotPortrait", true, false)[0]
	assert_eq(_viewports(ld), 1, "one SubViewport on screen")
	assert_eq(p.type_id, "scoopie")
	var built: int = RobotPortrait.builds
	for i: int in 6:
		ld.refresh()
	await wait_process_frames(40)  # the plate refreshes twice a second; nothing changes
	assert_eq(RobotPortrait.builds, built, "no rebuild while the robot stays the same")
	for rid: String in Economy.robot_order:
		if rid != "scoopie":
			assert_true(ld.select_id("build_" + rid))
			break
	await wait_process_frames(2)
	var ps: Array = ld.find_children("*", "RobotPortrait", true, false)
	assert_eq(ps.size(), 1)
	assert_same(ps[0], p, "the same portrait shows the next row")
	assert_eq(_viewports(ld), 1, "still one SubViewport")
	assert_eq(RobotPortrait.builds, built + 1, "one rebuild for the new robot")
	assert_lt(RobotPortrait.last_build_ms, 250.0, "a robot builds fast")


func test_hidden_screen_frees_the_viewport() -> void:
	var b: Array = _bay()
	var ld: ListDetail = b[1]
	ld.select_id("build_scoopie")
	await wait_process_frames(2)
	assert_eq(_viewports(ld), 1)
	ld.visible = false
	await wait_process_frames(2)
	assert_eq(_viewports(ld), 0, "no viewport while the Bot Bay is closed")
	ld.visible = true
	await wait_process_frames(2)
	assert_eq(_viewports(ld), 1, "back when it opens")
	var p: RobotPortrait = ld.find_children("*", "RobotPortrait", true, false)[0]
	assert_not_null(p.get("_bot"), "the robot is back too")


func test_locked_type_is_a_silhouette() -> void:
	var b: Array = _bay()
	var ld: ListDetail = b[1]
	var rid: String = ""
	for t: String in Economy.robot_order:
		if not Research.robot_unlocked(t):
			rid = t
			break
	if rid == "":
		pass_test("every type researched")
		return
	assert_true(ld.select_id("build_" + rid))
	await wait_process_frames(2)
	var p: RobotPortrait = ld.find_children("*", "RobotPortrait", true, false)[0]
	assert_true(p.locked)
	var bot: Node = p.get("_bot")
	assert_not_null(bot)
	var dark: int = 0
	var meshes: Array = bot.find_children("*", "MeshInstance3D", true, false)
	for m: MeshInstance3D in meshes:
		if m.material_override == RobotPortrait._sil_mat:
			dark += 1
	assert_eq(dark, meshes.size(), "every part is the dark silhouette")


func test_tier_row_shows_the_next_look() -> void:
	var b: Array = _bay()
	var f: Fleet = b[0]
	var ld: ListDetail = b[1]
	f.spawn("scoopie", 0, Vector3.ZERO, 0.0, "Tier-01")
	ld.refresh(true)
	assert_true(ld.select_id("tier_scoopie"))
	await wait_process_frames(2)
	var ps: Array = ld.find_children("*", "RobotPortrait", true, false)
	assert_eq(ps.size(), 1)
	assert_eq((ps[0] as RobotPortrait).tier, 1, "the Mk II look")
	assert_eq(_viewports(ld), 1)


func test_slots_size_and_cap() -> void:
	var s := BenchBots.Slots.new()
	add_child_autofree(s)
	s.set_counts(2, 3)
	assert_true(s.visible)
	assert_almost_eq(s.custom_minimum_size.x, 3 * BenchBots.Slots.W + 2 * BenchBots.Slots.GAP, 0.01)
	s.set_counts(2, BenchBots.Slots.MAX_SHOWN + 1)
	assert_false(s.visible, "too many spots: the count line says it")


func test_fabricator_shows_what_it_builds_next() -> void:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = "test_portrait"
	f.set_process(false)
	BotFabricator.state("test_portrait")["built"] = true
	f.cap = 6
	f.only_types = ["scoopie"]
	f.count_fn = func() -> int: return 0
	var p := FabricatorPanel.new()
	p.fab = f
	add_child_autofree(p)
	await wait_process_frames(2)
	p.refresh()
	await wait_process_frames(2)
	var ps: Array = p.find_children("*", "RobotPortrait", true, false)
	assert_eq(ps.size(), 1, "one picture beside the progress")
	assert_eq((ps[0] as RobotPortrait).type_id, "scoopie", "the robot it builds next")
	assert_false((ps[0] as RobotPortrait).locked)
	assert_eq(_viewports(p), 1)


func test_short_screen_takes_height_off_the_picture() -> void:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child_autofree(sc)
	sc.size = Vector2(400, 220)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	sc.add_child(v)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 150)
	v.add_child(gap)
	var p: RobotPortrait = RobotPortrait.take()
	p.set_px(Vector2(122, 100))
	v.add_child(p)
	p.show_robot("scoopie", 0, false)
	await wait_process_frames(10)
	assert_almost_eq(p.custom_minimum_size.y, 70.0, 1.0, "gives up the 30 px that do not fit")
	assert_almost_eq(p.custom_minimum_size.x, roundf(122.0 * 70.0 / 100.0), 1.0, "keeps its shape")
	assert_false(p.squeezed)
	gap.custom_minimum_size.y = 120.0  # room comes free: grows back to the size asked
	await wait_process_frames(6)
	assert_almost_eq(p.custom_minimum_size.y, 100.0, 1.0)
	gap.custom_minimum_size.y = 400.0  # far too short: the least, and the plate hears of it
	watch_signals(p)
	await wait_process_frames(6)
	assert_eq(p.custom_minimum_size.y, RobotPortrait.MIN_H)
	assert_true(p.squeezed)
	assert_signal_emitted(p, "squeeze")


func test_tier_plate_gives_up_the_picture_when_too_short() -> void:
	var sc := ScrollContainer.new()
	add_child_autofree(sc)
	sc.size = Vector2(400, 200)
	var v := VBoxContainer.new()
	sc.add_child(v)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 260)
	v.add_child(gap)
	var tp := BenchBots.TierPlate.new()
	tp.type_id = "scoopie"
	tp.tier = 1
	v.add_child(tp)
	await wait_process_frames(12)
	assert_false(tp.visible, "no room even at the least: the plate hides")
	assert_eq(_viewports(sc), 0, "and its viewport goes")
	var p: RobotPortrait = RobotPortrait.take()  # the next plate gets it back
	p.set_px(Vector2(120, 100))
	assert_true(p.visible)
	assert_false(p.squeezed)
	if not p.is_inside_tree():
		p.free()
