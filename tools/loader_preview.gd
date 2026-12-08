extends Node
## Dev: shows the loading screen's picture with the bar filling from 0 to 1, without loading a
## scene, and saves frames (render with --fixed-fps):
##   xvfb-run ... godot --path . --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 10 \
##       res://tools/loader_preview.tscn -- --loader-frames=/abs/prefix [--loader-secs=6]
## [loader2] --loader-planet=ID paints it in a planet's colours (verdance, ochre, tidewell, rime,
## anvil); --loader-at=P holds the progress at P (a still: add --loader-secs=0.5).

var _f: int = 0
var _n: int = 60
var _out: String = ""


func _ready() -> void:
	_out = DevHooks.get_s("loader-frames", "")
	_n = int(float(DevHooks.get_s("loader-secs", "6")) * 10.0)  # frames at --fixed-fps 10
	Loader._status.text = Loader._status_text(1)
	Loader.set_planet(DevHooks.get_s("loader-planet", "verdance"))
	Loader._alpha = DevHooks.get_f("loader-alpha", 1.0)  # [loader2] a fade's frame (the picture must fade too)
	Loader._fading_out = DevHooks.has("loader-alpha")  # (holds that alpha: no fade-in)
	Loader._apply_alpha()


func _process(_delta: float) -> void:
	var k: float = float(_f) / float(maxi(1, _n - 1))
	Loader.shown = clampf(k * 1.05, 0.0, 1.0) if not DevHooks.has("loader-at") else DevHooks.get_f("loader-at", 0.5)
	if k > 0.6:
		Loader._status.text = Loader._status_text(2)
	if _f > 1 and _out != "":
		get_viewport().get_texture().get_image().save_png("%s_%04d.png" % [_out, _f])
	_f += 1
	if _f > _n + 1:
		get_tree().quit()
