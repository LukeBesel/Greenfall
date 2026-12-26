extends GutTest
## Like test_tidewell_chess.gd, this drives real prompts on the round planet.
## Play one half of every favour, save all eight together, Continue and finish
## them in reverse order. Each play's half_ok() checks its own rebuilt props.

const Fun := preload("res://planet/planets/tidewell/fun.gd")
const Favours := preload("res://planet/planets/tidewell/fun_favours.gd")
const Pipe := preload("res://planet/planets/tidewell/fun_favours_pipe.gd")
const Phone := preload("res://planet/planets/tidewell/fun_favours_phone.gd")
const Terns := preload("res://planet/planets/tidewell/fun_favours_terns.gd")
const Lantern := preload("res://planet/planets/tidewell/fun_favours_lantern.gd")
const Words := preload("res://planet/planets/tidewell/fun_favours_words.gd")
const SAVE: String = "res://tests/fixtures/old_saves/real/v1223a_tidewell/"
const DEV: String = "tw_favours_test"
const FAST: float = 4.0

var _keep: Array
var _planet: String
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


## The preview's hands, with its checks as this test's checks.
class Hands extends "res://tools/tw_fun_preview.gd":
	var test: GutTest
	var second: bool = false  # after the Continue
	var saved: bool = false

	func _ready() -> void:
		pass

	func resuming() -> bool:
		return second

	func saving() -> bool:
		return not second

	func say(what: String, ok: bool) -> void:
		test.assert_true(ok, what)

	func fly(site: int) -> bool:
		Engine.time_scale = 1.0
		var ok: bool = await super(site)
		Engine.time_scale = FAST
		return ok

	func save_and_quit() -> void:
		saved = SaveManager.save_game()
		SaveManager.finish_write()

	func end() -> void:
		pass


class Sea extends "res://planet/planets/tidewell/fun.gd":
	var gifts: int = 0

	func gift(_at: Vector3, _income_s: float, _parts_n: int = 0) -> void:
		gifts += 1

	func pad(_at: int) -> Vector3:
		return Vector3.UP * 1300.0


## Model an island where only a shelf 122 m out has space.
class OuterShore extends "res://planet/planets/tidewell/fun_favours.gd":
	var searched: Array[Vector2] = []

	func spot(_site: int, from: Vector3, near: float, far: float, _room: float, _avoid: Array) -> Vector3:
		searched.append(Vector2(near, far))
		return from + Vector3.RIGHT * 122.0 if near <= 122.0 and far >= 122.0 else Vector3.ZERO


## Capture the actual callbacks. The pile can change twice within one delay.
class Pile extends "res://planet/planets/tidewell/fun_favours_seamark.gd":
	var checks: Array[Callable] = []
	var delays: Array[float] = []

	func later(s: float, what: Callable) -> void:
		delays.append(s)
		checks.append(what)

	func _pick(_k: int) -> void:
		pass

	func _stand_pile() -> void:
		pass


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, Engine.time_scale, SaveManager.damage_notice]
	_state = GameState.to_dict()
	_planet = PlanetCfg.current


func before_each() -> void:
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args["hop-skip"] = "1"
	DevHooks.args.erase("fresh")
	DevHooks.args.erase("tw-fun")
	DevHooks.args.erase("tw-favour")
	SaveManager.dev_dir = DEV + str(Time.get_ticks_usec())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.damage_notice = ""


func after_each() -> void:
	Engine.time_scale = 1.0
	await _close()
	SaveManager.finish_write()
	SaveManager.enabled = false
	_wipe(SaveManager.root_dir())


func after_all() -> void:
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	Engine.time_scale = _keep[7]
	SaveManager.damage_notice = _keep[8]
	GameState.from_dict(_state)
	PlanetCfg.current = _planet
	PlanetWords.apply()
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


func test_each_favour_is_post_story_and_pays_once_even_after_reload() -> void:
	assert_has(Fun.switched_on(), "favours")
	var old: Dictionary = GameState.flags.duplicate(true)
	GameState.flags.erase(Fun.STATE)
	GameState.flags.erase(Fun.ANSWERED)
	var sea := Sea.new()
	var favs := Favours.new()
	favs.fun = sea
	favs.id = "favours"
	assert_eq(Favours.ORDER.size(), 8)
	favs.poll(9999.0)
	for id: String in Favours.ORDER:
		favs._open(id)
		assert_false(favs.is_there(id), id)
		favs.finish(id, Vector3.ZERO)
	assert_eq(sea.gifts, 0)
	GameState.flags[Fun.ANSWERED] = true
	var count: int = 0
	for id: String in Favours.ORDER:
		var site: int = favs.site_of(id)
		assert_eq(favs.at_site(site), id, "each island has its own board")
		assert_false(HubPlan.hub_name(Fun.PLANET, site).is_empty())
		for key: String in ["title", "body", "ask", "thanks"]:
			assert_false(str(Words.of(id).get(key, "")).is_empty(), id + " " + key)
		favs.came(site)
		favs._open(id)
		favs._open(id)
		assert_eq(favs.open_one(), id)
		assert_eq(favs._list("asked").count(id), 1)
		favs.left(site)
		GameState.flags[Fun.STATE] = JSON.parse_string(JSON.stringify(GameState.flags[Fun.STATE]))
		favs.came(site)
		assert_true(favs.is_there(id) and not favs.is_done(id), id)
		favs.finish(id, Vector3.ZERO)
		count += 1
		assert_eq(sea.gifts, count, id + " paid")
		favs.left(site)
		GameState.flags[Fun.STATE] = JSON.parse_string(JSON.stringify(GameState.flags[Fun.STATE]))
		favs.came(site)
		favs._open(id)
		favs.finish(id, Vector3.ZERO)
		assert_true(favs.is_done(id) and favs.open_one().is_empty(), id)
		assert_eq(sea.gifts, count, id + " still paid only once")
		assert_eq(favs._list("thanks").count(id), 1)
		favs.left(site)
	favs.free()
	sea.free()
	GameState.flags = old


