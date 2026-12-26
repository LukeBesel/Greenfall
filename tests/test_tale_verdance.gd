extends GutTest
## What the Settlers want to see first: a small thread through Verdance. Cards in the paper trash
## (data/banter.json, card_*), WREN's word about the list on the way to bases 5 and 6
## (data/chapters.json, big_wheel and tall_stack) and one name ticked off on the first way back
## (data/story_arc.json). Each is reached in play, heard once and kept by a save. Then the lines that
## were put right: they are the ones the game really says.

const CARDS: Array[String] = ["card_bed", "card_lake", "card_helper", "card_wheel", "card_late"]

var _saved: Dictionary
var _state: Array


## The tags are set by hand and play is free.
class Free extends Banter:
	var on: Array = []

	func tag(id: String) -> bool:
		return id in on

	func play_free() -> bool:
		return true


class Hud extends Node:
	var notes: Array = []

	func notify(text: String, _kind: String = "info") -> void:
		notes.append(text)


class Yard extends Node:
	var wren: Wren
	var hud: Hud
	var goals: Goals
	var patch: Node3D
	var orbit: Node

	func any_modal_open() -> bool:
		return false


func before_each() -> void:
	_saved = GameState.to_dict()
	_state = [CradleMode.profile, CradleMode.persist, Homeward.hud_override, Objectives.quiet_until_ms, Subtitles.current, PlanetCfg.current, TranslationServer.get_locale()]
	GameState.new_game()
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = 0.046
	Objectives.quiet_until_ms = 0
	Subtitles.current = null
	PlanetCfg.current = "verdance"
	TranslationServer.set_locale("en")


func after_each() -> void:
	GameState.from_dict(_saved)
	CradleMode.profile = _state[0]
	CradleMode.persist = _state[1]
	Homeward.hud_override = _state[2]
	Objectives.quiet_until_ms = _state[3]
	Subtitles.current = _state[4]
	PlanetCfg.current = _state[5]
	TranslationServer.set_locale(_state[6])


func _reload_save() -> void:
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))


# --- The cards ----------------------------------------------------------------------------------

func _talk(on: Array) -> Free:
	var b := Free.new()
	b.on = on
	add_child_autofree(b)
	b.set_process(false)
	b.rng.seed = 11
	return b


func _heard(b: Banter, m: Dictionary) -> void:
	b.playing = m
	b.beat = (m["beats"] as Array).size() - 1
	b._shown = 5.0
	b.stop()


func test_every_card_turns_up_in_the_paper_once_and_a_save_keeps_it() -> void:
	var b := _talk(["juno", "verdance"])
	_heard(b, b.pick(true))  # the first small talk of the game, as ever, is no card
	assert_eq(b.pick(false), {}, "no paper picked up: no card")
	b.on.append("paper")
	var got: Array = []
	for i: int in CARDS.size():
		var m: Dictionary = b.pick(false)
		assert_true(str(m.get("id", "")) in CARDS, "a card in the paper: %s" % m.get("id", "nothing"))
		assert_false(m.get("id", "") in got, "each once")
		got.append(m.get("id", ""))
		_heard(b, m)
		_reload_save()
	assert_eq(got.size(), CARDS.size())
	assert_eq(b.pick(false), {}, "all read, also after loading")


func test_picking_up_paper_on_verdance_is_what_brings_a_card() -> void:
	var b := Banter.new()
	add_child_autofree(b)
	b.set_process(false)
	EventBus.junk_scooped.emit("paper", Vector3.ZERO)
	assert_true(b.tag("paper"))
	assert_true(b.tag("verdance"))
	PlanetCfg.current = "ochre"
	assert_false(b.tag("verdance"), "the Settlers of Verdance wrote them")
	for id: String in CARDS:
		var when: Array = Banter._by_id(id)["when"]
		assert_true("paper" in when and "verdance" in when, id)


# --- WREN's list --------------------------------------------------------------------------------

func _yard() -> Yard:
	var w := Yard.new()
	add_child_autofree(w)
	w.hud = Hud.new()
	w.add_child(w.hud)
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	w.wren.set_process(false)
	return w


func _goal_ids() -> Array[String]:
	var ids: Array[String] = []
	for d: Dictionary in Economy.read_json("res://data/goals.json")["goals"]:
		var id := str(d["id"])
		if not Homeward.goal_hidden(id):
			ids.append(id)
	return ids


## The card at goal `id`, every goal before it done, as a load makes it.
func _at_goal(w: Yard, id: String) -> Objectives:
	var gids := _goal_ids()
	assert_has(gids, id)
	GameState.flags["goals_done"] = gids.slice(0, gids.find(id))
	GameState.flags["objective_step"] = (Economy.read_json("res://data/objectives.json")["objectives"] as Array).size()
	GameState.flags["signal_tower"] = 2
	var o := _load(w)
	assert_eq(w.goals.chain.map(func(d: Dictionary) -> String: return str(d["id"])), gids, "visible goals in file order")
	return o


func _load(w: Yard) -> Objectives:
	for f: String in ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey", "research_grant_v9", "onboard_brief", "wren_briefed"]:
		GameState.flags[f] = true
	w.goals = Goals.new()
	w.goals.world = w
	w.add_child(w.goals)
	w.goals.set_process(false)
	var o := Objectives.new()
	add_child_autofree(o)
	o.set_process(false)
	o.world = w
	o._catch_up()
	o.revealed = true
	return o


func _queued(w: Yard) -> Array:
	return w.wren._queue.map(func(l: Dictionary) -> String: return str(l["text"]))


