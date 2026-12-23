extends Node
## STUB
var run: Node3D
var running: bool = false
func play() -> void:
	running = true
	await get_tree().create_timer(2.0).timeout
	running = false
	run.morning()
func want() -> float:
	return 0.0
