class_name SphereCommand
extends Node
## [orbC] Command view on a round planet: SphereCam's "command" view (30-400 m up, top of the
## screen = the camera frame's forward) replaces the flat overhead camera. Picking ray-casts
## against the globe (the terrain height, not a plane) and returns cell ids, so zone painting,
## robot orders and hex picking all speak cell ids like the rest of the sphere code.
## CommandOverlay draws only unfinished tiles in signal.
## Input (when `input_enabled`): move keys / left stick pan the view away from Lumi (who stands
## still meanwhile), click selects, drag pans, Shift-drag or Scoop paints the job's zone, right drag or Bale erases it, middle click
## or Lens View (V / right stick click) sends the nearest robot to the highlighted hex.
## Tab cycles the role, interact (E) recentres on Lumi.
## CommandOverlay draws the robots (clustered when they crowd), the zone and the role label.

signal cell_picked(cell: int)

## [v6crew] Jobs a zone can be painted for (Haul Bugs follow the bales, so they have none).
const ROLES: Array[String] = ["clean", "plant", "water", "skim"]
const COMMAND_KEYS := [KEY_TAB, KEY_MINUS, KEY_KP_SUBTRACT, KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_ESCAPE]

const SignalNetwork := preload("res://systems/fable/f056/signal_network.gd")
const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")
var coverage: SignalMask
var signal_edges := PackedVector3Array()
var _network: SignalNetwork
var _last_signal: Array = []
var _relay_wait := 0.0
var beyond_signal := false


func refresh_signal(delta: float) -> void:
	_relay_wait -= delta
	if _relay_wait > 0.0:
		return
	_relay_wait = 0.25
	if not grid or not crew or not is_instance_valid(crew.focus) or not is_instance_valid(crew.world):
		coverage = null
		return
	var orbit := crew.world.get("orbit") as SliceOrbit
	if not orbit or not orbit.globe or not orbit.globe.site_manager:
		coverage = null
		return
	var sm := orbit.globe.site_manager
	var cell := grid.cell_at(surface.up_at(crew.focus.global_position))
	var tier := SignalTower.tier()
	var lenses := Codex.is_unlocked("relics:lenses")
	var stamp := [cell, tier, lenses, sm.built.duplicate(), sm.levels.duplicate()]
	if coverage and _network.grid == grid and stamp == _last_signal:
		return
	_last_signal = stamp
	_network = SignalNetwork.new(grid)
	if lenses:
		for i: int in _network.lumi_m.size():
			_network.lumi_m[i] += 40.0
	coverage = _network.mask(SignalNetwork.bases_from_sites(sm), grid.centers[cell], tier)
	signal_edges = coverage.perimeter()


func in_signal(cell: int) -> bool:
	# [O056] The mask's bitset (built once per mask; frame() builds it anyway) instead of testing
	# every relay on each call: the painted-zone loop asks this for every painted cell every frame.
	return cell >= 0 and (coverage == null or coverage.sees_cell(cell))


func worker_visible(unit: Dictionary) -> bool:
	return coverage == null or in_signal(grid.cell_at(crew.unit_dir(unit)))


func signal_hint() -> String:
	return tr("Out of signal. Move closer or upgrade the Signal Tower.")


var cam: SphereCam
var surface: SphereSurface
var grid: SphereGrid
var crew: SphereCrew
var streamer: SphereStreamer
var input_enabled: bool = true
var role: String = "clean"
var hover_cell: int = -1
# Left press is tentative until release. Once panning begins, returning
# to the start cannot turn that drag back into a work order.
const PAN_THRESHOLD := 7.0
var _map_pressed := false
var _map_dragging := false
var _map_origin := Vector2.ZERO
var _map_last := Vector2.ZERO
var _map_cell := -1
var drag_worker: Dictionary = {}
var drag_role := ""
var _brush_button := MOUSE_BUTTON_NONE
var _paint: int = 0  # 1 paint, -1 erase
var _paint_key: Key = KEY_NONE  # Only the key that started this stroke can release it.
## [v3qa] Controller: the cell under the screen centre is the cursor; A held paints, X held
## erases, Y cycles the role (the flat Command view's pad scheme). A kid on a pad could not
## paint a zone at all, so "Send your robot to work" never finished.
var using_pad: bool = false
var _keyboard_aim := false
var _pointer_delta := Vector2.ZERO
var dispatch_hint := ""
var _hint_left := 0.0
var _pad_paint: int = 0
var _was_command: bool = false
## Lumi's input: off while commanding, so the move keys pan the view instead of walking.
var lumi_input: PlayerInput
var overlay: CommandOverlay
## [v6crew] Cells painted since the view was opened (the guided step's "Good!" line).
var painted_now: int = 0
## [v6crew] The robot under the cursor (or the pad's reticle): its line is shown by the overlay.
var hover_unit: Dictionary = {}


