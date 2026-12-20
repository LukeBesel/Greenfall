extends GutTest
## O213 · Reenter the map while a drag is interrupted by a story beat and verify order count.
## Real SphereCommand + real SphereCrew (the tests/test_v8bot.gd fixture), real story-beat locks
## (Cine.begin/end, TvBroadcast._lock, StarPeek._lock), real map/modal path (SliceOrbit.set_input),
## real Command toggling (the open_command / ui_cancel keys reach SphereCommand first, then the
## world flips SphereCam.view). The order ledger counts every SphereCrew.order() call and every
## call that actually changed a robot's job.

const PAN := 60.0  # well past SphereCommand.PAN_THRESHOLD (7 px)

var _g: SphereGrid
var _t: SphereTerrain


## Independent order ledger: wraps the production order().
class CountingCrew extends SphereCrew:
	var calls := 0
	var accepted := 0

	func order(u: Dictionary, cell: int) -> void:
		calls += 1
		var before := int(u.job)
		super.order(u, cell)
		if int(u.job) == cell and before != cell:
			accepted += 1


class CursorCommand extends SphereCommand:
	var cursor := Vector2.INF

	func _aim_point(vp: Viewport) -> Vector2:
		return super._aim_point(vp) if centered() or cursor == Vector2.INF else cursor


## What a story beat reads from `world`: cam, patch, hud, music.
class FakePatch extends Node:
	var input: Variant = null


class World extends Node3D:
	var cam: SphereCam
	var patch: Node
	var hud: Node
	var music: Node


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func _crew() -> CountingCrew:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := CountingCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.hubs = PackedInt32Array([100])
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	return crew


func _run(crew: SphereCrew, seconds: float, dt: float = 0.1) -> void:
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)


## [crew, units nearest first, goal cell (dirty), world, cmd]. Crew deterministic (no RNG draw).
func _fixture() -> Array:
	var crew := _crew()
	var ring: PackedInt32Array = _g.cells_around(100, 3)
	var zc: int = ring[ring.size() - 1]
	var by_d: Array = []
	for c: int in ring:
		if c != zc and c != 100:
			by_d.append([_g.distance_m(c, zc), c])
	by_d.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var us: Array = []
	for k: int in [0, by_d.size() / 2, by_d.size() - 1]:
		us.append(crew.spawn("scoopie", 0, int(by_d[k][1])))
	_run(crew, 5.0)
	crew.cells.set_state(zc, 0)
	crew.cells.set_junk(zc, 1.0)
	var world := World.new()
	world.patch = FakePatch.new()
	world.add_child(world.patch)
	add_child_autofree(world)
	var cam := SphereCam.new()
	cam.target = crew.focus
	cam.surface = crew.surface
	world.add_child(cam)
	world.cam = cam
	cam.view = "command"
	cam.set_physics_process(false)
	cam.set_process(false)
	cam.command_focus = _g.centers[zc]
	var ground := crew.surface.ground(_g.centers[zc])
	cam.camera.look_at_from_position(ground + _g.centers[zc] * 80.0, ground, SphereMath.any_perpendicular(_g.centers[zc]))
	var cmd := CursorCommand.new()
	cmd.name = "SphereCommand"
	cmd.crew = crew
	cmd.surface = crew.surface
	cmd.cam = cam
	cmd.grid = _g
	world.add_child(cmd)
	cmd._process(0.0)
	crew.calls = 0
	crew.accepted = 0
	return [crew, us, zc, world, cmd]


func _center() -> Vector2:
	return get_viewport().get_visible_rect().size * 0.5


