class_name OchreLandBlooms
extends MultiMeshInstance3D
## [ochre-land] The flowers on the cacti beside Ochre's haul roads (OchreHinterCacti). A plant flowers
## once the ground round it is clean; if that happens while Lumi is near, its buds open one after the
## other in the next seconds. At night the petals fold a little.
## All flowers near Lumi are one draw call in the land's plain material (ochre_land_plain.gdshader,
## bloom = 1): the shader opens them. They are placed anew only when the land itself is (OchreHinter
## .rebuilt: Lumi has gone 40 m, or something turned clean). Nothing is saved: what is clean flowers.

const NEAR_M: float = 78.0     # the land is laid anew every 40 m: a flower 38 m off is always there
const NEAR_LOW_M: float = 62.0
const MOST: int = 220
const MOST_LOW: int = 110
const OPEN_S: float = 5.0      # as in the shader
const SPREAD_S: float = 6.0    # the last bud of a plant begins this much after the first
const PETALS: int = 7

static var _flower: ArrayMesh

var land: OchreHinter
var mat: ShaderMaterial
var _ids := PackedInt32Array()     # the plan's cacti that carry flowers
var _was: Dictionary = {}          # cactus -> whether it was clean when last looked at (those near Lumi)
var _born: Dictionary = {}         # cactus -> the second its first bud opens, while it is opening
var _now: float = 0.0
var _awake: float = -1.0
var _xf: Array[Transform3D] = []   # what is drawn now, and the second each begins to open (below 0: open)
var _begins := PackedFloat32Array()


static func make(p_land: OchreHinter) -> OchreLandBlooms:
	var b := OchreLandBlooms.new()
	b.name = "Blooms"
	b.land = p_land
	b._build()
	p_land.rebuilt.connect(b.lay)
	return b


func _build() -> void:
	mat = ShaderMaterial.new()
	mat.shader = preload("res://planet/planets/ochre/ochre_land_plain.gdshader")
	mat.set_shader_parameter("bloom", 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = flower()
	multimesh = mm
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	set_meta("no_collide", true)
	visible = false
	set_process(false)


## One open flower, 12 cm across, looking up +Y: two rows of petals round a yellow heart.
static func flower() -> ArrayMesh:
	if _flower != null:
		return _flower
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var paint := PackedFloat32Array()
	var idx := PackedInt32Array()
	var up: Array[float] = [0.1, 0.65, 0.65, 1.0]  # how far out on the petal
	for row: int in 2:
		var l: float = 0.062 if row == 0 else 0.044
		for k: int in PETALS:
			var a: float = TAU * (k + 0.5 * row) / PETALS
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a))
			var lift := Vector3(0, 0.012 + 0.012 * row, 0)
			var pts: Array[Vector3] = [out * 0.008 + lift * 0.5, out * l * 0.62 - side * l * 0.3 + lift, out * l * 0.62 + side * l * 0.3 + lift, out * l + lift * 1.7]
			var o: int = v.size()
			for i: int in 4:
				v.append(pts[i])
				n.append((Vector3.UP - out * 0.35 + side * (0.2 if i == 2 else (-0.2 if i == 1 else 0.0))).normalized())
				c.append(Color(up[i], 1, 0.5, 1))
				paint.append_array(PackedFloat32Array([1.0, 1.0, 1.0, 1.0]))
			KitMesh._emit_tri(idx, o, o + 1, o + 2, v[o], v[o + 1], v[o + 2], Vector3.UP)
			KitMesh._emit_tri(idx, o + 1, o + 3, o + 2, v[o + 1], v[o + 3], v[o + 2], Vector3.UP)
	var h: int = v.size()
	for k: int in 6:  # the heart: a low cone
		var a: float = TAU * k / 5.0
		v.append(Vector3(cos(a) * 0.013, 0.012, sin(a) * 0.013) if k < 5 else Vector3(0, 0.03, 0))
		n.append((Vector3(cos(a), 1.0, sin(a)) if k < 5 else Vector3.UP).normalized())
		c.append(Color(0, 1, 0.5, 1))
		paint.append_array(PackedFloat32Array([0.78, 0.6, 0.2, 0.0]))
	for k: int in 5:
		KitMesh._emit_tri(idx, h + k, h + (k + 1) % 5, h + 5, v[h + k], v[h + (k + 1) % 5], v[h + 5], n[h + k] + n[h + (k + 1) % 5])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	var uv := PackedVector2Array()  # not read: with it the flowers share the pipeline of the land's other things
	uv.resize(v.size())
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_CUSTOM0] = paint
	arrays[Mesh.ARRAY_INDEX] = idx
	_flower = ArrayMesh.new()
	_flower.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return _flower


## Every flower on the clean plants round the last fill's middle, the nearest plants first.
func lay() -> void:
	if _ids.is_empty():
		for id: int in land._kt.size():
			if land._kinds[land._kt[id]] in [OchreHinterCacti.TALL, OchreHinterCacti.PEAR]:
				_ids.append(id)
	var low: bool = Settings.quality <= 0
	var near: float = NEAR_LOW_M if low else NEAR_M
	var most: int = MOST_LOW if low else MOST
	var at: Vector3 = land._last_pos
	var plants: Array = []  # [distance, id]
	var was: Dictionary = {}
	for id: int in _ids if not land._hidden else PackedInt32Array():
		var d: float = land._xt[id].origin.distance_to(at)
		if d > near:
			continue
		var clean: bool = land._tidy[id] == 1
		was[id] = clean
		if clean:
			plants.append([d, id])
			if _was.get(id, true) == false:  # it was dirty when Lumi last looked: now it opens
				_born[id] = _now
	_was = was
	plants.sort()
	_xf.clear()
	_begins.clear()
	var cols := PackedColorArray()
	for p: Array in plants:
		var id2: int = p[1]
		var spots: Array = OchreHinterCacti.blooms(land._kinds[land._kt[id2]])
		if _xf.size() + spots.size() > most:
			break
		var from: float = float(_born.get(id2, -1.0))
		for k: int in spots.size():
			_xf.append(land._xt[id2] * (spots[k][0] as Transform3D))
			_begins.append(from + SPREAD_S * fmod(k * 0.618, 1.0) if from >= 0.0 else -1.0)
			cols.append(spots[k][1])
	multimesh.instance_count = _xf.size()
	for i: int in _xf.size():
		multimesh.set_instance_transform(i, _xf[i])
		multimesh.set_instance_custom_data(i, Color(_begins[i], cols[i].r, cols[i].g, cols[i].b))
	mat.set_shader_parameter(&"now", _now)
	visible = not _xf.is_empty()
	set_process(not _born.is_empty())


## Runs only while buds are opening.
func _process(delta: float) -> void:
	_now += delta
	mat.set_shader_parameter(&"now", _now)
	for id: int in _born.keys():
		if _now - float(_born[id]) > SPREAD_S + OPEN_S:
			_born.erase(id)
	if _born.is_empty():
		_now = 0.0
		lay()  # all of them open for good


func set_awake(v: float) -> void:
	if absf(v - _awake) >= 0.02:
		_awake = v
		mat.set_shader_parameter(&"awake", v)
