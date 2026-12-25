extends Node
## [anvil-finish] Anvil's film for systems/finish_ahead.gd: its set in a small view of its own world, as
## finish_show.gd opens it.

const SIZE := Vector2i(160, 90)

var film: AnvilFinish
var _vp: SubViewport


func _ready() -> void:
	name = "AnvilFilmRehearsal"
	_vp = SubViewport.new()
	_vp.size = SIZE
	_vp.world_3d = World3D.new()
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.gui_disable_input = true
	_vp.scaling_3d_scale = get_viewport().scaling_3d_scale
	add_child(_vp)
	var set_root := Node3D.new()
	_vp.add_child(set_root)
	film = AnvilFinish.build(set_root, {"caption": false, "in_pieces": true, "rehearsal": true})


func raise_piece() -> bool:
	film._step()
	return not film.stands


func views() -> Array:
	return film.sky.worlds.map(func(w: Dictionary) -> SubViewport: return w["view"]) + [_vp]


func moving() -> Array:
	return [_vp]


func length() -> float:
	return AnvilFinish.DURATION


func seek(at: float) -> void:
	film.camera.current = true
	film.seek(at)
