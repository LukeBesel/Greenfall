extends GutTest
## [place] WREN's line about each base (story/place_lines.gd, data/place_lines.json): the data
## matches the planets' hubs and the voice rules, and the rule says each line once, one per
## 180 game s, never on top of the arrival title, and lets the half line cover first_clean.

const KINDS: Array[String] = ["first_clean", "night", "half"]

var _saved: Dictionary
var pl: PlaceLines


func before_each() -> void:
	_saved = GameState.to_dict()
	GameState.flags = {}
	pl = PlaceLines.new()
	pl.load_lines()
	autofree(pl)


func after_each() -> void:
	GameState.from_dict(_saved)


## A look at garden_row at time t with nothing in the way; `over` changes keys.
func _o(t: float, over: Dictionary = {}) -> Dictionary:
	var o: Dictionary = {"planet": "verdance", "hub": "garden_row", "now": t, "awake": true, "title_up": false,
		"title_last_t": -INF, "title_shown_t": -INF, "wren_t": -INF, "night": false, "stay_s": 100.0,
		"cleaned": false, "clean": 0.1}
	o.merge(over, true)
	return o


# --- Data ---------------------------------------------------------------------------------------

func test_every_hub_exists_in_its_planet() -> void:
	var planets: Dictionary = Economy.read_json("res://data/planets.json")
	assert_false(pl.lines.is_empty(), "data/place_lines.json loads")
	var n: int = 0
	for p: String in pl.lines:
		if p.begins_with("_"):
			continue
		assert_true(planets.has(p), "planet %s is in data/planets.json" % p)
		var ids: Array = []
		for h: Variant in (planets.get(p, {}) as Dictionary).get("hubs", []):
			ids.append(str((h as Dictionary).get("id", "")))
		for hub: String in pl.for_planet(p):
			assert_true(ids.has(hub), "%s/%s is a hub id of that planet" % [p, hub])
			for kind: String in pl.hub_lines(p, hub):
				assert_true(KINDS.has(kind), "%s/%s: kind %s is first_clean, night or half" % [p, hub, kind])
				n += 1
	assert_gt(n, 20, "the Verdance lines are there")


func test_every_line_keeps_the_voice_rules() -> void:
	for p: String in pl.lines:
		if p.begins_with("_"):
			continue
		for hub: String in pl.for_planet(p):
			for kind: String in pl.hub_lines(p, hub):
				var s: String = str(pl.hub_lines(p, hub)[kind])
				var k: String = PlaceLines.key(p, hub, kind)
				assert_between(s.length(), 12, 110, "%s: 12-110 characters (%d)" % [k, s.length()])
				assert_false(s.contains("!"), "%s: no exclamation mark" % k)
				assert_false(s.contains("—") or s.contains("–"), "%s: no em or en dash" % k)


# --- The rule -----------------------------------------------------------------------------------

func test_each_line_once_and_remembered_in_the_save() -> void:
	assert_eq(pl.decide(_o(100.0, {"night": true})), "night")
	assert_true(PlaceLines.said("verdance", "garden_row", "night"))
	assert_eq(GameState.flags.get("place_said"), ["verdance/garden_row/night"])
	assert_eq(pl.decide(_o(1000.0, {"night": true})), "", "a night line is said once")
	# Through a save file and back: still said.
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.flags = {}
	assert_false(PlaceLines.said("verdance", "garden_row", "night"), "a save without the key: nothing said yet")
	assert_eq(pl.decide(_o(5000.0)), "", "and nothing is due")
	GameState.from_dict(d)
	var fresh := PlaceLines.new()
	autofree(fresh)
	fresh.load_lines()
	assert_eq(fresh.decide(_o(10.0, {"night": true})), "", "said in the loaded save")


func test_one_place_line_per_180_game_seconds() -> void:
	assert_eq(pl.decide(_o(100.0, {"night": true, "clean": 0.6})), "night", "the night line goes first")
	assert_eq(pl.decide(_o(150.0, {"clean": 0.6})), "", "half waits: 50 s after the last")
	assert_eq(pl.decide(_o(279.0, {"clean": 0.6})), "", "179 s: still waiting")
	assert_eq(pl.decide(_o(280.0, {"clean": 0.6})), "half", "180 s: said")
	# Another base's line waits for the same spacing.
	assert_eq(pl.decide(_o(300.0, {"hub": "fairground", "night": true})), "")
	assert_eq(pl.decide(_o(460.0, {"hub": "fairground", "night": true})), "night")


func test_half_drops_first_clean() -> void:
	assert_eq(pl.decide(_o(100.0, {"night": true})), "night")
	# A hex comes clean while the spacing holds; by the time it ends the base is half clean.
	assert_eq(pl.decide(_o(120.0, {"cleaned": true, "clean": 0.45})), "")
	assert_eq(pl.decide(_o(300.0, {"cleaned": true, "clean": 0.55})), "half", "the half line, not first_clean")
	assert_eq(pl.decide(_o(9000.0, {"cleaned": true, "clean": 0.3})), "", "first_clean stays dropped after half")
	assert_false(PlaceLines.said("verdance", "garden_row", "first_clean"))


func test_first_clean_waits_for_the_title_and_then_fires() -> void:
	# The arrival title went up at 100 and was last on screen at 104.
	var o: Dictionary = {"cleaned": true, "title_shown_t": 100.0, "title_last_t": 104.0}
	assert_eq(pl.decide(_o(102.0, o.merged({"title_up": true}, true))), "", "never while the title is up")
	assert_eq(pl.decide(_o(120.0, o)), "", "16 s after the title: too soon")
	assert_eq(pl.decide(_o(124.5, o)), "", "20 s after the title went, but 24.5 s after it came")
	assert_eq(pl.decide(_o(125.0, o)), "first_clean", "25 s after the title: said")


func test_waits_while_wren_is_not_awake_or_just_spoke() -> void:
	assert_eq(pl.decide(_o(100.0, {"clean": 0.5, "awake": false})), "", "no tower, no WREN")
	assert_eq(pl.decide(_o(110.0, {"clean": 0.5, "wren_t": 100.0})), "", "she spoke 10 s ago")
	assert_eq(pl.decide(_o(115.0, {"clean": 0.5, "wren_t": 100.0})), "half", "said once she has been quiet a while")


func test_night_needs_a_while_at_the_base_and_a_night() -> void:
	assert_eq(pl.decide(_o(100.0, {"night": true, "stay_s": 10.0})), "", "just arrived")
	assert_eq(pl.decide(_o(130.0, {"night": false, "stay_s": 40.0})), "", "day: the night line waits for a night")
	assert_eq(pl.decide(_o(900.0, {"night": true, "stay_s": 40.0})), "night")


func test_missing_lines_and_places_say_nothing() -> void:
	# Landing Yard has no first_clean line; a hub with no lines and no hub at all say nothing.
	assert_eq(pl.decide(_o(100.0, {"hub": "landing_yard", "cleaned": true})), "")
	assert_eq(pl.decide(_o(100.0, {"hub": "nowhere", "night": true})), "")
	assert_eq(pl.decide(_o(100.0, {"hub": "", "night": true})), "")
	assert_eq(pl.decide(_o(100.0, {"planet": "ochre", "hub": "garden_row", "night": true})), "")
	assert_false(GameState.flags.has("place_said"), "nothing was marked")
