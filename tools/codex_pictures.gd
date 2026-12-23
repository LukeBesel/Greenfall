extends Node
## Dev: photographs everything the Codex and the collection show (systems/codex_art.gd) from the
## game's own models, in a small studio with a warm key, a cool fill and the colour of the planet it
## comes from: ui/pictures/codex/<category>_<id>.webp. Run it again after a model changes, then --import.
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 res://tools/codex_pictures.tscn -- --fresh \
##     [--only=animals:fox,egg:] [--missing] [--out=/abs/dir] [--sheet=/abs/sheet.png]
## --only takes keys or beginnings of keys, --missing skips what has a picture, --sheet also writes
## one contact sheet of what was made. A thing without a model is reported and the run ends with 1.
##
## The models come from tools/codex_pictures/*.gd. Each file has static functions:
##   keys() -> Array             the keys it photographs
##   make(key) -> Node3D         the model, front to +z, not yet in a tree; null if it has none
##   look(key) -> Dictionary     optional: planet, yaw, pitch (degrees), zoom (1 = fills the frame),
##                               ground (Color), frames (how long to wait before the photo)

const SETS: String = "res://tools/codex_pictures/"
const DRAW: int = 2  # drawn larger, then scaled down
## planet -> [floor, wall high, wall low]
const PLANETS: Dictionary = {
	"": [Color(0.150, 0.155, 0.160), Color(0.11, 0.125, 0.14), Color(0.25, 0.27, 0.285)],
	"verdance": [Color(0.135, 0.155, 0.120), Color(0.10, 0.14, 0.13), Color(0.30, 0.36, 0.30)],
	"ochre": [Color(0.235, 0.180, 0.120), Color(0.20, 0.14, 0.10), Color(0.52, 0.38, 0.24)],
	"tidewell": [Color(0.180, 0.190, 0.170), Color(0.06, 0.14, 0.16), Color(0.24, 0.40, 0.41)],
	"rime": [Color(0.260, 0.285, 0.310), Color(0.11, 0.15, 0.21), Color(0.38, 0.47, 0.56)],
	"anvil": [Color(0.135, 0.115, 0.105), Color(0.10, 0.075, 0.075), Color(0.38, 0.22, 0.15)],
}
const FLOOR_SHADER: String = "shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 col : source_color;
uniform float reach;
varying vec2 at;
void vertex() { at = VERTEX.xz; }
void fragment() { ALBEDO = col; ROUGHNESS = 1.0; ALPHA = 1.0 - smoothstep(reach * 0.2, reach, length(at)); }"
const WALL_SHADER: String = "shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform vec3 high : source_color;
uniform vec3 low : source_color;
void fragment() {
	vec2 p = UV - vec2(0.5, 0.56);
	ALBEDO = mix(low, high, clamp(length(p * vec2(1.0, 1.15)) * 1.75, 0.0, 1.0));
}"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var out: String = DevHooks.get_s("out", "")
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	var dir: String = out if out != "" else ProjectSettings.globalize_path(CodexArt.DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var made: Array[Image] = []
	var bad: int = 0
	for f: String in DirAccess.get_files_at(SETS):
		if not f.ends_with(".gd"):
			continue
		var set_: GDScript = load(SETS + f)
		for key: String in set_.call("keys"):
			if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return key == o or (o.ends_with(":") or o.ends_with("_")) and key.begins_with(o)):
				continue
			var to: String = dir.path_join(CodexArt.path(key).get_file())
			if DevHooks.has("missing") and FileAccess.file_exists(to):
				continue
			var model: Node3D = set_.call("make", key)
			if model == null:
				print("[codex-pictures] NO MODEL %s (%s)" % [key, f])
				bad += 1
				continue
			var look: Dictionary = set_.call("look", key) if _has(set_, "look") else {}
			var img: Image = await _photo(model, look)
			img.convert(Image.FORMAT_RGBA8)  # one pixel not quite opaque keeps it RGBA (tests/test_texture_formats.gd)
			img.set_pixel(0, 0, Color(img.get_pixel(0, 0), 0.996))
			img.save_webp(to, true, 0.88)
			made.append(img)
			print("[codex-pictures] %s" % key)
	if DevHooks.get_s("sheet", "") != "" and not made.is_empty():
		_sheet(made).save_png(DevHooks.get_s("sheet", ""))
	print("[codex-pictures] done: %d made, %d without a model" % [made.size(), bad])
	get_tree().quit(1 if bad > 0 else 0)


