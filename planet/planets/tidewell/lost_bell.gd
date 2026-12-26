extends Node
## The Marigold's bell hangs again (lost_run.gd): the camera glides to it from where it was, stays
## while it swings, and glides back. Any press ends it early.

signal closed

const GLIDE_S: float = 1.6
const STAY_S: float = 4.2
const FROM := Vector3(1.5, 1.45, 3.3)     # where it looks from, in the bell frame's own space
const AT := Vector3(0.0, 0.95, 0.0)
const FOV: float = 42.0

var _world: Node
var _frame: Node3D
var _before: Camera3D
var _cam: Camera3D
var _hud: Array[CanvasLayer] = []
var _t: float = 0.0
var _home: bool = false
var _done: bool = false          # camera, HUD and controls are given back
var _way: float = 0.0            # 0 at Lumi, 1 at the bell


static func open(world: Node, frame: Node3D) -> Node:
	var look: Node = (load("res://planet/planets/tidewell/lost_bell.gd") as GDScript).new()
	look._world = world
	look._frame = frame
	world.add_child(look)
	return look


func _ready() -> void:
	name = "LostBell"
	_before = get_viewport().get_camera_3d()
	if _before == null or not is_instance_valid(_frame):
		_end()
		return
	add_to_group(StoryScene.FILMS)
	StoryScene.set_input(_world, false)
	StoryScene.stand_still(_world)
	_cam = Camera3D.new()
	_cam.near = _before.near
	_cam.far = _before.far
	_cam.attributes = _before.attributes
	_cam.environment = _before.environment
	add_child(_cam)
	_hud = HoloFrame.hide_hud(get_tree(), 15)
	_place(0.0)
	_cam.current = true


func _process(delta: float) -> void:
	if not is_instance_valid(_before) or not is_instance_valid(_frame):
		_end()
		return
	if StoryScene.screen_over(_world):
		return  # opened from the pause menu: the film waits
	StoryScene.set_input(_world, false)  # the pause menu gave them back as it closed
	_t += delta
	if _t > GLIDE_S + STAY_S:
		_home = true
	var step: float = 1.0 if Settings.reduced_motion else delta / GLIDE_S  # a cut there and a cut back
	_way = move_toward(_way, 0.0 if _home else 1.0, step)
	_place(smoothstep(0.0, 1.0, _way))
	if _home and _way <= 0.0:
		_end()


func _unhandled_input(event: InputEvent) -> void:
	if StoryScene.screen_over(_world):
		return
	if _t > 0.6 and StoryScene.is_press(event):
		_home = true
	StoryScene.swallow(get_viewport(), event)


func _place(f: float) -> void:
	var up: Vector3 = _frame.global_basis.y.normalized()
	var there := Transform3D(Basis.IDENTITY, _frame.global_transform * FROM).looking_at(_frame.global_transform * AT, up)
	_cam.global_transform = _before.global_transform.orthonormalized().interpolate_with(there, f)
	_cam.fov = lerpf(_before.fov, FOV, f)


## Everything is given back before `closed`: the purser's list may open on it, and takes the HUD and
## the controls for itself.
func _end() -> void:
	set_process(false)
	_give_back()
	closed.emit()
	queue_free()


func _exit_tree() -> void:
	_give_back()


func _give_back() -> void:
	if _cam == null or _done:
		return
	_done = true
	remove_from_group(StoryScene.FILMS)
	if _cam.current and is_instance_valid(_before) and _before.is_inside_tree():
		_before.current = true
	HoloFrame.show_hud(_hud)
	StoryScene.set_input(_world, true)
