extends Node3D
## STUB
var run: Node3D
func count() -> int:
	return 6
func hang_lantern() -> void:
	run.finish()
func focus() -> Dictionary:
	GameState.stats["tw_wind_shore"] = 6
	return {}
