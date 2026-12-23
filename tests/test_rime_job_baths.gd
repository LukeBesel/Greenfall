extends GutTest
## [rime-jobs] Thaw Springs' three baths: the sums behind the taps (planet/planets/rime/jobs/baths_rules.gd).

const Rules := preload("res://planet/planets/rime/jobs/baths_rules.gd")

var step: Dictionary


func before_all() -> void:
	for s: Dictionary in HubPlan.chain("rime", 1):
		if s["do"] == "job":
			step = s


func _play(rules: Rules, k: int) -> int:
	var n: int = 0
	while not rules.next_click(k).is_empty() and n < 30:
		var todo: Array = rules.next_click(k)
		assert_true(rules.turn(k, todo[0], todo[1]), "bath %d can be turned that way" % k)
		n += 1
	return n


func test_only_one_setting_makes_all_three_right() -> void:
	var rules := Rules.new(step)
	var found: Array = []
	var each: Array = []
	for h: int in rules.most + 1:
		for c: int in rules.most + 1:
			each.append([h, c])
	for one: Array in each:
		for two: Array in each:
			for three: Array in each:
				rules.taps = [one, two, three]
				if rules.ready(0) and rules.ready(1) and rules.ready(2):
					found.append([one, two, three])
	assert_eq(found, [[rules.answer(0), rules.answer(1), rules.answer(2)]])


func test_played_in_order() -> void:
	var rules := Rules.new(step)
	for k: int in 3:
		assert_false(rules.ready(k), "bath %d is wrong as it is found" % k)
	_play(rules, 0)
	assert_true(rules.ready(0))
	_play(rules, 1)
	assert_true(rules.ready(1), "right before the big one draws from it")
	assert_eq(rules.taps[1], Rules._ints(step["pools"][1]["first"]))
	_play(rules, 2)
	assert_true(rules.right(2))
	assert_false(rules.right(1), "the big bath drew the middle one down")
	assert_false(rules.ready(2))
	_play(rules, 1)
	assert_true(rules.ready(2))


func test_the_marks_stay_on_the_board() -> void:
	var rules := Rules.new(step)
	for k: int in 3:
		for v: int in [rules.want_heat(k), rules.want_water(k), rules.heat(k), rules.water(k)]:
			assert_between(v, 0, Rules.MARKS)


func test_a_tap_stops_at_its_ends() -> void:
	var rules := Rules.new(step)
	assert_false(rules.turn(0, Rules.HOT, -1), "shut is shut")
	for n: int in rules.most:
		assert_true(rules.turn(0, Rules.HOT, 1))
	assert_false(rules.turn(0, Rules.HOT, 1), "open is open")
	assert_eq(rules.clicks[0], rules.most, "a stopped wheel is no try")


func test_help_comes_and_is_true() -> void:
	var rules := Rules.new(step)
	for k: int in 3:
		assert_eq(rules.help(k), 0)
		assert_gt(int(step["pools"][k]["help"][0]), 4, "not at once")
		rules.clicks[k] = int(step["pools"][k]["help"][0])
		assert_eq(rules.help(k), 1)
		rules.clicks[k] = int(step["pools"][k]["help"][1])
		assert_eq(rules.help(k), 2)


func test_a_save_comes_back() -> void:
	var rules := Rules.new(step)
	rules.turn(0, Rules.HOT, 1)
	rules.turn(1, Rules.COLD, -1)
	var saved: Dictionary = {}
	rules.write_state(saved)
	var back := Rules.new(step)
	back.read_state(JSON.parse_string(JSON.stringify(saved)), [false, false, false])
	assert_eq(back.taps, rules.taps)
	assert_eq(back.clicks, rules.clicks)
	assert_eq(typeof(back.taps[0][0]), TYPE_INT)


func test_old_saves_show_it_finished() -> void:
	var rules := Rules.new(step)
	rules.read_state({}, [true, true, true])
	for k: int in 3:
		assert_true(rules.ready(k))
	rules = Rules.new(step)
	rules.read_state({}, [true, true, false])
	assert_true(rules.ready(0) and rules.ready(1))
	assert_false(rules.ready(2))


func test_all_words_are_there() -> void:
	var words: Array = [step["text"], step["done"], step["hint"], step["duck"]["toast"]]
	for p: Dictionary in step["pools"]:
		words.append(p["text"])
		words.append_array(p["lines"])
		assert_eq((p["lines"] as Array).size(), 2)
		if p.has("toast"):
			words.append(p["toast"])
		if p.has("first"):
			words.append(p["hint"])
	for w: String in words:
		assert_between(w.length(), 10, 89, w)
		assert_false(w.contains(" - ") or w.contains("—") or w.contains("–"), w)
	assert_eq(words.filter(func(w: String) -> bool: return w.contains("%d")).size(), 1)
