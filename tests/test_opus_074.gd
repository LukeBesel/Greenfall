extends GutTest
## O074 (docs/opus/O074.md): first-use messages can be lost; is a replayable explanation reachable
## before each mechanic is required? Production calls only (Objectives.texts, Subtitles.cut,
## SeedFinds._on_scooped, Wren.say, KeyHints.items_for, Codex.categories). Fixture evidence.

const PLANETS: Array[String] = ["verdance", "tidewell", "rime", "ochre", "anvil"]

var _flags: Dictionary
var _stats: Dictionary
var _upgrades: Dictionary
var _toasts: Array = []


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_upgrades = GameState.upgrades.duplicate(true)
	_toasts.clear()
	if not EventBus.toast.is_connected(_on_toast):
		EventBus.toast.connect(_on_toast)


func after_each() -> void:
	if EventBus.toast.is_connected(_on_toast):
		EventBus.toast.disconnect(_on_toast)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.upgrades = _upgrades


func _on_toast(text: String, kind: String) -> void:
	_toasts.append([text, kind])


func _base_chain() -> Array:
	return (Economy.read_json(Objectives.PATH) as Dictionary).get("objectives", [])


## Every card step on every world carries a why line (the always-on, re-readable explanation; G
## expands it). A step with an empty why is listed with its planet and id.
func test_every_card_step_has_a_why_line() -> void:
	var empty: Array[String] = []
	var n := 0
	for p: String in PLANETS:
		var chain: Array = PlanetSteps.objectives(_base_chain(), p)
		for d: Variant in chain:
			if not (d is Dictionary):
				continue
			n += 1
			var t: Array[String] = Objectives.texts(d)
			gut.p("[o074] %s %-14s title='%s' why='%s'" % [p, str(d.get("id", "")), t[0], t[1].left(90)])
			if t[0].strip_edges() == "":
				empty.append("%s/%s (no title)" % [p, str(d.get("id", ""))])
			elif t[1].strip_edges() == "":
				empty.append("%s/%s" % [p, str(d.get("id", ""))])
	gut.p("[o074] card steps %d, without why %d: %s" % [n, empty.size(), str(empty)])
	assert_gt(n, 40, "all five chains were built")
	assert_eq(empty, [] as Array[String], "every card step has a why line")


## The mechanic-teaching steps name their action on the card (not only in a WREN line or toast).
func test_mechanic_steps_name_their_action_on_the_card() -> void:
	var want := {
		"dump3": "Dump trash", "compartment": "Chest", "baler": "bin", "power": "{cube}", "tower": "Build tab",
		"glim": "Build tab", "hex": "outline", "bench2": "Bot Bay", "robot": "{interact}",
		"haul": "Haul Bug", "base2": "Workshop", "shuttle": "launch pad", "tower2": "Upgrades tab",
		"research1": "Research", "base3": "Upgrades tab",
	}
	for d: Dictionary in _base_chain():
		var id := str(d.get("id", ""))
		if not want.has(id):
			continue
		var raw := Objectives.step_why(d) + " " + str(d.get("hint", ""))
		assert_true(raw.contains(str(want[id])), "%s why names '%s' (%s)" % [id, want[id], raw])
	# Tidewell's own chain re-teaches bales and the scale on the card.
	var tw: Array = PlanetSteps.objectives(_base_chain(), "tidewell")
	var salt: Array = tw.filter(func(d: Dictionary) -> bool: return d.get("id") == "tw_salt")
	assert_eq(salt.size(), 1)
	assert_string_contains(Objectives.step_why(salt[0]), "scale")


## The bar cuts every "hint"/"tip" toast before the first robot (Subtitles.cut), and the toast is
## never shown later: the only gate is the caller's own once flag.
func test_hint_toasts_are_cut_before_the_first_robot() -> void:
	GameState.stats["robots_built"] = 0
	assert_true(Subtitles.cut("A dry old seed, still sealed in its husk. Junk hides a few of these.", "hint"))
	assert_true(Subtitles.cut(Objectives.bale_howto(), "hint"), "the out-of-order Baler how-to is cut too")
	assert_false(Subtitles.cut("x", "info"))
	assert_false(Subtitles.cut("x", "story"))
	GameState.stats["robots_built"] = 1
	assert_false(Subtitles.cut(Objectives.bale_howto(), "hint"))


