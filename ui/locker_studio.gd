extends ModelPreview
## Drag a job's live model on its display stand. Each selection owns just one viewport.

var _dragging := false
var _still := 0.0
var _radius := 1.0
var _distance := 3.0
var _height := 0.6
var _zoom := 0.0
var robot: RobotVisual


func stage(dist: float, centre: float, radius: float, turn: float) -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(218, 134)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	tooltip_text = tr("Drag to turn  ·  Wheel to zoom")
	HoloFrame.instrument(self,true)
	spin = 0.0 if Settings.reduced_motion else turn
	_radius = radius
	_distance = dist
	_height = centre
	# The turntable sits under the wheels. Its metal rim and the paint share a warm key.
	for node: Node in _vp.get_children():
		if node is MeshInstance3D and node.mesh is TorusMesh:
			node.scale = Vector3.ONE * radius
			node.material_override = Mats.lamp(Inst.ORANGE, 0.65)
		elif node is WorldEnvironment:
			node.environment.background_color = Color("#1b1e22")
			node.environment.ambient_light_energy = 0.8
		elif node is DirectionalLight3D and node.light_energy > 1.0:
			node.light_color = Color(1, 0.95, 0.87)
	_ring.hide()
	_projection = Node3D.new()
	_projection.scale = Vector3.ONE*radius*2
	_vp.add_child(_projection)
	_build_projection()
	resized.connect(_fit)
	_fit()


func _fit() -> void:
	var aspect := size.x / maxf(1.0, size.y)
	# At this pitch the near edge of the stand projects lower than the wheels.
	# Reserve it for long tools as they turn towards the viewer.
	var near_edge := _height * 2.96 + _radius * 1.82
	var width := _radius * 3.72 / maxf(0.6, aspect)
	frame(maxf(_distance, maxf(near_edge, width)) * (1.0 - 0.5 * _zoom), _height)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_still = 0.0
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom = clampf(_zoom + (0.08 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.08), 0.0, 1.0)
		_fit()
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_pivot.rotation.y += event.relative.x * 0.014
		accept_event()


## Let go in another window, or with this page gone: the engine keeps that release from scripts.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_VISIBILITY_CHANGED]:
		_dragging = false


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var stick := Input.get_joy_axis(Settings.last_pad_device, JOY_AXIS_RIGHT_X)
	if absf(stick) > 0.2:
		_pivot.rotation.y += stick * delta * 2.4
		_still = 0.0
	var triggers := Input.get_joy_axis(Settings.last_pad_device, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(Settings.last_pad_device, JOY_AXIS_TRIGGER_LEFT)
	if absf(triggers) > 0.15:
		_zoom = clampf(_zoom + triggers * delta, 0.0, 1.0)
		_fit()
	if not _dragging and not Settings.reduced_motion:
		if _projection: _projection.rotate_y(minf(delta,0.05)*0.46)
		_still += delta
		_pivot.rotation.y += spin * delta * smoothstep(1.5, 2.2, _still)
	if robot and not Settings.reduced_motion:
		robot.animate(0.0, false, delta)


func shadow() -> void:
	if _projection:
		_projection.hide()
	_vp.transparent_bg = true
	for node in _vp.get_children():
		if node is MeshInstance3D:
			node.hide()
	HoloFrame.mask_preview(self,true)