## [v8bot] Owner: "you should be able to select how many robots come and it should choose the
## closest ones". With a zone painted for the job, the card shows "Robots here: − N +": click the
## buttons, press - / +, or D-pad left / right. N closest robots of the job come (SphereCrew
## zone_count / _assign_zones); "all" is the default.
func focus_in_signal() -> bool:
	return coverage == null or cam == null or cam.command_focus == Vector3.ZERO or in_signal(grid.cell_at(cam.command_focus))


var _here_memo: Array = []


func zone_here() -> bool:
	if crew == null or not focus_in_signal():
		return false
	# [O056] Asked several times a frame; the answer only changes with the paint or the mask.
	# zone_for() hands out a new dictionary whenever the paint changes, so its identity is the key.
	var z: Dictionary = crew.zone_for(role, view_hub())
	var rev: int = coverage.revision if coverage else -1
	if _here_memo.size() == 5 and is_same(_here_memo[0], z) and int(_here_memo[1]) == z.size() and is_same(_here_memo[2], coverage) and int(_here_memo[3]) == rev:
		return bool(_here_memo[4])
	var hit := false
	for cell: int in z:
		if in_signal(cell):
			hit = true
			break
	_here_memo = [z, z.size(), coverage, rev, hit]
	return hit


## [v8bot] [count shown, robots of the job here]: count 0 = all.
func count_now() -> Array[int]:
	var hub := view_hub()
	var total: int = int(crew.zone_crew(role, hub)["total"]) if crew != null else 0
	var n: int = crew.zone_count(role, hub) if crew != null else 0
	return [0 if n <= 0 or n >= total else n, total]


## [v8bot] One more (+1) or one fewer (-1) robot for the painted zone; never below 1 (erase the
## paint to call none), and as many as the crew has is "all".
## [audit] A press that can change nothing buzzes and says why, instead of doing nothing silently.
func change_count(step: int) -> void:
	if crew == null:
		return
	if not zone_here():
		_count_refused(tr("Paint a zone first."))
		return
	var ct: Array[int] = count_now()
	var total: int = ct[1]
	if total <= 0:
		_count_refused(tr("No robots for this job here yet."))
		return
	var cur: int = total if ct[0] == 0 else ct[0]
	var nxt: int = clampi(cur + step, 1, total)
	if cur == nxt:
		_count_refused(tr("All robots for this job are already assigned.") if step > 0 else tr("At least one robot works a zone. Erase the paint to call none."))
		return
	dispatch_hint = ""
	_hint_left = 0.0
	crew.set_zone_count(role, 0 if nxt >= total else nxt, view_hub())
	Audio.play("blip", 1.3 if step > 0 else 1.1, -12.0)


func _count_refused(why: String) -> void:
	dispatch_hint = why
	_hint_left = 2.0
	Audio.play("buzz", 1.2, -8.0)


## [v6crew] The jobs the player can paint right now: those he has a robot for (always "clean").
func roles() -> Array[String]:
	var out: Array[String] = ["clean"]
	if crew != null:
		for r: String in ROLES:
			if r == "clean":
				continue
			for u: Dictionary in crew.robots():
				if str(u["role"]) == r:
					out.append(r)
					break
	return out


func next_role() -> void:
	dispatch_hint = ""
	var rs: Array[String] = roles()
	role = rs[(rs.find(role) + 1) % rs.size()]
	cancel_stroke()
	painted_now = 0


## [v6crew] The hub this view is over (the one nearest the camera's focus).
func view_hub() -> int:
	if crew == null:
		return -1
	var d: Vector3 = cam.command_focus if cam != null and cam.command_focus != Vector3.ZERO else Vector3.ZERO
	if d == Vector3.ZERO and crew.focus != null and is_instance_valid(crew.focus):
		d = surface.up_at(crew.focus.global_position)
	return crew.nearest_hub(d) if d != Vector3.ZERO else crew.hub_cell


