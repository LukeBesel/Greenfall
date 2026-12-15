extends GutTest
## F070. The player who missed every temporary line (tools/fable/f070/persisted_player.gd; docs/fable/F070.md).

const Player := preload("res://tools/fable/f070/persisted_player.gd")

var _save: Dictionary
var _research: Dictionary
var _active: String
var _profile: Dictionary
var _persist: bool
var m: RefCounted


func before_each() -> void:
	_save = GameState.to_dict().duplicate(true)
	_research = Research.state().duplicate(true)
	_active = HubPlan.active_planet
	_profile = CradleMode.profile.duplicate(true)
	_persist = CradleMode.persist
	m = Player.new()


func after_each() -> void:
	m.free_nodes()
	GameState.from_dict(_save)
	var st := Research.state()
	st.clear()
	st.merge(_research)
	Research.reload()
	HubPlan.active_planet = _active
	HubPlan.reload()
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	Homeward.hud_override = -1.0


## `runs` seeded games: up to 14 random legal actions (a Continue after one in five), then the
## persisted-only player takes over. Returns {ok, how: {firmness: moves}, by: {surface: moves}, stuck: {why: [n, scramble, moves]}}.
func _games(runs: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	var out := {"ok": 0, "how": {}, "by": {}, "stuck": {}, "moves": 0}
	for run: int in runs:
		rng.seed = 7000 + run
		m.start_attempt("hub_fly_2", run % 5 == 4)
		m.tick()
		var scramble: Array = []
		for n: int in rng.randi_range(0, 14):
			var open: Array[String] = m.actions()
			if open.is_empty() or m.finished():
				break
			var a: String = open[rng.randi_range(0, open.size() - 1)]
			m.act(a)
			if rng.randf() < 0.2:
				m.do_continue()
			m.tick()
			scramble.append(a)
		var r: Dictionary = m.play()
		if r.ok:
			out.ok += 1
		else:
			var k := "%s | %s" % [r.stuck.get("how", "?"), r.stuck.get("by", "?")]
			if not out.stuck.has(k):
				out.stuck[k] = [0, " > ".join(scramble), " > ".join(r.trace.map(func(t: Dictionary) -> String: return str(t.action)))]
			out.stuck[k][0] += 1
		for t: Dictionary in r.trace:
			out.moves += 1
			out.how[t.how] = int(out.how.get(t.how, 0)) + 1
			var b := "%s | %s" % [t.how, str(t.by)]
			out.by[b] = int(out.by.get(b, 0)) + 1
	return out


func _print(name: String, runs: int, g: Dictionary) -> void:
	print("[f070] %s: %d runs, %d reached the open gate, %d moves: %s" % [name, runs, g.ok, g.moves, str(g.how)])
	var keys: Array = g.by.keys()
	keys.sort()
	for k: String in keys:
		print("[f070]   x%d  %s" % [g.by[k], k])
	for k: String in g.stuck:
		print("[f070] STUCK x%d  %s  after [%s] then [%s]" % [g.stuck[k][0], k, g.stuck[k][1], g.stuck[k][2]])


func _runs() -> int:
	return int(OS.get_environment("F070_RUNS")) if OS.get_environment("F070_RUNS") != "" else 1000


func test_what_stays_on_screen_is_enough_from_any_scrambled_state() -> void:
	var g := _games(_runs())
	_print("all surfaces", _runs(), g)
	assert_eq(g.ok, _runs(), "every game reaches the open leave gate")
	assert_eq(g.stuck.size(), 0, "no state needs a guess or a remembered line")
	assert_false(g.how.has(Player.GUESS))
	assert_lt(float(g.how.get(Player.INFERRED, 0)) / float(g.moves), 0.03, "few moves need two surfaces joined")


## The card's text does not name the town on the flight and wake steps. The rocket list's tag does.
func test_without_the_rocket_list_tag_the_card_alone_leaves_a_guess() -> void:
	m.off.assign(["list_tag"])
	var g := _games(40)
	_print("no NEXT STOP tag", 40, g)
	assert_lt(g.ok, 40, "the card text alone is not enough")
	assert_gt(g.stuck.size(), 0)


func test_a_fresh_game_is_named_move_by_move() -> void:
	m.start_attempt("hub_fly_2")
	var r: Dictionary = m.play()
	assert_true(r.ok)
	var moves: Array = r.trace.map(func(t: Dictionary) -> String: return str(t.action))
	print("[f070] fresh game: %s" % " > ".join(moves))
	assert_eq(moves.slice(0, 5), ["walk:9", "restore", "rocket", "fly:7", "restore"], "walk, coil, rocket, the failed flight, the frame")
	for t: Dictionary in r.trace:
		assert_ne(t.how, Player.GUESS)
