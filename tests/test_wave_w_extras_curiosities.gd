extends GutTest
## The line on finding a curiosity counts like the Codex page: every planet's finds, of the ones
## that are listed. It read this planet's finds alone, so it began again at 1 after a flight, and
## "Every curiosity on the list is found." could never come: no planet holds them all.

const DONE: String = "Every curiosity on the list is found."

var _kept: Array
var _dev: Dictionary
var _toasts: Array[String] = []


func before_each() -> void:
	_kept = [GameState.flags, GameState.stats, GameState.orbit, GameState.currencies]
	_dev = DevHooks.args.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	GameState.currencies = {}
	DevHooks.args.erase("close-planets")
	DevHooks.args["open-planets"] = true
	_toasts.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	Engine.time_scale = 1.0
	GameState.flags = _kept[0]
	GameState.stats = _kept[1]
	GameState.orbit = _kept[2]
	GameState.currencies = _kept[3]
	DevHooks.args.clear()
	DevHooks.args.merge(_dev)


func _on_toast(text: String, _kind: String) -> void:
	_toasts.append(text)


func _eggs() -> EasterEggs:
	var eggs := EasterEggs.new()
	for e: Dictionary in Codex.egg_defs():
		eggs.defs[str(e["id"])] = e
	add_child_autofree(eggs)
	eggs.set_process(false)
	return eggs


## All of the list but these, brought along from the planets before (LockerItems).
func _brought_along(without: Array = []) -> void:
	var ids: Array = Codex.egg_defs().map(func(e: Dictionary) -> String: return str(e["id"]))
	GameState.flags["museum_eggs"] = ids.filter(func(id: String) -> bool: return not id in without)


func test_the_line_after_a_flight_counts_like_the_codex() -> void:
	GameState.flags["museum_eggs"] = ["duck", "mural"]
	_eggs().found("hopscotch")
	assert_eq(Codex.curiosities_found(), 3)
	var want: String = "(%d / %d)" % [3, Codex.curiosities_total()]
	assert_true(_toasts.any(func(t: String) -> bool: return t.contains(want)), "%s in %s" % [want, _toasts])


func test_the_last_one_on_any_planet_finishes_the_list() -> void:
	_brought_along(["cairn"])
	_eggs().found("cairn")
	assert_eq(Codex.curiosities_found(), Codex.curiosities_total())
	Engine.time_scale = 8.0  # the line waits six seconds for the find's own words
	await wait_seconds(6.5)
	assert_eq(_toasts.count(tr(DONE)), 1)


func test_finding_one_again_elsewhere_does_not_finish_it_twice() -> void:
	_brought_along()
	_eggs().found("cairn")
	Engine.time_scale = 8.0
	await wait_seconds(6.5)
	assert_eq(_toasts.count(tr(DONE)), 0)


func _achievement(id: String) -> Dictionary:
	for a: Dictionary in Achievements.defs():
		if str(a["id"]) == id:
			return a
	return {}


## "Find all N": N is the number there is, not the number there was when the text was written.
func test_the_find_them_all_achievements_ask_for_all_of_them() -> void:
	var home: int = Museum.egg_ids("verdance").size()
	var every := _achievement("curio_all")
	assert_eq(int(every["cond"]["target"]), home)
	assert_true(str(every["desc"]).contains(" %d " % home), str(every["desc"]))
	var wild: int = Codex.egg_defs().filter(func(e: Dictionary) -> bool: return str(e.get("where", "")) == "wild").size()
	assert_eq(int(_achievement("wild_curio_all")["cond"]["target"]), wild)
