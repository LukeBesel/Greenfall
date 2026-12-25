extends RefCounted
## Shared by Ochre's marks from 50 to 100% (planet/planets/ochre/marks/, their rows in data/planets/ochre/marks.json):
## B shift's suggestion box. The office stamped every slip "NO", the robots read "NO 10" as "number ten" and
## carry them out from the top of the pile: No. 10 at 55% down to No. 1, the first one ever written, at 100%.
## No. 2 is Sam Okafor's: find out who eats my sandwich. The places give it away bit by bit; the answer is at 95%.
## The five of B shift are the ones on the tally board of the camps (ochre_moment_camps.gd).

const Early := preload("res://planet/planets/ochre/marks/marks_early_props.gd")

const PLANK: String = "wood:#a37a4c"
const PLANK_DARK: String = "wood:#7a5836"
const RIG: String = "paint:#d99a1c"
const TEAL: String = "paint:#2f7f7c"
const TIN: String = "paint:#bfae8c"
const RED: String = "paint:#a3372a"
const BLUE: String = "paint:#3b5f8a"
const CREAM: String = "paint:#e6d9bd"
const PAPER := Color("#d9ccb0")
const INK := Color(0.2, 0.13, 0.1)
const OFFICE := Color(0.62, 0.16, 0.12)
const YES := Color(0.13, 0.4, 0.24)
## S. Okafor, M. Zhao, A. Quispe, L. Nygaard, P. Nair: their colours, as on the camps' tally board.
const SHIFT: Array[String] = [RED, TEAL, "paint:#c27a1c", BLUE, "paint:#5d7a35"]

## The share at which slip No. 10, 9 .. 1 is carried out.
const SLIPS: Array[float] = [0.55, 0.6, 0.65, 0.7, 0.75, 0.8, 0.85, 0.9, 0.95, 1.0]


## Slip k of SLIPS, as it is read out at the box.
static func slip(k: int) -> String:
	return [
		TranslationServer.translate("No. 10. \"A swing. The big kind.\" M. Zhao"),
		TranslationServer.translate("No. 9. \"Four hundred cracked mirrors. That is 2,800 years of bad luck. Dominoes?\" L. Nygaard"),
		TranslationServer.translate("No. 8. \"This place is called Bench Cut. There is no bench.\" P. Nair"),
		TranslationServer.translate("No. 7. \"Could somebody rake the slag? It looks like the end of the world.\" A. Quispe"),
		TranslationServer.translate("No. 6. \"The wheel goes round all day with nobody on it. Seats?\" M. Zhao"),
		TranslationServer.translate("No. 5. \"We have a field of glass. We could be curling.\" L. Nygaard"),
		TranslationServer.translate("No. 4. \"The sea.\" A. Quispe"),
		TranslationServer.translate("No. 3. \"The smelter makes hot air all day. So does the office. Use one of them.\" P. Nair"),
		TranslationServer.translate("No. 2. \"Find out who eats my sandwich.\" S. Okafor"),
		TranslationServer.translate("No. 1. \"One table. All five of us. No bell.\" B shift"),
	][k]


## How many slips are carried out by now.
static func slips_done() -> int:
	var n: int = 0
	for p: float in SLIPS:
		n += 1 if Early.share() >= p - Homeward.SHARE_EPS else 0
	return n


