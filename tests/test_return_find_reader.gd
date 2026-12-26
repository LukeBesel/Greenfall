extends GutTest
## These fixtures also run before any of the planets gets its return entries.

class Yard extends Node:
	var objectives: Objectives
	var field: HexField


const PLANET := "ochre"
var _flags: Dictionary
var _catalogue: Array


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}
	_catalogue = Treasures.others(PLANET)


func after_each() -> void:
	GameState.flags = _flags
	Treasures._others[PLANET] = _catalogue


func test_original_indices_including_the_disc_survive_new_rows() -> void:
	var t: Treasures = autofree(Treasures.new())
	t.hub_index = 2
	var a := {"id": "first", "site": 2}
	var b := {"id": "second", "site": 2}
	var disc := {"id": "cd:old", "cd": "old", "site": 2}
	var extra := {"id": "later", "site": 2, "after_story": true}
	var last := {"id": "last", "site": 2, "after_story": true}
	var away := {"id": "distant", "site": 1, "after_story": true}
	var saved := t._site_plan([a, b, disc])
	assert_eq_deep(saved, [a, b, disc])
	var plan := t._site_plan([a, extra, away, b, last, disc])
	assert_eq_deep(plan.slice(0, saved.size()), saved)
	assert_eq_deep(plan.slice(saved.size()), [extra, last])
	assert_eq_deep(GameState.flags, {})


func test_only_the_local_finished_chain_and_a_clean_hex_reveal_a_return_find() -> void:
	var yard: Yard = autofree(Yard.new())
	yard.field = HexField.new()
	yard.field.hex_clean = PackedByteArray([1])
	var t: Treasures = autofree(Treasures.new())
	t.world = yard
	var early := {"id": "here", "hex": 0, "def": {"reveal": "clean"}}
	var extra := {"id": "later", "hex": 0, "def": {"reveal": "clean", "after_story": true}}
	assert_true(t._shown(early))
	assert_false(t._shown(extra))
	var story: Objectives = autofree(Objectives.new())
	yard.objectives = story
	story.world = yard
	assert_false(t._shown(extra), "the story has not loaded")
	story.chain = [{"id": "a"}, {"id": "b"}]
	story.step = 1
	assert_false(t._shown(extra), "the last card is still up")
	story.step = 2
	assert_true(t._shown(extra), "no flight or reload needed")
	yard.field.hex_clean[0] = 0
	assert_false(t._shown(extra), "still buried")
	yard.field.hex_clean[0] = 1
	story.world = null
	assert_false(t._shown(extra), "old host")
	assert_eq_deep(GameState.flags, {})


func test_stamp_survives_load_without_giving_away_a_slot(flag: String = use_parameters(["museum_ochre", "museum_complete"])) -> void:
	Treasures._others[PLANET] = [{"id": "a"}, {"id": "b"}, {"id": "back", "after_story": true}]
	var exhibit := Museum.exhibit("things_ochre")
	GameState.flags = {"treasures": ["a", "b"]}
	assert_false(Museum.is_full(exhibit), "without a stamp a new collection must fill all slots")
	GameState.flags[flag] = true
	var wire := JSON.stringify(GameState.flags)
	GameState.flags = JSON.parse_string(wire)
	assert_true(Museum.is_full(exhibit))
	assert_eq(Museum.filled([exhibit]), 1)
	assert_eq(Museum.progress(exhibit), Vector2i(2, 3))
	assert_eq_deep(GameState.flags, JSON.parse_string(wire))
	GameState.flags["treasures"] = ["a", "back"]
	assert_false(Museum.is_full(exhibit), "a missing old item is still missing")
	GameState.flags = {"treasures": ["a", "b", "back"]}
	assert_true(Museum.is_full(exhibit))
	assert_eq(Museum.progress(exhibit), Vector2i(3, 3))