func _ready() -> void:
	Settings.changed.connect(cancel_stroke)
	Settings.changed.connect(func() -> void: _pin_controls.clear())
	var cl := CanvasLayer.new()
	cl.layer = 4  # [v7look] under the HUD (5): the overlay's shade dims the world, never the HUD
	add_child(cl)
	overlay = CommandOverlay.new()
	overlay.cmd = self
	cl.add_child(overlay)


## Where a camera ray through `screen_pos` meets the ground: a unit direction (ZERO = sky).
## Intersects the sphere at the planet radius, then refines against the terrain height there.
static func pick_dir(camera: Camera3D, screen_pos: Vector2, p_surface: SphereSurface) -> Vector3:
	var o: Vector3 = camera.project_ray_origin(screen_pos) - p_surface.center
	var d: Vector3 = camera.project_ray_normal(screen_pos)
	return ray_dir(o, d, p_surface)


## Ray (origin relative to the planet centre, unit direction) against the ground.
static func ray_dir(o: Vector3, d: Vector3, p_surface: SphereSurface) -> Vector3:
	var h: float = 0.0
	var hit := Vector3.ZERO
	for _i: int in 5:
		var r: float = p_surface.radius + h
		var b: float = o.dot(d)
		var c: float = o.dot(o) - r * r
		var disc: float = b * b - c
		if disc < 0.0:
			return hit  # misses the planet (or the refined shell): keep the last hit
		var t: float = -b - sqrt(disc)
		if t < 0.0:
			t = -b + sqrt(disc)
			if t < 0.0:
				return hit
		hit = (o + d * t).normalized()
		var nh: float = p_surface.height(hit)
		if absf(nh - h) < 0.02:
			break
		h = nh
	return hit


static func pick_cell(camera: Camera3D, screen_pos: Vector2, p_surface: SphereSurface, p_grid: SphereGrid) -> int:
	var d: Vector3 = pick_dir(camera, screen_pos, p_surface)
	return p_grid.cell_at(d) if d != Vector3.ZERO else -1


## [v8bot] Whether `world` (the slice) shows the Command view now: the event banner and the play
## HUD step aside for it.
static func open_in(world: Object) -> bool:
	if world == null or not is_instance_valid(world):
		return false
	var orb: Variant = world.get("orbit")
	if not orb is SliceOrbit:
		return false
	var c: SphereCam = (orb as SliceOrbit).cam
	return c != null and c.view == "command"


func is_active() -> bool:
	return cam != null and cam.view == "command"


## A menu can take the release event or pause the tree entirely.
## Cancel strokes on entry so closing it cannot keep painting.
func cancel_stroke() -> void:
	_map_pressed = false
	_map_dragging = false
	_map_cell = -1
	drag_worker = {}
	drag_role = ""
	_brush_button = MOUSE_BUTTON_NONE
	_paint = 0
	_paint_key = KEY_NONE
	_pad_paint = 0


func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_pointer_delta = Vector2.ZERO
		cancel_stroke()


## Keyboard panning and the controller share a reticle. Moving the
## pointer lets a trackpad user point at a hex and press V instead.
func centered() -> bool:
	return using_pad or _keyboard_aim


func _aim_point(vp: Viewport) -> Vector2:
	return vp.get_visible_rect().size * 0.5 if centered() else vp.get_mouse_position()


## The lens only operates in Follow. Reuse its binding here unless
## it has been remapped onto one of Command's fixed controls.
static func dispatch_binding(pad: bool) -> InputEvent:
	var ev := Settings.binding("lens_view", pad)
	if ev is InputEventJoypadButton and ev.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		return null
	if ev is InputEventKey and KeyNames.code_of(ev) in COMMAND_KEYS:
		return null
	if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		return null
	return ev


## The default mouse button comes first in both actions. Look up the
## keyboard alternative directly so the legend and the brush agree.
static func paint_binding(action: String) -> InputEventKey:
	if action not in ["scoop", "cube"] or not InputMap.has_action(action):
		return null
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey and KeyNames.code_of(ev) not in COMMAND_KEYS and Settings.find_conflict(action, ev).is_empty():
			return ev
	return null


