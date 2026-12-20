extends GutTest
## O092. A paint that waits for Lumi, raced against remote (crew) cleaning, area streaming,
## save/reload and a double claim. Everything here drives production code at 6762a03:
##   - SliceOrbit.on_hex_clean -> LumiStyle.find_paint (copper / midnight / rosegold on Lumi's
##     3rd / 14th / 40th counted first clean), with by_lumi / quiet exactly as the crew and
##     Lumi call it (orbit_crews.gd cell_cleaned, slice.gd collect_lumi_piece);
##   - FieldRelics (the Ferry blue paint can 650 m from Landing Yard), the only paint that is a
##     PLACED world object in this build: _process places it when Lumi is near, E recovers it.
## Saves go through SaveManager.write_dict / read_dict / migrate and GameState.to_dict /
## from_dict (the real file round trip, zstd, in the isolated user:// dir).
## The only stand-ins are the world node (a Node3D with the fields FieldRelics reads), the
## globe (a level-3 SphereGrid as in test_glim_hat_finds) and the trail entry, which is built
## exactly as FieldRelics._plan builds it (its geometry needs a site manager; see O092.md).

const Relics := preload("res://systems/field_relics.gd")
const STEPS := [3, 14, 40]
const SAVE := "user://o092_probe.save"


class Carrier extends Patch:
	func _ready() -> void:
		pass


class World extends Node3D:
	var patch: Patch
	var interactables: Interactables
	var objectives: Objectives = null
	var building: bool = false

	func any_modal_open() -> bool:
		return false


var _snap: Dictionary
var _motion: bool
var _planet: String
var _toasts: Array = []
var _orbit_node: SliceOrbit


func before_each() -> void:
	_snap = GameState.to_dict()
	_motion = Settings.reduced_motion
	_planet = PlanetCfg.current
	GameState.new_game()
	Settings.reduced_motion = true
	PlanetCfg.current = "verdance"
	LumiStyle.dev_all = false
	_toasts = []
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.from_dict(_snap)
	Settings.reduced_motion = _motion
	PlanetCfg.current = _planet
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _on_toast(line: String, kind: String) -> void:
	_toasts.append([line, kind])


func _reward_toasts() -> int:
	var n := 0
	for t: Array in _toasts:
		if str(t[1]) == "reward" and str(t[0]).contains("paint"):
			n += 1
	return n


func _orbit() -> SliceOrbit:
	var grid := SphereGrid.new()
	grid.generate(3)
	grid.radius_m = SphereGrid.radius_for(3, 10.0)
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = autofree(World.new())
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.cells = SphereCells.new(grid.cell_count())
	orbit.globe.field = SphereField.new(grid, SphereTerrain.new(grid, 17), orbit.globe.cells, 17)
	return orbit


## Lumi's own clean (slice.gd collect_lumi_piece -> collect_piece(pid, true) -> on_hex_clean(h, false, {}, true)).
func _lumi(o: SliceOrbit, hid: int) -> void:
	o.on_hex_clean(hid, false, {}, true)


## A crew's clean (orbit_crews.gd cell_cleaned): quiet when Lumi is over 60 m away, never by_lumi.
func _crew(o: SliceOrbit, hid: int, near: bool) -> void:
	o.on_hex_clean(hid, not near, {})


func _swatches_earned() -> Array:
	var out: Array = []
	for k: Variant in GameState.flags.get("style_earned", []):
		if str(k).begins_with("swatch:"):
			out.append(str(k))
	return out


func _save() -> Dictionary:
	assert_true(SaveManager.write_dict(SAVE, GameState.to_dict()))
	return SaveManager.read_dict(SAVE)


func _load(d: Dictionary) -> void:
	GameState.from_dict(SaveManager.migrate(d.duplicate(true)))


# --- Exploration paints (count based, no world object) -----------------------------------

func test_robot_cleans_far_or_near_never_earn_or_advance_a_paint() -> void:
	GameState.flags["locker_owned"] = true
	var o := _orbit()
	assert_gt(o.globe.cells.n, 120)
	for h: int in range(1, 121):
		_crew(o, h, h % 2 == 0)
	assert_eq(int(GameState.flags.get("paint_search", 0)), 0, "crew cleans never count toward Lumi's finds")
	assert_eq(_swatches_earned(), [])
	assert_eq(_reward_toasts(), 0)
	assert_eq((GameState.orbit["hexes_paid"] as Dictionary).size(), 120, "crew cleans still pay")