func _mouse(cmd: SphereCommand, at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = at
	e.button_index = button
	e.pressed = down
	cmd._unhandled_input(e)


func _move(cmd: SphereCommand, at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	cmd._unhandled_input(e)


func _frames(cmd: SphereCommand, n: int) -> void:
	for i: int in n:
		cmd._process(1.0 / 60.0)


## Start a row drag (the "Cleaners" row) and carry it past the pan threshold.
func _row_drag(cmd: CursorCommand) -> Vector2:
	var row := Rect2(20, 155, 180, 22)
	cmd.overlay.worker_rows["clean"] = row
	_mouse(cmd, row.get_center(), true)
	assert_eq(cmd.drag_role, "clean", "row drag armed")
	_move(cmd, _center() + Vector2(0, -PAN))
	_move(cmd, _center())
	assert_true(cmd._map_dragging)
	return row.get_center()


## Start a robot drag (press on its dot) and carry it to the goal.
func _worker_drag(cmd: CursorCommand, worker: Dictionary) -> void:
	var dot := _center() + Vector2(88, 42)
	cmd.overlay.dots.append({"unit": worker, "pos": dot})
	_mouse(cmd, dot, true)
	assert_true(is_same(cmd.drag_worker, worker), "robot drag armed")
	_move(cmd, _center())
	assert_true(cmd._map_dragging)


## Leave Command and come back with the real keys: SphereCommand sees the key first (it is a child
## of the world, so _unhandled_input reaches it before slice.gd), then the world flips the view.
func _reenter(cmd: SphereCommand, frames_between: int, key := "open_command") -> void:
	var press := InputEventAction.new()
	press.action = key
	press.pressed = true
	cmd._unhandled_input(press)
	cmd.cam.view = "follow"
	_frames(cmd, frames_between)
	var again := InputEventAction.new()
	again.action = "open_command"
	again.pressed = true
	cmd._unhandled_input(again)  # inactive here: ignored, as in the game
	cmd.cam.view = "command"
	_frames(cmd, 1)


func _assert_no_order(crew: CountingCrew, goal: int, why: String) -> void:
	assert_eq(crew.calls, 0, why + ": no order() call")
	assert_false(crew.is_claimed(goal), why + ": goal unclaimed")


# --- Controls: an uninterrupted drag gives exactly one order --------------------------------

func test_control_row_drag_orders_once() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	_row_drag(cmd)
	_mouse(cmd, _center(), false)
	assert_eq(crew.calls, 1)
	assert_eq(crew.accepted, 1)
	assert_eq(crew._claimed.get(f[2]), f[1][0].name, "nearest robot")
	_mouse(cmd, _center(), false)  # duplicated release
	assert_eq(crew.calls, 1, "a second release adds nothing")


func test_control_worker_drag_orders_once() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	_worker_drag(cmd, f[1][2])
	_mouse(cmd, _center(), false)
	assert_eq(crew.calls, 1)
	assert_eq(crew._claimed.get(f[2]), f[1][2].name, "the dragged robot")


# --- A real Cine (story beat) interrupts the drag ---------------------------------------------

func _cine(world: World) -> Cine:
	var c := Cine.new()
	c.world = world
	world.add_child(c)
	c.begin()
	return c


func test_cine_mid_row_drag_release_during_film_then_reenter() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	_row_drag(cmd)
	var c := _cine(f[3])
	assert_false(cmd.cam.input_enabled, "the beat takes the controls")
	_frames(cmd, 3)
	assert_eq(cmd.drag_role, "", "the stroke ends while the film runs")
	c._unhandled_input(_release_event())  # the film does not swallow mouse releases
	_mouse(cmd, _center(), false)
	await c.end()
	assert_true(cmd.cam.input_enabled)
	_reenter(cmd, 2)
	_mouse(cmd, _center(), false)  # a stale second release after reentry
	_assert_no_order(crew, f[2], "interrupted row drag")
	_row_drag(cmd)
	_mouse(cmd, _center(), false)
	assert_eq(crew.calls, 1, "a fresh drag after reentry orders exactly once")
	assert_eq(crew.accepted, 1)


func test_cine_mid_worker_drag_held_through_film_released_after() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	_worker_drag(cmd, f[1][1])
	var c := _cine(f[3])
	_frames(cmd, 2)
	await c.end()
	_frames(cmd, 1)
	_move(cmd, _center() + Vector2(2, 1))  # still holding, moves after the film
	_mouse(cmd, _center(), false)  # first release the game sees
	_assert_no_order(crew, f[2], "worker drag held through a film")
	_reenter(cmd, 1, "ui_cancel")
	_worker_drag(cmd, f[1][1])
	_mouse(cmd, _center(), false)
	assert_eq(crew.calls, 1)
	assert_eq(crew._claimed.get(f[2]), f[1][1].name)


func test_cine_mid_row_click_no_send_to_selection() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	crew.set_zone_cell("clean", f[2], true)
	crew.set_zone_count("clean", 1)
	_run(crew, 0.2)
	for u: Dictionary in f[1]:
		crew._drop_job(u)
		u.mode = "idle"
	crew._claimed.clear()
	crew.calls = 0
	crew.accepted = 0
	var row := Rect2(20, 155, 180, 22)
	cmd.overlay.worker_rows["clean"] = row
	_mouse(cmd, row.get_center(), true)  # a click, not a drag: would call send_to_selection
	var c := _cine(f[3])
	_frames(cmd, 2)
	await c.end()
	_reenter(cmd, 1)
	cmd.overlay.worker_rows["clean"] = row  # the overlay rebuilds its rows each draw; keep the fixture row live
	_mouse(cmd, row.get_center(), false)
	assert_eq(crew.calls, 0, "the interrupted click sends nobody")
	cmd.overlay.worker_rows["clean"] = row
	_mouse(cmd, row.get_center(), true)
	_mouse(cmd, row.get_center(), false)
	# The crew keeps working under the film: the painted zone (count 1) already called one robot.
	var on_goal: int = (f[1] as Array).filter(func(u: Dictionary) -> bool: return int(u.job) == f[2]).size()
	assert_eq(on_goal, 1, "exactly one robot on the goal (zone call during the film)")
	assert_eq(crew.calls, 0, "a fresh click respects the count of 1: no extra order")
	assert_string_contains(cmd.dispatch_hint, "1")


# --- Other story-beat locks and the map ------------------------------------------------------

func test_tv_and_star_peek_locks_cancel_a_drag() -> void:
	for beat: Node in [TvBroadcast.new(), StarPeek.new()]:
		var f := _fixture()
		var crew: CountingCrew = f[0]
		var cmd: CursorCommand = f[4]
		beat.set("world", f[3])
		_row_drag(cmd)
		beat.call("_lock", true)
		_frames(cmd, 1)
		beat.call("_lock", false)
		_reenter(cmd, 1)
		_mouse(cmd, _center(), false)
		_assert_no_order(crew, f[2], beat.get_class() + " " + str(beat.get_script().resource_path))
		beat.free()


func test_map_open_close_mid_drag_via_slice_orbit_set_input() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	var so := SliceOrbit.new()
	so.w = f[3]
	f[3].patch = null  # SliceOrbit.set_input types it as Patch; null is its no-Lumi path
	so.cam = cmd.cam
	_worker_drag(cmd, f[1][0])
	so.set_input(false)  # OrbitLayers.open_survey / any modal
	assert_true(cmd.drag_worker.is_empty(), "set_input(false) cancels synchronously, no frame needed")
	so.set_input(true)
	_mouse(cmd, _center(), false)
	_assert_no_order(crew, f[2], "map opened and closed mid drag")
	so.free()


func test_tree_pause_beat_cancels() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	_row_drag(cmd)
	cmd.notification(Node.NOTIFICATION_PAUSED)  # DocumentView.show_doc pauses the tree (letters)
	cmd.notification(Node.NOTIFICATION_UNPAUSED)
	_mouse(cmd, _center(), false)
	_assert_no_order(crew, f[2], "paused beat")


# --- Boundaries --------------------------------------------------------------------------------

## A lock that is taken and given back before SphereCommand runs a frame or sees an event leaves
## the drag alive: the order is placed by the later release. Measured, not a reachable beat on this
## SHA (Cine.end awaits >= 0.4 s; TvBroadcast / StarPeek hold for their duration).
func test_boundary_zero_frame_lock_keeps_the_drag() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	_row_drag(cmd)
	cmd.cam.input_enabled = false
	cmd.cam.input_enabled = true
	_mouse(cmd, _center(), false)
	assert_eq(crew.calls, 1, "documented: one order, never two")


## Reentering Command by the real keys always cancels, even with zero frames between.
func test_boundary_same_frame_reentry_by_key_cancels() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	_row_drag(cmd)
	_reenter(cmd, 0)
	_mouse(cmd, _center(), false)
	_assert_no_order(crew, f[2], "same-frame reentry")


## Twenty alternating interrupted / clean drags: orders == clean drags exactly.
func test_ledger_twenty_cycles() -> void:
	var f := _fixture()
	var crew: CountingCrew = f[0]
	var cmd: CursorCommand = f[4]
	var expected := 0
	for i: int in 20:
		for u: Dictionary in f[1]:
			crew._drop_job(u)
			u.mode = "idle"
		crew._claimed.clear()
		_row_drag(cmd)
		if i % 2 == 0:
			cmd.cam.input_enabled = false  # the beat lock
			_frames(cmd, 1 + i % 3)
			cmd.cam.input_enabled = true
			_reenter(cmd, i % 2)
		else:
			expected += 1
		_mouse(cmd, _center(), false)
		_mouse(cmd, _center(), false)
	assert_eq(crew.calls, expected, "order() calls == uninterrupted drags")
	assert_eq(crew.accepted, expected)


func _release_event() -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.position = _center()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = false
	return e
