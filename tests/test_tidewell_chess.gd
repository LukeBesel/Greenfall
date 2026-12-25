extends GutTest
## Tidewell's small surprises (planet/planets/tidewell/fun.gd): a part is switched on in its own file.
## And the first of them, the chess game by bottle (fun_chess.gd): its letters are a real game that ends
## in mate, and the whole of it is played on the real planet, with a save, a quit and a Continue after
## the third bottle. The playing is the part's own demo(), driven by tools/tw_fun_preview.gd.
## Everything is in a scratch save folder (SaveManager.dev_dir), never the player's.

const Fun := preload("res://planet/planets/tidewell/fun.gd")
const Part := preload("res://planet/planets/tidewell/fun_part.gd")
const Chess := preload("res://planet/planets/tidewell/fun_chess.gd")
const Words := preload("res://planet/planets/tidewell/fun_chess_words.gd")
const Props := preload("res://planet/planets/tidewell/fun_chess_props.gd")
const SAVE: String = "res://tests/fixtures/old_saves/real/v1223a_tidewell/"
const DEV: String = "tw_chess_test"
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


## Stand-ins for the game's list of what is on (systems/marks/surprises.gd): a clean mark has its moment,
## and an odd find is in Lumi's hands.
class MarkIsOn extends RefCounted:
	static func holds(_world_: Node, _but: Node = null) -> bool:
		return true

	static func on(_world_: Node) -> String:
		return "surprise"


class FindIsOn extends RefCounted:
	static func holds(_world_: Node, _but: Node = null) -> bool:
		return false

	static func on(_world_: Node) -> String:
		return "odd find"


## The chess and what it asks about the sea, without a world.
class Sea extends "res://planet/planets/tidewell/fun.gd":
	var bases: int = 0

	func awake(at: int) -> bool:
		return at <= bases


class Game extends "res://planet/planets/tidewell/fun_chess.gd":
	func purpose_sites() -> int:
		return BOTTLES


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override]
	_state = GameState.to_dict()
	_planet = PlanetCfg.current


