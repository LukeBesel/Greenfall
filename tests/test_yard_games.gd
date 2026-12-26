extends GutTest
## The yard games (planet/games/, data/yard_games.json) and throwing trash.

const Thrown := preload("res://planet/games/thrown.gd")
const Arm := preload("res://planet/games/throw_arm.gd")
const LockerItems := preload("res://systems/locker_items.gd")

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats


func test_every_game_is_there_and_unlocks_something() -> void:
	var seen: Dictionary = {}
	for d: Dictionary in YardGames.all():
		var id: String = d["id"]
		assert_false(seen.has(id), "%s once" % id)
		seen[id] = true
		assert_true(ResourceLoader.exists("res://planet/games/%s.gd" % d["script"]), "%s: its script" % id)
		for key: String in ["name", "how", "unlock", "told", "perk"]:
			assert_ne(str(d.get(key, "")), "", "%s: %s" % [id, key])
		assert_gt(int(d["master"]), int(d["pass"]) * 2, "%s: the first win is easy, the second mark is not" % id)
		assert_false(YardGames.perk(d["perk"]), "%s: closed in a new game" % id)
		GameState.flags["games_won"] = [id]
		assert_true(YardGames.perk(d["perk"]), "%s: open once it is won" % id)
		GameState.flags = {}


func test_every_master_hat_is_in_the_locker_and_has_a_shape() -> void:
	for d: Dictionary in YardGames.all():
		if not d.has("hat"):
			continue
		var hat: Dictionary = LumiStyle.option("head", d["hat"])
		assert_false(hat.is_empty(), d["id"])
		assert_eq(str(hat["unlock"]["cond"]["key"]), "game_%s_master" % d["id"])
		assert_true(FileAccess.get_file_as_string("res://player/lumi_hats.gd").contains('"%s":' % hat["build"]), "%s: built" % d["hat"])


func test_the_first_win_of_the_toss_needs_no_luck() -> void:
	var d: Dictionary = YardGames.all().filter(func(g: Dictionary) -> bool: return g["id"] == "toss")[0]
	var near: int = int(d["rows"][0]["points"])
	assert_lte(float(d["pass"]) / near, float(d["throws"]) * 0.7, "hits on the near Scoopie alone are enough")
	var most: int = int(d["throws"]) * (int(d["rows"][2]["points"]) + 1)
	assert_lte(int(d["master"]), most / 2, "and the master score leaves room for misses")


func test_a_piece_flies_the_way_the_arc_shows() -> void:
	var p := Vector3(0, 1840, 0)
	var v := Vector3(0, 14.8, -14.8)
	for k: int in 200:
		var next: Array[Vector3] = Thrown.fly(p, v, 1.0 / 60.0)
		p = next[0]
		v = next[1]
		if p.length() < 1840.0:
			break
	assert_almost_eq(Thrown.along(Vector3(0, 1840, 0), p), 21.9, 0.6, "v squared over gravity at 45 degrees")
	assert_almost_eq(Thrown.along(Vector3(0, 1840, 0), Vector3(0, 1845, -10)), 10.0, 0.1, "measured along the ground, not up")


func test_looking_up_throws_higher() -> void:
	assert_almost_eq(rad_to_deg(Arm.rise(-0.06)), 45.0, 1.0, "as far as it goes with the view at its highest")
	assert_lt(Arm.rise(-0.5), 0.12)
	assert_gt(Arm.rise(-0.5), 0.0)


func test_a_throw_is_kept_only_when_it_is_longer() -> void:
	assert_true(YardGames.note_throw("far", 21.38))
	assert_false(YardGames.note_throw("far", 20.0))
	assert_almost_eq(YardGames.throw_best("far"), 21.38, 0.011)
	assert_eq(YardGames.throw_best("bin"), 0.0)
	assert_almost_eq(float(GameState.stats["throw_far_m"]), 21.38, 0.011)


func test_the_two_long_throws_are_secret_until_done() -> void:
	for id: String in ["throw_far", "throw_bin"]:
		var a: Dictionary = Achievements.def(id)
		assert_true(Achievements.secret(a), id)
		assert_false(Achievements.on_steam(a), "%s: Steam's list is full" % id)
		assert_false(Achievements.met(a))
	YardGames.note_throw("far", 36.0)
	Achievements.check_all(100.0)
	assert_true(Achievements.is_unlocked("throw_far"))
	assert_false(Achievements.secret(Achievements.def("throw_far")), "now the Codex tells what it was")
	assert_false(Achievements.is_unlocked("throw_bin"))


func test_what_was_won_travels_with_lumi() -> void:
	var profile: Dictionary = {}
	var here: Dictionary = {"games_won": ["toss"], "throw_best": {"far": 3000, "bin": 900}}
	LockerItems.archive(profile, here)
	var there: Dictionary = {"throw_best": {"far": 1200, "bin": 1500}}
	LockerItems.restore(profile, there, {})
	assert_eq(there["games_won"], ["toss"])
	assert_eq(there["throw_best"], {"far": 3000, "bin": 1500})


func test_no_game_is_on_in_a_world_without_games() -> void:
	var world: Node = autofree(Node.new())
	assert_false(YardGames.running(world))
	assert_false(YardGames.on_screen(world))
	assert_false(Races.running(world))


func test_a_base_on_rime_keeps_level_ground_for_its_game() -> void:
	var d: Dictionary = YardGames.all().filter(func(g: Dictionary) -> bool: return g["id"] == "snow")[0]
	var flats: Array[Vector3] = YardGames.flats("rime", str(HubPlan.entry("rime", int(d["site"]))["id"]))
	assert_gt(flats.size(), 2)
	assert_lt(Vector2(flats[1].x - d["at"][0], flats[1].y - d["at"][1]).length(), 0.01, "round its line")
	assert_eq(YardGames.flats("rime", "drill_camp").size(), 0, "and only there")
