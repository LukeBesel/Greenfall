extends Node
## Dev: the ark and the planet in the story's other off-world shots, without the globe, as PNGs:
##   xvfb-run ... godot --path . --rendering-driver opengl3 --resolution 960x540 --fixed-fps 10 \
##       res://tools/stage_preview.tscn -- --stage-view=home --stage-at=6 --out=/abs/prefix
## --stage-view: home (Homecoming's space shot: green planet, the ark waking, the rocket docking),
## answers (the Cradle answers: planet 0.75 green, the ark coming in), brown (the same as home
## with the planet still trashed). Saves PREFIX_<view>.png at --stage-at seconds, then quits.

var _stage: SpaceStage
var _t: float = 0.0
var _at: float = 6.0
var _view: String = "home"
var _ark: CradleShip
var _done: bool = false


func _ready() -> void:
	_view = DevHooks.get_s("stage-view", "home") if DevHooks.has("stage-view") else "home"
	_at = DevHooks.get_f("stage-at", 6.0)
	var layer := CanvasLayer.new()
	add_child(layer)
	_stage = SpaceStage.new()
	layer.add_child(_stage)
	get_viewport().disable_3d = true
	_setup.call_deferred()


func _setup() -> void:
	var st: SpaceStage = _stage
	st.show_set("space")
	_ark = st.ark
	_ark.rotation = Vector3(0, -PI * 0.5, 0)
	if _view == "answers":
		st.set_planet_green(0.75)
		_ark.position = Vector3(-60, 6, -10)
		_ark.thrust = 1.4
		_ark.create_tween().tween_property(_ark, "position", Vector3(0, 2, 0), 14.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		SystemProps.add_planets(st, Vector3.ZERO, {})
		st.shot(Vector3(34, 10, 58), Vector3(-10, -6, 0), Vector3(20, 6, 44), Vector3(0, -2, 0), 14.0, 44.0, 40.0)
	else:
		st.set_planet_green(0.0 if _view == "brown" else 1.0)
		SystemProps.add_planets(st, Vector3.ZERO, {})
		_ark.position = Vector3(0, 8, 0)
		_ark.thrust = 0.25
		var rocket: RocketModel = SystemProps.add_rocket(st, Vector3(10, -46, 16))
		rocket.scale = Vector3.ONE * 0.55
		st.shot(Vector3(24, -30, 40), Vector3(10, -40, 16), Vector3(30, -6, 46), Vector3(2, 0, 4), 16.0, 46.0, 42.0)
		SystemProps.wake_ark(_ark, 1.0)


func _process(dt: float) -> void:
	_t += dt
	if _done or _t < _at:
		return
	_done = true
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var out: String = DevHooks.get_s("out", "user://stage_preview") + "_" + _view + ".png"
	img.save_png(out)
	print("[stage-preview] %s at %.1f s -> %s" % [_view, _t, out])
	get_tree().quit()