static func _has(s: GDScript, method: String) -> bool:
	return s.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == method)


func _photo(model: Node3D, look: Dictionary) -> Image:
	var tone: Array = PLANETS.get(str(look.get("planet", "")), PLANETS[""])
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.size = CodexArt.SIZE * DRAW
	vp.msaa_3d = Viewport.MSAA_4X
	vp.positional_shadow_atlas_size = 2048
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = tone[1]
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8fa0b8")
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	vp.add_child(model)
	model.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	await get_tree().process_frame
	var box: AABB = RobotPicture.bounds(model)
	var c: Vector3 = box.get_center()
	var r: float = maxf(box.size.length() * 0.5, 0.02)
	# Everything is measured in the model's own size, so a token and a car get the same light.
	_lamp(vp, Color("#fff0d8"), 1.15, Vector3(-42, -38, 0), r, true)
	_lamp(vp, Color("#b9d0f0"), 0.5, Vector3(-24, 142, 0), r, false)
	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * r * 14.0
	floor_.mesh = plane
	floor_.position = Vector3(c.x, box.position.y - r * 0.002, c.z)
	var fm := ShaderMaterial.new()
	fm.shader = Shader.new()
	fm.shader.code = FLOOR_SHADER
	fm.set_shader_parameter("col", look.get("ground", tone[0]))
	fm.set_shader_parameter("reach", r * 5.0)
	floor_.material_override = fm
	floor_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vp.add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 26.0
	cam.near = r * 0.05
	cam.far = r * 60.0
	vp.add_child(cam)
	var dir := Vector3.BACK.rotated(Vector3.RIGHT, -deg_to_rad(float(look.get("pitch", 16.0)))).rotated(Vector3.UP, deg_to_rad(float(look.get("yaw", 28.0))))
	cam.look_at_from_position(c + dir * r * 6.0, c, Vector3.UP)
	# Back off until the box itself, not the ball round it, fills the frame.
	var tan_v: float = tan(deg_to_rad(cam.fov * 0.5))
	var tan_h: float = tan_v * float(CodexArt.SIZE.x) / CodexArt.SIZE.y
	var view: Basis = cam.global_basis.inverse()
	var dist: float = 0.0
	for i: int in 8:
		var p: Vector3 = view * (box.get_endpoint(i) - c)
		dist = maxf(dist, p.z + maxf(absf(p.x) / tan_h, absf(p.y) / tan_v))
	dist *= 1.28 / float(look.get("zoom", 1.0))
	cam.look_at_from_position(c + dir * dist, c, Vector3.UP)
	cam.current = true
	var wall := MeshInstance3D.new()
	var quad := QuadMesh.new()
	var far: float = dist + r * 12.0
	quad.size = Vector2(tan_h, tan_v) * far * 2.1
	wall.mesh = quad
	var wm := ShaderMaterial.new()
	wm.shader = Shader.new()
	wm.shader.code = WALL_SHADER
	wm.set_shader_parameter("high", tone[1])
	wm.set_shader_parameter("low", tone[2])
	wm.render_priority = -100
	wall.material_override = wm
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(wall)
	wall.position = Vector3(0, 0, -far)
	for i: int in int(look.get("frames", 4)):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(CodexArt.SIZE.x, CodexArt.SIZE.y, Image.INTERPOLATE_LANCZOS)
	vp.queue_free()
	await get_tree().process_frame
	return img


static func _lamp(vp: SubViewport, col: Color, energy: float, turn: Vector3, r: float, shadow: bool) -> void:
	var l := DirectionalLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.rotation_degrees = turn
	l.shadow_enabled = shadow
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = r * 16.0
	l.shadow_blur = 1.6
	l.shadow_bias = 0.02
	l.shadow_normal_bias = 0.6
	vp.add_child(l)


static func _sheet(all: Array[Image]) -> Image:
	var cell := Vector2i(320, 240)
	var cols: int = mini(5, all.size())
	var out := Image.create(cell.x * cols, cell.y * ceili(all.size() / float(cols)), false, Image.FORMAT_RGBA8)
	for i: int in all.size():
		var small: Image = all[i].duplicate()
		small.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols, i / cols) * cell)
	return out
