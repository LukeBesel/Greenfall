extends Node3D
## STUB
var run: Node3D
var _spot: Node3D
func _process(_d: float) -> void:
	if _spot != null or run == null or not run.ready_:
		return
	var l: Dictionary = run.light()
	if l.is_empty():
		return
	_spot = Node3D.new()
	add_child(_spot)
	var up: Vector3 = l["up"]
	_spot.global_position = (l["pos"] as Vector3) + (run.purpose().sm.pad_xf(0).origin - (l["pos"] as Vector3)).slide(up).normalized() * float(run.cfg["board_m"])
	run.use_spot(_spot, 3.0, func() -> String: return "%s   %s" % ["E", run.phase()], run.use_board, func() -> bool: return run.phase() in ["warn", "ready", "watch", "lamp"])
func focus() -> Dictionary:
	return {"pos": _spot.global_position} if _spot != null else {}
