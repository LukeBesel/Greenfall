extends Node3D
## Lumi's dances in the studio, as numbered pictures at a fixed rate with the song's own clock, so the
## recording can be laid under them afterwards.
##   ... --fixed-fps 30 res://tools/hero/dance.tscn -- --fresh --song=sunbaked --at=30 --s=8 --out=DIR/a
##   --step=solo     only this step, over and over      --cam-yaw=0 (deg, 0 = from the front)
##   --sheet         every step in one picture, eight moments each (no --song needed)

const FPS := 30.0
var _m: PatchModel
var _cam: Camera3D
var _dance := LumiDance.new()
var _f: int = -2
var _frames: int
var _at: float
var _step: String
var _song: String
var _out: String
var _list: Array[String] = []
var _sheet: Image
const CELL := Vector2i(240, 270)


func _ready() -> void:
	_song = DevHooks.get_s("song", "clean_sweep")
	_step = DevHooks.get_s("step", "")
	_out = DevHooks.get_s("out", "screenshots/hero/dance")
	_at = DevHooks.get_f("at", 0.0)
	_frames = int(DevHooks.get_f("s", 8.0) * FPS)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.25, 0.27, 0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.65)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12.0
	add_child(sun)
	sun.look_at_from_position(Vector3(-1.5, 4.0, -3.5), Vector3.ZERO, Vector3.UP)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30, 30)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.31, 0.3)
	floor_mesh.material = mat
	var ground := MeshInstance3D.new()
	ground.mesh = floor_mesh
	add_child(ground)
	_m = PatchModel.new()
	_m.preview_variant = "aurora"
	add_child(_m)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	add_child(_cam)
	var yaw := deg_to_rad(DevHooks.get_f("cam-yaw", 24.0))
	_cam.position = Basis(Vector3.UP, yaw) * Vector3(0, 1.15, -3.7)
	_cam.look_at(Vector3(0, 0.68, 0), Vector3.UP)
	_cam.current = true
	seed(7)
	if DevHooks.has("sheet"):
		for s: String in LumiMoves.STEPS:
			_list.append(s)
		var only := DevHooks.get_s("only", "")
		if only != "":
			_list.assign(Array(only.split(",")))
		get_window().size = CELL
		_sheet = Image.create(CELL.x * 8, CELL.y * _list.size(), false, Image.FORMAT_RGB8)
		_frames = _list.size() * 8


## A moment of a step held for a few frames, so the prop is there and the springs are calm.
const HOLD := 9
func _sheet_step() -> void:
	var i := _f / HOLD
	if _f % HOLD == 0 and i > 0:
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		_sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i((i - 1) % 8 * CELL.x, (i - 1) / 8 * CELL.y))
	if i >= _frames:
		_sheet.save_png(_out + ".png")
		print("[dance] ", _list)
		get_tree().quit()
		return
	var s := _list[i / 8]
	var beats := 12.0 if s in ["waltz", "dip"] else 8.0
	_m.dance_pose(LumiMoves.pose(s, (i % 8) * (beats / 8.0) * 1.0 + 0.25 * (i % 2), beats), 0.0, 1.0)
	_m.dance_prop(LumiMoves.STEPS[s])


func _process(delta: float) -> void:
	_f += 1
	if _f < 0:
		return
	if _sheet:
		_sheet_step()
		# Only the pictures that are kept are drawn (needs --fixed-fps).
		RenderingServer.render_loop_enabled = _f % HOLD >= HOLD - 2
		return
	if _f > 0:
		get_viewport().get_texture().get_image().save_jpg("%s_%04d.jpg" % [_out, _f - 1], 0.92)
	if _f >= _frames:
		get_tree().quit()
		return
	var t := _at + _f / FPS
	if _step != "":
		var b := LumiDance.beat_at(_song, t)
		_m.dance_pose(LumiMoves.pose(_step, fposmod(b, 8.0), 8.0), 0.0, 1.0)
		_m.dance_prop(LumiMoves.STEPS[_step])
		return
	if _f == 0:
		_dance.start(_song, t)
		_dance._phrases = 1
	_dance.beat = LumiDance.beat_at(_song, t)
	_dance.advance()
	_m.dance_pose(_dance._pose, 0.0, 1.0)
	_m.dance_prop(LumiMoves.STEPS[_dance.step])


func _exit_tree() -> void:
	_dance.free()