func test_tern_rocks_looks_past_the_crowded_inner_shore() -> void:
	var sea := Sea.new()
	var shore := OuterShore.new()
	shore.fun = sea
	var site: int = shore.site_of("terns")
	assert_eq(site, 9)
	for what: String in ["board", "posts"]:
		var want: Dictionary = shore.cfg["board"] if what == "board" else shore.cfg["plays"]["terns"]
		var store: Dictionary = {}
		shore.searched.clear()
		var found: Vector3 = await shore._place(store, what, site, float(want["near"]), float(want["far"]), float(want["room"]))
		assert_eq(found, sea.pad(site) + Vector3.RIGHT * 122.0)
		assert_eq(shore.searched.size(), 2, "the original range is always tried first")
		assert_has(store, what)
	shore.searched.clear()
	assert_eq(await shore._place({}, "board", shore.site_of("lantern"), 15.0, 75.0, 1.6), Vector3.ZERO)
	assert_eq(shore.searched, [Vector2(15.0, 75.0)], "other islands are unchanged")
	shore.free()
	sea.free()


func test_naming_the_sardine_tern_first_retires_its_tin() -> void:
	var old: Dictionary = GameState.flags.duplicate(true)
	GameState.flags.erase(Fun.STATE)
	var favs := Favours.new()
	favs.id = "favours"
	var terns := Terns.new()
	terns.host = favs
	terns.id = "terns"
	assert_true(terns._can_take_tin())
	terns.st()["named"] = [2.0]  # a save, with both other posts still empty
	assert_false(terns.is_done())
	assert_false(terns._can_take_tin())
	terns._take_tin()
	assert_false(terns._tin or terns.carries())
	terns.free()
	favs.free()
	GameState.flags = old


func test_only_the_same_balanced_six_can_finish_after_settling() -> void:
	var old: Dictionary = GameState.flags.duplicate(true)
	GameState.flags.erase(Fun.STATE)
	GameState.flags[Fun.ANSWERED] = true
	var sea := Sea.new()
	var favs := Favours.new()
	favs.fun = sea
	favs.id = "favours"
	favs._open("seamark")
	var mark := Pile.new()
	mark.host = favs
	mark.id = "seamark"
	mark.cfg = favs.cfg["plays"][mark.id]
	for k: int in 5:
		mark.pile().append([k, PI if k % 2 == 1 else 0.0])
	mark._settle()
	assert_true(mark.checks.is_empty(), "no timer on a partial load")
	mark.pile().append([5, PI])
	assert_true(mark.lean().length() < mark.may_lean())
	mark._settle()
	mark._take_top()
	mark.pile().append([5, 0.0])
	assert_true(mark.lean().length() > mark.may_lean())
	mark._falling = true
	mark.checks[0].call()
	assert_false(mark.is_done(), "a falling replacement cannot finish")
	mark._falling = false
	mark.pile().pop_back()
	mark.pile().append([5, PI])
	mark._settle()
	mark._take_top()
	mark.pile().append([5, PI])
	mark._settle()
	assert_eq(mark.delays, [1.6, 1.6, 1.6])
	mark.checks[1].call()
	assert_eq(sea.gifts, 0, "even an identical replacement needs its own delay")
	mark.checks[2].call()
	assert_true(mark.is_done())
	mark.checks[2].call()
	assert_eq(sea.gifts, 1)
	mark.free()
	favs.free()
	sea.free()
	GameState.flags = old


func test_short_pipe_routes_do_not_lose_the_valve() -> void:
	var nodes: Dictionary = {"leak": Vector3.UP, "v": Vector3.RIGHT}
	var valve: Array = Pipe.NODES[4]
	assert_eq(Pipe._previous(valve, nodes), "leak")
	nodes["j1"] = Vector3.LEFT
	assert_eq(Pipe._previous(valve, nodes), "j1")
	nodes["j2"] = Vector3.FORWARD
	assert_eq(Pipe._previous(valve, nodes), "j2")
	nodes.erase("j1")
	assert_eq(Pipe._previous(Pipe.NODES[2], nodes), "leak")


