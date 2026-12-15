extends GutTest
## [F100] Cross-branch risks of PRs 140, 143 and 147 against this branch (codex/planet-one line).
## The PRs sit on another history and cannot be merged; their changes would be carried over as
## patches. tools/fable/f100/apply_matrix.py says which hunks still fit. These tests reproduce,
## on this branch's real classes, what happens when the hunks that fit are carried over and the
## ones that do not are left behind, and check the candidate that closes each gap.
## Nothing here changes the game.

const StoryHold := preload("res://systems/fable/f100/story_hold.gd")
const RingCompat := preload("res://systems/fable/f100/ring_compat.gd")
const BankGate := preload("res://systems/fable/f100/bank_gate.gd")


class QuietGarden extends Garden:
	func on_paving(_s: int) -> bool:
		return false

	func _update_inst(_s: int) -> void:
		pass


class Yard extends Node:
	var field: SphereField
	var planet: PlanetData
	var view: Node
	var garden: Garden
	var hex_levels: HexLevels

	func set_life(_id: int, _life: float) -> void:
		pass


var _saved: Array


func before_each() -> void:
	_saved = [GameState.world, GameState.orbit, GameState.stats, GameState.flags, Bellford.inst]
	GameState.world = {}
	GameState.orbit = {}
	GameState.stats = {}
	GameState.flags = {}


func after_each() -> void:
	GameState.world = _saved[0]
	GameState.orbit = _saved[1]
	GameState.stats = _saved[2]
	GameState.flags = _saved[3]
	Bellford.inst = _saved[4]


# --- PR 143: story lines held while WREN is silent ------------------------------------------------

func _queued(w: Wren) -> Array:
	return w._queue.map(func(l: Dictionary) -> String: return str(l["text"]))


func test_pr143_held_lines_are_never_said_by_this_branchs_tower() -> void:
	var w := Wren.new()
	add_child_autofree(w)
	assert_false(w.awake(), "no tower yet")
	var lines: Array[String] = ["Tidewell. Rain, islands, and the harbour radio is still on.", "Second arrival line."]
	assert_true(StoryHold.hold(w, lines), "PR 143's block (it fits systems/story_arc.gd here) holds them")
	assert_true(StoryHold.hold(w, lines), "asked twice")
	assert_eq(GameState.flags[StoryHold.HELD_KEY], lines, "held once each, in order")
	# The tower goes up: this branch's own on_signal_raised (PR 143's change to it does not fit).
	GameState.flags["signal_tower"] = 1
	w.on_signal_raised(1)
	assert_true(w.awake())
	assert_eq(GameState.flags.get(StoryHold.HELD_KEY, []), lines, "FINDING: still held after the tower stands")
	for l: String in lines:
		assert_false(l in _queued(w), "FINDING: and never queued to be said")
	assert_eq(GameState.flags.get("wren_backlog"), [], "this branch clears its own backlog here, on purpose ([clarity])")


func test_pr143_candidate_says_the_held_lines_once_after_the_wake_line() -> void:
	var w := Wren.new()
	add_child_autofree(w)
	var lines: Array[String] = ["First held line.", "Second held line."]
	StoryHold.hold(w, lines)
	GameState.flags["signal_tower"] = 1
	w.on_signal_raised(1)
	var before: int = w._queue.size()
	assert_eq(StoryHold.release(w, 1), 2)
	assert_eq(_queued(w).slice(before), lines, "in order, after whatever the tower itself said")
	assert_false(GameState.flags.has(StoryHold.HELD_KEY), "and the flag is gone")
	assert_eq(StoryHold.release(w, 1), 0, "a second call says nothing")
	# A later tier is not the first contact: nothing is replayed there.
	StoryHold.hold(null, lines)
	GameState.flags[StoryHold.HELD_KEY] = ["Late line."]
	assert_eq(StoryHold.release(w, 2), 0)
	assert_true(GameState.flags.has(StoryHold.HELD_KEY))
	# Once he is awake nothing is held at all.
	assert_false(StoryHold.hold(w, lines))


# --- PR 147: the saved watering history ------------------------------------------------------------

func _yard() -> Yard:
	var w: Yard = autofree(Yard.new())
	w.view = w
	var grid := SphereGrid.for_hex_size(3)
	var cells := SphereCells.new(grid.cell_count())
	cells.set_junk(0, 0.0)
	cells.set_junk(1, 0.0)
	cells.set_state(3, PlanetData.State.WATER)
	w.field = SphereField.new(grid, SphereTerrain.new(grid), cells)
	w.planet = PlanetData.new(4471, 3)
	w.planet.junk = cells.junk.duplicate()
	w.planet.state = cells.state.duplicate()
	w.garden = autofree(QuietGarden.new())
	w.garden.world = w
	w.garden.sparse = true
	w.garden.setup()
	w.hex_levels = autofree(HexLevels.new())
	w.hex_levels.world = w
	w.hex_levels.sparse = true
	w.hex_levels.celebrate = false
	w.hex_levels.setup()
	return w


## A save block written by this branch, with two cells that have different histories.
func _written_here() -> Dictionary:
	var hl := _yard().hex_levels
	hl.track_away(PackedInt32Array([0, 1]))
	hl._push(0, 0)
	hl._push(0, 100)
	hl._push(1, 0)
	var d: Dictionary = hl.persist()
	assert_eq((d["rings"] as Dictionary).size(), 2, "both cells have a history")
	return d


func _disk(d: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(d))


func _load_here(block: Dictionary) -> HexLevels:
	GameState.orbit = {"hex_levels": block}
	return _yard().hex_levels


