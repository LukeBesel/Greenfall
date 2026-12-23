class_name SightBoard
extends Node3D
## A board up on posts (a yard's name sign): nothing to bump into, so no sweep of the camera's arm
## finds it, and it filled the view and hid Lumi when he walked past behind it. While it stands
## between the play camera and Lumi it drops out of that camera's view, as a thin yard post does
## (SphereCam._clear_sight), and the camera keeps its place. Pulling the camera in front of it
## instead cut 2.85 m off the view in one frame at each pass. Its shadow stays, and every other
## camera (films, photo mode) still sees it.
## Put the board's meshes and labels under this node and give `box`, the board in local metres.

## Room round the board (m) that counts as in the way: Lumi's own width, and a view that would be
## half full of board before it reaches him. A little more before it comes back, so that the edge
## of the board never flickers.
const MARGIN := Vector3(0.7, 0.5, 0.35)
const RELEASE := 0.25
## Nothing beyond this from Lumi can be on the camera's arm (m).
const NEAR_M := 40.0

var box: AABB
var _layers: Dictionary = {}  # what is out of view -> its own render layers


func _init() -> void:
	process_priority = 100  # after the camera has moved


func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	var out: bool = _in_the_way()
	if out == is_masked():
		return
	if out:
		for n: Node in find_children("*", "VisualInstance3D", true, false):
			_layers[n] = (n as VisualInstance3D).layers
			(n as VisualInstance3D).layers = 1 << (SphereCam.POST_LAYER - 1)
	else:
		for n: Variant in _layers:
			if is_instance_valid(n):
				(n as VisualInstance3D).layers = _layers[n]
		_layers.clear()


func is_masked() -> bool:
	return not _layers.is_empty()


func _in_the_way() -> bool:
	if not is_visible_in_tree():
		return false
	var cam: Camera3D = get_viewport().get_camera_3d()
	var rig: SphereCam = cam.get_parent() as SphereCam if cam else null
	if rig == null or rig.view != "follow" or rig.lens_view or not is_instance_valid(rig.target) or rig.target is SphereCam.ChaseFocus:
		return false
	var at: Vector3 = rig.target.global_position
	if at.distance_squared_to(global_transform * box.get_center()) > NEAR_M * NEAR_M:
		return false
	var room: Vector3 = MARGIN + Vector3.ONE * (RELEASE if is_masked() else 0.0)
	var grown := AABB(box.position - room, box.size + room * 2.0)
	var inv: Transform3D = global_transform.affine_inverse()
	return grown.intersects_segment(inv * (at + rig.surface.up_at(at) * 0.6), inv * cam.global_position) != null
