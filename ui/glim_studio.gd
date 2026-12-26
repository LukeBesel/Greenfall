extends ModelPreview
## One actual flight model, including earned wings and the current hat.
## Frame wide wings without cropping the tips, and return to a front view
## for each new choice so the player can see a miniature's stitched face.

var _model: GlimBot
var _angle := -0.20
var _dragging := false
var _manual := false
var _zoom := 0.0


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	for node: Node in _vp.get_children():
		if node is MeshInstance3D:
			node.hide()
		elif node is WorldEnvironment:
			node.environment.background_color = Color("#172332")
			node.environment.ambient_light_energy = 0.46
		elif node is DirectionalLight3D:
			if node.light_energy > 1.0:
				node.light_color = Color("#fff0d7")
				node.light_energy = 1.05
			else:
				node.light_energy = 0.84
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	resized.connect(_fit)


func present(bot: GlimBot) -> void:
	_model = bot
	_model.position.y = 1.0
	_model.scale = Vector3.ONE * 2.86
	_model.rotation.y = PI
	set_model(_model)
	LiveLayers.shine_on(_model.light, 0)
	_model.light.shadow_enabled = false
	reset_view()


func reset_view() -> void:
	_t = 0.0
	_angle = -0.20
	_pivot.rotation.y = _angle
	_manual = false
	_zoom = 0.0
	_fit()


func _fit() -> void:
	if not _model or not _model._wings:
		return
	var width := 1.63 if _model._wings.design == "lantern" else 2.95
	var rise := 0.0
	if _model._hat_mesh:
		rise = maxf(0.0, _model._hat_mesh.mesh.get_aabb().end.y - 0.78)
	var height := 1.73 + 0.48 * rise
	var centre := 1.16 + 0.24 * rise
	var aspect := size.x / maxf(1.0, size.y)
	_cam.size = maxf(height, width / maxf(0.6, aspect)) * (1.0 - _zoom)
	_cam.look_at_from_position(Vector3(0, centre + 0.52, 4.0), Vector3(0, centre, 0), Vector3.UP)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_manual = true
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_angle += event.relative.x * 0.016
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom = clampf(_zoom + (0.06 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.06), -0.16, 0.43)
		_fit()
		accept_event()


## Let go in another window, or with this page gone: the engine keeps that release from scripts.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_VISIBILITY_CHANGED]:
		_dragging = false


func _process(delta: float) -> void:
	if not _model or not _model.visible or not is_visible_in_tree():
		return
	var stick := Input.get_axis("look_left", "look_right")
	if absf(stick) > 0.2:
		_manual = true
		_angle += stick * delta * 2.4
	var triggers := Input.get_axis("photo_farther", "photo_closer")
	if absf(triggers) > 0.15:
		_zoom = clampf(_zoom + triggers * delta * 0.6, -0.16, 0.43)
		_fit()
	if not _manual and not Settings.reduced_motion:
		_t += delta
		_angle = -0.20 + 0.45 * sin(_t * 0.55)
	_pivot.rotation.y = _angle
	# Leave a little bob while containing a full celebration in the frame.
	_model.position.y = 1.0 - _model._root.position.y * 2.20
