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
	SaveManager.dev_dir = "o013_gut"  # user://saves_o013_gut_round, never a player's profile
	SaveManager.set_process(false)
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())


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
		if not (ok and loaded) or rig.yard.stations == null:
			assert_true(false, "%s k=%d: the save or the load failed" % [variant, k])
			rig.teardown()
			remove_child(rig)
			rig.free()
			return {}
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


## Without --fixed-fps 60 every rig frame waits a real 1/60 s (about 10 s a case): then only the
## first window of each list runs. Run the suite with --fixed-fps 60 for all of them.
var _fast: int = -1


## --fixed-fps does not show in OS.get_cmdline_args(): time 30 rig frames instead (a real 1/60 s
## each takes 0.5 s; with --fixed-fps 60 headless they take a few ms).
func _fixed_fps() -> bool:
	if _fast < 0:
		var t := Time.get_ticks_msec()
		for i: int in 30:
			await get_tree().physics_frame
			await get_tree().process_frame
		_fast = 1 if Time.get_ticks_msec() - t < 250 else 0
	return _fast == 1


func _sweep(variant: String, frames: Array) -> void:
	if not await _fixed_fps():
		frames = frames.slice(0, 3)
		gut.p("O013: no --fixed-fps 60, running %s only (see the header)" % str(frames))
	var ref: Dictionary = await _case(variant, -1)
	assert_true(ref["trace"].is_empty(), "reference run is clean: %s" % str(ref["trace"]))
	assert_lt(int(ref["frames"]), PLAY_TO + 3000, "the reference yard goes quiet")
	for k: int in frames:
		var r: Dictionary = await _case(variant, k)
		if r.is_empty():
			return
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
	await _sweep("B", [121, 140, 260, 331, 346, 347, 538, 539, 731, 732])


## C: Lumi's bale onto the conveyor pad (turntable, then a belt).
func test_variant_c_conveyor_pad_windows() -> void:
	await _sweep("C", [119, 120, 121, 122, 135, 150, 160, 200, 300, 330, 400])
