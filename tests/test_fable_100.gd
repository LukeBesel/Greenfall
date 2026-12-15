extends GutTest
## F100: PRs 140, 143 and 147 against this branch. Each test runs one fixture through the game
## script of this checkout and through the same script as a pull request (or the proposed
## compatible patch) would leave it, built in memory by systems/fable/f100/variant.gd from the
## patch files in tools/fable/f100/patches/. Nothing is merged and no game file is changed.
## A variant that cannot be built (no `patch` tool, or the branch moved and a patch no longer
## applies) marks its test pending: not measured is never reported as a pass.

const Variant100 := preload("res://systems/fable/f100/variant.gd")
const RingSave := preload("res://systems/fable/f100/ring_save.gd")
const PATCHES := "res://tools/fable/f100/patches/"
const HEX_LEVELS := "res://plants/hex_levels.gd"
const BELLFORD := "res://planet/bellford/bellford.gd"
const WREN := "res://story/wren.gd"
const STORY_ARC := "res://systems/story_arc.gd"


class FakeView:
	extends RefCounted
	var lives: Dictionary = {}
	func set_life(id: int, life: float) -> void:
		lives[id] = life


class FakeWorld:
	extends Node
	var field: HexField
	var view := FakeView.new()
	var planet: PlanetData
	var slice_cells := PackedInt32Array()
	var garden: Garden
	var hex_levels: Node


class Bag:
	extends Node
	var wren: Node


var _cur: Dictionary
var _stats: Dictionary
var _world_state: Dictionary
var _flags: Dictionary
var _starter: Dictionary
var _inst: Bellford


func before_each() -> void:
	AutoGrow.force = 0
	_cur = GameState.currencies.duplicate()
	_stats = GameState.stats.duplicate(true)
	_world_state = GameState.world.duplicate(true)
	_flags = GameState.flags
	_inst = Bellford.inst
	_starter = (BellfordRiver.cfg().get("starter", {}) as Dictionary).duplicate(true)
	GameState.world = {}
	GameState.flags = {}


func after_each() -> void:
	AutoGrow.force = -1
	GameState.currencies = _cur
	GameState.stats = _stats
	GameState.world = _world_state
	GameState.flags = _flags
	Bellford.inst = _inst
	BellfordRiver.cfg()["starter"] = _starter


func _variant(source: String, patch: String, swaps: Dictionary = {}) -> GDScript:
	var s: GDScript = Variant100.plain(source, swaps) if patch == "" else Variant100.build(source, PATCHES + patch, swaps)
	if s == null:
		pending("variant not built: %s" % Variant100.error)
	return s


# --- PR 147: the saved sustain rings ---------------------------------------------------------------

func _world() -> FakeWorld:
	var w := FakeWorld.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	w.field = HexField.new(2, 10.0, 5)
	w.field.generate(types, Vector2i(5, 8))
	w.planet = PlanetData.new(5, 3, 10.0)
	w.planet.generate()
	w.slice_cells.resize(w.field.hex_count())
	for i: int in w.field.hex_count():
		w.slice_cells[i] = i
	add_child_autofree(w)
	w.garden = Garden.new()
	w.garden.world = w
	w.add_child(w.garden)
	w.garden.setup()
	w.garden.set_process(false)
	return w


func _levels(w: FakeWorld, script: GDScript) -> Node:
	var hl: Node = script.new()
	hl.world = w
	hl.celebrate = false
	w.add_child(hl)
	hl.setup()
	hl.set_process(false)
	w.hex_levels = hl
	return hl


## Cleans and plants `hid` and keeps it watered for `seconds` of the sustain window.
func _grow(w: FakeWorld, hl: Node, hid: int, seconds: int) -> void:
	for pid: int in w.field.hex_pieces[hid].duplicate():
		w.field.remove_piece(pid)
	GameState.currencies["seeds"] = BigNum.from_float(1000)
	var g: Garden = w.garden
	for s: int in g.hex_slots[hid]:
		if g.slot_species[s] < 0:
			g.plant(s)
		g.slot_stage[s] = 2
		g.slot_water[s] = 100000.0
	g._recount(hid)
	for i: int in seconds:
		hl.step(1.0)


## Seconds of watering until `hid` is Sustained (level 4) after a load, capped at two windows.
func _seconds_to_sustained(hl: Node, hid: int) -> int:
	var cap: int = int(hl.cfg["sustain_window_s"]) * 2
	for s: int in cap:
		if hl.level_of(hid) >= 4:
			return s
		hl.step(1.0)
	return cap


