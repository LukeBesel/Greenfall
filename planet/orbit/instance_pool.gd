class_name InstancePool
extends Node3D
## Many small copies of a few meshes in one MultiMesh per mesh. Handles stay valid while copies
## come and go; a freed copy's slot is filled by the last one, so only live copies are drawn.

var _index: Dictionary = {}           # key -> group
var _mm: Array[MultiMesh] = []
var _cast: Array[MultiMesh] = []      # group -> the same copies as light meshes that only cast shadows (null: none)
var _ids: Array[PackedInt32Array] = []  # group -> handle per slot
var _group := PackedInt32Array()      # handle -> group (-1 free)
var _slot := PackedInt32Array()
var _xf: Array[Transform3D] = []      # handle -> transform
var _free := PackedInt32Array()


## The group of a key, made from make.call() (a Mesh) the first time. shadow_mesh, called the same
## way, makes the lighter mesh that casts the copies' shadows; without it they cast none.
func group(key: String, make: Callable, shadow_mesh := Callable()) -> int:
	if _index.has(key):
		return _index[key]
	var g: int = _mm.size()
	_index[key] = g
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = make.call()
	var node := MultiMeshInstance3D.new()
	node.name = key.validate_node_name().replace("#", "_")
	node.multimesh = mm
	node.extra_cull_margin = 4.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_mm.append(mm)
	var cast: MultiMeshInstance3D = caster(shadow_mesh.call(), false) if shadow_mesh.is_valid() else null
	if cast:
		add_child(cast)
	_cast.append(cast.multimesh if cast else null)
	_ids.append(PackedInt32Array())
	return g


## Copies of a mesh that show only as shadows. The full meshes cost as much in every shadow split
## as in the picture itself.
## With `trim` a small thing casts none on Low, where every batch of shadows is a draw call.
static func caster(mesh: Mesh, trim: bool = true) -> MultiMeshInstance3D:
	var small: bool = trim and mesh.get_aabb().get_longest_axis_size() < LowDetail.SHADOW_FROM_M
	var node: MultiMeshInstance3D = SmallShadow.new() if small else MultiMeshInstance3D.new()
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.mesh = mesh
	node.extra_cull_margin = 4.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	return node


func add(g: int, xf: Transform3D) -> int:
	var h: int
	if _free.is_empty():
		h = _group.size()
		_group.append(g)
		_slot.append(0)
		_xf.append(xf)
	else:
		h = _free[_free.size() - 1]
		_free.resize(_free.size() - 1)
		_group[h] = g
	var mm: MultiMesh = _mm[g]
	var n: int = _ids[g].size()
	if n >= mm.instance_count:
		mm.instance_count = maxi(32, n * 2)
		if _cast[g]:
			_cast[g].instance_count = mm.instance_count
		for i: int in n:  # resizing clears the copies: put them back
			_put(g, i, _xf[_ids[g][i]])
	_ids[g].append(h)
	_slot[h] = n
	_xf[h] = xf
	_put(g, n, xf)
	_count(g, n + 1)
	return h


func move(h: int, xf: Transform3D) -> void:
	_xf[h] = xf
	_put(_group[h], _slot[h], xf)


func _put(g: int, i: int, xf: Transform3D) -> void:
	_mm[g].set_instance_transform(i, xf)
	if _cast[g]:
		_cast[g].set_instance_transform(i, xf)


func _count(g: int, n: int) -> void:
	_mm[g].visible_instance_count = n
	if _cast[g]:
		_cast[g].visible_instance_count = n


func drop(h: int) -> void:
	var g: int = _group[h]
	var last: int = _ids[g].size() - 1
	var i: int = _slot[h]
	if i != last:
		var moved: int = _ids[g][last]
		_put(g, i, _xf[moved])
		_ids[g][i] = moved
		_slot[moved] = i
	_ids[g].resize(last)
	_count(g, last)
	_group[h] = -1
	_free.append(h)


## Where the copies drawn by this pool's multimesh stand (pool space). A headless run cannot read
## them back from the MultiMesh itself: it answers with the identity for every copy.
func placed(mm: MultiMesh) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var g: int = _mm.find(mm)
	if g >= 0:
		for h: int in _ids[g]:
			out.append(_xf[h])
	return out


func live() -> int:
	return _group.size() - _free.size()


## Hidden by its layers: its owner shows and hides the node itself as copies come and go.
class SmallShadow extends MultiMeshInstance3D:
	func _ready() -> void:
		Settings.changed.connect(_fit)
		_fit()

	func _fit() -> void:
		LiveLayers.put(self, 0 if LowDetail.wanted() else 1)
