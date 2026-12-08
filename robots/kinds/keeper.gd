extends RefCounted
## Placeholder (being built).


static func build(v: RobotVisual) -> void:
	var shell: Material = v._gloss(Color(0.86, 0.85, 0.8), 0.35)
	v._mi(v._body, ProcMesh.box(Vector3(0.5, 0.9, 0.5)), shell, Vector3(0, 0.45, 0))


static func animate(_v: RobotVisual, _speed: float, _working: bool, _delta: float) -> void:
	pass