func test_pr147_save_loads_here_without_its_watering_history() -> void:
	var mine: Dictionary = _written_here()
	var same := _load_here(_disk(mine))
	assert_eq(same._ring.size(), 2, "this branch reads its own save")
	assert_eq(same.persist(), mine)
	var theirs: Dictionary = _disk(RingCompat.to_shared(mine))
	assert_true(RingCompat.is_shared(theirs))
	assert_true(theirs.has("ring_bufs") and not ((theirs["rings"]["0"] as Array)[0] is String), "PR 147's form: an index, not the samples")
	var lost := _load_here(theirs)
	assert_engine_error_count(2, "the engine complains once per cell (the index read as base64); the game says nothing")
	assert_eq(lost.levels, same.levels, "the levels survive")
	assert_eq(lost._ring.size(), 0, "FINDING: every cell's history is dropped, without a word")
	assert_ne(lost.persist(), mine)


func test_pr147_candidate_reader_keeps_every_cells_history() -> void:
	var mine: Dictionary = _written_here()
	var theirs: Dictionary = _disk(RingCompat.to_shared(mine))
	var back: Dictionary = RingCompat.to_inline(theirs)
	assert_eq(_disk(back), _disk(mine), "the same block this branch wrote")
	var kept := _load_here(back)
	assert_eq(kept._ring.size(), 2)
	assert_eq(kept.persist(), mine, "cursor, count and samples of both cells")
	assert_eq(RingCompat.to_inline(_disk(mine)), _disk(mine), "a block already in this form is left alone")
	assert_false(RingCompat.is_shared(_disk(mine)))
	# A cell that names a buffer which is not there is left out, the others stay.
	var broken: Dictionary = theirs.duplicate(true)
	(broken["rings"]["1"] as Array)[0] = 7
	assert_eq((RingCompat.to_inline(broken)["rings"] as Dictionary).keys(), ["0"])


# --- PR 140: bank shares follow the departure gate ---------------------------------------------------

func _town(script: GDScript, west_total: int) -> Bellford:
	var town: Bellford = autofree(script.new())
	Bellford.inst = town
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.bridge = autofree(BellfordBridge.new())
	town.totals.west = Vector2i(0, west_total)
	return town


func test_pr140_changes_nothing_at_todays_gate() -> void:
	var gate: float = Homeward.leave_pct(Homeward.planet_index("verdance"))
	assert_almost_eq(gate, BankGate.GATE_REF, 0.0001, "the gate PR 140 was tuned for is today's gate")
	for local: bool in [true, false]:
		GameState.flags = {"wend_local_route": true} if local else {}
		for total: int in [50, 400, 1599, 4000]:
			var here := _town(load("res://planet/bellford/bellford.gd"), total)
			for naive: bool in [true, false]:
				var port := _town(BankGate, total)
				port.set("naive", naive)
				assert_almost_eq(port.west_needed(), here.west_needed(), 0.000001, "west, %d blocks, local %s" % [total, local])
				assert_almost_eq(port.bank_goal(), here.bank_goal(), 0.000001)


func test_pr140_as_written_moves_the_banks_but_not_the_first_job_if_the_gate_moves() -> void:
	GameState.flags = {"wend_local_route": true}
	var here := _town(load("res://planet/bellford/bellford.gd"), 1599)
	assert_eq(roundi(here.west_needed() * 1599), 100, "new landings: 100 blocks before the bridge")
	assert_eq(here._blocks_needed(1599, here.bank_goal()), 32, "and 2% of each bank for the short rocket")
	var naive := _town(BankGate, 1599)
	naive.set("naive", true)
	naive.set("gate_override", 0.25)
	assert_eq(naive._blocks_needed(1599, naive.bank_goal()), 54, "the gate at 25%: the banks follow (x 1.67)")
	assert_eq(roundi(naive.west_needed() * 1599), 100, "FINDING: the west job PR 140 meant to move stays at 100 blocks")
	var port := _town(BankGate, 1599)
	port.set("gate_override", 0.25)
	assert_eq(roundi(port.west_needed() * 1599), 167, "candidate: the block count follows too")
	assert_eq(port._blocks_needed(1599, port.bank_goal()), 54)
	# Older saves (no local route) have the share PR 140 did scale.
	GameState.flags = {}
	var old := _town(BankGate, 1599)
	old.set("gate_override", 0.25)
	assert_almost_eq(old.west_needed(), 0.01 * 0.25 / 0.15, 0.000001)


# --- which hunks fit ---------------------------------------------------------------------------------

func test_patch_fit_matches_the_report_when_the_pr_commits_are_here() -> void:
	var out: Array = []
	var code: int = OS.execute("python3", [ProjectSettings.globalize_path("res://tools/fable/f100/apply_matrix.py"), "--json"], out, true)
	if code != 0:
		pending("PR commits not fetched in this checkout (git fetch origin game/crash-fold game/story-port game/perf-load)")
		return
	var m: Dictionary = JSON.parse_string(str(out[0]).strip_edges().get_slice("\n", 0))
	var state := func(pr: String, path: String) -> String:
		for r: Dictionary in m[pr]:
			if r["path"] == path:
				return str(r["state"])
		return "?"
	assert_eq(state.call("143", "systems/story_arc.gd"), "fits", "the hold")
	assert_eq(state.call("143", "story/wren.gd"), "conflict", "the release")
	assert_eq(state.call("147", "plants/hex_levels.gd"), "fits", "writer and reader travel together")
	assert_eq(state.call("147", "planet/sites/site_reach.gd"), "there", "already on this branch")
	assert_eq(state.call("140", "planet/bellford/bellford.gd"), "conflict")
	assert_eq(state.call("140", "player/patch.gd"), "fits")
