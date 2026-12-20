extends GutTest
## O187. A placed paint (the Ferry blue can, FieldRelics, the only paint that is a world object on
## 6762a03) under a town footprint that registers AFTER the can was placed, with robot cleanup
## under it and travel (a scene rebuild from the save) afterwards.
##
## Production code driven: FieldRelics._process / _place / _recover (via Interactables),
## TargetReach.beacon_point / why / open_spot, YardKeepOut.add_world (the call VerdanceSite and
## Hinterland use to register a town's footprints), SliceOrbit.on_hex_clean (crew shape),
## SaveManager.write_dict / read_dict / migrate, GameState.to_dict / from_dict, Codex.
## Stand-ins: the world node (only the fields FieldRelics and TargetReach read), the globe (a
## level-7 10 m SphereGrid with seed 4471, as tests/test_target_reach.gd) and the trail entry
## (built as FieldRelics._plan builds it). The real Verdance geometry is measured by
## tools/opus/o187/probe.gd (see docs/opus/O186.md, O187).

const Relics := preload("res://systems/field_relics.gd")
const SAVE := "user://o187_probe.save"


class Carrier extends Patch:
	func _ready() -> void:
		pass


class World extends Node3D:
	var patch: Patch
	var interactables: Interactables
	var objectives: Objectives = null
	var building: bool = false
	var field: SphereField

	func any_modal_open() -> bool:
		return false


static var _grid: SphereGrid
static var _terrain: SphereTerrain
var _cells: SphereCells
var _field: SphereField
var _ko: YardKeepOut
var _dir: Vector3
var _snap: Dictionary
var _motion: bool


func before_all() -> void:
	if _grid == null:
		_grid = SphereGrid.for_hex_size(7, 10.0)
		_terrain = SphereTerrain.new(_grid, 4471)


func before_each() -> void:
	_snap = GameState.to_dict()
	_motion = Settings.reduced_motion
	GameState.new_game()
	Settings.reduced_motion = true
	GameState.flags["locker_owned"] = true
	_cells = SphereCells.new(_grid.cell_count())
	_field = SphereField.new(_grid, _terrain, _cells, 4471)
	_ko = YardKeepOut.new()
	_ko.radius = _terrain.R
	_field.keep_out = _ko.blocks
	var t := TargetReach.for_field(_field)
	_dir = Vector3.ZERO
	var base: Vector3 = Vector3(0.3, 0.8, 0.2).normalized()
	for k: int in 200:
		var d: Vector3 = (base + Vector3(sin(k * 1.7), cos(k * 2.3), sin(k * 0.9)) * 0.01 * k).normalized()
		if t.why(d) == "" and t.reach(d) == "":
			_dir = d
			break


func after_each() -> void:
	GameState.from_dict(_snap)
	Settings.reduced_motion = _motion
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _orbit() -> SliceOrbit:
	var o: SliceOrbit = autofree(SliceOrbit.new())
	var w: World = autofree(World.new())
	w.field = _field
	o.w = w
	o.globe = autofree(OrbitPlanet.new())
	o.globe.cells = _cells
	o.globe.field = _field
	add_child(w)
	w.patch = Carrier.new()
	w.add_child(w.patch)
	w.patch.set_physics_process(false)
	w.patch.set_process(false)
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	o.cam = autofree(SphereCam.new())
	return o


## FieldRelics as attach + _plan leave it for this save (only the finds the Codex lacks).
func _relics(o: SliceOrbit) -> Node3D:
	var node: Node3D = Relics.new()
	node.orbit = o
	node.registry = (o.w as World).interactables
	add_child_autofree(node)
	var defs := Relics.catalog()
	if not Codex.is_unlocked("relics:ferry_blue"):
		node.trail.append({"info": defs[3], "i": 3, "pos": _terrain.ground(_dir), "hinted": false})
	node.set_process(false)
	return node


func _walk(node: Node3D, o: SliceOrbit, p: Vector3) -> void:
	(o.w as World).patch.global_position = p
	node.poll = 0.0
	node._process(0.2)


## A point `m` metres east of the can's planned spot in its ground frame.
func _off(m: float) -> Vector3:
	var fr := SphereGrid.frame(_dir)
	return _terrain.ground((_dir * _terrain.R + fr.x * m).normalized())


## The footprint a town registers later: a 14 x 10 m building centred on the can.
func _late_footprint() -> void:
	var fr := Transform3D(SphereGrid.frame(_dir), _terrain.ground(_dir))
	_ko.add_world("town_late", [[fr, Rect2(-7, -5, 14, 10)]])


func _save() -> Dictionary:
	assert_true(SaveManager.write_dict(SAVE, GameState.to_dict()))
	return SaveManager.read_dict(SAVE)


