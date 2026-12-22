class_name InstancePool
extends Node3D
## Many small copies of a few meshes in one MultiMesh per mesh. Handles stay valid while copies
## come and go; a freed copy's slot is filled by the last one, so only live copies are drawn.

var _index: Dictionary = {}           # key -> group
var _mm: Array[MultiMesh] = []
var _ids: Array[PackedInt32Array] = []  # group -> handle per slot
var _group := PackedInt32Array()      # handle -> group (-1 free)
var _slot := PackedInt32Array()
var _xf: Array[Transform3D] = []      # handle -> transform
var _free := PackedInt32Array()


## The group of a key, made from make.call() (a Mesh) the first time.
func group(key: String, make: Callable, shadows: bool) -> int:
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
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_mm.append(mm)
	_ids.append(PackedInt32Array())
	return g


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
		for i: int in n:  # resizing clears the copies: put them back
			mm.set_instance_transform(i, _xf[_ids[g][i]])
	_ids[g].append(h)
	_slot[h] = n
	_xf[h] = xf
	mm.set_instance_transform(n, xf)
	mm.visible_instance_count = n + 1
	return h


func move(h: int, xf: Transform3D) -> void:
	_xf[h] = xf
	_mm[_group[h]].set_instance_transform(_slot[h], xf)


func drop(h: int) -> void:
	var g: int = _group[h]
	var mm: MultiMesh = _mm[g]
	var last: int = _ids[g].size() - 1
	var i: int = _slot[h]
	if i != last:
		var moved: int = _ids[g][last]
		mm.set_instance_transform(i, _xf[moved])
		_ids[g][i] = moved
		_slot[moved] = i
	_ids[g].resize(last)
	mm.visible_instance_count = last
	_group[h] = -1
	_free.append(h)


func live() -> int:
	return _group.size() - _free.size()
