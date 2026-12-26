extends SubViewport
## A portrait of the player's fitted shuttle. Only a rocket transfer
## creates this world. Keep it independent of both scenes during the switch.

const CAPTION_END := 0.39
## Seconds after which the portrait is taken once more, whatever the bar does: the first one can come
## before all of the ship's materials are ready, and a stalled load kept that torn picture for 20 s.
const RETAKES: Array[float] = [0.4, 1.2, 3.0, 6.0, 12.0]

var ship: ShipModel
var _camera: Camera3D
var _focus: Vector3
var _last_bank := -1.0
var _born_ms := 0
var _retakes := 0
var _engines: Array[RocketPlume] = []
var _glow: GradientTexture2D


func _ready() -> void:
	_born_ms = Time.get_ticks_msec()
	own_world_3d = true
	transparent_bg = true
	size = Vector2i(1024, 640)
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ONCE
	gui_disable_input = true

	ship = ShipModel.for_display(-1, 1.0)
	add_child(ship)
	_engines = ship.pose_for_transfer()

	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.size = 14.5 if ship.tier >= 6 else 10.8
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a2bcf1")
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_camera.environment = env
	add_child(_camera)
	_focus = Vector3(0.0, 1.50, ShipModel.front_shift(ship.tier) * 0.5)
	if ship.tier >= 6:
		# Mk VI and VII carry long wings and outboard engines aft and
		# below the cockpit. Frame those pods even at the steepest bank.
		_focus = Vector3(0.0, 0.86, -0.32)
	_bank(0.5)
	_light(Vector3(2, 2, -5), Color("ffb563"), 3.1)
	_light(Vector3(-4, 1, 3), Color("96caff"), 0.89 if ShipStyle.paint_color().get_luminance() > 0.20 else 1.65)
	_light(Vector3(3, -2, -1), Color("ff9959"), 1.8)

	_glow = GradientTexture2D.new()
	_glow.width = 256
	_glow.height = 96
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	var light := Gradient.new()
	light.offsets = PackedFloat32Array([0.0, 0.12, 0.32, 0.67, 1.0])
	light.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.76), Color(1, 1, 1, 0.35),
			Color(1, 1, 1, 0.056), Color(1, 1, 1, 0.0)])
	_glow.gradient = light


## During a stall the canvas can move and light the ship using the last
## exposure. Never ask a struggling renderer to keep drawing a second world.
func track(progress: float, still: bool) -> void:
	if _retakes < RETAKES.size() and (Time.get_ticks_msec() - _born_ms) * 0.001 >= RETAKES[_retakes]:
		_retakes += 1
		render_target_update_mode = SubViewport.UPDATE_ONCE
	if still:
		return
	if absf(progress - _last_bank) >= 0.012:
		_bank(progress)


func _bank(progress: float) -> void:
	_last_bank = progress
	var bank := smoothstep(0.0, 1.0, progress) - 0.5
	var eye := Vector3(-10.0, 5.8 - 2.6 * bank, -7.4 + 5.0 * bank)
	_camera.look_at_from_position(_focus + eye, _focus)
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _light(from: Vector3, tint: Color, energy: float) -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = tint
	sun.light_energy = energy
	add_child(sun)
	sun.look_at_from_position(from, Vector3.ZERO)


## Track the real bar horizontally. Ease up over the horizon, then lower
## the nose for final approach. Only the hover and engine vary at a standstill.
static func shuttle_pose(progress: float, time_s: float, reduced: bool) -> Transform2D:
	var p := clampf(progress, 0.0, 1.0)
	var rise := 0.0 if reduced else sin(PI * p)
	var pitch := 0.0 if reduced else -0.10 * cos(PI * p)
	var bob := 0.0 if reduced else 0.0087 * sin(2.5 * time_s)
	return Transform2D(pitch, Vector2(p, 0.421 - 0.042 * rise + bob))


func draw_ship(c: Control, pose: Transform2D, time_s: float) -> void:
	var frame := Vector2(size)
	var scale := minf(c.size.y * 0.85, c.size.x * 0.48) / frame.x
	var center := c.size * Vector2(0.64 + pose.origin.x * 0.11, pose.origin.y)
	var angle := pose.get_rotation()
	c.draw_set_transform(center, angle, Vector2.ONE * scale)
	c.draw_texture_rect(get_texture(), Rect2(-frame * 0.5, frame), false)
	var px := frame.x / _camera.size
	for jet in _engines:
		var p := _camera.unproject_position(jet.global_position)
		var axis := _camera.unproject_position(jet.global_position + Vector3.BACK) - p
		var nozzle := center + (p - frame * 0.5).rotated(angle) * scale
		c.draw_set_transform(nozzle, angle + axis.angle(), Vector2.ONE * scale)
		var r := jet.radius * px
		var length := jet.scale_len * px * (5.0 + 0.18 * sin(5.0 * time_s + p.y))
		# Even the outboard pod at launch must clear the left caption.
		length = minf(length, maxf(0.0, (nozzle.x - c.size.x * CAPTION_END) / (scale * 1.17)))
		_flare(c, -length * 0.45, length * 0.72, r * 2.1, Color("ff762c", 0.42))
		_flare(c, -length * 0.28, length * 0.39, r, Color("ffb349", 0.95))
		_flare(c, -length * 0.14, length * 0.23, r * 0.55, Color("fff9ce"))
		_flare(c, 0.0, r * 4.0, r * 4.0, Color("ffb468", 0.58))
		_flare(c, 0.0, r * 1.05, r * 1.65, Color("fff5b2"))
		_flare(c, 0.0, r * 0.8, r, Color.WHITE)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _flare(c: Control, x: float, rx: float, ry: float, color: Color) -> void:
	c.draw_texture_rect(_glow, Rect2(x - rx, -ry, rx * 2.0, ry * 2.0), false, color)
