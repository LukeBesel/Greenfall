class_name LowDetail
extends Node
## Low only: a town draws hundreds of small things that are a few pixels tall from where Lumi
## stands, and every surface of every shadow is a draw call of its own. Here small things stop
## drawing where they are that small, the smallest cast no shadow, and a thing with many surfaces
## casts the same shadow in one piece. Nothing changes up close, and the other presets are left alone.

const SEEN_M: float = 60.0        # a thing 1 m across is drawn this far (about 8 pixels at 720p)
const LEAST_M: float = 45.0
const SHADOW_FROM_M: float = 0.9  # smaller things cast no shadow
const SHADOW_STRAY_M: float = 0.035  # a dot of the sun's shadow on Low is about that wide (35 m, 2048 dots)
const PER_FRAME: int = 60
const LOOK_S: float = 1.0
const PIXEL_M: float = 400.0      # a part of an animal or robot 1 m across is a pixel or so this far off
const PART_M: float = 12.0        # the least such a part is drawn
const NEAR_PART_M: float = 30.0   # at the crash site, where the game starts
const WAS: StringName = &"low_detail_was"
const DONE: StringName = &"low_detail"
const TWIN: String = "LowShadow"
## Things that stand alone, each measured whole: a rocket's fins do not vanish before the rocket.
const WHOLE: Array[String] = ["HubFrame/EasterEggs", "HubFrame/Treasures", "HubFrame/Outposts", "SphereCrew", "HubFrame/Fauna", "CrashSite"]

var sites: SiteManager = null  # the globe's site manager
var world: Node3D = null
var _todo: Array[Array] = []  # [node, size of the whole thing or 0, the least distance for a part]
var _look: float = 0.0
var _turn: int = 0


static func wanted() -> bool:
	return Settings.quality == Settings.Quality.LOW


func _ready() -> void:
	Settings.changed.connect(_on_settings)


func _process(delta: float) -> void:
	if not wanted():
		return
	var ht: int = Hitch.t()
	for i: int in mini(PER_FRAME, _todo.size()):
		var row: Array = _todo.pop_back()
		if is_instance_valid(row[0]):
			trim(row[0] as GeometryInstance3D, row[1], row[2])
	Hitch.mark("low detail", ht)
	_look -= delta
	if _look > 0.0 or not _todo.is_empty():
		return
	_look = LOOK_S
	ht = Hitch.t()
	_find()
	Hitch.mark("low detail look", ht)


## One new place, or one kind of thing, at a time.
func _find() -> void:
	if is_instance_valid(sites):
		for i: int in sites.prefabs.size():
			var p: SitePrefab = sites.prefab(i)
			if p and p.is_built and is_instance_valid(p.content) and not p.content.has_meta(DONE):
				_take(p.content, false)
				return
	if not is_instance_valid(world):
		return
	_turn = (_turn + 1) % WHOLE.size()
	var group: Node = world.get_node_or_null(WHOLE[_turn])
	if group == null:
		return
	for n: Node in group.get_children():
		if n is Node3D and int(n.get_meta(DONE, -1)) != _pieces(n):  # an animal gets its body later
			_take(n, true, NEAR_PART_M if WHOLE[_turn] == "CrashSite" else PART_M)
			if _todo.size() > PER_FRAME:
				return


static func _pieces(n: Node) -> int:
	return n.find_children("*", "GeometryInstance3D", true, false).size()


func _take(root: Node, whole: bool, least: float = PART_M) -> void:
	var all: Array[Node] = root.find_children("*", "GeometryInstance3D", true, false)
	root.set_meta(DONE, all.size())
	var size: float = 0.0
	if whole:
		for n: Node in all:
			if n is MeshInstance3D and (n as MeshInstance3D).mesh:
				var g := n as MeshInstance3D
				size = maxf(size, g.global_position.distance_to((root as Node3D).global_position) + _size(g))
	for n: Node in all:
		_todo.append([n, size, least])


## How far a thing this big is worth drawing, from its own edge.
static func reach(size_m: float) -> float:
	return maxf(LEAST_M, size_m * SEEN_M)


static func trim(g: GeometryInstance3D, whole_m: float = 0.0, least: float = PART_M) -> void:
	var one: float = _size(g)
	if one <= 0.0 or g.has_meta(WAS) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return
	g.set_meta(WAS, [g.visibility_range_end, g.visibility_range_end_margin, g.cast_shadow])
	# The distance counts from the middle of the batch, so half its width comes on top.
	var far: float = reach(maxf(one, whole_m))
	if whole_m > 0.0:
		far = minf(far, maxf(one * PIXEL_M, least))
	far += g.get_aabb().size.length() * 0.5
	# A batch that keeps no list of its places may hold them grown (a lamp's pool of light is 9 m).
	var sure: bool = not g is MultiMeshInstance3D or g.has_meta("inst_xf")
	if sure and (g.visibility_range_end <= 0.0 or far < g.visibility_range_end):
		g.visibility_range_end = far
		g.visibility_range_end_margin = 4.0
	if one < SHADOW_FROM_M:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The longest side of one piece. 0: not something to trim.
static func _size(g: GeometryInstance3D) -> float:
	var mesh: Mesh = null
	var grown: float = g.global_basis.get_scale().x if g.is_inside_tree() else 1.0
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		# Its places are only known where the builder kept a copy: asking the graphics card stalls.
		var places: Array = g.get_meta("inst_xf", [])
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
		var s: Vector3 = (places[0] as Transform3D).basis.get_scale() if not places.is_empty() else Vector3.ONE
		grown *= maxf(s.x, maxf(s.y, s.z))
	return mesh.get_aabb().get_longest_axis_size() * grown if mesh else 0.0