## One row of the matrix: `writer` saves a hex 60% of the way through its sustain window, the
## save goes through JSON as a real save does, `reader` loads it. Returns what the reader has.
func _roundtrip(writer: GDScript, reader: GDScript, convert: bool = false) -> Dictionary:
	GameState.world = {}
	var w: FakeWorld = _world()
	var hid: int = 10
	var a: Node = _levels(w, writer)
	var window: int = int(a.cfg["sustain_window_s"])
	var watered: int = int(window * 0.6)
	_grow(w, a, hid, watered)
	var saved: Dictionary = RingSave.through_json(a.persist())
	if convert:
		saved = RingSave.to_inline(saved)
	a.queue_free()
	GameState.world["hex_levels"] = saved
	var b: Node = _levels(w, reader)
	var out := {"window": window, "watered": watered, "level": b.level_of(hid), "progress": b.sustain_progress(hid),
		"ratio": b.watered_ratio(hid), "indexed": RingSave.is_indexed(saved)}
	out["wait_s"] = _seconds_to_sustained(b, hid)
	return out


func test_pr147_save_loses_every_sustain_ring_on_this_branch() -> void:
	var here: GDScript = _variant(HEX_LEVELS, "")
	var pr: GDScript = _variant(HEX_LEVELS, "pr147_hex_levels_as_proposed.patch")
	var fixed: GDScript = _variant(HEX_LEVELS, "pr147_reader_only.patch")
	if here == null or pr == null or fixed == null:
		return
	var same: Dictionary = _roundtrip(here, here)
	var forward: Dictionary = _roundtrip(here, pr)
	var back: Dictionary = _roundtrip(pr, here)
	var back_fixed: Dictionary = _roundtrip(pr, fixed)
	var fixed_own: Dictionary = _roundtrip(fixed, fixed)
	var converted: Dictionary = _roundtrip(pr, here, true)
	var window: int = same.window
	var left: int = window - int(same.watered)
	for row: Array in [["this branch -> this branch", same], ["this branch -> PR 147", forward], ["PR 147 -> this branch", back],
			["PR 147 -> reader-only patch", back_fixed], ["reader-only patch -> itself", fixed_own], ["PR 147 -> to_inline -> this branch", converted]]:
		gut.p("[f100] rings %-34s level %d  window kept %3.0f%%  seconds to Sustained %d" % [row[0], row[1].level, row[1].progress * 100.0, row[1].wait_s])
	# Control and the direction PR 147 planned for: nothing lost.
	assert_almost_eq(float(same.progress), 0.6, 0.01)
	assert_eq(int(same.wait_s), left, "a kept window needs only the rest of it")
	assert_false(bool(same.indexed))
	assert_almost_eq(float(forward.progress), 0.6, 0.01, "PR 147 reads this branch's saves")
	assert_eq(int(forward.wait_s), left)
	# The issue: a save written by PR 147, read here. No error, the level is kept, the window is gone.
	assert_true(bool(back.indexed), "PR 147 writes ring_bufs")
	assert_eq(int(back.level), 3, "the earned level survives")
	assert_eq(float(back.progress), 0.0, "this branch drops the ring")
	# All a log shows is one engine error per ring ("b64_decode ... != OK": the index read as a
	# buffer). The player sees nothing. One ring in this fixture, and no other row logs one.
	assert_engine_error_count(1, "one base64 error for the one dropped ring, none from the other five loads")
	assert_eq(int(back.wait_s), window, "the whole window again: %d s instead of %d s" % [window, left])
	# The compatible patch (reader only, the writer and the save format stay as they are here).
	assert_almost_eq(float(back_fixed.progress), 0.6, 0.01, "reader-only patch keeps the window")
	assert_almost_eq(float(back_fixed.ratio), float(same.ratio), 0.0001)
	assert_eq(int(back_fixed.wait_s), left)
	assert_false(bool(fixed_own.indexed), "the patch does not change what is written")
	assert_eq(int(fixed_own.wait_s), left)
	# The module route, for a build that cannot take the reader: convert before loading.
	assert_false(bool(converted.indexed))
	assert_almost_eq(float(converted.progress), 0.6, 0.01)
	assert_eq(int(converted.wait_s), left)


