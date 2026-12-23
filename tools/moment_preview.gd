extends Node
## Dev: the pictures of a flight between planets on the loading screen, without a load
## (story/finish/moment_flight.gd). Render with --fixed-fps 10:
##   res://tools/moment_preview.tscn -- --mm-out=/abs/prefix --mm-from=ochre --mm-to=tidewell
##       [--mm-left=0.35] [--mm-was=0.2 --mm-now=0.6] [--mm-secs=9] [--mm-every=5] [--mm-plain]
## --mm-plain: the loading screen alone, as it was before.

var _f: int = 0
var _n: int = 90
var _out: String = ""


func _ready() -> void:
	_out = DevHooks.get_s("mm-out", "")
	_n = int(DevHooks.get_f("mm-secs", 9.0) * 10.0)
	var to: String = DevHooks.get_s("mm-to", "tidewell")
	Loader._status.text = Loader._status_text(1)
	Loader.set_planet(to)
	Loader.flight_destination = tr(PlanetCfg.name_of(to))
	Loader._sky_mat.set_shader_parameter("in_flight", true)
	Loader._flight = LoadingScreen.Flight.new()
	Loader.add_child(Loader._flight)
	Loader._alpha = 1.0
	Loader._apply_alpha()
	Loader.active = true
	Loader.set_process(false)
	Loader.shown = 0.0
	if DevHooks.has("mm-plain"):
		return
	var look := MomentFlight.new()
	look.from_id = DevHooks.get_s("mm-from", "ochre")
	look.from_share = DevHooks.get_f("mm-left", 0.35)
	look.from_bases = _some(5, 3)
	look.to_id = to
	look.was = DevHooks.get_f("mm-was", 0.0)
	look.now = DevHooks.get_f("mm-now", 0.0)
	look.to_bases = _some(4, 8)
	look.board()


func _process(_delta: float) -> void:
	var k: float = float(_f) / float(maxi(1, _n - 1))
	Loader.shown = clampf(k * 1.05, 0.0, 1.0)
	Loader._update_lumi(0.1)
	Loader._canvas.queue_redraw()
	if _f > 1 and _out != "" and _f % int(DevHooks.get_f("mm-every", 5.0)) == 0:
		get_viewport().get_texture().get_image().save_png("%s_%04d.png" % [_out, _f])
	_f += 1
	if _f > _n + 1:
		get_tree().quit()


## A handful of made-up bases, no two close together.
func _some(n: int, seed_: int) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out: Array[Vector3] = []
	while out.size() < n:
		var d := Vector3(rng.randfn(), rng.randfn() * 0.6, rng.randfn()).normalized()
		if d.z > -0.2 and out.all(func(o: Vector3) -> bool: return o.angle_to(d) > 0.5):
			out.append(d)
	return out