func before_each() -> void:
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args["hop-skip"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = DEV
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.damage_notice = ""


func after_each() -> void:
	Engine.time_scale = 1.0
	await _close()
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


# --- The switch ---------------------------------------------------------------------------------------

func test_a_part_is_switched_on_in_its_own_file() -> void:
	var on: Array[String] = Fun.switched_on()
	assert_has(on, "chess")
	assert_does_not_have(on, "regatta", "the races are planet/races")
	for id: String in on:
		var part: GDScript = load(Fun.DIR + "fun_%s.gd" % id)
		assert_eq(part.get_base_script(), Part, "%s is a part" % id)
	var other := GDScript.new()
	other.source_code = "extends RefCounted\n"
	assert_eq(other.reload(), OK)
	assert_false(Fun.in_the_game(other), "a part that doesn't say so stays out")
	var ready_one := GDScript.new()
	ready_one.source_code = "extends RefCounted\nconst %s: bool = true\n" % Fun.SWITCH
	assert_eq(ready_one.reload(), OK)
	assert_true(Fun.in_the_game(ready_one), "one line in its own file is enough")


func test_helpers_and_other_files_are_no_parts() -> void:
	assert_eq(Fun.part_in("fun_chess.gd"), "chess")
	for file: String in ["fun.gd", "fun_part.gd", "fun_chess_words.gd", "fun_chess.gd.uid", "fun_regatta.json", "mail_run.gd"]:
		assert_eq(Fun.part_in(file), "", file)


# --- The game -----------------------------------------------------------------------------------------

func _kind(code: String) -> String:
	return "n" if code == "wduck" else code.substr(1)


## Whether the piece on `from` may go to `to` by how it moves (its own king's safety is asked apart).
func _goes(at: Dictionary, from: String, to: String) -> bool:
	var side: String = str(at[from]).left(1)
	if from == to or str(at.get(to, "-")).left(1) == side:
		return false
	var d := Vector2i(to.unicode_at(0) - from.unicode_at(0), to.unicode_at(1) - from.unicode_at(1))
	var far: int = maxi(absi(d.x), absi(d.y))
	match _kind(at[from]):
		"p":
			var ahead: int = 1 if side == "w" else -1
			if absi(d.x) == 1:
				return d.y == ahead and at.has(to)
			if d.x != 0 or at.has(to):
				return false
			return d.y == ahead or (d.y == 2 * ahead and from[1] == ("2" if side == "w" else "7") and not at.has(_step(from, Vector2i(0, ahead))))
		"n":
			return far == 2 and absi(d.x) + absi(d.y) == 3
		"k":
			return far == 1
		"r":
			if d.x != 0 and d.y != 0:
				return false
		"b":
			if absi(d.x) != absi(d.y):
				return false
		"q":
			if d.x != 0 and d.y != 0 and absi(d.x) != absi(d.y):
				return false
	for k: int in range(1, far):
		if at.has(_step(from, Vector2i(signi(d.x), signi(d.y)) * k)):
			return false
	return true


func _step(from: String, by: Vector2i) -> String:
	return String.chr(from.unicode_at(0) + by.x) + String.chr(from.unicode_at(1) + by.y)


func _in_check(at: Dictionary, side: String) -> bool:
	var king: String = str(at.find_key(side + "k"))
	return at.keys().any(func(sq: String) -> bool: return str(at[sq]).left(1) != side and _goes(at, sq, king))


func _after(at: Dictionary, from: String, to: String) -> Dictionary:
	var next: Dictionary = at.duplicate()
	next[to] = next[from]
	next.erase(from)
	return next


func test_the_letters_are_a_real_game_and_it_ends_in_mate() -> void:
	var at: Dictionary = Props.start()
	assert_eq(at.size(), 32)
	var moves: Array = Words.bottles().map(func(b: Dictionary) -> String: return str(b["uci"]))
	assert_eq(moves.size(), Chess.BOTTLES)
	moves.append(Chess.LAST_MOVE)
	for k: int in moves.size():
		var from: String = str(moves[k]).left(2)
		var to: String = str(moves[k]).right(2)
		var side: String = "w" if k % 2 == 0 else "b"
		assert_eq(str(at.get(from, "")).left(1), side, "move %d is %s's" % [k + 1, side])
		assert_true(_goes(at, from, to), "move %d, %s" % [k + 1, moves[k]])
		at = _after(at, from, to)
		assert_false(_in_check(at, side), "move %d leaves no king standing in check" % (k + 1))
	assert_eq(at[str(Chess.LAST_MOVE).right(2)], "wduck", "the duck has the last word")
	assert_eq(at[Chess.KING_FALLS], "bk")
	assert_true(_in_check(at, "b"))
	var ways_out: Array[String] = []
	for from: String in at.keys().filter(func(sq: String) -> bool: return str(at[sq]).left(1) == "b"):
		for k: int in 64:
			var to: String = _step("a1", Vector2i(k % 8, k / 8))
			if _goes(at, from, to) and not _in_check(_after(at, from, to), "b"):
				ways_out.append(from + to)
	assert_eq(ways_out, [] as Array[String], "Black has no move left")


## A save after any letter sets up the board of that letter.
func test_the_board_can_be_set_up_after_every_move() -> void:
	GameState.flags.erase(Fun.STATE)
	var at: Dictionary = Props.start()
	for k: int in Chess.BOTTLES + 1:
		var got: Dictionary = Chess.replay(k)
		assert_eq(got["at"], at, "after %d moves" % k)
		assert_eq((got["taken"] as Array).size(), 32 - at.size(), "taken after %d moves" % k)
		var next: String = str(Words.bottles()[k]["uci"]) if k < Chess.BOTTLES else Chess.LAST_MOVE
		at = _after(at, next.left(2), next.right(2))
	Fun.state("chess")["mate"] = true
	assert_eq(Chess.replay(Chess.BOTTLES)["at"], at, "after the mate")
	GameState.flags.erase(Fun.STATE)


## Between two letters there is always an awake island where the next one can wash up.
func test_no_letter_is_ever_without_an_island() -> void:
	var sea := Sea.new()
	var game := Game.new()
	game.fun = sea
	game.id = "chess"
	GameState.flags.erase(Fun.STATE)
	GameState.flags.erase(Fun.ANSWERED)
	var had: Array = []
	for k: int in Chess.BOTTLES:
		sea.bases = Chess.FIRST_AWAKE + k if k < Chess.EARLY else Chess.BOTTLES - 1
		if k == Chess.EARLY:
			assert_false(range(Chess.BOTTLES).any(game.due), "the later half waits for the end of the story")
			GameState.flags[Fun.ANSWERED] = true
		var open: Array = range(Chess.BOTTLES).filter(func(i: int) -> bool: return sea.awake(i) and game.due(i))
		assert_false(open.is_empty(), "letter %d has an island" % (k + 1))
		if open.is_empty():
			break
		had.append(float(open[-1]))  # a loaded save has them as floats
		Fun.state("chess")["found"] = had.duplicate()
	assert_false(range(Chess.BOTTLES).any(game.due), "and there is no thirteenth")
	GameState.flags.erase(Fun.STATE)
	GameState.flags.erase(Fun.ANSWERED)
	game.free()
	sea.free()


func test_the_board_has_words_for_every_move() -> void:
	var seen: Array[String] = []
	for k: int in Chess.BOTTLES + 2:
		assert_does_not_have(seen, Words.look(k), "move %d" % k)
		seen.append(Words.look(k))


## Twelve bottles on twelve islands, the board at Corran Rig and the move nobody sent, from a save that
## a player's game wrote at the start of Tidewell. It is saved, closed and continued after three bottles.
func test_a_whole_game_with_a_save_in_the_middle() -> void:
	var dir: String = SaveManager.root_dir().path_join("p1")
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in ["profile.save", "slot_1.save"]:
		assert_eq(DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE + f), ProjectSettings.globalize_path(dir.path_join(f))), OK, f)
	if not await _continue():
		fail_test("Continue refused the save")
		return
	var first: Hands = await _play(false)
	assert_true(first.saved, "saved after three bottles")
	_takes_turns()
	await _close()
	GameState.new_game()
	assert_true(await _continue(), "and continued")
	await _play(true)
	var chess: Dictionary = Fun.state("chess")
	assert_eq((chess["found"] as Array).size(), Chess.BOTTLES)
	assert_true(bool(chess["mate"]) and bool(chess["note"]), "won, and the note in the duck is read")


