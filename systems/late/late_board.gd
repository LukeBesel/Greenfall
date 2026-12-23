class_name LateBoard
extends Node3D
## [late works] The drawing board of a late work (systems/late/late_works.gd): a pane of smoky glass
## on a steel easel with the work's drawing in cyan lines, its name and the next stage. It faces +Z.

const CYAN := Color(0.5, 0.92, 1.0)
const PANE := Vector2(1.7, 1.25)
const TILT := -0.22
const LINE_M := 0.011

static var _steel: StandardMaterial3D
static var _glass: StandardMaterial3D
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
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.03, 0.06, 0.075, 0.86)
		_glass.roughness = 0.12
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ink = StandardMaterial3D.new()
		_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ink.albedo_color = CYAN
		_ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-0.7, 0.7]:
		_bar(st, Vector3(x, 1.0, -0.12), Vector3(0.06, 2.1, 0.06), -0.1)
		_bar(st, Vector3(x, 0.03, 0.0), Vector3(0.08, 0.06, 0.9))
	_bar(st, Vector3(0, 0.72, 0.08), Vector3(1.8, 0.05, 0.14))
	var frame := MeshInstance3D.new()
	frame.name = "Easel"
	frame.mesh = st.commit()
	frame.material_override = _steel
	add_child(frame)
	_pane = Node3D.new()
	_pane.transform = Transform3D(Basis(Vector3.RIGHT, TILT), Vector3(0, 1.38, 0.03))
	add_child(_pane)
	var glass := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(PANE.x, PANE.y, 0.03)
	glass.mesh = box
	glass.material_override = _glass
	_pane.add_child(glass)
	_name = _label(34, Vector3(0, PANE.y * 0.5 - 0.1, 0.02))
	_stage = _label(26, Vector3(0, -PANE.y * 0.5 + 0.09, 0.02))


static func _bar(st: SurfaceTool, at: Vector3, size: Vector3, tilt: float = 0.0) -> void:
	var b := BoxMesh.new()
	b.size = size
	st.append_from(b, 0, Transform3D(Basis(Vector3.RIGHT, tilt), at))


func _label(size: int, at: Vector3) -> Label3D:
	var l: Label3D = EggProps.label("", size, CYAN, at, Vector3.ZERO)
	l.visibility_range_end = 30.0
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
	_stage.text = "%d / %d  ·  %s" % [bought + 1, all.size(), tr(str(all[bought]["name"]))] if bought < all.size() else ""
	for l: Label3D in [_name, _stage]:  # a long name in any language stays on the glass
		var wide: float = l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size if l.font else 0.0
		if wide > PANE.x - 0.16:
			l.font_size = int(l.font_size * (PANE.x - 0.16) / wide)


## The sketch: every line a flat ribbon on the glass.
func _draw(lines: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var room := Vector2(PANE.x - 0.3, PANE.y - 0.4)
	var n := 0
	for l: Array in lines:
		for i: int in range(0, l.size() - 3, 2):
			var a := (Vector2(float(l[i]), float(l[i + 1])) - Vector2(0.5, 0.5)) * room
			var b := (Vector2(float(l[i + 2]), float(l[i + 3])) - Vector2(0.5, 0.5)) * room
			var along: Vector2 = (b - a).normalized() * LINE_M * 0.5
			var side := Vector2(-along.y, along.x)
			a -= along
			b += along
			for p: Vector2 in [a - side, a + side, b + side, a - side, b + side, b - side]:
				st.set_normal(Vector3.BACK)
				st.add_vertex(Vector3(p.x, p.y, 0.018))
			n += 1
	if n == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Drawing"
	mi.mesh = st.commit()
	mi.material_override = _ink
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pane.add_child(mi)