func _chapter_starts(base_goal: String, first_goal: String, id: String, done: String) -> void:
	# The base still precedes its flight. A side job between them can now close the chapter.
	var ids := _goal_ids()
	var flight := ids.find(first_goal)
	if ids.find(base_goal) < 0 or flight <= ids.find(base_goal):
		fail_test("%s must come before %s" % [base_goal, first_goal])
		return
	var done_goal := ids[flight - 1]
	var w := _yard()
	var o := _at_goal(w, done_goal)
	assert_eq(str(o.current().get("id", "")), done_goal)
	o.complete()
	assert_eq(str(o.current().get("id", "")), first_goal)
	assert_true(str(w.hud.notes[0]).ends_with(done), "the chapter before says what it gave: %s" % w.hud.notes[0])
	o._hold = 0.0
	o._narrate()
	var c: int = Chapters.index_of(id, "verdance")
	assert_eq(o.chapter(), c)
	assert_has(_queued(w), Chapters.line(c, "verdance"), "WREN says it as the flight there comes up")
	o._narrate()
	assert_eq(_queued(w).count(Chapters.line(c, "verdance")), 1, "once")
	_reload_save()
	var again := _yard()
	var next := _load(again)
	next._hold = 0.0
	next._narrate()
	assert_eq(next.chapter(), c, "Continue is in the same chapter")
	assert_does_not_have(_queued(again), Chapters.line(c, "verdance"), "and does not say it again")
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_the_big_wheel_has_its_word_before_the_flight_to_the_fairground() -> void:
	await _chapter_starts("base_4", "hub_fly_5", "big_wheel", "Four bases are awake, and the rocket has a star chart.")


func test_the_tall_stack_has_its_word_before_the_flight_to_stack_works() -> void:
	await _chapter_starts("base_5", "hub_fly_6", "tall_stack", "The Big Wheel turns again, and its lamps are on.")


## A save from before the two chapters: it knows "by_air" and stands at base 6, or beyond.
func test_an_older_save_takes_its_place_without_a_moment() -> void:
	for at: Array in [["hub_wake_6", "tall_stack", ["crash_yard", "voice", "first_crew", "coast", "by_air"]],
		["pct_21", "quarter", ["crash_yard", "voice", "first_crew", "coast", "by_air", "quarter"]]]:
		GameState.flags["chapters_seen"] = (at[2] as Array).duplicate()
		var w := _yard()
		var o := _at_goal(w, at[0])
		assert_eq(o.chapter(), Chapters.index_of(at[1], "verdance"), at[0])
		assert_eq(o._chapter_due, -1)
		assert_true(w.hud.notes.is_empty())
		for id: String in ["big_wheel", "tall_stack"]:
			assert_true(id in (GameState.flags["chapters_seen"] as Array), "%s is not told later" % id)


func test_the_first_way_back_ticks_one_wish_off() -> void:
	var lines: Array = StoryArc.arrive_lines(0)
	assert_eq(lines.size(), 1)
	assert_string_contains(str(lines[0]), "grass")
	assert_string_contains(str(lines[0]), "ticked it off")


# --- The lines that were put right ------------------------------------------------------------------

func test_wren_says_the_new_lines_at_their_signal_stage() -> void:
	var want: Array = [["vision_town", 0, "You have been down it"], ["egg_time_capsule", 2, "started with the ground"],
		["egg_bench_bots", 2, "left them a flower"], ["egg_mailbox", 2, "somebody watered it"], ["egg_microwave", 0, "tell somebody"],
		["egg_odd_sock", 0, "is a start"], ["egg_odd_sock", 1, "They did look"], ["egg_potato", 0, "grow that big"],
		["egg_fishing_net", 0, "Now it can rest"], ["egg_builders_notes", 0, "wrote down"], ["egg_scarecrow", 0, "still on duty"],
		["home_half", 0, "old message here"], ["home_restored", 2, "Planet restored by"]]
	for row: Array in want:
		var wren := Wren.new()
		add_child_autofree(wren)
		wren.set_process(false)
		GameState.flags["signal_tower"] = int(row[1]) + 1
		wren.say(row[0], 1.0, true)
		assert_eq(wren.queued(), 1, row[0])
		if wren.queued() == 1:
			var text: String = wren._queue[0]["text"]
			assert_string_contains(text, row[2])
			assert_false(text.contains("{"), "names are filled in: %s" % text)


## What these said was not so: the first robot is a new one, WREN is "he", the office with its
## papers is gone, the old robots' power ran out, and nothing came down from the ark before Lumi.
func test_what_was_not_so_is_no_longer_said() -> void:
	var gone: Dictionary = {
		"res://data/wren_lines.json": ["One of the old cleaners, working again", "driven down it", "I will try to wake them", "Let's find it", "...signal... old one..."],
		"res://data/eggs.json": ["paperwork", "so it would look fresh when the ark came down"],
		"res://data/homeward.json": ["known she helped"],
		"res://data/codex.json": ["The ark's seed vault carried their eggs"],
		"res://data/story_reasons.json": ["the more the crews can keep clean without you"],
		"res://data/planets.json": ["Its route still leads home"]}
	for path: String in gone:
		var text: String = FileAccess.get_file_as_string(path)
		assert_gt(text.length(), 1000, path)
		for old: String in gone[path]:
			assert_false(text.contains(old), "%s: %s" % [path.get_file(), old])


func test_two_goals_of_the_second_base_no_longer_share_one_reason() -> void:
	assert_ne(Objectives.goal_reason({"id": "base2_3"}), Objectives.goal_reason({"id": "base2_4"}))
	assert_lte(Objectives.goal_reason({"id": "pct_17"}).length(), 80)