func _process(_delta: float) -> void:
	var on: bool = is_active()
	if not dispatch_hint.is_empty():
		_hint_left -= _delta
		if not on or _hint_left <= 0.0:
			dispatch_hint = ""
	if on:
		refresh_signal(_delta)
	else:
		_relay_wait = 0.0
	beyond_signal = false
	if on != _was_command:
		_was_command = on
		_pin_controls.clear()
		_pointer_delta = Vector2.ZERO
		if on:
			using_pad = Settings.last_input_pad
			_keyboard_aim = true
			if overlay:
				overlay.open_survey()
		cancel_stroke()
		painted_now = 0
		if not roles().has(role):
			role = "clean"
		if lumi_input:
			lumi_input.enabled = not on and (cam == null or cam.input_enabled)
		if not on and cam:
			cam.recenter_command()
	var ready_to_paint := on and input_enabled and cam.input_enabled
	if ready_to_paint and not InputGuard.away and InputMap.has_action("move_left"):  # a controller goes on sending behind another window
		cam.pan_command(Input.get_vector("move_left", "move_right", "move_forward", "move_back"), _delta)
	if not ready_to_paint or cam.camera == null:
		_pointer_delta = Vector2.ZERO
		cancel_stroke()
		hover_cell = -1
		hover_unit = {}
		return
	var vp: Viewport = cam.get_viewport()
	if vp == null:
		return
	var at := _aim_point(vp)
	if not centered() and _over_controls(at):
		hover_cell = -1
		hover_unit = {}
		return
	hover_cell = pick_cell(cam.camera, at, surface, grid)
	if hover_cell >= 0 and not in_signal(hover_cell):
		beyond_signal = true
		hover_cell = -1
	var paint: int = _pad_paint if using_pad else _paint
	if paint != 0:
		_brush(hover_cell, paint)
	hover_unit = _unit_near(at, 26.0) if crew != null and paint == 0 else {}


## The card and hints are drawn directly, so GUI input does not stop at
## their edges. The moving robot tooltip must never interrupt a stroke.
func _over_controls(at: Vector2) -> bool:
	if overlay == null:
		return false
	for panel: Dictionary in overlay.panels:
		if panel.name in ["card", "hints", "flag"] and (panel.rect as Rect2).has_point(at):
			return true
	return _count_button(at) != 0


func _count_button(at: Vector2) -> int:
	if overlay != null and not overlay.buttons.is_empty() and zone_here():
		for k: String in overlay.buttons:
			if (overlay.buttons[k] as Rect2).grow(4.0).has_point(at):
				return -1 if k == "minus" else 1
	return 0


## Cleared ground can still take planting orders, but never an invisible cleanup order.
func can_highlight(cell: int) -> bool:
	if cell < 0 or not crew or not in_signal(cell):
		return false
	if role != "clean":
		return true
	return CommandOverlay.survey_state(crew.cells, cell, false) == CommandOverlay.Survey.DIRTY


## A tap can begin and end between frames. Apply the first cell at
## button-down, then let the normal frame loop extend a held stroke.
func _brush(cell: int, paint: int) -> void:
	if cell < 0 or crew == null or paint == 0:
		return
	if not in_signal(cell):
		_count_refused(signal_hint())
		return
	if paint > 0 and not can_highlight(cell):
		return
	if paint > 0 and not (crew.zones.get(role, {}) as Dictionary).has(cell):
		painted_now += 1
	dispatch_hint = ""
	crew.set_zone_cell(role, cell, paint > 0)


func _key_stroke(event: InputEventKey, action: String) -> void:
	cancel_stroke()
	if is_inside_tree():
		get_viewport().set_input_as_handled()
	if not crew or not cam.camera:
		return
	var point := _aim_point(cam.get_viewport())
	if not centered() and _over_controls(point):
		return
	var cell := pick_cell(cam.camera, point, surface, grid)
	if cell >= 0:
		_paint_key = KeyNames.code_of(event)
		_paint = 1 if action == "scoop" else -1
		_brush(cell, _paint)
		if in_signal(cell):
			cell_picked.emit(cell)


func _drag_map(at: Vector2) -> void:
	if not _map_dragging and at.distance_to(_map_origin) < PAN_THRESHOLD:
		return
	_map_dragging = true
	if drag_role != "" or not drag_worker.is_empty():
		_map_last = at
		return
	var shift := _map_last - at
	_map_last = at
	var height := maxf(1.0, cam.get_viewport().get_visible_rect().size.y)
	# Convert viewport pixels to the same ground displacement as keyboard
	# panning. Use total motion, independent of trackpad event frequency.
	var span := 2.0 * tan(deg_to_rad(cam.camera.fov) * 0.5)
	cam.pan_command(shift.normalized(), shift.length() * span / (height * 1.2))


# Looking for key conflicts involves every action. Do it once per input
# device until the player rebinds controls or opens Command again.
var _pin_controls := {}


