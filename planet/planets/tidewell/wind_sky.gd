extends Node
## STUB
var run: Node3D
var level: float = 0.0
var gust: float = 0.0
func wind_dir(at: Vector3) -> Vector3:
	var up: Vector3 = at.normalized()
	return Vector3.UP.cross(up).slide(up).normalized()
