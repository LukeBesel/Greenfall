class_name LoadOffLens
extends Node
## What Lumi carries rides over his head. Where the camera comes in close over him (a wall behind him)
## it would look out from inside it, or see the load where Lumi should be: so it leaves the picture for as
## long as the lens is that near, or near and right behind the load as seen from him.

const NEAR_M: float = 1.3  # from the middle of the load
const FAR_M: float = 1.6
const MIDDLE_M: float = 0.35  # over its foot
const LUMI_M: float = -0.7  # his middle, under its foot
const CLOSE_M: float = 4.0  # farther off the load is small in the picture, however high the camera looks from
const WIDE_M: float = 0.5  # nearer than this to the line from the lens to him, it covers him
const CLEAR_M: float = 0.65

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
	var eye: Vector3 = lens.global_position
	var middle: Vector3 = carried.to_global(Vector3(0, MIDDLE_M, 0))
	var off: float = eye.distance_to(middle)
	var beside: float = INF
	if off < CLOSE_M:
		beside = middle.distance_to(Geometry3D.get_closest_point_to_segment(middle, eye, carried.to_global(Vector3(0, LUMI_M, 0))))
	if _hid:
		if off > FAR_M and beside > CLEAR_M:
			_hid = false
			carried.visible = true
	elif (off < NEAR_M or beside < WIDE_M) and carried.visible:
		_hid = true
		carried.visible = false