func pin_control(pad: bool) -> InputEvent:
	if not _pin_controls.has(pad):
		_pin_controls[pad] = pin_binding(pad)
	return _pin_controls[pad]


## Juno's flag has no effect on worker orders. Leave a rebound control alone.
static func pin_binding(pad: bool) -> InputEvent:
	if pad:
		var up := Settings._joy(JOY_BUTTON_DPAD_UP)
		return up if Settings.find_conflict("tool_scoop", up).is_empty() else null
	for key: Key in [KEY_R, KEY_T, KEY_Y, KEY_O, KEY_L]:
		var ev := Settings._key(key)
		if Settings.find_conflict("", ev).is_empty():
			return ev
	return null


func pin_cell() -> int:
	var p := Waypoint.personal_point()
	return grid.cell_at(surface.up_at(p)) if grid and surface and p != Vector3.ZERO else -1


func _clear_pin() -> void:
	Waypoint.set_personal(Vector3.ZERO)
	dispatch_hint = tr("Waypoint cleared.")
	_hint_left = 2.0
	Audio.play("focus", 1.2, -10.0)


func _set_pin(cell: int) -> void:
	if not grid or not surface or cell < 0 or cell >= grid.cell_count():
		_count_refused(tr("Point at a block to set a waypoint."))
		return
	# Clearing an existing destination never issues a remote order.
	if pin_cell() == cell:
		_clear_pin()
		return
	if not in_signal(cell):
		_count_refused(signal_hint())
		return
	Waypoint.set_personal(surface.ground(grid.centers[cell]))
	dispatch_hint = tr("Follow the cyan pin on your compass.")
	_hint_left = 2.0
	Audio.play("focus", 1.2, -10.0)


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or not is_active() or not cam.input_enabled:
		cancel_stroke()
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or event.is_action_pressed("open_juno"):
		cancel_stroke()
		return  # The world handles closing Command or opening Pause.
	if InputGuard.away and (event is InputEventJoypadButton or event is InputEventJoypadMotion) and event.is_pressed():
		# A controller goes on sending behind another window. Its releases still count, or a stroke
		# begun before stays held. Nothing under the Command view gets the press either.
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		if not event.pressed:
			if _paint_key != KEY_NONE and KeyNames.code_of(event) == _paint_key:
				cancel_stroke()
			return
		if event.echo:
			return
		# Leave Cmd+V, Cmd+C and other shortcuts alone. A modifier can
		# be a tool binding itself. Always process stroke releases above.
		if (event.ctrl_pressed or event.meta_pressed or event.alt_pressed) and KeyNames.code_of(event) not in [KEY_CTRL, KEY_META, KEY_ALT]:
			return
	if (event is InputEventKey or event is InputEventJoypadButton) and event.pressed:
		var pad := event is InputEventJoypadButton
		var key := pin_control(pad)
		if key and Settings.same_event(event, key):
			if not cam.camera or not is_inside_tree():
				return
			get_viewport().set_input_as_handled()
			if _map_pressed or _paint != 0 or _pad_paint != 0:
				return
			using_pad = pad
			if event is InputEventKey and event.shift_pressed:
				_clear_pin()
				return
			var aim := _aim_point(cam.get_viewport())
			if centered() or not _over_controls(aim):
				_set_pin(pick_cell(cam.camera, aim, surface, grid))
			return
		var job_key := job_binding(pad)
		if not hover_unit.is_empty() and job_key and Settings.same_event(event, job_key) and not _map_pressed and _paint == 0 and _pad_paint == 0:
			get_viewport().set_input_as_handled()
			next_job(hover_unit)
			return
	if _map_pressed:
		if event is InputEventMouseMotion:
			_drag_map(event.position)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			var cell := _map_cell
			var select: bool = not _map_dragging and event.position.distance_to(_map_origin) < PAN_THRESHOLD and not _over_controls(event.position)
			if drag_role != "":
				var job := drag_role
				var dragged: bool = _map_dragging or event.position.distance_to(_map_origin) >= PAN_THRESHOLD
				cancel_stroke()
				if dragged and cam.camera and not _over_controls(event.position):
					_dispatch(pick_cell(cam.camera, event.position, surface, grid), {}, job)
				elif not dragged and overlay and overlay.worker_rows.has(job) and overlay.worker_rows[job].has_point(event.position):
					send_to_selection(job)
				get_viewport().set_input_as_handled()
				return
			var chosen := drag_worker
			var tapped: bool = select and overlay != null and is_same(overlay.worker_at(event.position), chosen)
			var drop := _map_dragging and not chosen.is_empty() and not _over_controls(event.position)
			cancel_stroke()
			if crew and not chosen.is_empty() and is_same(chosen, crew.rescue) and worker_visible(chosen):
				_set_pin(crew.unit_cell(chosen))
			elif drop and cam.camera:
				_dispatch(pick_cell(cam.camera, event.position, surface, grid), chosen)
			elif tapped and not chosen.is_empty():
				next_job(chosen)
			elif select and cell >= 0 and chosen.is_empty():
				_brush(cell, 1)
				if in_signal(cell):
					cell_picked.emit(cell)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton or event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4) or event is InputEventKey:
			cancel_stroke()
	# A late release from the previous device cannot move a new stroke.
	if event is InputEventJoypadButton and not event.pressed and not using_pad:
		return
	if event is InputEventMouseButton and not event.pressed and (using_pad or _paint_key != KEY_NONE):
		return
	var send := event.is_action_pressed("lens_view")
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and (send or absf(event.axis_value) > 0.4)):
		using_pad = true  # [v3qa]
		_pointer_delta = Vector2.ZERO
		_paint = 0
		_paint_key = KEY_NONE
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		if event is InputEventMouseMotion and centered():
			# Slow trackpad motion adds up. Back-and-forth jitter cancels out.
			_pointer_delta += event.relative
			if _pointer_delta.length() <= 2.0:
				return
		_pointer_delta = Vector2.ZERO
		# A pointer stroke follows the trackpad. A centred one must not
		# jump across the globe when the pointer takes over.
		if _paint_key != KEY_NONE and (_keyboard_aim or event is InputEventMouseButton):
			cancel_stroke()
		using_pad = false
		_keyboard_aim = false
		_pad_paint = 0
	elif event is InputEventKey:
		if using_pad or (_paint == 0 and (event.is_action_pressed("move_left") or event.is_action_pressed("move_right")
				or event.is_action_pressed("move_forward") or event.is_action_pressed("move_back"))):
			_keyboard_aim = true
			_pointer_delta = Vector2.ZERO
		using_pad = false
		_pad_paint = 0
	if send and dispatch_binding(using_pad):
		if event is InputEventJoypadMotion and not Input.is_action_just_pressed_by_event("lens_view", event):
			return
		cancel_stroke()
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		if crew and cam.camera:
			var point := _aim_point(cam.get_viewport())
			if not centered() and _over_controls(point):
				return
			var cell := pick_cell(cam.camera, point, surface, grid)
			_dispatch(cell)
			if in_signal(cell):
				cell_picked.emit(cell)
		return
	if event is InputEventJoypadButton:  # [v3qa] A paint, X erase, Y next role
		var jb: InputEventJoypadButton = event
		# Y and Tab also open the workbench in Follow. A also interacts.
		if jb.button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y] and is_inside_tree():
			get_viewport().set_input_as_handled()
		match jb.button_index:
			JOY_BUTTON_DPAD_LEFT:  # [v8bot] how many robots come
				if jb.pressed:
					change_count(-1)
			JOY_BUTTON_DPAD_RIGHT:
				if jb.pressed:
					change_count(1)
			JOY_BUTTON_A:
				_pad_paint = 1 if jb.pressed else (0 if _pad_paint == 1 else _pad_paint)
			JOY_BUTTON_X:
				_pad_paint = -1 if jb.pressed else (0 if _pad_paint == -1 else _pad_paint)
			JOY_BUTTON_Y:
				if jb.pressed:
					next_role()
		if jb.pressed and jb.button_index in [JOY_BUTTON_A, JOY_BUTTON_X] and crew and cam.camera:
			var center := cam.get_viewport().get_visible_rect().size * 0.5
			_brush(pick_cell(cam.camera, center, surface, grid), _pad_paint)
		return
	if event is InputEventKey:  # [v8bot]
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_NONE:
			kc = (event as InputEventKey).physical_keycode
		if kc == KEY_TAB:
			if is_inside_tree():
				get_viewport().set_input_as_handled()
			next_role()
			return
		if kc in [KEY_MINUS, KEY_KP_SUBTRACT]:
			change_count(-1)
			return
		if kc in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]:
			change_count(1)
			return
		for action: String in ["scoop", "cube"]:
			if event.is_action_pressed(action) and Settings.same_event(event, paint_binding(action)):
				_key_stroke(event, action)
				return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index not in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			return  # Wheel events belong to the camera.
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		if not mb.pressed:
			if mb.button_index == _brush_button:
				_brush_button = MOUSE_BUTTON_NONE
				_paint = 0  # Also end a drag released over a count button.
			return
		var step := _count_button(mb.position)
		if step != 0:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				change_count(step)
			return
		if overlay and mb.button_index == MOUSE_BUTTON_LEFT and cam.camera:
			for job: String in overlay.worker_rows:
				if (overlay.worker_rows[job] as Rect2).has_point(mb.position):
					cancel_stroke()
					# A row represents a job. Choose the worker only once we know the destination.
					drag_role = job
					_map_pressed = true
					_map_origin = mb.position
					_map_last = mb.position
					return
		if not cam.camera or _over_controls(mb.position):
			return
		var c: int = pick_cell(cam.camera, mb.position, surface, grid)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if not mb.shift_pressed:
				cancel_stroke()
				_map_pressed = true
				_map_origin = mb.position
				_map_last = mb.position
				_map_cell = c
				if overlay:
					drag_worker = overlay.worker_at(mb.position)
				return
			# Choose once so crossing a cell twice cannot undo the stroke.
			_brush_button = mb.button_index
			_paint = -1 if (crew.zones.get(role, {}) as Dictionary).has(c) else 1
			_brush(c, _paint)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_brush_button = mb.button_index
			_paint = -1
			_brush(c, _paint)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dispatch(c)
		if in_signal(c):
			cell_picked.emit(c)
	elif event.is_action_pressed("interact"):
		cancel_stroke()
		cam.recenter_command()


