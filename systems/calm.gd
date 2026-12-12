class_name Calm
extends RefCounted
## [calm] A machine's thump shakes the camera only when the camera is near it. Machines used to ask
## for a shake wherever Lumi was: with robots running the yard the picture twitched about five times
## a minute for work happening out of sight. Full strength within NEAR_M of the camera, none past
## FAR_M, a straight ramp between.

const NEAR_M: float = 12.0
const FAR_M: float = 30.0


## 1 within NEAR_M, 0 from FAR_M on.
static func falloff(dist_m: float) -> float:
	return clampf((FAR_M - dist_m) / (FAR_M - NEAR_M), 0.0, 1.0)


## Asks for a camera shake for something that happened at `from` (the node's own place by default).
## With no camera to measure from (headless tests) the shake goes out at full strength.
static func shake_at(node: Node3D, strength: float, from: Variant = null) -> void:
	if node == null or not node.is_inside_tree():
		return
	var pos: Vector3 = from if from is Vector3 else node.global_position
	var cam: Camera3D = node.get_viewport().get_camera_3d()
	var k: float = falloff(cam.global_position.distance_to(pos)) if cam else 1.0
	if strength * k > 0.004:
		EventBus.shake_requested.emit(strength * k)