## Back as it was when the player picks another preset.
func _on_settings() -> void:
	if wanted() or not is_instance_valid(world):
		return
	_todo.clear()
	for n: Node in world.find_children("*", "Node3D", true, false):
		if n.has_meta(DONE):
			n.remove_meta(DONE)
		if n.has_meta(WAS):
			var was: Array = n.get_meta(WAS)
			var g := n as GeometryInstance3D
			g.visibility_range_end = was[0]
			g.visibility_range_end_margin = was[1]
			g.cast_shadow = was[2]
			n.remove_meta(WAS)
		if n.name.begins_with(TWIN):
			part_shadow(n.get_parent() as MeshInstance3D)


# --- One shadow a thing -------------------------------------------------------------------------

## Behind the loading screen: every thing under `root` with two or more plain surfaces casts its
## shadow from one mesh of their triangles. A child, so it moves and hides with the thing.
static func join_shadows(root: Node) -> void:
	if not wanted():
		return
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		if join_shadow(n as MeshInstance3D):
			await BuildBudget.check("low shadows")


static func join_shadow(g: MeshInstance3D) -> bool:
	if g.mesh == null or not g.mesh is ArrayMesh or g.skin or g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		return false
	var n: int = g.mesh.get_surface_count()
	if n < 2 or g.mesh.get_blend_shape_count() > 0 or g.mesh.get_aabb().get_longest_axis_size() < 0.1:
		return false
	var cull: int = -1
	var casts: Array[int] = []
	for s: int in n:
		var c: int = _plain(g.get_active_material(s))
		if c == OWN and (g.mesh as ArrayMesh).surface_get_array_index_len(s) > LABEL_POINTS:
			return false
		if c < 0:
			continue  # it casts none, or it is a label lying on the thing
		casts.append(s)
		cull = BaseMaterial3D.CULL_DISABLED if cull >= 0 and c != cull else c
	if casts.is_empty():
		return false
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	for s: int in casts:
		var a: Array = MeshData.arrays(g.mesh, s)
		if a.size() <= Mesh.ARRAY_INDEX or a[Mesh.ARRAY_VERTEX] == null:
			return false
		var from: int = points.size()
		points.append_array(a[Mesh.ARRAY_VERTEX])
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size() - from))
		for i: int in idx:
			order.append(from + i)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	AutoLod.later(mesh, [arrays], SHADOW_STRAY_M)
	var twin := MeshInstance3D.new()
	twin.name = TWIN
	twin.mesh = mesh
	twin.material_override = _shade(cull)
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	twin.visibility_range_begin = g.visibility_range_begin
	twin.visibility_range_end = g.visibility_range_end
	twin.set_meta("no_collide", true)
	g.add_child(twin)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true


static func part_shadow(g: MeshInstance3D) -> void:
	var twin: Node = g.get_node_or_null(TWIN) if g else null
	if twin:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		twin.queue_free()


const OWN: int = -1   # a shadow that is not simply its triangles: cut out, or moved by the shader
const NONE: int = -2  # glass and glows cast no shadow in the engine either
const LABEL_POINTS: int = 36


## The side a material leaves out, or OWN or NONE.
static func _plain(m: Material) -> int:
	var std := m as BaseMaterial3D
	if std:
		if std.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			return NONE
		return std.cull_mode if std.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not std.grow else OWN
	var own := m as ShaderMaterial
	if own == null or own.shader == null:
		return OWN
	var id: int = own.shader.get_instance_id()
	if not _sides.has(id):
		_sides[id] = _side_of(own.shader.code)
	return _sides[id]


static var _sides: Dictionary = {}
static var _shades: Dictionary = {}


static func _side_of(code: String) -> int:
	var include := RegEx.create_from_string("#include\\s+\"([^\"]+)\"")
	for deep: int in 4:  # an include may bring its own
		for part: RegExMatch in include.search_all(code):
			var inc := load(part.get_string(1)) as ShaderInclude
			if inc == null:
				return OWN
			code = code.replace(part.get_string(), inc.code)
	for part: RegExMatch in RegEx.create_from_string("(?s)#ifdef\\s+(\\w+)((?:(?!#if|#el).)*?)#endif").search_all(code):
		if not RegEx.create_from_string("#define\\s+%s\\b" % part.get_string(1)).search(code):
			code = code.replace(part.get_string(), "")  # not in this shader
	# What is cut out of the picture only, as the posts that open for Lumi, still casts its whole shadow.
	code = RegEx.create_from_string("if \\(!IN_SHADOW_PASS\\b[^{}]*\\{\\s*discard;\\s*\\}").sub(code, "", true)
	var odd := RegEx.create_from_string("\\bALPHA|\\bdiscard\\b|\\bPOSITION\\b|\\bVERTEX(\\.\\w+)?\\s*[-+*/]?=[^=]|shadows_disabled|#include")
	if odd.search(code):
		return OWN
	return BaseMaterial3D.CULL_DISABLED if "cull_disabled" in code else (BaseMaterial3D.CULL_FRONT if "cull_front" in code else BaseMaterial3D.CULL_BACK)


static func _shade(cull: int) -> StandardMaterial3D:
	if not _shades.has(cull):
		var m := StandardMaterial3D.new()
		m.cull_mode = cull as BaseMaterial3D.CullMode
		_shades[cull] = m
	return _shades[cull]
