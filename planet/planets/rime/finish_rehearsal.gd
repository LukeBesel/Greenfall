extends Node
## [rime-finish] Rime's film for systems/finish_ahead.gd: its set (rime_finish_set.gd) in a small view, moved
## through the shots of data/planets/rime/finish.json by the film's own _frame().

const SIZE := Vector2(160, 90)
const FILM := preload("res://planet/planets/rime/rime_finish.gd")

var _film: Node3D  # never in the tree: no pool is laid, no key is taken
var _set: SubViewportContainer
var _layer: CanvasLayer


func _ready() -> void:
	name = "RimeFilmRehearsal"
	_layer = CanvasLayer.new()
	_layer.visible = false
	add_child(_layer)
	var frame := Control.new()
	frame.size = SIZE
	_layer.add_child(frame)
	_film = FILM.new()
	_film._cfg = FILM.config()
	_set = FILM.SET_SCRIPT.new()
	_set.cfg = _film._cfg
	_set.rehearsal = true
	frame.add_child(_set)
	_film._set = _set
	_film._veil = ColorRect.new()


func _exit_tree() -> void:
	if is_instance_valid(_film):
		_film._veil.free()
		_film.free()


## The set builds itself, a piece a frame.
func raise_piece() -> bool:
	return not _set.built


func views() -> Array:
	return [_set._mirror, _set.vp]


func shots() -> int:
	return (_film._cfg.get("shots", []) as Array).size()


func show_shot(i: int) -> void:
	var sh: Dictionary = _film._cfg["shots"][i]
	_film._t = _film._start_of(sh) + float(sh["dur"]) * 0.8
	_film._frame(0.0)
