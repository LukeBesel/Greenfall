class_name LoadOffLens
extends Node
## What Lumi carries rides over his head. Where the camera comes in close over him (a wall behind him)
## it would look out from inside it: so it leaves the picture for as long as the lens is that near.

const NEAR_M: float = 1.3  # from the middle of the load
const FAR_M: float = 1.6
const MIDDLE_M: float = 0.35  # over its foot

var _hid: bool = false
var _holder: Node


## Call it once the thing hangs on him. Put down somewhere else, it is on its own again.
static func watch(carried: Node3D) -> void:
	var me := LoadOffLens.new()
	me._holder = carried.get_parent()
	carried.add_child(me)


func _process(_delta: float) -> void:
	var carried := get_parent() as Node3D
	var lens: Camera3D = get_viewport().get_camera_3d()
	if carried == null or lens == null:
		return
	if carried.get_parent() != _holder:
		if _hid:
			carried.visible = true
		queue_free()
		return
	var off: float = lens.global_position.distance_to(carried.to_global(Vector3(0, MIDDLE_M, 0)))
	if _hid:
		if off > FAR_M:
			_hid = false
			carried.visible = true
	elif off < NEAR_M and carried.visible:
		_hid = true
		carried.visible = false