static func X(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


## A thing from the art kit, one mesh.
static func kit(seed_v: int, make: Callable) -> MeshInstance3D:
	return OchreMoment.kit(900 + seed_v, make)


## The same with its lamps on: for lights that are to look lit by day too.
static func lit(seed_v: int, make: Callable) -> MeshInstance3D:
	var b := KitMesh.Builder.new(6100 + seed_v, OchreSites.KIT_PALETTE, "repaired")
	make.call(b)
	return KitMesh.instance(b, "repaired", true)


## Painted words facing +Z of xf.
static func words(parent: Node3D, text: String, xf: Transform3D, height: float, col: Color = INK, seen_m: float = 60.0) -> Label3D:
	OchreLandmarks.marking(parent, text, xf, height, col, seen_m)
	return parent.get_child(-1) as Label3D


## A plain coat of one colour, for what the art kit does not make.
static func colour_mat(col: Color, rough: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic_specular = 0.3
	return m


## Paper, string and chalk: boxes without the art kit's wear, which eats anything as thin as this. One mesh, a row
## for each: [size, Transform3D, Color].
static func plain(rows: Array) -> MeshInstance3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for row: Array in rows:
		var box := BoxMesh.new()
		box.size = row[0]
		var t: Transform3D = row[1]
		var a: Array = box.get_mesh_arrays()
		for i: int in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
			idx.append(v.size() + i)
		for p: Vector3 in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			v.append(t * p)
			c.append(row[2])
		for q: Vector3 in (a[Mesh.ARRAY_NORMAL] as PackedVector3Array):
			n.append(t.basis * q)
	var all: Array = []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_NORMAL] = n
	all[Mesh.ARRAY_COLOR] = c
	all[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	var m: StandardMaterial3D = colour_mat(Color.WHITE, 0.95)
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	return mi


## A cloth or skin over a grid of points (rows of equal length), seen from both sides, a colour for every column.
static func skin(rows: Array, cols: Array[Color], closed: bool = false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = (rows[0] as PackedVector3Array).size()
	for k: int in (n if closed else n - 1):
		st.set_color(cols[k % cols.size()])
		for r: int in rows.size() - 1:
			var a: Vector3 = rows[r][k]
			var b: Vector3 = rows[r][(k + 1) % n]
			var c: Vector3 = rows[r + 1][(k + 1) % n]
			var d: Vector3 = rows[r + 1][k]
			for v: Vector3 in [a, b, c, a, c, d]:
				st.set_smooth_group(k)
				st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.95
	m.metallic_specular = 0.1
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	return mi


## Still clear water, `r` metres round (or a strip `strip` metres wide and long).
static func water(r: float, strip: Vector2 = Vector2.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if strip == Vector2.ZERO:
		var disc := CylinderMesh.new()
		disc.top_radius = r
		disc.bottom_radius = r
		disc.height = 0.02
		disc.radial_segments = 40
		mi.mesh = disc
	else:
		var p := PlaneMesh.new()
		p.size = strip
		mi.mesh = p
	var m: ShaderMaterial = (OchreSites.mat("water") as ShaderMaterial).duplicate()
	m.set_shader_parameter("pond_r", maxf(r, 0.1))
	m.set_shader_parameter("clean", 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A lunch tin with a handle, its foot at t.
static func tin(b: KitMesh.Builder, t: Transform3D, key: String) -> void:
	b.box(key, Vector3(0.34, 0.2, 0.22), t * X(Vector3(0, 0.1, 0)), 0.03)
	b.box("steel", Vector3(0.35, 0.015, 0.23), t * X(Vector3(0, 0.145, 0)), 0.0)
	b.tube("dark_steel", PackedVector3Array([t * Vector3(-0.08, 0.2, 0), t * Vector3(-0.07, 0.26, 0), t * Vector3(0.07, 0.26, 0), t * Vector3(0.08, 0.2, 0)]), 0.012, 5)


static func mug(b: KitMesh.Builder, t: Transform3D, key: String) -> void:
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0, 0), Vector3(0.055, 0.12, 0), Vector3(0.045, 0.12, 0), Vector3(0.04, 0.02, 0), Vector3(0, 0.02, 0)]), 10), t)
	b.tube(key, PackedVector3Array([t * Vector3(0.05, 0.1, 0), t * Vector3(0.095, 0.09, 0), t * Vector3(0.09, 0.04, 0), t * Vector3(0.05, 0.03, 0)]), 0.01, 5)


## Sounds of our own when they are there, one the game has until then.
static func sound(own: String, stand_in: String, at: Vector3, pitch: float = 1.0, db: float = -8.0) -> void:
	Audio.play_at(own if Audio.has_sound(own) else stand_in, at, pitch, db)


## The crew has just let go of it: dust round its foot, `half` metres to each side of xf's middle. A mark whose share
## is reached before Lumi's eyes appears in this.
static func arrive(m: CleanMark, xf: Transform3D, half: Vector2) -> void:
	if bool(m.get_meta("waited", false)):
		Early.dust_round(xf, half)
	Early.arrive(m, xf, half)


## No trash here, and nothing the base strews about (marks_early_props.gd). Again from tend() while not swept().
static func clear_ground(m: CleanMark, key: String, xf: Transform3D, half: Vector2) -> void:
	Early.clear_ground(m, key, xf, half)


static func swept(m: CleanMark) -> bool:
	return Early.swept(m)


## The two suns of this world, the brighter one first: the directions they stand in.
static func suns(near: Node) -> Array[Vector3]:
	var lights: Array[DirectionalLight3D] = []
	for n: Node in near.get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var l: DirectionalLight3D = n
		if l.is_visible_in_tree():
			lights.append(l)
	lights.sort_custom(func(a: DirectionalLight3D, b: DirectionalLight3D) -> bool: return a.light_energy > b.light_energy)
	var out: Array[Vector3] = []
	for l: DirectionalLight3D in lights.slice(0, 2):
		out.append(l.global_basis.z.normalized())
	return out