## FINDING F1: the seed-find explanation sets its once flag, then its "hint" toast is cut when no
## robot exists yet (5 hand-cleaned hexes open the seed tin before any robot is required to be
## built). The next seed find stays silent: the explanation is gone for the save.
func test_seed_find_explanation_is_lost_before_the_first_robot() -> void:
	GameState.flags["seeds_unlocked"] = true
	GameState.flags.erase("seed_find_hint")
	GameState.stats["robots_built"] = 0
	var sf := SeedFinds.new()
	add_child_autofree(sf)
	sf._cfg = {"chance": 1.0, "organic_mult": 1.0, "cooldown_s": 0.0}
	sf._on_scooped("paper", Vector3.ZERO)
	assert_eq(int(GameState.stats.get("seeds_found_rubble", 0)), int(_stats.get("seeds_found_rubble", 0)) + 1, "a seed was found")
	assert_true(bool(GameState.flags.get("seed_find_hint", false)), "once flag spent")
	var hint: Array = _toasts.filter(func(t: Array) -> bool: return str(t[0]).contains("dry old seed"))
	assert_eq(hint.size(), 1, "the explanation was emitted once")
	if hint.size() == 1:
		assert_true(Subtitles.cut(str(hint[0][0]), str(hint[0][1])), "and HUD.show_toast drops it (Subtitles.cut)")
	# After the first robot: the next find says nothing.
	GameState.stats["robots_built"] = 1
	_toasts.clear()
	sf._cooldown = 0.0
	sf._on_scooped("paper", Vector3.ZERO)
	assert_eq(_toasts.filter(func(t: Array) -> bool: return str(t[0]).contains("dry old seed")).size(), 0,
		"F1: no later chance to see it")


## FINDING F2: WREN's "Look for parts in the junk" once flag is spent on the first upgrade even
## when she cannot speak (no Signal Tower yet: Wren.say returns before queueing). The first
## upgrade in the chain (the bigger chest) always comes before the tower.
func test_first_robot_hint_flag_spent_before_wren_can_speak() -> void:
	GameState.flags.erase("wren_hint_robot")
	GameState.flags["signal_tower"] = 0
	var parts0: BigNum = GameState.get_currency("parts")
	GameState.currencies["parts"] = BigNum.from_float(0.0)
	var w := Wren.new()
	add_child_autofree(w)
	var said: Array[String] = []
	w.line_started.connect(func(t: String, _s: int) -> void: said.append(t))
	assert_false(w.awake(), "no tower: WREN is silent")
	EventBus.upgrade_bought.emit("compartment_size", 1)
	assert_true(bool(GameState.flags.get("wren_hint_robot", false)), "once flag spent")
	assert_eq(w._queue.size(), 0, "and nothing was queued, not even in the backlog")
	GameState.currencies["parts"] = parts0


## The fallbacks the card itself carries for F1/F2 and the bale how-to: the parts line under a
## parts-short price, the bale key in the pause key list once the Baler is fitted.
func test_replayable_fallbacks_exist() -> void:
	var keys: Array = KeyHints.items_for(true, true).map(func(it: Array) -> String: return str(it[0]))
	assert_has(keys, "cube", "pause key list names the bale key once the Baler is fitted")
	assert_does_not_have(KeyHints.items_for(true, false).map(func(it: Array) -> String: return str(it[0])), "cube")
	assert_has(keys, "toggle_goals", "and the goals key that unfolds the card's why")
	# The card's parts line is static text in objective_card.gd / objectives.gd situation_hint.
	var src := FileAccess.get_file_as_string("res://ui/objective_card.gd")
	assert_string_contains(src, "Scoop electronics and metal to find Parts.")


## The Codex lists discoveries only. It holds no entry for any mechanic the card requires, so it
## is not a replayable explanation for them (bales, scale, tower, Bot Bay, research, rocket).
func test_codex_has_no_mechanic_category() -> void:
	var ids: Array = Codex.categories().map(func(c: Dictionary) -> String: return str(c["id"]))
	gut.p("[o074] codex categories: %s" % str(ids))
	for k: String in ["mechanics", "howto", "help", "tutorial", "guide"]:
		assert_does_not_have(ids, k)
	var keys: Array = Codex.entries().map(func(e: Dictionary) -> String: return str(e["key"]))
	for k: String in ["bale", "scale", "baler", "signal_tower", "bot_bay", "research", "rocket"]:
		assert_eq(keys.filter(func(x: String) -> bool: return x.ends_with(":" + k)).size(), 0, "no Codex entry for %s" % k)