## One press on a robot gives it the next job whose crew has room. Only a Multibot can change.
func next_job(u: Dictionary) -> void:
	if not worker_visible(u):
		_count_refused(signal_hint())
		return
	var jobs := SphereRobotKinds.JOBS
	var fleet := crew.world.get("fleet") as Fleet if is_instance_valid(crew.world) else null
	var why := ""
	for i: int in range(1, jobs.size()):
		var job := jobs[(jobs.find(str(u["role"])) + i) % jobs.size()]
		var taken := 0
		for o: Dictionary in crew.hub_robots(int(u["hub"])):
			taken += 1 if str(o["role"]) == job else 0
		if fleet != null and taken >= fleet.crew_cap() and str(u["type"]) == "multibot":
			why = "full"
			continue
		why = crew.set_job(u, job)
		if why == "":
			dispatch_hint = "%s  ·  %s" % [u["name"], tr(str(CommandOverlay.ROLE_NAME[job]))]
			_hint_left = 2.0
			Audio.play("focus", 1.2, -10.0)
		break
	match why:
		"full":
			_count_refused(tr("The other crews here are full."))
		"only":
			_count_refused(tr("%s has one job. A Multibot can change jobs.") % tr(str(Economy.robots.get(str(u["type"]), {}).get("name", u["type"]))))
		"busy":
			_count_refused(tr("This robot is busy."))