func test_double_report_of_lumis_third_clean_in_one_frame_gives_copper_once() -> void:
	GameState.flags["locker_owned"] = true
	var o := _orbit()
	_lumi(o, 1)
	_lumi(o, 2)
	# Same frame: Lumi's last scoop, a duplicate report of it, and a crew that finished the same cell.
	_lumi(o, 3)
	_lumi(o, 3)
	_crew(o, 3, true)
	_crew(o, 3, false)
	assert_eq(int(GameState.flags["paint_search"]), 3)
	assert_eq(_swatches_earned(), ["swatch:copper"])
	assert_eq(_reward_toasts(), 1)
	assert_true(LumiStyle.swatch_unlocked("copper"))


func test_crew_finishing_the_tile_first_leaves_the_step_for_lumi() -> void:
	GameState.flags["locker_owned"] = true
	var o := _orbit()
	_lumi(o, 1)
	_lumi(o, 2)
	_crew(o, 3, true)  # a robot beside Lumi takes the last piece of the third cell
	_lumi(o, 3)        # Lumi's late report of that cell: not a first clean any more
	assert_eq(int(GameState.flags["paint_search"]), 2, "the robot neither took nor burned the step")
	assert_eq(_swatches_earned(), [])
	_lumi(o, 4)
	assert_eq(_swatches_earned(), ["swatch:copper"])
	assert_eq(_reward_toasts(), 1)


func test_no_locker_holds_the_count_and_the_first_find_still_comes() -> void:
	var o := _orbit()
	for h: int in range(1, 6):
		_lumi(o, h)
	assert_eq(int(GameState.flags.get("paint_search", 0)), 0)
	GameState.flags["locker_owned"] = true
	for h: int in range(6, 9):
		_lumi(o, h)
	assert_eq(_swatches_earned(), ["swatch:copper"])


func test_reload_before_and_after_each_claim_never_doubles_or_loses_a_paint() -> void:
	GameState.flags["locker_owned"] = true
	var o := _orbit()
	var h := 1
	var claimed: Array = []
	for step: int in STEPS:
		while int(GameState.flags.get("paint_search", 0)) < step - 1:
			_lumi(o, h)
			h += 1
		var before := _save()        # on disk one clean before the claim
		_lumi(o, h)                   # the claim
		var after := _save()         # on disk with it
		var paint: String = str(_swatches_earned().back()).trim_prefix("swatch:")
		claimed.append(paint)
		# Crash before the next save: Continue loads the pre-claim file. The cell is dirty again
		# there, Lumi cleans it again, and gets the same paint exactly once.
		_load(before)
		assert_false(LumiStyle.swatch_unlocked(paint), "%s not in the pre-claim save" % paint)
		_lumi(o, h)
		assert_eq(_swatches_earned().count("swatch:" + paint), 1)
		# Continue from the post-claim file: replaying the same report gives nothing.
		_load(after)
		var count := int(GameState.flags["paint_search"])
		_lumi(o, h)
		_crew(o, h, true)
		assert_eq(int(GameState.flags["paint_search"]), count)
		assert_eq(_swatches_earned().count("swatch:" + paint), 1)
		h += 1
	assert_eq(claimed, ["copper", "midnight", "rosegold"])
	assert_eq(_swatches_earned(), ["swatch:copper", "swatch:midnight", "swatch:rosegold"])
	for k: int in 30:
		_lumi(o, h + k)
	assert_eq(_swatches_earned().size(), 3, "no fourth find after the last step")
	assert_eq(int(GameState.flags["paint_search"]), 40)


func test_finds_never_charge_and_bought_colours_are_skipped_across_reload() -> void:
	GameState.flags["locker_owned"] = true
	GameState.currencies["parts"] = BigNum.from_float(100.0)
	assert_true(LumiStyle.buy("swatch", "midnight"))
	var o := _orbit()
	for h: int in range(1, 4):
		_lumi(o, h)
	_load(_save())
	for h: int in range(4, 41):
		_lumi(o, h)
	assert_eq(_swatches_earned(), ["swatch:copper", "swatch:rosegold"])
	# (Lumi's first cleans pay HexSalvage Parts, so the wallet is read after them.)
	var wallet := GameState.get_currency("parts").to_float()
	assert_false(LumiStyle.buy("swatch", "copper"))
	assert_false(LumiStyle.buy("swatch", "rosegold"))
	assert_eq(GameState.get_currency("parts").to_float(), wallet, "a found paint cannot be bought again")


# --- The placed paint: Ferry blue can (FieldRelics) ---------------------------------------

func _ferry_entry() -> Dictionary:
	var defs := Relics.catalog()
	assert_eq(str(defs[3].id), "ferry_blue")
	return {"info": defs[3], "i": 3, "pos": Vector3(0.0, 0.0, 650.0), "hinted": false}


