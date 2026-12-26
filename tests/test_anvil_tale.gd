extends GutTest
## Anvil's story as one tale: the counting robot from the driver's book to 100%. The chapters after the
## home light are played on the real card (story/objectives.gd): each line is spoken once, in order, on
## the way from the light to the last goal, also across a save, and an old save hears none of them late.
## The rest holds the facts together that stand in different files.

const DIR: String = "res://data/planets/anvil/"
const Nine := preload("res://planet/planets/anvil/nine_words.gd")
const Light := preload("res://planet/planets/anvil/light_words.gd")
const AFTER: Array = ["open_door", "flower_names", "lost_in_a_garden"]
const LOADED: Array[String] = ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey", "research_grant_v9", "onboard_brief", "wren_briefed"]


class World extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var fleet: Fleet
	var goals: Goals
	var objectives: Objectives
	var wren: Wren
	var hud: Node

	func any_modal_open() -> bool:
		return false


class Notes extends Node:
	var notes: Array = []

	func notify(text: String, _kind: String = "info") -> void:
		notes.append(text)


var _save: Dictionary
var _prev: Array


func before_each() -> void:
	_save = GameState.to_dict()
	_prev = [CradleMode.profile, CradleMode.persist, PlanetCfg.current, HubPlan.active_planet, Subtitles.current, Objectives.quiet_until_ms]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Subtitles.current = null
	Objectives.quiet_until_ms = 0
	var k: int = Homeward.planet_index("anvil")
	Homeward.make_planet_world(k)
	CradleMode.profile["current"] = Homeward.world_of(k)
	Homeward.state().drive = 6
	PlanetCfg.current = "anvil"
	HubPlan.active_planet = "anvil"
	for f: String in LOADED:
		GameState.flags[f] = true
	GameState.flags["signal_tower"] = 3
	GameState.flags["route_ids"] = _ids()
	GameState.flags["route_sites"] = ",".join(HubPlan.entries("anvil").map(func(e: Dictionary) -> String: return str(int(e["site"]))))


func after_each() -> void:
	CradleMode.profile = _prev[0]
	CradleMode.persist = _prev[1]
	PlanetCfg.current = _prev[2]
	HubPlan.active_planet = _prev[3]
	Subtitles.current = _prev[4]
	Objectives.quiet_until_ms = _prev[5]
	GameState.from_dict(_save)


func _ids() -> Array:
	return PlanetSteps.objectives([], "anvil").map(func(d: Dictionary) -> String: return str(d["id"]))


func _chapter(id: String) -> Dictionary:
	return Chapters.entry(Chapters.index_of(id, "anvil"), "anvil")


## The card as a load makes it, with the goals after the story and WREN on the radio.
func _card() -> Objectives:
	var w := World.new()
	w.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	w.hud = Notes.new()
	w.add_child(w.hud)
	w.wren = Wren.new()
	w.wren.world = w
	w.add_child(w.wren)
	w.goals = autofree(Goals.new())
	w.goals.world = w
	w.goals.driven = true
	w.goals.load_chain()
	var o := Objectives.new()
	o.set_process(false)
	o.world = w
	w.objectives = o
	add_child_autofree(o)
	o.set_process(false)
	return o


## The chapter lines WREN has to say once the next card shows (he also answers a milestone now and then).
func _heard(o: Objectives) -> Array:
	var wren: Wren = (o.world as World).wren
	o._hold = 0.0
	o._narrate()
	var lines: Array = Chapters.list("anvil").map(func(ch: Dictionary) -> String: return str(ch["line"]))
	var out: Array = wren._queue.map(func(l: Dictionary) -> String: return str(l["text"])).filter(func(text: String) -> bool: return text in lines)
	wren._queue.clear()
	return out


func _notes(o: Objectives) -> Array:
	return ((o.world as World).hud as Notes).notes