func test_to_inline_is_exact_and_leaves_inline_saves_alone() -> void:
	var a := Marshalls.raw_to_base64(PackedByteArray([100, 100, 0]))
	var b := Marshalls.raw_to_base64(PackedByteArray([50, 0, 0]))
	var indexed := {"levels": "x", "window": 3, "ring_bufs": [a, b],
		"rings": {"4": [0, 2, 2], "9": [1.0, 1.0, 1.0], "12": [0, 0, 3], "13": [7, 0, 1], "14": [0], "15": "junk"}}
	var out: Dictionary = RingSave.to_inline(RingSave.through_json(indexed))
	assert_false(out.has("ring_bufs"))
	assert_eq(out.rings, {"4": [a, 2, 2], "9": [b, 1, 1], "12": [a, 0, 3]}, "bad entries are left out, as the reader leaves them")
	assert_eq(out.levels, "x")
	assert_eq(int(out.window), 3)
	var inline := {"levels": "x", "window": 3, "rings": {"4": [a, 2, 2]}}
	assert_eq(RingSave.to_inline(inline), inline)
	assert_eq(RingSave.to_inline({}), {})
	assert_true(indexed.has("ring_bufs"), "the input is not changed")


# --- PR 140: the Wend bridge threshold -------------------------------------------------------------

func _town(script: GDScript, total: int) -> Node:
	var town: Node = autofree(script.new())
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.totals.west = Vector2i(0, total)
	return town


func _bridge_blocks(town: Node) -> int:
	return town._blocks_needed(town.totals.west.y, town.west_needed())


func test_pr140_taken_as_written_drops_the_bridge_from_100_blocks_to_16() -> void:
	# _ready() registers the town in a variable typed Bellford, which an unnamed copy is not. The
	# towns of this test never enter the tree, so that one line is taken out of all three copies.
	var swaps := {"\tinst = self\n": "\tpass\n"}
	var here: GDScript = _variant(BELLFORD, "", swaps)
	var theirs: GDScript = _variant(BELLFORD, "pr140_bellford_take_theirs.patch", swaps)
	var compat: GDScript = _variant(BELLFORD, "pr140_bellford_compatible.patch", swaps)
	if here == null or theirs == null or compat == null:
		return
	var gate: float = Homeward.leave_pct(Homeward.planet_index("verdance"))
	assert_almost_eq(gate, 0.15, 0.0001, "Verdance's gate today")
	var starter: Dictionary = BellfordRiver.cfg()["starter"]
	starter["gate_ref"] = 0.15  # what both versions of the patch add to data/bellford.json
	GameState.flags = {"wend_local_route": true}  # every new landing (scenes/slice_orbit.gd)
	var total: int = 1599  # the west bank of tests/test_bellford.gd
	assert_eq(_bridge_blocks(_town(here, total)), 100, "this branch: 100 blocks before the bridge")
	assert_eq(_bridge_blocks(_town(theirs, total)), 16, "PR 140's own west_needed: 1% of the bank")
	assert_eq(_bridge_blocks(_town(compat, total)), 100, "compatible patch: unchanged at today's gate")
	# The compatible patch changes nothing at today's gate, on either route, for any bank size.
	for route: bool in [true, false]:
		GameState.flags = {"wend_local_route": true} if route else {}
		for n: int in [1, 4, 5, 37, 50, 400, 499, 500, 1599, 5000, 12000]:
			var a: Node = _town(here, n)
			var c: Node = _town(compat, n)
			assert_eq(c.west_needed(), a.west_needed(), "west_needed, bank of %d, local route %s" % [n, route])
			assert_eq(c.bank_goal(), a.bank_goal(), "bank_goal, bank of %d" % n)
	# If the gate were 25% (shares tuned at 15%): both thresholds move together, by 5/3.
	GameState.flags = {"wend_local_route": true}
	starter["gate_ref"] = 0.15 * 0.15 / 0.25  # the same ratio as a 25% gate against a 15% reference
	var moved: Node = _town(compat, total)
	var theirs_moved: Node = _town(theirs, total)
	gut.p("[f100] bridge blocks on a 1599-hex bank: this branch 100, PR 140 as written 16; at a 25%% gate: compatible %d, as written %d; banks goal %.2f%%" % [
		_bridge_blocks(moved), _bridge_blocks(theirs_moved), moved.bank_goal() * 100.0])
	assert_eq(_bridge_blocks(moved), 167)
	assert_almost_eq(float(moved.bank_goal()), 0.02 * 25.0 / 15.0, 0.00001)
	assert_eq(_bridge_blocks(theirs_moved), 27)
	# Older profiles (no starter block in play) never scale.
	starter["gate_ref"] = 0.05
	GameState.flags = {}
	var old: Node = _town(compat, total)
	old.so.globe.shore_v = 4
	var old_here: Node = _town(here, total)
	old_here.so.globe.shore_v = 4
	assert_eq(old.west_needed(), old_here.west_needed())
	assert_eq(old.bank_goal(), old_here.bank_goal())


