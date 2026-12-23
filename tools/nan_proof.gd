extends SceneTree
## Proof render for tools/nan_scan.gd's findings: each shader's own vertex() runs on one instance with
## no size (a zero basis at the planet's centre) and paints a tile: MAGENTA when the position, the
## normal or the matrix it leaves is NaN, infinite, absurdly large or (the normal) of no length,
## GREEN when all is finite. Left half: the tree given by --before=DIR; right half: this tree. --out=PNG saves it.
## `-s tools/nan_proof.gd` through render.sh; it needs a real renderer.

const CASES: Array = [
	["flora (known bug, control)", "plants/flora.gdshader", ""],
	["salvage_models", "art/shaders/salvage_models.gdshader", ""],
	["quay_props", "art/shaders/quay_props.gdshader", ""],
	["glim_lift", "systems/glim/glim_lift.gdshader", ""],
	["vision_frond", "art/shaders/vision_frond.gdshader", ""],
	["flutter firefly", "plants/flutter.gd", "const FIREFLY"],
	["garden_marks drop", "plants/garden_marks.gd", "const DROP_SHADER"],
	["junk_piece (clean)", "art/shaders/junk_piece.gdshader", ""],
	["litter_item (clean)", "art/shaders/litter_item.gdshader", ""],
	["litter_carpet (clean)", "art/shaders/litter_carpet.gdshader", ""],
]


func _initialize() -> void:
	_run()


func _arg(name: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.get_slice("=", 1)
	return fallback


func _source(dir: String, file: String, mark: String) -> String:
	var path: String = dir.path_join(file)
	if dir == _arg("before", "") and file == "plants/flora.gdshader" and _arg("flora-before", "") != "":
		path = _arg("flora-before", "")
	var text: String = FileAccess.get_file_as_string(path)
	if mark != "":
		var a: int = text.find('"""', text.find(mark)) + 3
		text = text.substr(a, text.find('"""', a) - a)
	return text


## The end of the function body that opens at the first "{" after `from`.
func _close(code: String, from: int) -> int:
	var depth: int = 0
	for i: int in range(code.find("{", from), code.length()):
		if code[i] == "{":
			depth += 1
		elif code[i] == "}":
			depth -= 1
			if depth == 0:
				return i
	return -1


func _probe(code: String) -> String:
	for fn: String in ["void fragment()", "void light()"]:
		var f: int = code.find(fn)
		if f >= 0:
			code = code.substr(0, f) + code.substr(_close(code, f) + 1)
	var world: bool = code.contains("world_vertex_coords")
	var rx := RegEx.new()
	rx.compile("render_mode[^;]*;")
	code = rx.sub(code, "")
	var st: int = code.find(";", code.find("shader_type")) + 1
	code = code.substr(0, st) + "\nrender_mode unshaded, cull_disabled%s;\nuniform vec2 nan_at;\nvarying float nan_flag;\n" % (", world_vertex_coords" if world else "") + code.substr(st)
	var v: int = code.find("void vertex()")
	var open: int = code.find("{", v) + 1
	code = code.substr(0, open) + "\n\tvec2 nan_uv = UV;\n" + code.substr(open)
	var end: int = _close(code, v)
	var test: String = "!(dot(VERTEX, VERTEX) < 1e24) || !(dot(NORMAL, NORMAL) > 1e-12) || !(dot(NORMAL, NORMAL) < 1e24)"
	if code.contains("POSITION ="):
		test += " || !(dot(POSITION, POSITION) < 1e24)"
	if code.contains("MODELVIEW_MATRIX ="):
		test += " || !(dot(MODELVIEW_MATRIX[3], MODELVIEW_MATRIX[3]) < 1e24)"
	code = code.substr(0, end) + "\tnan_flag = (%s) ? 1.0 : 0.0;\n\tPOSITION = vec4((nan_uv - 0.5) * 0.07 + nan_at, 0.5, 1.0);\n" % test + code.substr(end)
	return code + "\nvoid fragment() {\n\tALBEDO = nan_flag > 0.5 ? vec3(1.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);\n}\n"


func _run() -> void:
	var before: String = _arg("before", "")
	var out: String = _arg("out", "user://nan_proof.png")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var quad := QuadMesh.new()
	var spots: Array = []
	for row: int in 2:
		var dir: String = before if row == 0 else ProjectSettings.globalize_path("res://").trim_suffix("/")
		for c: int in CASES.size():
			var sh := Shader.new()
			sh.code = _probe(_source(dir, CASES[c][1], CASES[c][2]))
			var mat := ShaderMaterial.new()
			mat.shader = sh
			var at := Vector2(-0.95 + 0.095 * c + 0.98 * row, 0.0)
			mat.set_shader_parameter("nan_at", at)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.use_colors = true
			mm.mesh = quad
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mat
			mi.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			spots.append([row, c, at])
	for k: int in 40:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png(out)
	for s: Array in spots:
		var at: Vector2 = s[2]
		var px := Vector2i(int((at.x * 0.5 + 0.5) * img.get_width()), int((0.5 - at.y * 0.5) * img.get_height()))
		var col: Color = img.get_pixelv(px)
		var verdict: String = "NaN" if col.r > 0.5 and col.b > 0.5 and col.g < 0.4 else ("finite" if col.g > 0.5 and col.r < 0.4 else "NOT DRAWN (%s)" % str(col))
		print("[nanproof] %-7s %-28s %s" % ["before" if int(s[0]) == 0 else "after", CASES[int(s[1])][0], verdict])
	quit()