## Pad and keys: the robot under the cursor changes jobs. Leaves a rebound control alone.
static func job_binding(pad: bool) -> InputEvent:
	if pad:
		var down := Settings._joy(JOY_BUTTON_DPAD_DOWN)
		return down if Settings.find_conflict("tool_scoop", down).is_empty() else null
	for key: Key in [KEY_N, KEY_J, KEY_K, KEY_U]:
		var ev := Settings._key(key)
		if Settings.find_conflict("", ev).is_empty() and not Settings.same_event(ev, pin_binding(false)):
			return ev
	return null


## Reuse the instruction line so orders never queue over story dialogue.
func _dispatch(cell: int, chosen: Dictionary = {}, row_job: String = "") -> void:
	var job := row_job if row_job != "" else str(chosen.get("role", role))
	if not chosen.is_empty():
		if not crew or not crew.robots().any(func(u: Dictionary) -> bool: return is_same(u, chosen)):
			return
		if not worker_visible(chosen):
			_count_refused(signal_hint())
			return
		if chosen.role == "haul" or chosen.mode not in ["go", "work", "idle"]:
			_count_refused(tr("This robot is busy."))
			return
	if cell >= 0 and not in_signal(cell):
		_count_refused(signal_hint())
		return
	var worker := order_nearest(cell, chosen, job)
	_hint_left = 2.0
	if not worker.is_empty():
		dispatch_hint = str(worker.name) + "  ·  " + tr("On my way to work.")
		Audio.play("focus", 1.2, -10.0)
		return
	if crew and crew._claimed.has(cell):
		dispatch_hint = str(crew._claimed[cell]) + "  ·  " + tr("Already assigned.")
	elif not crew or not grid or cell < 0 or cell >= grid.cell_count() or not crew.wants(job, cell):
		dispatch_hint = tr("Pick a block with work for this robot.")
	else:
		dispatch_hint = tr("No available robot can reach this block.")
	Audio.play("buzz", 1.2, -10.0)


