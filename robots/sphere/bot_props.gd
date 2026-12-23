class_name BotProps
extends Node3D
## The little things robots set down (a neat heap of sand, three cans, a snow figure): they pop up,
## stand a while and sink away. One node under the crew with a few meshes that are used again and
## again; when all are out the oldest one goes to the next robot. Nobody bumps into them.

const NODE: StringName = &"CharacterProps"
const GROW_S: float = 0.45
const SINK_S: float = 1.6

var _things: Array[MeshInstance3D] = []
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()  # 0: free
var _at: Array[Transform3D] = []


static func of(crew: Node) -> BotProps:
	var p: BotProps = crew.get_node_or_null(NodePath(NODE)) as BotProps
	if p == null:
		p = BotProps.new()
		p.name = NODE
		p.set_process(false)
		crew.add_child(p)
	return p


## Puts `id` down at `at` (world, +y up).
func put(id: String, at: Transform3D, planet: String) -> void:
	var def: Dictionary = (BotCharacterBook.of(planet)["props"] as Dictionary).get(id, {})
	if def.is_empty():
		return
	var i: int = _free_place(int(BotCharacterBook.by_quality(planet, "props")))
	var m: MeshInstance3D = _things[i]
	m.mesh = BotKeepsakes.mesh_of("props", id, planet)
	_age[i] = 0.0
	_life[i] = float(def["life"])
	_at[i] = at
	_pose(i)
	m.visible = true
	set_process(true)


func out() -> int:
	var n: int = 0
	for l: float in _life:
		n += int(l > 0.0)
	return n


func _free_place(most: int) -> int:
	var oldest: int = 0
	for i: int in _things.size():
		if _life[i] <= 0.0:
			return i
		if _age[i] > _age[oldest]:
			oldest = i
	if _things.size() >= most:
		return oldest
	var m := MeshInstance3D.new()
	m.material_override = BotKeepsakes.paint()
	m.visibility_range_end = 40.0
	m.top_level = true
	add_child(m)
	_things.append(m)
	_age.append(0.0)
	_life.append(0.0)
	_at.append(Transform3D.IDENTITY)
	return _things.size() - 1


func _process(delta: float) -> void:
	var any: bool = false
	for i: int in _things.size():
		if _life[i] <= 0.0:
			continue
		var was: float = _age[i]
		_age[i] += delta
		any = true
		if _age[i] >= _life[i]:
			_life[i] = 0.0
			_things[i].visible = false
		elif was < GROW_S or _age[i] > _life[i] - SINK_S:
			_pose(i)
	if not any:
		set_process(false)


func _pose(i: int) -> void:
	var up: float = smoothstep(0.0, GROW_S, _age[i])
	var down: float = smoothstep(_life[i] - SINK_S, _life[i], _age[i])
	var xf: Transform3D = _at[i]
	xf.origin -= xf.basis.y * 0.35 * down
	_things[i].global_transform = xf.scaled_local(Vector3.ONE * maxf(up * (1.0 - 0.4 * down), 0.01))
