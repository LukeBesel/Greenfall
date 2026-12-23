extends Node
## Dev, rendered: consecutive frames while Lumi drives and the camera turns, to judge smearing.
##   -- --fresh --orbit --no-intro --motion-shots=/abs/folder
## Six frames as the game draws them, then the same drive with MetalFX's temporal kind (High on a Mac).

const FRAMES: int = 6
const TURN: float = 0.9  # radians a second
const DRIVE_S: float = 1.6

var _so: SliceOrbit
var _turning: bool = false


func _ready() -> void:
	_so = get_tree().current_scene.get("orbit") as SliceOrbit
	while Loader.busy() or bool(_so.w.get("building")):
		await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	await _drive("now")
	var vp: Viewport = get_viewport()
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	vp.scaling_3d_scale = 0.67
	await get_tree().create_timer(20.0).timeout  # its shaders compile
	await _drive("temporal")
	get_tree().quit()


func _process(delta: float) -> void:
	if _turning:
		_so.cam.add_yaw(TURN * minf(delta, 0.03))


func _drive(label: String) -> void:
	var lumi: Patch = _so.w.get("patch")
	var g: OrbitPlanet = _so.globe
	var at: Vector3 = g.site_point(0, Vector3(6.0, 0.0, -12.0))
	lumi.place_on_sphere(at, (g.site_point(0, Vector3(6.0, 0.0, -13.0)) - at).normalized())
	_so.cam.reset_frame(lumi.forward())
	_so.cam.snap()
	await get_tree().create_timer(0.8).timeout
	Input.action_press("move_forward")
	_turning = true
	await get_tree().create_timer(DRIVE_S).timeout
	var shots: Array[Image] = []
	for i: int in FRAMES:
		await RenderingServer.frame_post_draw
		shots.append(get_viewport().get_texture().get_image())
	Input.action_release("move_forward")
	_turning = false
	var dir: String = DevHooks.get_s("motion-shots", "/tmp")
	DirAccess.make_dir_recursive_absolute(dir)
	for i: int in FRAMES:
		shots[i].save_png(dir.path_join("%s_%d.png" % [label, i]))
	print("[motion] %s: %d frames" % [label, FRAMES])
