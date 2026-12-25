class_name LateBoard
extends Node3D
## [late works] The drawing board of a late work (systems/late/late_works.gd): a big blueprint on a steel
## easel with a brass rail and a lamp strip over it, readable from across the pad and drawn on both sides.
## It carries the work's drawing, its name and the next stage. It faces +Z.

const INK := Color(0.86, 0.97, 1.0)
const PANE := Vector2(2.3, 1.65)
const TILT := -0.22
const LINE_M := 0.026

static var _steel: StandardMaterial3D
static var _sheet: StandardMaterial3D
static var _brass: StandardMaterial3D
static var _lamp: StandardMaterial3D
static var _ink: StandardMaterial3D

var _shown := -1
var _pane: Node3D
var _name: Label3D
var _stage: Label3D


func _init() -> void:
	if _steel == null:
		_steel = StandardMaterial3D.new()
		_steel.albedo_color = Color(0.16, 0.17, 0.18)
		_steel.roughness = 0.45
		_steel.metallic = 0.6
		_sheet = StandardMaterial3D.new()
		_sheet.albedo_color = Color(0.05, 0.2, 0.36)
		_sheet.roughness = 0.7
		_sheet.emission_enabled = true  # so that it is no black hole in the evening
		_sheet.emission = Color(0.03, 0.13, 0.24)
		_brass = StandardMaterial3D.new()
		_brass.albedo_color = Color(0.72, 0.5, 0.22)
		_brass.roughness = 0.4
		_brass.metallic = 0.7
		_lamp = StandardMaterial3D.new()
		_lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lamp.albedo_color = Color(1.0, 0.86, 0.58)
		_ink = StandardMaterial3D.new()
		_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ink.albedo_color = INK
		_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-0.95, 0.95]:
		_bar(st, Vector3(x, 1.2, -0.16), Vector3(0.07, 2.5, 0.07), -0.1)
		_bar(st, Vector3(x, 0.03, 0.0), Vector3(0.09, 0.06, 1.1))
	_bar(st, Vector3(0, 0.74, 0.1), Vector3(2.4, 0.06, 0.16))
	var frame := MeshInstance3D.new()
	frame.name = "Easel"
	frame.mesh = st.commit()
	frame.material_override = _steel
	add_child(frame)
	_pane = Node3D.new()
	_pane.transform = Transform3D(Basis(Vector3.RIGHT, TILT), Vector3(0, 1.62, 0.03))
	add_child(_pane)
	_part("Sheet", Vector3(PANE.x, PANE.y, 0.04), Vector3.ZERO, _sheet)
	for y: float in [-1.0, 1.0]:
		_part("Rail", Vector3(PANE.x + 0.1, 0.05, 0.07), Vector3(0, y * PANE.y * 0.5, 0), _brass)
	_part("Lamp", Vector3(PANE.x * 0.8, 0.035, 0.05), Vector3(0, PANE.y * 0.5 + 0.09, 0.06), _lamp)
	_name = _label(50, Vector3(0, PANE.y * 0.5 - 0.16, 0.025))
	_stage = _label(50, Vector3(0, -PANE.y * 0.5 + 0.24, 0.025))
	_stage.line_spacing = -10.0


func _part(what: String, size: Vector3, at: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = what
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = at
	_pane.add_child(mi, true)


static func _bar(st: SurfaceTool, at: Vector3, size: Vector3, tilt: float = 0.0) -> void:
	var b := BoxMesh.new()
	b.size = size
	st.append_from(b, 0, Transform3D(Basis(Vector3.RIGHT, tilt), at))


func _label(size: int, at: Vector3) -> Label3D:
	var l: Label3D = EggProps.label("", size, INK, at, Vector3.ZERO)
	l.visibility_range_end = 45.0
	_pane.add_child(l)
	return l


func show_stage(def: Dictionary, bought: int) -> void:
	if bought == _shown:
		return
	if _shown < 0:
		_draw(def.get("sketch", []))
	_shown = bought
	var all: Array = def["stages"]
	_name.text = tr(str(def["name"]))
	_stage.text = "%d / %d\n%s" % [bought + 1, all.size(), tr(str(all[bought]["name"]))] if bought < all.size() else ""
	for l: Label3D in [_name, _stage]:  # a long name in any language stays on the glass
		var wide: float = l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size if l.font else 0.0
		if wide > PANE.x - 0.16:
			l.font_size = int(l.font_size * (PANE.x - 0.16) / wide)


## The sketch: every line a flat ribbon on the sheet, and once more on its back.
func _draw(lines: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var room := Vector2(PANE.x - 0.3, PANE.y - 0.78)
	var up := Vector2(0, 0.1)  # over the two lines at the bottom
	var n := 0
	for l: Array in lines:
		for i: int in range(0, l.size() - 3, 2):
			var a := (Vector2(float(l[i]), float(l[i + 1])) - Vector2(0.5, 0.5)) * room + up
			var b := (Vector2(float(l[i + 2]), float(l[i + 3])) - Vector2(0.5, 0.5)) * room + up
			var along: Vector2 = (b - a).normalized() * LINE_M * 0.5
			var side := Vector2(-along.y, along.x)
			a -= along
			b += along
			for p: Vector2 in [a - side, a + side, b + side, a - side, b + side, b - side]:
				st.set_normal(Vector3.BACK)
				st.add_vertex(Vector3(p.x, p.y, 0.024))
			n += 1
	if n == 0:
		return
	var mesh: ArrayMesh = st.commit()
	for turn: float in [0.0, PI]:
		var mi := MeshInstance3D.new()
		mi.name = "Drawing"
		mi.mesh = mesh
		mi.material_override = _ink
		mi.rotation.y = turn
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pane.add_child(mi, true)
