extends GutTest
## [junk3] Litter leaves in motion: a scooped piece shrinks toward the scoop, a cell that comes clean
## drains in a wave from where it was last swept. The books (alive, counts) change at once; only the
## drawing lags. Reduced motion takes everything at once, as before.


## The headless renderer keeps no MultiMesh buffers: this one keeps the drawn transforms itself.
class Lit:
	extends SphereLitter
	var drawn: Dictionary = {}

	func _get_xf(mm: MultiMesh, slot: int) -> Transform3D:
		return drawn.get([mm.get_instance_id(), slot], Transform3D())

	func _set_xf(mm: MultiMesh, slot: int, xf: Transform3D) -> void:
		drawn[[mm.get_instance_id(), slot]] = xf


var _lit: Lit
var _rm: bool


func before_each() -> void:
	_rm = Settings.reduced_motion
	Settings.reduced_motion = false
	_lit = Lit.new()
	_lit.set_process(false)  # the test steps the fades itself
	add_child_autofree(_lit)


func after_each() -> void:
	Settings.reduced_motion = _rm


## A cell of n pieces in a row along x (0, 1, 2 ... m), one MultiMesh.
func _cell(c: int, n: int, paper: bool = false) -> Dictionary:
	var node := Node3D.new()
	_lit.add_child(node)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = paper
	mm.mesh = QuadMesh.new()
	mm.instance_count = n
	var wpos := PackedVector3Array()
	var mmi := PackedInt32Array()
	var slots := PackedInt32Array()
	var thr := PackedFloat32Array()
	for i: int in n:
		_lit._set_xf(mm, i, Transform3D(Basis(), Vector3(i, 0, 0)))
		wpos.append(Vector3(i, 0, 0))
		mmi.append(0)
		slots.append(i)
		thr.append(float(i) / n)
	var alive := PackedByteArray()
	alive.resize(n)
	alive.fill(1)
	var cd := {"node": node, "mms": [mm], "pos": wpos, "thr": thr, "mm": mmi, "slot": slots,
		"alive": alive, "bins": {}, "inv": Transform3D(), "n": n}
	_lit._cell[c] = cd
	return cd


func _scale(cd: Dictionary, i: int) -> float:
	return _lit._get_xf(cd["mms"][0], i).basis.x.length()


func test_a_scooped_piece_shrinks_toward_the_mouth() -> void:
	var cd := _cell(1, 4)
	_lit._hide(cd, 2, SphereLitter.SCOOP_S, Vector3(2, 0, 4))
	assert_eq(int(cd["n"]), 3, "off the books at once")
	assert_eq(cd["alive"][2], 0)
	assert_almost_eq(_scale(cd, 2), 1.0, 0.001, "still drawn the frame it is taken")
	_lit._step_fades(SphereLitter.SCOOP_S * 0.5)
	var xf: Transform3D = _lit._get_xf(cd["mms"][0], 2)
	assert_between(xf.basis.x.length(), 0.05, 0.95, "half way: smaller")
	assert_gt(xf.origin.z, 0.1, "and drawn toward the scoop")
	_lit._step_fades(SphereLitter.SCOOP_S)
	assert_almost_eq(_scale(cd, 2), 0.0, 0.001, "gone")
	assert_true(_lit._fades.is_empty(), "nothing left running")


func test_a_clean_cell_drains_in_a_wave_from_the_last_sweep() -> void:
	var cd := _cell(2, 12)
	var node: Node3D = cd["node"]
	_lit._sweep_pos = Vector3(0, 0, 0)
	_lit._sweep_at = _lit._now()
	_lit._drop(2, true)
	assert_false(_lit._cell.has(2), "off the books at once")
	assert_eq(_lit.piece_count(), 0)
	assert_true(is_instance_valid(node) and not node.is_queued_for_deletion(), "drawn while it drains")
	_lit._step_fades(0.3)
	assert_lt(_scale(cd, 0), _scale(cd, 11), "the near end goes first")
	assert_almost_eq(_scale(cd, 11), 1.0, 0.001, "the far end has not started")
	for k: int in 40:
		_lit._step_fades(0.1)
	assert_true(_lit._fades.is_empty(), "the wave ends")
	assert_true(node.is_queued_for_deletion(), "and the cell's node goes")


func test_loose_sheets_turn_into_the_scoop_without_lifting_a_remote_cleanup() -> void:
	var cd := _cell(3, 4, true)
	_lit._hide(cd, 0, SphereLitter.SCOOP_S, Vector3(3.0, 0.2, 0.0))
	_lit._hide(cd, 1, SphereLitter.THIN_S)
	_lit._step_fades(SphereLitter.SCOOP_S * 0.5)
	var sheet := _lit._get_xf(cd["mms"][0], 0)
	assert_between(sheet.origin.x, 0.15, 0.3, "short tug even at the far edge of the scoop")
	assert_between(sheet.origin.y, 0.08, 0.15, "just above the road")
	assert_gt(sheet.basis.x.y, 0.1, "the leading edge lifts")
	assert_between(sheet.basis.x.length(), 0.65, 0.9, "still legible during the pull")
	var remote := _lit._get_xf(cd["mms"][0], 1)
	assert_eq(remote.origin, Vector3.RIGHT)
	assert_eq(remote.basis.x.y, 0.0)
	_lit._step_fades(SphereLitter.THIN_S)
	assert_eq(_scale(cd, 0), 0.0)
	assert_eq(_scale(cd, 1), 0.0)
	assert_eq(_scale(cd, 2), 1.0, "untouched sheet")


func test_thinning_fades_too_and_reduced_motion_is_instant() -> void:
	var cd := _cell(3, 6)
	var batch := {}
	_lit._hide(cd, 0, SphereLitter.THIN_S, Vector3.INF, batch)
	_lit._hide(cd, 1, SphereLitter.THIN_S, Vector3.INF, batch)
	assert_eq(_lit._fades.size(), 1, "one fade for the batch")
	Settings.reduced_motion = true
	_lit._hide(cd, 2, SphereLitter.THIN_S)
	assert_almost_eq(_scale(cd, 2), 0.0, 0.001, "reduced motion: gone at once")
	var node: Node3D = cd["node"]
	_lit._drop(3, true)
	assert_true(node.is_queued_for_deletion(), "reduced motion: no drain")
	assert_eq(_lit._fades.size(), 1, "no drain fades added")
