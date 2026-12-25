extends RefCounted
## The miners' painted signs and the tap behind the fourth one (ochre_signs.gd), built with the art
## kit. Every frame: +Z is the front, the foot on the ground; posts and slabs go on below it, for
## ground that slopes.

const Camps := preload("res://planet/planets/ochre/moments/ochre_moment_camps_props.gd")
const Gates := preload("res://planet/planets/ochre/moments/ochre_moment_gates.gd")

const TIMBER: String = "paint:#6b5138"
const CREAM: String = "paint:#e6dabd"
const STEEL: String = "dark_steel"
const PIPE: String = "paint:#2f7f7c"
const TRIMS: Array[String] = ["paint:#a3372a", "paint:#c27a1c", "paint:#2f7f7c", "paint:#3b5f8a", "paint:#5d7a35"]
const INK := Color(0.12, 0.1, 0.09)

const BOARD_W: float = 2.6
const BOARD_AT := Vector3(0, 1.86, 0.1)       # the middle of the painted planks
const ROOM := Vector2(2.3, 0.86)              # what the words may fill
const PLATE_AT := Vector3(0, 2.62, 0.1)       # the round plate with the sign's number

const WHEEL_AT := Vector3(0, 1.4, -0.35)
const SPOUT_AT := Vector3(0, 1.0, 0.2)
const BASIN_AT := Vector3(0, 0.06, 0.28)
const BASIN_R: float = 0.54
const WATER_LOW: float = 0.2
const WATER_FULL: float = 0.47
const LANTERN_FOOT := Vector3(-1.45, 0, -0.5)

## What grows round the tap: x and z in its frame, and the size. The front stays free to stand in.
const PALMS: Array[Vector3] = [Vector3(1.7, -1.5, 0.7)]
const AGAVES: Array[Vector3] = [Vector3(-2.2, 0.4, 0.7), Vector3(0.7, -2.1, 0.55)]
const REEDS: Array[Vector3] = [Vector3(1.5, 0.62, 0.8), Vector3(1.95, -0.05, 0.95), Vector3(2.35, 0.55, 0.75),
	Vector3(1.25, -0.65, 0.7), Vector3(2.1, -0.6, 0.85), Vector3(2.7, 0.25, 0.65)]
const FLOWERS: Array[Vector3] = [Vector3(-1.95, -0.35, 0.95), Vector3(-1.15, -1.15, 0.8), Vector3(-0.4, -1.3, 1.0),
	Vector3(0.55, -1.2, 0.85), Vector3(1.4, 1.1, 0.8), Vector3(2.95, -0.1, 0.9), Vector3(-2.3, -0.95, 0.75), Vector3(2.0, 1.0, 0.95)]


static func X(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


# --- A sign --------------------------------------------------------------------------------------

## One sign, planks on two posts. `clean`: as it was painted; else grey, split and full of sand.
static func sign_board(b: KitMesh.Builder, k: int, clean: bool) -> void:
	for s: float in [-1.0, 1.0]:
		b.box(TIMBER, Vector3(0.15, 3.0, 0.13), X(Vector3(s * 0.95, 0.9, 0)), 0.02)
	for i: int in 3:
		var tilt: float = 0.0 if clean else [2.0, 0.0, -5.0][i]
		b.box(CREAM if clean else "paint:#a58f6b", Vector3(BOARD_W, 0.34, 0.05), X(BOARD_AT + Vector3(0, (i - 1) * 0.35, 0), Vector3(0, 0, tilt)), 0.015)
	b.cyl(TRIMS[k], 0.23, 0.05, X(PLATE_AT - Vector3(0, 0, 0.02), Vector3(90, 0, 0)), 0.012, 18)
	if clean:
		for y: float in [-0.55, 0.55]:
			b.box(TRIMS[k], Vector3(BOARD_W + 0.06, 0.07, 0.08), X(BOARD_AT + Vector3(0, y, 0)), 0.015)
		b.box("concrete", Vector3(2.3, 0.5, 0.34), X(Vector3(0, -0.18, 0)), 0.04)


## The sand that lies at its foot until it stands again.
static func sign_sand(b: KitMesh.Builder) -> void:
	OchreHinterProps._drift(b, Vector3(0.1, 0, 0.1), Vector3(2.9, 0.42, 1.7), 0.15, 8)


## That sand as a node, in the open ground's own colour like every other drift out here (the kit's
## "sand" is a pale paint, and its worn look put a dark cap on the heap).
static func sand_heap() -> MeshInstance3D:
	var mi: MeshInstance3D = OchreMoment.kit(420, sign_sand, false)
	for s: int in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, OchreHinterKit.material("sand", true))
	return mi