# --- PR 143: story beats held for the signal tower -------------------------------------------------

func _wren(script: GDScript) -> Node:
	var wr: Node = autofree(script.new())
	wr.lines = Economy.read_json("res://data/wren_lines.json")
	return wr


func _texts(wr: Node) -> Array:
	return wr._queue.map(func(l: Dictionary) -> String: return str(l["text"]))


func test_pr143_story_arc_alone_swallows_the_beats_before_a_tower() -> void:
	var arc_pr: GDScript = _variant(STORY_ARC, "pr143_story_arc_as_proposed.patch")
	var wren_fixed: GDScript = _variant(WREN, "pr143_wren_compatible.patch")
	if arc_pr == null or wren_fixed == null:
		return
	var beats: Array[String] = ["First beat.", "Second beat."]
	# This branch today: a story beat is spoken even with no tower (forced past the gate).
	var bag: Bag = autofree(Bag.new())
	bag.wren = _wren(load(WREN))
	assert_false(bag.wren.awake())
	assert_eq(StoryArc.speak(bag, beats), 2)
	assert_eq(_texts(bag.wren), beats, "today WREN says story beats before the tower")
	# systems/story_arc.gd from PR 143 applies cleanly here. With this branch's WREN (PR 143's
	# story/wren.gd hunk conflicts and is left out): the beats are held, then never said.
	GameState.flags = {}
	bag.wren = _wren(load(WREN))
	assert_eq(arc_pr.speak(bag, beats), 2, "reports both as queued")
	assert_eq(_texts(bag.wren), [], "held: silent before the tower, as Lucas asked")
	assert_eq(GameState.flags.get("wren_held"), beats)
	GameState.flags["signal_tower"] = 1
	bag.wren.on_signal_raised(1)
	var said: Array = _texts(bag.wren)
	assert_does_not_have(said, "First beat.", "this branch's WREN never says the held beats")
	assert_does_not_have(said, "Second beat.")
	assert_eq(GameState.flags.get("wren_held"), beats, "and the flag stays in the save for good")
	gut.p("[f100] held beats after the tower, PR 143 story_arc + this branch's WREN: said %d of 2, still held %d" % [
		0 if not said.has("First beat.") else 1, (GameState.flags.get("wren_held", []) as Array).size()])
	# The compatible patch to story/wren.gd: the first line, then the held beats in order, once.
	GameState.flags = {"wren_held": beats.duplicate()}
	var fixed: Node = _wren(wren_fixed)
	GameState.flags["signal_tower"] = 1
	fixed.on_signal_raised(1)
	said = _texts(fixed)
	assert_eq(said.slice(said.size() - 2), beats, "held beats follow the first line, in order")
	assert_false(GameState.flags.has("wren_held"), "said once")
	var count: int = said.size()
	fixed.on_signal_raised(2)
	assert_does_not_have(_texts(fixed).slice(count), "First beat.", "a later tier does not repeat them")
	# With nothing held the patched WREN queues exactly what this branch's does.
	GameState.flags = {"signal_tower": 1}
	var plain: Node = _wren(load(WREN))
	var patched: Node = _wren(wren_fixed)
	plain.on_signal_raised(1)
	patched.on_signal_raised(1)
	assert_eq(patched._queue.size(), plain._queue.size(), "one first line (its wording is drawn from a pool)")
	assert_eq(patched._queue.size(), 1)


## PR 143's ten new shards name a base each (data/shards.json "hub"). Every one of those bases
## exists on this branch, so the clean part of that change has what it needs here.
func test_pr143_new_shard_bases_exist_here() -> void:
	var known: Array = HubPlan.entries("verdance").map(func(e: Dictionary) -> String: return str(e.get("id", "")))
	for hub: String in ["landing_yard", "garden_row", "gantry_works", "signal_heights", "fairground", "stack_works",
			"bus_depot", "crane_court", "tank_hill", "lake_light"]:
		assert_has(known, hub)