## One small surprise at a time: ours, the game's others and the races.
func _takes_turns() -> void:
	var fun: Fun = _world.get_node("TideFun")
	var chess: Chess = fun.parts["chess"]
	var list: GDScript = fun._list
	fun._list = null
	assert_true(fun.at_ease() and fun.may_begin() and not fun.surprise_on(), "a free moment")
	chess.moving = true
	assert_true(fun.surprise_on(), "the others see that the pieces move")
	assert_true(fun.at_ease() and not fun.may_begin(), "and no other part begins")
	chess.moving = false
	fun._list = FindIsOn
	assert_true(fun.at_ease() and not fun.may_begin(), "nothing begins beside an odd find")
	fun._list = MarkIsOn
	assert_false(fun.at_ease(), "a clean mark has its moment")
	fun._list = null
	var races: Races = _world.get_node("Races")
	races.run = {"id": "tw_flags"}
	assert_false(fun.at_ease(), "nor during a race")
	races.run = {}
	assert_true(fun.may_begin(), "free again")
	fun._list = list
	fun._quiet_until = 0.0
	fun.radio(["Hello."])
	assert_gt(fun._quiet_until, 0.0, "the radio takes a plain list of lines")


func _play(second: bool) -> Hands:
	(_world.get("events") as WorldEvents).active = {}  # the save has a rain shower with 7 s left
	(_world.get("events") as Node).set_process(false)  # a supply drop is another test's; a bottle waits for its end
	var hands := Hands.new()
	hands.test = self
	hands.second = second
	_world.add_child(hands)
	Engine.time_scale = FAST
	await hands.play("chess")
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
	return true
