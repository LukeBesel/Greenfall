extends GutTest
## O081: matched collection workloads for walking, the real hover-sled and a modelled sweeper.
## The harness: systems/opus/o081/workload.gd. Findings: docs/opus/O081.md.
## The full table: tools/opus/o081/sweep.sh (behind O081_SWEEP=1 here).

const WL := preload("res://systems/opus/o081/workload.gd")
const R := 1840.0

var _wl: WL
var _had_sled: Variant


func before_each() -> void:
	_had_sled = GameState.upgrades.get(HoverSled.UPGRADE_ID)


func after_each() -> void:
	if _wl:
		_wl.close()
		_wl = null
	if _had_sled == null:
		GameState.upgrades.erase(HoverSled.UPGRADE_ID)
	else:
		GameState.upgrades[HoverSled.UPGRADE_ID] = _had_sled
	for k: Key in [KEY_E]:
		_key(k, false)


func _open() -> WL:
	_wl = WL.new()
	_wl.open(self, 4471)
	return _wl


func _save_text() -> String:
	var d := GameState.to_dict()
	d.erase("saved_unix")
	return JSON.stringify(d)


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _press_e() -> void:
	_key(KEY_E, true)
	await wait_physics_frames(2)
	_key(KEY_E, false)
	await wait_physics_frames(3)


# --- the real game: what the sled allows -------------------------------------------------------

## A real Patch on a sphere with the real input source, and the real HoverSled beside him.
func _lumi_and_sled() -> Array:
	HoverSled.register_upgrade()
	GameState.upgrades[HoverSled.UPGRADE_ID] = 1
	var lumi := Patch.new()
	lumi.input = SphereInput.new()
	lumi.enable_sphere(SphereSurface.new(R), null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3(0, R, 0), Vector3(0, 0, -1))
	var sled := HoverSled.new()
	sled.name = "HoverSled"  # as OrbitSites names it (Patch finds it by name while riding)
	sled.lumi = lumi
	add_child_autofree(sled)
	sled.global_position = lumi.global_position
	await wait_physics_frames(4)
	return [lumi, sled]


func _bale_at(p: Vector3) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(10.0), {"fill": 1.0})
	add_child_autofree(c)
	c.freeze = true
	c.global_position = p
	return c


func test_riding_keeps_the_scoop_zone_on_the_ground() -> void:
	# Mounted, Lumi rides RIDE_LIFT higher; the scoop zone's height band (2.5 m) still covers
	# junk on the ground ahead, and nothing in Patch stops the scoop while riding.
	var pair: Array = await _lumi_and_sled()
	var lumi: Patch = pair[0]
	var sled: HoverSled = pair[1]
	sled.mount()
	await wait_physics_frames(30)
	assert_true(sled.mounted)
	var lift := lumi.sphere_motor.surface.altitude(lumi.global_position)
	assert_almost_eq(lift, HoverSled.RIDE_LIFT, 0.15, "riding height")
	var wl := _open()
	var field := SphereField.new(wl.grid, wl.terrain, SphereCells.new(wl.grid.cell_count()), 4471)
	var cell := 0
	for c: int in wl.grid.cell_count():
		if field.hex_water[c] == 0 and field.hex_hub[c] == 0:
			field.materialize(c)
			if field.pieces_in(c).size() > 0:
				cell = c
				break
	var pid := field.pieces_in(cell)[0]
	var ground: Vector3 = field.piece_pos[pid]
	var u := ground.normalized()
	# A rider's scoop origin over that piece's ground, 1 m short of it, facing it.
	var fwd := SphereMath.any_perpendicular(u)
	var origin := ground - fwd * 1.0 + u * (HoverSled.RIDE_LIFT + 0.2)
	assert_eq(field.find_scoop_target_sized(origin, fwd, 2.4, 1.4, 2), pid, "the rider's zone reaches the piece")
	assert_true(lumi.can_hover_water(), "and floats over water while riding (F017)")


func test_e_while_riding_dismounts_and_never_picks_up_a_bale() -> void:
	var pair: Array = await _lumi_and_sled()
	var lumi: Patch = pair[0]
	var sled: HoverSled = pair[1]
	sled.mount()
	await wait_physics_frames(10)
	var bale := _bale_at(lumi.global_position + lumi.global_basis.z * 0.9)
	assert_eq(lumi.pickup_target(), bale, "the bale is in pickup range")
	await _press_e()
	assert_false(sled.mounted, "E dismounted")
	assert_false(bale.carried, "the same E did not pick the bale up")
	assert_almost_eq(sled.global_position.distance_to(lumi.global_position), 1.7, 0.4, "Lumi stands 1.6 m to the side")