## The words and the number on it. Not translated by the node: the caller gives tr().
static func paint_words(parent: Node3D, k: int, text: String) -> void:
	letters(parent, text, BOARD_AT + Vector3(0, 0, 0.032), ROOM, INK)
	letters(parent, str(k + 1), PLATE_AT + Vector3(0, 0, 0.036), Vector2(0.3, 0.32), Color(0.97, 0.95, 0.88))


## Painted letters as large as fit into `room` (metres) on one line or more, whatever the language.
static func letters(parent: Node3D, text: String, at: Vector3, room: Vector2, ink: Color) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.face("bold", 1)
	l.font_size = 96
	l.outline_size = 0
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.modulate = ink
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.pixel_size = fit(l.font, text, room)
	l.width = room.x / l.pixel_size
	l.position = at
	l.visibility_range_end = 90.0
	parent.add_child(l)
	return l


## Metres a pixel at which the text, wrapped between words, just fits into the room.
static func fit(font: Font, text: String, room: Vector2) -> float:
	var px: float = room.y / 96.0
	for i: int in 40:
		var size: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room.x / px, 96)
		if size.x * px <= room.x + 0.001 and size.y * px <= room.y:
			break
		px *= 0.94
	return px


# --- The tap -------------------------------------------------------------------------------------

static func tap(b: KitMesh.Builder) -> void:
	b.box("concrete", Vector3(1.9, 0.6, 1.5), X(Vector3(0, -0.24, 0.05)), 0.05)
	b.cyl(STEEL, 0.13, 0.1, X(Vector3(0, 0.04, -0.35)), 0.015, 12)
	b.cyl(PIPE, 0.065, 1.28, X(Vector3(0, 0.05, -0.35)), 0.01, 12)
	b.cyl(STEEL, 0.095, 0.12, X(Vector3(0, 1.12, -0.35)), 0.015, 12)
	b.tube(PIPE, PackedVector3Array([Vector3(0, 1.18, -0.35), Vector3(0, 1.2, -0.05), Vector3(0, 1.17, 0.15), SPOUT_AT]), 0.045, 8, 0.08)
	b.cyl(STEEL, 0.06, 0.05, X(SPOUT_AT - Vector3(0, 0.02, 0)), 0.01, 10)
	# The basin is half an oil drum.
	b.add("paint:#8f7a5c", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.58, 0, 1), Vector3(0.58, 0.46, 1), Vector3(0.61, 0.47, 1), Vector3(0.61, 0.5, 1),
		Vector3(0.545, 0.5, 1), Vector3(0.545, 0.1, 1), Vector3(0, 0.1, 0)]), 22), X(BASIN_AT))
	for y: float in [0.14, 0.32]:
		b.add(STEEL, KitMesh.lathe(PackedVector3Array([Vector3(0.575, y - 0.02, 1), Vector3(0.605, y, 0), Vector3(0.575, y + 0.02, 1)]), 22), X(BASIN_AT))
	# A tin cup on its chain, for whoever comes by.
	b.rod(STEEL, Vector3(0.05, 0.98, -0.35), Vector3(0.24, 1.0, -0.33), 0.012, 5)
	b.rod("steel", Vector3(0.24, 1.0, -0.33), Vector3(0.24, 0.74, -0.33), 0.006, 4)
	b.cyl("steel", 0.052, 0.1, X(Vector3(0.24, 0.64, -0.33)), 0.01, 10)
	Camps.lantern_post(b, LANTERN_FOOT)