## A fresh FieldRelics as attach + _plan leave it: only finds the save doesn't have yet.
func _relics(o: SliceOrbit) -> Node3D:
	var w := o.w as World
	if not w.is_inside_tree():
		add_child(w)
		w.patch = Carrier.new()
		w.add_child(w.patch)
		w.patch.set_physics_process(false)
		w.patch.set_process(false)
		w.interactables = Interactables.new()
		w.add_child(w.interactables)
		o.cam = autofree(SphereCam.new())
	var node: Node3D = Relics.new()
	node.orbit = o
	node.registry = w.interactables
	add_child_autofree(node)
	if not Codex.is_unlocked("relics:ferry_blue"):  # FieldRelics._plan's filter
		node.trail.append(_ferry_entry())
	node.set_process(false)
	return node


func _walk(node: Node3D, w: World, z: float) -> void:
	w.patch.global_position = Vector3(0.0, 0.0, z)
	node.poll = 0.0
	node._process(0.2)


func _codex_count(key: String) -> int:
	return (GameState.flags.get("codex", []) as Array).count(key)


func test_ferry_can_waits_through_remote_cleaning_and_streaming_then_lumi_claims_it_once() -> void:
	GameState.flags["locker_owned"] = true
	var o := _orbit()
	var w := o.w as World
	var relics := _relics(o)
	_walk(relics, w, 0.0)  # Lumi at home, 650 m away: nothing placed
	assert_false(relics.trail[0].has("node"))
	for h: int in range(1, 101):  # remote crews finish the whole map while the area is unloaded
		_crew(o, h, false)
	assert_eq(relics.trail.size(), 1)
	assert_false(LumiStyle.swatch_unlocked("ferry_blue"))
	_walk(relics, w, 580.0)  # within 80 m: it is placed and usable
	assert_true(relics.trail[0].has("node"))
	var anchor: Node3D = relics.trail[0].node
	assert_true(anchor.visible)
	assert_eq(w.interactables.count(), 1)
	_walk(relics, w, 400.0)  # walks off: hidden, still there
	assert_false(anchor.visible)
	assert_true(w.interactables.nearest(Vector3(0.0, 0.0, 650.0)).is_empty(), "no prompt while hidden")
	# Streaming / scene rebuild: the node goes, only the save's Codex says what is left.
	_load(_save())
	relics.queue_free()
	await get_tree().process_frame
	w.interactables.nearest(Vector3.ZERO)  # the registry drops freed anchors
	assert_eq(w.interactables.count(), 0)
	relics = _relics(o)
	assert_eq(relics.trail.size(), 1, "the can is back after reload")
	_walk(relics, w, 648.0)
	var e: Dictionary = w.interactables.nearest(Vector3(0.0, 0.0, 650.0))
	assert_false(e.is_empty())
	# Double claim in one frame: E twice, and the crew finishing the tile under it.
	(e["use"] as Callable).call()
	(e["use"] as Callable).call()
	var lumi := w.patch
	w.patch = null  # a near crew's clean cheers Lumi's model, which the stand-in has not got
	_crew(o, 101, true)
	w.patch = lumi
	assert_true(LumiStyle.swatch_unlocked("ferry_blue"))
	assert_eq(_codex_count("relics:ferry_blue"), 1)
	var found := 0
	for t: Array in _toasts:
		if str(t[0]).begins_with(tr("Ferry blue paint found!")):
			found += 1
	assert_eq(found, 1)
	assert_eq(relics.trail.size(), 0)
	assert_eq(w.interactables.count(), 0)
	assert_false(relics.is_processing())


func test_ferry_can_reload_around_the_claim_and_a_stale_node_cannot_pay_twice() -> void:
	GameState.flags["locker_owned"] = true
	var o := _orbit()
	var w := o.w as World
	var relics := _relics(o)
	_walk(relics, w, 640.0)
	var before := _save()
	var e: Dictionary = w.interactables.nearest(Vector3(0.0, 0.0, 650.0))
	(e["use"] as Callable).call()
	var after := _save()
	# Back to the pre-claim save: the can must be there again and claimable once.
	_load(before)
	assert_false(LumiStyle.swatch_unlocked("ferry_blue"))
	var again := _relics(o)
	assert_eq(again.trail.size(), 1)
	_walk(again, w, 650.0)
	var e2: Dictionary = w.interactables.nearest(Vector3(0.0, 0.0, 650.0))
	assert_false(e2.is_empty())
	# A stale node from before the load (the old scene, not yet freed) and the new one both used.
	var stale := _relics(o)  # planned while the save still lacks it, so it holds an entry too
	_walk(stale, w, 650.0)
	(e2["use"] as Callable).call()
	stale._recover(stale.trail[0])
	assert_eq(_codex_count("relics:ferry_blue"), 1, "two live cans, one paint")
	# Forward to the post-claim save: nothing is planned, nothing to claim.
	_load(after)
	assert_true(LumiStyle.swatch_unlocked("ferry_blue"))
	assert_eq(_relics(o).trail.size(), 0)
	assert_eq(_codex_count("relics:ferry_blue"), 1)