func _codex_count(key: String) -> int:
	return (GameState.flags.get("codex", []) as Array).count(key)


func test_rig_has_open_ground() -> void:
	assert_ne(_dir, Vector3.ZERO, "an open, reachable spot for the can")


## Footprints known before Lumi arrives: the can is placed on open ground (the real-game case
## on seed 4471, all four relics; tools/opus/o187/probe.gd).
func test_footprint_known_before_placing_moves_the_can_out() -> void:
	_late_footprint()
	var o := _orbit()
	var relics := _relics(o)
	_walk(relics, o, _off(40.0))
	assert_true(relics.trail[0].has("node"))
	var at: Vector3 = (relics.trail[0].node as Node3D).global_position
	var t := TargetReach.for_world(o.w)
	assert_eq(t.why(at.normalized()), "", "placed outside the building")
	assert_eq(t.reach(at), "")


## The boundary O187 asks about: the footprint registers after the can is placed (a hub town or
## hinterland hex that finishes building while Lumi is already near). Crews then clean the cell
## under it. The can must stay claimable, once, from open ground.
func test_footprint_after_placing_with_crew_cleanup_and_travel() -> void:
	var o := _orbit()
	var relics := _relics(o)
	_walk(relics, o, _off(40.0))
	assert_true(relics.trail[0].has("node"), "placed within 80 m")
	var can: Node3D = relics.trail[0].node
	_late_footprint()
	# Crews (near and far) clean the cell under the can and its neighbours.
	var hid := _grid.cell_at(_dir)
	for h: int in [hid] + Array(_grid.neighbors(hid)):
		o.on_hex_clean(h, true, {})
	for k: int in 20:  # a few seconds of play near the can
		_walk(relics, o, _off(30.0))
	assert_true(is_instance_valid(can), "crew cleanup never removes the can")
	assert_eq(relics.trail.size(), 1)
	var t := TargetReach.for_world(o.w)
	var at := can.global_position
	var stuck := t.why(at.normalized()) == "building"
	# Lumi stands on the nearest open ground to the can and presses E.
	var stand := t.open_spot(_terrain.ground(_dir))
	assert_eq(t.why(stand.normalized()), "", "the stand point is open ground")
	var e: Dictionary = (o.w as World).interactables.nearest(stand)
	var fixed := relics.has_method("refit")
	if not fixed:
		# 6762a03: the can keeps the spot it took before the footprint was known.
		assert_true(stuck, "COUNTEREXAMPLE (base): the can sits inside the late footprint")
		assert_true(e.is_empty(), "COUNTEREXAMPLE (base): no E prompt from open ground; claim waits for a reload")
	else:
		assert_false(stuck, "the can moved out of the late footprint")
		assert_false(e.is_empty(), "E from open ground reaches the can")
	# Travel: save, the scene goes, the world is rebuilt from the save (FieldRelics re-planned).
	var saved := _save()
	relics.queue_free()
	await get_tree().process_frame
	(o.w as World).interactables.nearest(Vector3.ZERO)  # drop freed anchors
	GameState.from_dict(SaveManager.migrate(saved.duplicate(true)))
	relics = _relics(o)
	_walk(relics, o, _off(40.0))
	assert_true(relics.trail[0].has("node"))
	can = relics.trail[0].node
	assert_eq(t.why(can.global_position.normalized()), "", "after travel the can is re-placed on open ground")
	stand = can.global_position
	e = (o.w as World).interactables.nearest(stand)
	assert_false(e.is_empty())
	(e["use"] as Callable).call()
	(e["use"] as Callable).call()
	assert_eq(_codex_count("relics:ferry_blue"), 1, "claimed once")
	assert_true(LumiStyle.swatch_unlocked("ferry_blue"))
	assert_true(relics.trail.is_empty())
	# A second rebuild plans nothing.
	GameState.from_dict(SaveManager.migrate(_save().duplicate(true)))
	var again := _relics(o)
	assert_true(again.trail.is_empty(), "nothing re-planned after the claim")


## Hidden (Lumi walked off past 95 m) when the footprint arrives, then back: same answer.
func test_footprint_while_hidden_then_return() -> void:
	var o := _orbit()
	var relics := _relics(o)
	_walk(relics, o, _off(40.0))
	var can: Node3D = relics.trail[0].node
	_walk(relics, o, _off(200.0))
	assert_false(can.visible)
	_late_footprint()
	_walk(relics, o, _off(30.0))
	assert_true(can.visible)
	var t := TargetReach.for_world(o.w)
	var inside := t.why(can.global_position.normalized()) == "building"
	assert_eq(inside, not relics.has_method("refit"), "base keeps it inside; the fix moves it")