func test_the_last_closed_boxes_have_enough_phone_pieces() -> void:
	# The worst search always opens a silent door if one is available.
	var missing: int = Phone.PIECES
	for k: int in Phone.BOXES:
		var left: int = Phone.BOXES - k - 1
		if Phone.is_in(left == 0, left, missing):
			missing -= 1
		assert_true(missing <= left)
	assert_eq(missing, 0)


func test_reading_the_whale_does_not_turn_the_blue_crank() -> void:
	var controls := Interactables.new()
	add_child(controls)
	var pad := Vector3.UP * 1300.0
	for k: int in 3:
		var crank := Marker3D.new()
		controls.add_child(crank)
		crank.global_position = pad + Vector3(Lantern.CRANKS[k].x, 0, Lantern.CRANKS[k].y)
		controls.register(crank, Lantern.CRANK_M, "crank", Callable())
	var cards: Array[Marker3D] = []
	for point: Vector2 in Lantern.CARDS:
		var card := Marker3D.new()
		controls.add_child(card)
		card.global_position = pad + Vector3(point.x, 0, point.y)
		cards.append(card)
		controls.register(card, Lantern.CARD_M, "card", Callable())
	for card: Marker3D in cards:
		for back: float in [0.55, 0.7, 0.85]:
			for drift: float in [-0.15, 0.0, 0.15]:
				var pos: Vector3 = card.global_position + Vector3(-back, 0.8, drift)
				assert_eq(controls.nearest(pos).get("node"), card, "the card in front of Lumi")
	controls.free()


func test_the_shadow_works_both_ways_round() -> void:
	var old: Dictionary = GameState.flags.duplicate(true)
	GameState.flags.erase(Fun.STATE)
	var favs := Favours.new()
	favs.id = "favours"
	var lantern := Lantern.new()
	lantern.host = favs
	lantern.id = "lantern"
	assert_false(lantern.is_picture())
	for i: int in Lantern.STEPS:
		lantern.st()["turns"] = [float(i), float(i), float(i)]
		assert_eq(lantern.is_picture(), i == 0 or i == 6)
		lantern.turns()[1] = (i + 1) % Lantern.STEPS
		assert_false(lantern.is_picture())
	lantern.free()
	favs.free()
	GameState.flags = old


func test_eight_visits_then_a_save_and_eight_returns() -> void:
	var dir: String = SaveManager.root_dir().path_join("p1")
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in ["profile.save", "slot_1.save"]:
		assert_eq(DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE + f), ProjectSettings.globalize_path(dir.path_join(f))), OK, f)
	if not await _continue():
		fail_test("Continue refused the save")
		return
	var wren := _world.get("wren") as Wren
	assert_not_null(wren)
	if wren == null:
		return
	var heard: Array[String] = []
	wren.line_out.connect(func(line: String, _stage: int) -> void: heard.append(line))
	var first: Hands = await _play(false)
	var request: String = str(Words.of("bottles")["ask"]) % HubPlan.hub_name(Fun.PLANET, 6)
	assert_eq(heard.count(request), 1, "WREN actually voiced the first request once")
	assert_true(first.saved, "saved with eight open favours")
	if not first.saved:
		return
	for id: String in Favours.ORDER:
		var progress: Dictionary = Fun.state("favours")["favs"][id]
		assert_true(bool(progress.get("begun", false)) and not bool(progress.get("done", false)), id)
	await _close()
	GameState.new_game()
	if not await _continue():
		fail_test("Continue refused the halfway save")
		return
	await _play(true)
	for id: String in Favours.ORDER:
		var progress: Dictionary = Fun.state("favours")["favs"][id]
		assert_true(bool(progress.get("done", false)), id + " finished after Continue")


func _play(second: bool) -> Hands:
	(_world.get("events") as WorldEvents).active = {}  # the save has a rain shower with 7 s left
	(_world.get("events") as Node).set_process(false)  # keep unrelated supply drops out of the test
	var hands := Hands.new()
	hands.test = self
	hands.second = second
	_world.add_child(hands)
	Engine.time_scale = FAST
	await hands.play("favours")
	Engine.time_scale = 1.0
	return hands


## The title's Continue, as tests/test_old_real_saves.gd has it.
func _continue() -> bool:
	SaveManager.enabled = true
	SaveManager.migrate_to_profiles(SaveManager.root_dir())
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	if not CradleMode.select_world(CradleMode.current_index()):
		return false
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _world.get("objectives") == null or SaveManager.loading() or BuildBudget.active()) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for i: int in 10:
		await get_tree().physics_frame
	return _world.get("orbit") != null and _world.get("objectives") != null and not SaveManager.loading() and not BuildBudget.active()