static func wheel(b: KitMesh.Builder) -> void:
	var hoop := PackedVector3Array()
	for k: int in 17:
		hoop.append(Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * 0.17)
	b.tube(TRIMS[0], hoop, 0.022, 6)
	for k: int in 2:
		var d := Vector3(cos(PI * 0.5 * k), 0, sin(PI * 0.5 * k)) * 0.17
		b.rod(TRIMS[0], -d, d, 0.014, 6)
	b.cyl(STEEL, 0.04, 0.14, X(Vector3(0, -0.1, 0)), 0.01, 8)


## The basin's still water: a disc round the origin.
static func pool() -> MeshInstance3D:
	var st: SurfaceTool = Gates._water_begin()
	Gates._ring(st, Vector2.ZERO, [0.0, 0.0, Color.GREEN], [BASIN_R, 0.0, Color.GREEN])
	return _water(st)


## From the spout into the basin, over its rim and away into the green. `ground`: Callable(x, z) -> height.
static func stream(ground: Callable) -> MeshInstance3D:
	var st: SurfaceTool = Gates._water_begin()
	Gates._strip(st, Vector2(0, SPOUT_AT.z), Vector2(0, SPOUT_AT.z + 0.05), SPOUT_AT.y - 0.02, WATER_FULL + 0.05, 0.035, Color.RED)
	var rim: float = BASIN_AT.y + 0.51
	var z: float = BASIN_AT.z
	Gates._strip(st, Vector2(BASIN_R - 0.08, z), Vector2(0.63, z), rim, rim - 0.01, 0.09, Color.BLACK)
	Gates._strip(st, Vector2(0.63, z), Vector2(0.7, z), rim - 0.01, 0.1, 0.08, Color.RED)
	var v: float = Gates._strip(st, Vector2(0.7, z), Vector2(1.0, z), 0.1, 0.1, 0.13, Color.BLACK)
	var from := Vector2(1.0, z)
	var y: float = 0.1
	for x: float in [1.4, 1.8, 2.2, 2.6]:
		var to := Vector2(x, z - 0.12 * (x - 1.0))
		var to_y: float = float(ground.call(to.x, to.y)) + 0.05
		v = Gates._strip(st, from, to, y, to_y, 0.13 + 0.05 * (x - 1.0), Color.BLACK, v)
		from = to
		y = to_y
	var mi: MeshInstance3D = _water(st)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _water(st: SurfaceTool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Gates._water_mat()
	mi.visibility_range_end = 200.0
	return mi


## The grass round the tap, laid on the ground as it is there.
static func grass(ground: Callable) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	Gates._blot(st, 1.0, 5411)
	var arrays: Array = st.commit_to_arrays()
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var heights: Dictionary = {}  # its triangles share their corners: the ground is asked once for each
	for i: int in pts.size():
		var at := Vector2(pts[i].x, pts[i].z)
		if not heights.has(at):
			heights[at] = float(ground.call(at.x, at.y)) + 0.045
		pts[i].y = float(heights[at])
	arrays[Mesh.ARRAY_VERTEX] = pts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = AssetLib.tex("leafy_grass", "diff")
	m.uv1_scale = Vector3.ONE * 0.45
	m.roughness = 0.95
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 200.0
	return mi


## [mesh, its places] for each kind of plant.
static func plants() -> Array:
	return [[OchreProps.palm(1), PALMS], [OchreProps.agave(1), AGAVES], [Gates._reeds(), REEDS], [Gates._flowers(), FLOWERS]]
