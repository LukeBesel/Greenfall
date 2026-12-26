extends GutTest
## Test every state the handles can reach, including wrong turns, detours
## and a JSON round trip after every single move.

const Rules := preload("res://planet/planets/anvil/fun/favour_rules.gd")
const Words := preload("res://planet/planets/anvil/fun/favour_words.gd")
const COUNTS := {4: 11, 6: 7, 8: 4, 9: 48, 11: 8, 14: 30}


func test_no_crew_can_be_left_with_an_impossible_job() -> void:
	assert_eq(Rules.SITES.size(), 6)
	for i: int in Rules.SITES:
		assert_false(HubPlan.hub_name("anvil", i).is_empty())
		assert_false(Words.note(i).is_empty())
		assert_false(Words.thanks(i).is_empty())
		var first: Array = Rules.start(i)
		assert_false(Rules.solved(i, first))
		var queue: Array = [first]
		var seen: Dictionary = {}
		var back: Dictionary = {}
		var complete: Array[String] = []
		while not queue.is_empty() and seen.size() <= int(COUNTS[i]):
			var p: Array = queue.pop_back()
			var id: String = str(p)
			if seen.has(id):
				continue
			seen[id] = true
			if Rules.solved(i, p):
				complete.append(id)
			for k: int in 3:
				if not Rules.solved(i, p):
					assert_false(Words.prompt(i, p, k, true).is_empty())
				var after: Array = Rules.advance(i, p, k)
				assert_eq(str(p), id, "move left the original alone")
				if Rules.solved(i, p):
					assert_eq(after, p, "a finished bench stays as it was")
				var saved: Dictionary = JSON.parse_string(JSON.stringify({"work": after}))
				assert_eq(Rules.read(i, saved), after)
				var next_id: String = str(after)
				if not back.has(next_id):
					back[next_id] = []
				back[next_id].append(id)
				queue.append(after)
		assert_eq(seen.size(), int(COUNTS[i]), "all states at base %d" % i)
		var possible: Dictionary = {}
		while not complete.is_empty():
			var id: String = complete.pop_back()
			if possible.has(id):
				continue
			possible[id] = true
			for previous: String in back.get(id, []):
				complete.append(previous)
		assert_eq(possible.size(), seen.size(), "a way home from each state at %d" % i)


func test_flues_share_dirt_until_the_damper_is_closed() -> void:
	var p: Array = Rules.advance(Rules.FLUES, [2, 2, 1], 0)
	assert_eq(p, [1, 3, 1])
	p = Rules.advance(Rules.FLUES, p, 1)
	assert_eq(Rules.advance(Rules.FLUES, p, 2), [1, 2, 0])
	assert_false(Rules.solved(Rules.FLUES, [0, 0, 0]))


func test_barges_need_their_ropes_and_the_right_order() -> void:
	var p: Array = Rules.start(Rules.CUT)
	assert_eq(Rules.advance(Rules.CUT, p, 1), p)
	assert_false(Rules.solved(Rules.CUT, [1, 2, 3, 0]))
	assert_true(Rules.solved(Rules.CUT, Rules.advance(Rules.CUT, [1, 2, 3, 0], 1)))


func test_broken_work_does_not_become_an_index_or_a_mesh_count() -> void:
	for work: Array in [[4], [null], [-1], [1.5], ["two"], [0, 1]]:
		assert_eq(Rules.read(Rules.SMELT, {"work": work}), Rules.start(Rules.SMELT))
	assert_eq(Rules.read(Rules.CUT, {"work": [2, 2, 3, 0]}), Rules.start(Rules.CUT))
	assert_eq(Rules.read(Rules.QUARRY, {"work": [9999999]}), Rules.start(Rules.QUARRY))
	assert_eq(Rules.read(Rules.FLUES, {"work": [3, 2, 0]}), Rules.start(Rules.FLUES))
	assert_eq(Rules.read(Rules.STACK, {"work": [48]}), Rules.start(Rules.STACK))
	assert_eq(Rules.read(Rules.RAIN, {"work": [2, 4]}), Rules.start(Rules.RAIN))