func test_e_within_sled_reach_mounts_instead_of_picking_up() -> void:
	var pair: Array = await _lumi_and_sled()
	var lumi: Patch = pair[0]
	var sled: HoverSled = pair[1]
	sled.mount()
	await wait_physics_frames(10)
	sled.dismount()
	await wait_physics_frames(10)
	# The bale lies right in front of Lumi, within pickup range; the parked sled is under REACH.
	var bale := _bale_at(lumi.global_position - lumi.global_basis.z * 0.8)
	assert_eq(lumi.pickup_target(), bale, "Patch would pick it up")
	assert_lt(sled.global_position.distance_to(lumi.global_position), HoverSled.REACH)
	await _press_e()
	assert_true(sled.mounted, "E rode the sled")
	assert_false(bale.carried, "and left the bale on the ground")


func test_beyond_sled_reach_e_picks_the_bale_up() -> void:
	var pair: Array = await _lumi_and_sled()
	var lumi: Patch = pair[0]
	var sled: HoverSled = pair[1]
	lumi.place_on_sphere(sled.global_position + Vector3(4.0, 0, 0), Vector3(0, 0, -1))
	await wait_physics_frames(6)
	var bale := _bale_at(lumi.global_position - lumi.global_basis.z * 0.8)
	await _press_e()
	assert_false(sled.mounted)
	assert_true(bale.carried, "out of the sled's reach the bale is picked up")


# --- the harness ------------------------------------------------------------------------------

func test_trips_match_f017_on_the_real_motor() -> void:
	var wl := _open()
	var walk: float = wl.trip_s(50.0, 0)["s"]
	var sled: float = wl.trip_s(50.0, 1)["s"]
	print("[o081] trip 50 m walk %.2f s, sled1 %.2f s (F017: 3.9 / 5.3)" % [walk, sled])
	assert_almost_eq(sled, 5.3, 0.5, "sled 1, 50 m, as F017")
	assert_between(walk, 3.6, 4.8, "boost walk, 50 m (F017 3.9 on a smooth globe, this one has terrain)")
	assert_lt(walk, sled, "on a bale run the boosted walk wins (F017)")
	assert_lt(wl.trip_s(300.0, 1)["s"], wl.trip_s(300.0, 0)["s"], "at 300 m the sled wins")


func test_matched_workload_is_the_same_field_and_credits_nothing() -> void:
	var wl := _open()
	var wallet := GameState.get_currency("cubes").to_float()
	var before := _save_text()
	var a := wl.run("walk", WL.MID, {"cells": 1})
	var b := wl.run("sled1", WL.MID, {"cells": 1})
	var c := wl.run("sweeper", WL.MID, {"cells": 1})
	assert_eq(a["cells"], b["cells"], "same blocks")
	assert_eq(a["cells"], c["cells"])
	for r: Dictionary in [a, b, c]:
		assert_false(bool(r["timeout"]), "%s finished" % r["mode"])
		assert_almost_eq(float(r["volume"]) + float(r["left_vol"]), float(a["volume"]) + float(a["left_vol"]), 0.5, "same junk on the ground")
		assert_gt(int(r["bales"]), 0)
	assert_eq(GameState.get_currency("cubes").to_float(), wallet, "income is reported, never credited")
	assert_eq(_save_text(), before, "the run changes no saved state")


func test_the_sled_rider_stops_for_every_bale() -> void:
	var wl := _open()
	var walk := wl.run("boost", WL.MID, {"cells": 1})
	var sled := wl.run("sled1", WL.MID, {"cells": 1})
	print("[o081] cells=1 boost-walk %.1f pieces/min %.0f/min; sled1 %.1f pieces/min %.0f/min, %.2f s a bale stop" % [
		walk["pieces_min"], walk["income_min"], sled["pieces_min"], sled["income_min"], sled["bale_s_each"]])
	assert_eq(int(sled["dismounts"]), int(sled["bales"]), "one dismount per bale")
	assert_gt(float(sled["bale_s_each"]), float(walk["bale_s_each"]) + 1.5, "a bale costs the rider seconds")
	assert_lt(float(sled["income_min"]), float(walk["income_min"]), "within a 60 m yard the rider earns less than a boosted walker")


func test_full_table() -> void:
	if OS.get_environment("O081_SWEEP") != "1":
		pending("set O081_SWEEP=1 or run tools/opus/o081/sweep.sh")
		return
	var wl := _open()
	for mode: String in ["walk", "boost", "boostall", "sled1", "sled2", "sled3", "sledhaul1", "sweeper"]:
		var r := wl.run(mode, WL.MID, {"cells": 4})
		print("[o081] ", JSON.stringify(r))
	pass_test("printed")
