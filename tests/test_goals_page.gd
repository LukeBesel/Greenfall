extends GutTest
## Juno's Goals page (ui/goals_page.gd): what it lists, and that it never names a step to come.


class StubHub extends JunoHub:
	func _ready() -> void:
		pass


class StubWorld extends Node:
	var objectives: Objectives
	var goals: Goals
	var hud: Node = null
	var orbit: Node = null
	var tutorial: Node = null
	var fleet: Node = null


var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	GameState.flags.erase("chapters_seen")


func after_each() -> void:
	GameState.flags = _flags


func _story(id: String) -> Objectives:
	var o := Objectives.new()  # not in the tree: only its lists are read
	autofree(o)
	o.chain = PlanetSteps.objectives(Economy.read_json("res://data/objectives.json")["objectives"], "verdance")
	o.step = o._chain_ids().find(id)
	return o


func test_done_steps_are_ticked_and_later_ones_only_counted() -> void:
	var o := _story("compartment")
	var s := GoalsPage.steps_of(o)
	assert_eq(s.done, ["Fill the trash bin 3 times"])
	assert_eq(s.now, "Buy a bigger chest")
	assert_eq(s.later, 2, "the Baler and the bales: counted, not named")


func test_a_chapter_lists_its_own_steps_only() -> void:
	var o := _story("tower")
	var s := GoalsPage.steps_of(o)
	assert_eq(s.done, [], "the yard's steps belong to the chapter before")
	assert_eq(s.now, "Build the signal tower")
	assert_gt(int(s.later), 0)


func test_the_page_shows_the_goal_its_reason_and_the_chapter() -> void:
	var w: StubWorld = add_child_autofree(StubWorld.new())
	var o := _story("compartment")
	o.world = w
	o.revealed = true
	w.objectives = o
	var hub: StubHub = autofree(StubHub.new())
	hub.world = w
	var page: GoalsPage = add_child_autofree(GoalsPage.new(hub))
	page.refresh()
	assert_eq(page._title.text, "Buy a bigger chest")
	assert_string_contains(page._why.text, "Chest Size")
	assert_eq(page._chapter.text, "Chapter 1 · The crash yard")
	assert_eq(page._steps.get_child_count(), 3, "one done, this one, and one line for the rest")
