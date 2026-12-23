extends Node
## The first clean patch gets one story beat per save. On Verdance WREN waits
## for the soil to turn green before answering her question about what survived.

signal grass_returned


func _ready() -> void:
	EventBus.hex_cleaned.connect(_on_hex_cleaned)
	EventBus.hex_level_changed.connect(_on_hex_level_changed)


func _watch_grass() -> bool:
	return AutoGrow.on() and PlanetCfg.current_or() == "verdance"


func _on_hex_cleaned(_hex_id: int, _pos: Vector3, _bonus: BigNum) -> void:
	if GameState.flags.get("beat_first_hex", false) or _watch_grass():
		return
	GameState.flags["beat_first_hex"] = true
	EventBus.toast.emit(tr("Hex clean. Green can grow here now."), "story")


func _on_hex_level_changed(_hex_id: int, level: int) -> void:
	# Level 2 is Grassy in automatic growth. A catch-up tick can skip past it.
	if level < 2 or GameState.flags.get("beat_first_hex", false) or not _watch_grass():
		return
	if int(GameState.flags.get("signal_tower", 0)) > 0 or Later.of("res://story/signal_tower.gd").tier() > 0:
		GameState.flags["beat_first_hex"] = true
		grass_returned.emit()
