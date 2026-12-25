extends Node
## [rime-finish] Rime's film for systems/finish_ahead.gd: its set (rime_finish_set.gd) in a small view, moved
## through the shots of data/planets/rime/finish.json by the film's own _frame().

const SIZE := Vector2(160, 90)
const FILM := preload("res://planet/planets/rime/rime_finish.gd")

var _film: Node3D  # never in the tree: no pool is laid, no key is taken
var _set: SubViewportContainer
var _layer: CanvasLayer
var _veil: ColorRect


func _ready() -> void:
	name = "RimeFilmRehearsal"
	_layer = CanvasLayer.new()
	_layer.visible = false
	add_child(_layer)
	var frame := Control.new()
	frame.size = SIZE
	_layer.add_child(frame)
	_film = FILM.new()
	_film.set("_cfg", FILM.config())
	_set = FILM.SET_SCRIPT.new()
	_set.set("cfg", _film.get("_cfg"))
	_set.set("rehearsal", true)
	frame.add_child(_set)
	_film.set("_set", _set)
	_veil = ColorRect.new()
	_film.set("_veil", _veil)


func _exit_tree() -> void:
	if is_instance_valid(_film):
		_veil.free()
		_film.free()


## The set builds itself, a piece a frame.
func raise_piece() -> bool:
	return not bool(_set.get("built"))


func views() -> Array:
	return [_set.get("_mirror"), _set.get("vp")]


func moving() -> Array:
	return views()


func _shots() -> Array:
	return (_film.get("_cfg") as Dictionary).get("shots", [])


func length() -> float:
	var last: Dictionary = _shots()[-1]
	return float(_film.call("_start_of", last)) + float(last["dur"])


func seek(at: float) -> void:
	_film.set("_t", at)
	_film.call("_frame", 0.0)