## Redirect one free worker at the destination yard.
## Share the zone travel metric. Straight-line proximity across a river
## can point at a longer road, or a crew that cannot reach this bank.
func order_nearest(cell: int, chosen: Dictionary = {}, row_job: String = "") -> Dictionary:
	var job := row_job if row_job != "" else str(chosen.get("role", role))
	if not crew or not grid or cell < 0 or cell >= grid.cell_count():
		return {}
	var hub := crew.nearest_hub(grid.centers[cell])
	if crew.crossing and crew.crossing.includes(cell):
		hub = crew.hub_cell
	var workers := crew.hub_robots(hub)
	if not chosen.is_empty():
		workers = workers.filter(func(u: Dictionary) -> bool: return is_same(u, chosen))
	return _send_closest(job, hub, workers, {cell: true})


## A click calls the requested number to distinct blocks. Preserve existing assignments.
func send_to_selection(job: String) -> void:
	var hub := view_hub()
	var area := crew.zone_for("clean" if job == "find" else job, hub)
	if area.is_empty():
		_count_refused(tr("Select some ground first, or drag this row to a block."))
		return
	var workers := crew.hub_robots(hub)
	var limit := crew.zone_count(job, hub)
	var already := 0
	for u: Dictionary in workers:
		# A called robot between two tiles of this zone (job -1 or its last tile beside it) still
		# fills one of the zone's places: sending another would go over the count.
		if u.role == job and ((area.has(int(u.job)) and in_signal(int(u.job))) or (limit > 0 and crew.is_called(u))):
			already += 1
	var available := workers.size() if limit == 0 else maxi(0, limit - already)
	var sent := 0
	for i in available:
		var worker := _send_closest(job, hub, workers, area, true)
		if worker.is_empty():
			break
		sent += 1
	if sent == 0 and already == 0:
		_count_refused(tr("No free robot can reach that work. Try a closer block."))
		return
	dispatch_hint = tr("Robots heading there or working: %d") % (already + sent)
	_hint_left = 2.0
	Audio.play("focus", 1.2, -10.0)


func _send_closest(job: String, hub: int, workers: Array[Dictionary], area: Dictionary, keep_assigned := false) -> Dictionary:
	var best: Dictionary = {}
	var target := -1
	var distance := SphereCrew.NO_ZONE_ROUTE_M
	var survey := crew._survey_for(hub) if job == "clean" else {}
	for u: Dictionary in workers:
		if is_same(u, crew.rescue) or u.role != job or u.mode not in ["go", "work", "idle"] or not worker_visible(u):
			continue
		if keep_assigned and area.has(int(u.job)):
			continue
		var here := crew.unit_cell(u)
		for cell: int in area:
			if not in_signal(cell) or crew._claimed.has(cell) or not crew.wants(job, cell):
				continue
			if grid.distance_m(here, cell) >= distance:
				continue
			if not crew._local_cell(hub, cell, crew.region_m() + 60.0, survey):
				continue
			if job == "clean" and not crew.can_haul(hub, cell):
				continue
			var d := crew.zone_dist_m(u, {cell: true})
			if d < distance:
				distance = d
				best = u
				target = cell
	if not best.is_empty():
		crew.order(best, target)
		if int(best.job) != target:
			return {}
	return best


## [v6crew] The robot drawn nearest a screen point, within `px` pixels ({} if none).
func _unit_near(at: Vector2, px: float) -> Dictionary:
	var best: Dictionary = {}
	var bd: float = px
	for u: Dictionary in crew.robots():
		if not worker_visible(u):
			continue
		var p: Vector3 = surface.ground(crew.unit_dir(u))
		var sp: Variant = CommandOverlay.screen_of(cam.camera, surface, p + surface.up_at(p) * 0.8)
		if sp == null:
			continue
		var d: float = (sp as Vector2).distance_to(at)
		if d < bd:
			bd = d
			best = u
	return best
