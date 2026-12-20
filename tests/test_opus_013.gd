extends GutTest
## O013: race the autosave with a bale press, a carried bale and the recycler's payout, then
## Continue and compare bale identities. tools/opus/o013/race_rig.gd plays one start yard with the
## real Patch, Depot, Stations (conveyor, auto-baler, recycler), SliceOrbit.persist_save /
## restore_world and SaveManager.save_game / load_game. Each case saves at one frame, loads into a
## fresh GameState and a rebuilt yard, plays on, and checks every bale identity (distinct values)
## ends exactly once, none paid before the save is back after it, the wallet at the load equals
## the wallet at the save, and the cubes paid equal an independent sum over where each bale went.
## The full every-frame sweep is tools/opus/o013/race.gd; this suite runs the windows that matter
## for each variant (A: scale, B: recycler by hand with a full queue, C: conveyor pad).

const Rig := preload("res://tools/opus/o013/race_rig.gd")
const Node_ := preload("res://tools/opus/o013/race_node.gd")
const PLAY_TO: int = 420

var _saved: Array
var _dev_dir: String
var _proc: bool


func before_all() -> void:
	_dev_dir = SaveManager.dev_dir
	_proc = SaveManager.is_processing()
	SaveManager.dev_dir = "o013_gut"  # user://saves_o013_gut, never a player's profile
	SaveManager.set_process(false)


func after_all() -> void:
	SaveManager.delete_save()
	SaveManager.dev_dir = _dev_dir
	SaveManager.set_process(_proc)


func before_each() -> void:
	_saved = [GameState.to_dict()]


func after_each() -> void:
	GameState.from_dict(_saved[0])


func _case(variant: String, k: int) -> Dictionary:
	SaveManager.delete_save()
	GameState.new_game()
	var rig: Node = Rig.new()
	rig.variant = variant
	add_child(rig)
	rig.build(true)
	rig.start_tracking()
	var res: Dictionary = {}
	var fates: Array = []
	if k < 0:
		await rig.play(0, PLAY_TO)
		res["frames"] = await rig.drain(PLAY_TO)
	else:
		await rig.play(0, k)
		res["at_save"] = rig.ledger()
		res["fates_before"] = rig.fates.duplicate()
		fates.append_array(rig.fates)
		res["trace_before"] = rig.trace.duplicate()
		var ok: bool = Rig.autosave()
		var at: Vector3 = rig.player.global_position
		rig.teardown()
		GameState.new_game()
		var loaded := SaveManager.load_game()
		rig.fates.clear()
		rig.trace.clear()
		rig.build(false, at)
		rig.start_tracking()
		res["save_ok"] = ok and loaded
		res["after_load"] = rig.ledger()
		await rig.play(k, maxi(k, PLAY_TO))
		res["frames"] = await rig.drain(maxi(k, PLAY_TO))
	fates.append_array(rig.fates)
	res.merge(rig.ledger())
	res["fates"] = fates
	res["trace"] = rig.trace.duplicate()
	res["sell_factor"] = rig._sf
	var rec: Array = []
	for fa: Array in fates:
		if fa[1] == "recycler":
			rec.append(fa[0])
	rec.sort()
	res["recycled_ids"] = rec
	rig.teardown()
	remove_child(rig)
	rig.free()
	return res


func _sweep(variant: String, frames: Array) -> void:
	var ref: Dictionary = await _case(variant, -1)
	assert_true(ref["trace"].is_empty(), "reference run is clean: %s" % str(ref["trace"]))
	assert_lt(int(ref["frames"]), PLAY_TO + 3000, "the reference yard goes quiet")
	for k: int in frames:
		var r: Dictionary = await _case(variant, k)
		var fails: Dictionary = Node_.check(ref, r)
		assert_true(fails.is_empty(), "%s k=%d: %s" % [variant, k, JSON.stringify(fails)])


## A: Lumi's press (start f0, ejection at 0.68 x 1.7 s = f70), lift f90, scale f120 (paid at
## once), the belt's three bales (turntable, both belts, scale and recycler payouts, f330-f545),
## and the auto-baler (press f0-f300, bale made at 0.45, ejected 0.86-1.0 + the ramp tween).
func test_variant_a_scale_windows() -> void:
	await _sweep("A", [0, 1, 68, 69, 70, 71, 89, 90, 91, 119, 120, 121, 135, 136, 137, 257, 258, 259, 260,
		300, 301, 302, 338, 339, 340, 526, 527, 528, 540, 543, 544, 545])


## B: every bale into the recycler, five belt bales plus Lumi's by hand: a full queue, the incline
## belt waiting at its top, payouts one after another.
func test_variant_b_recycler_by_hand_and_full_queue_windows() -> void:
	await _sweep("B", [70, 120, 121, 122, 140, 141, 200, 260, 330, 331, 332, 400, 480, 520, 560, 600, 640, 700])


## C: Lumi's bale onto the conveyor pad (turntable, then a belt).
func test_variant_c_conveyor_pad_windows() -> void:
	await _sweep("C", [119, 120, 121, 122, 135, 150, 160, 200, 300, 330, 400])
