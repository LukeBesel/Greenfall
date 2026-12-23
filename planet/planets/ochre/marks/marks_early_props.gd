extends RefCounted
## What Ochre's marks from 2 to 45% share (planet/planets/ochre/marks/, data/planets/ochre/marks_early.json):
## the kit, chalk and paint lettering, the soft materials, sounds with a stand-in until the real one is there.

const DATA: Array[String] = ["res://data/planets/ochre/marks.json", "res://data/planets/ochre/marks_early.json"]
const LAST: float = 0.45
const CHALK := Color(0.93, 0.9, 0.82)
const CHALK_YELLOW := Color(0.98, 0.78, 0.3)
const INK := Color(0.28, 0.1, 0.07)
const TIMBER: String = "wood:#7a5c3e"
const TIN: String = "paint:#a9a493"
const RIG: String = "paint:#d99a1c"

static var _hand: FontVariation
static var _rows: Array = []


static func kit(seed_v: int, make: Callable) -> MeshInstance3D:
	return OchreMoment.kit(seed_v, make)


static func at(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


## The marks that are a job on Sam's board (they have a `title`), by share.
static func rows() -> Array:
	for path: String in DATA:
		if not _rows.is_empty() or not FileAccess.file_exists(path):
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		for row: Dictionary in ((d as Dictionary).get("marks", []) if d is Dictionary else []):
			if row.has("title") and float(row["pct"]) <= LAST + 0.001:
				_rows.append(row)
	return _rows


## Its moment is still to come: it stands there as it was before, and play() brings it to life.
static func fresh(m: CleanMark) -> bool:
	var wait: Variant = CleanMarks.st().get("wait")
	return wait is Array and m.id in (wait as Array)


## Where a mark stands, for the director: the spot itself, not the middle of its base.
static func spot(m: CleanMark, at_: Vector2) -> Vector3:
	return m.site_xf() * Vector3(at_.x, 0, at_.y)


## The highest share of Ochre that was ever clean (0 to 1), as the marks count it.
static func share() -> float:
	return float(CleanMarks.st().get("top", 0.0))


## A spot in the base's frame, on the ground, its front to the middle of the base.
static func facing(m: CleanMark, x: float, z: float) -> Transform3D:
	return m.on_ground(x, z, atan2(-x, -z))


## No trash on this ground, and none of the crates, stones and plants the base itself strews about (they have no
## colliders, and lie elsewhere at every level of the base). From plan(), and from tend() while not swept().
static func clear_ground(m: CleanMark, key: String, xf: Transform3D, half: Vector2) -> void:
	m.keep_free(key, xf, half)
	if swept(m):
		return
	var content: Node3D = m.sites().sm.prefab(m.site()).content
	content.set_meta("swept_" + m.id, true)
	for n: Node in content.find_children("*", "MultiMeshInstance3D", true, false):
		if not str(n.get_parent().name).begins_with("OchreSite_"):
			continue
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		var size: Vector3 = mm.mesh.get_aabb().size
		var to_mark: Transform3D = xf.affine_inverse() * (n as Node3D).global_transform
		for i: int in mm.instance_count:
			var t: Transform3D = mm.get_instance_transform(i)
			var reach: float = minf(maxf(size.x, size.z) * t.basis.get_scale().x * 0.5, 2.0)
			var p: Vector3 = to_mark * t.origin
			if absf(p.x) < half.x + reach and absf(p.z) < half.y + reach:
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), t.origin + Vector3(0, -5, 0)))


## True as well while the base is not there to be swept.
static func swept(m: CleanMark) -> bool:
	var s: OrbitSites = m.sites()
	var p: SitePrefab = s.sm.prefab(m.site()) if s != null and s.sm != null else null
	return p == null or not p.is_built or not is_instance_valid(p.content) or p.content.has_meta("swept_" + m.id)


# --- Lettering -------------------------------------------------------------------------------------

## Quick, slanted lettering: what somebody wrote with chalk or a brush.
static func hand() -> Font:
	if _hand == null:
		_hand = FontVariation.new()
		_hand.base_font = UITheme.face("medium", 1)
		_hand.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.24, 1), Vector2.ZERO)
	return _hand


## Letters `height` metres tall facing +Z of xf, starting at its origin (or centred there), never wider than max_w.
static func letters(parent: Node3D, text: String, xf: Transform3D, height: float, col: Color, max_w: float,
		centred: bool = true, font: Font = null) -> Label3D:
	var l := Label3D.new()
	l.font = font if font != null else UITheme.face("bold", 2)
	l.font_size = 72
	l.outline_size = 0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centred else HORIZONTAL_ALIGNMENT_LEFT
	l.transform = xf
	l.visibility_range_end = 120.0
	parent.add_child(l)
	set_text(l, text, height, max_w)
	return l


static func set_text(l: Label3D, text: String, height: float, max_w: float) -> void:
	l.text = text
	var w: float = l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	l.pixel_size = minf(height / l.font_size, max_w / maxf(w, 1.0))


# --- Materials and small shapes ----------------------------------------------------------------------

static func shader(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://planet/planets/ochre/marks/%s.gdshader" % path)
	return m


static func plain(col: Color, rough: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic_specular = 0.25
	return m


static func lamp(col: Color, energy: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = plain(col, 0.4)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


static func node(mesh: Mesh, mat: Material, xf: Transform3D = Transform3D.IDENTITY, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Drawn strokes (from, to in x, y) as one flat mesh facing +Z.
static func strokes(lines: Array, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for l: Array in lines:
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		var s: Vector2 = (b - a).normalized().orthogonal() * width * 0.5
		var p: Array[Vector2] = [a + s, b + s * 0.7, b - s * 0.7, a - s]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(Vector3(p[k].x, p[k].y, 0))
	return st.commit()


static func strokes_node(lines: Array, width: float, col: Color, xf: Transform3D) -> MeshInstance3D:
	var m: StandardMaterial3D = plain(col, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return node(strokes(lines, width), m, xf, false)


# --- Sound and dust ------------------------------------------------------------------------------------

## Ochre's own sound, or the stand-in while it is not there.
static func sound(own: String, or_else: String, pos: Vector3, pitch: float = 1.0, db: float = -6.0) -> void:
	if Audio.has_sound(own):
		Audio.play_at(own, pos, 1.0, db)
	else:
		Audio.play_at(or_else, pos, pitch, db)


static func dust(pos: Vector3, amount: float = 0.8) -> void:
	Vfx.burst("dust", pos, FxPalette.dust(0.4), amount)
