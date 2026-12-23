extends CanvasLayer
## STUB
var run: Node3D
var is_open: bool = false
func open() -> void:
	run.pick(run.waiting()[0])