func test_after_the_home_light_the_tale_goes_on_to_the_last_goal() -> void:
	GameState.flags["objective_step"] = _ids().size() - 1
	var o: Objectives = _card()
	assert_eq(_ids()[o.step], "anvil_light_on")
	assert_eq(Chapters.entry(o.chapter())["id"], "home_light")
	_heard(o)
	o.complete()  # the light is lit
	assert_eq(str(_notes(o)[-1]), str(_chapter("home_light")["done"]), "the home light's own last word is shown now")
	assert_eq(Chapters.entry(o.chapter())["id"], "open_door")
	var spoken: Array = _heard(o)
	var goals: Goals = (o.world as World).goals
	var said_at: Array = ["the light"]
	for i: int in goals.chain.size():
		if goals.current().is_empty():
			break  # some "earned" goals are met by the pay of those before them
		var id: String = str(goals.chain[goals.current()[0]]["id"])
		o.complete()
		var now: Array = _heard(o)
		if not now.is_empty():
			said_at.append(id)
		spoken.append_array(now)
	assert_true(goals.current().is_empty(), "every goal is done")
	assert_eq(spoken, AFTER.map(func(c: String) -> String: return str(_chapter(c)["line"])), "each line once, in order")
	assert_eq(said_at, ["the light", "anvil_g_hex300", "anvil_g_hex400"], "with a stretch of cleaning between them")
	for c: String in AFTER.slice(0, 2):
		var told: Array = _notes(o).filter(func(n: String) -> bool: return n.ends_with(str(_chapter(c)["done"])))
		assert_eq(told.size(), 1, "%s: its last word ends one notice" % c)
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_a_save_in_the_middle_keeps_the_chapter_and_says_nothing_twice() -> void:
	GameState.flags["objective_step"] = _ids().size() - 1
	var o: Objectives = _card()
	o.complete()
	while str(Chapters.entry(o.chapter())["id"]) != "flower_names":
		o.complete()
	assert_eq(_heard(o), [str(_chapter("flower_names")["line"])])
	var label: String = o.chapter_label()
	assert_true(label.ends_with("Names for flowers"), label)
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	var again: Objectives = _card()
	assert_eq(again.chapter_label(), label)
	assert_true(_heard(again).is_empty(), "nothing is said twice")
	again.complete()
	assert_true(_heard(again).is_empty(), "nor after the next goal of the same chapter")
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_an_old_save_past_the_light_joins_in_without_late_lines() -> void:
	# From before these chapters: the story is done, half the planet is clean, the home light was the last.
	var ids: Array = Chapters.goal_ids("anvil")
	GameState.flags["objective_step"] = _ids().size()
	GameState.flags["chapters_seen"] = Chapters.list("anvil").map(func(ch: Dictionary) -> String: return str(ch["id"])).slice(0, Chapters.index_of("open_door"))
	GameState.flags["goals_done"] = ids.slice(0, ids.find("anvil_g_pct50") + 1)
	var o: Objectives = _card()
	assert_eq(Chapters.entry(o.chapter())["id"], "flower_names")
	assert_true(_heard(o).is_empty(), "a load plays nothing")
	var spoken: Array = []
	for i: int in ids.find(str(_chapter("lost_in_a_garden")["starts_at"])) - ids.find("anvil_g_pct50") - 1:
		o.complete()
		spoken.append_array(_heard(o))
	assert_eq(spoken, [str(_chapter("lost_in_a_garden")["line"])], "it hears the rest")
	await wait_seconds(Objectives.NEXT_DELAY_S + 0.1)


func test_edwins_letter_reaches_the_counting_robot() -> void:
	# "Someone has to tell the counting robot" is a promise: WREN keeps it once he can talk to the office.
	assert_string_contains(str(_chapter("live_wire")["done"]), "has to tell the counting robot")
	var told: String = str(_chapter("last_furnace")["line"])
	assert_string_contains(told, "Edwin's letter")
	var at: int = Chapters.start_pos(_chapter("last_furnace"), _ids())
	assert_gt(at, _ids().find("anvil_edwin"), "the letter is found by then")
	assert_gt(at, _ids().find("anvil_tower3"), "and the tower reaches the office")


func test_he_is_named_only_after_his_book_was_read() -> void:
	var book: int = _ids().find("anvil_nine_book")
	for id: String in ["gardens", "tall_stack"]:
		assert_gt(Chapters.start_pos(_chapter(id), _ids()), book, id)
		assert_false(str(_chapter(id)["line"]).contains("Someone"), "%s: the player knows who counts" % id)


func test_the_numbers_of_the_gardens_agree() -> void:
	# He has a number on 215 gardens: the pots he orders go on from there, and his last report says so.
	var half: String = str(StoryArc._lines(Homeward.planet_index("anvil"), "half")[0])
	assert_string_contains(half, "215 gardens")
	assert_string_contains(str(Nine.letters()["order"]["body"]), "starting at 216")
	assert_string_contains(str(Homeward.cfg()["docs"]["anvil_half"]["body"]), "215 counts")
	assert_false(half.contains("wants to stop"), "at half he has stopped: the home light came long before")


func test_the_book_explains_the_fresh_wheel_tracks() -> void:
	var body: String = str(Nine.letters()["book"]["body"])
	assert_string_contains(body, "roll the engine out and back")
	assert_lt(body.length(), 800, "the longest paper in the game does not get longer than a page")


func test_nobody_digs_and_glass_is_no_metal() -> void:
	var dig := RegEx.create_from_string("(?i)\\b(dig|digs|digging|dug)\\b")
	for text: String in FileAccess.get_file_as_string("res://planet/planets/anvil/nine_words.gd").split("\n"):
		assert_null(dig.search(text), text)
	for text: String in Light.FILM.values() + [Light.OPENED, Light.LIT, str(_chapter("home_light")["line"])]:
		assert_null(dig.search(text), text)
	assert_false(str(_chapter("home_light")["line"]).contains("metals"), "Ochre sent glass")
