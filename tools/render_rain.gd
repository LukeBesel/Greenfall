extends Node
## Renders the rain bed (audio/rain_bed.gd) offline: each layer alone, and a 40 s shower that
## builds, holds and thins, mixed at the levels of data/rain_sound.json. Nobody can listen here:
## `python3 tools/check_audio.py --wav DIR/rain_*.wav` stands in for ears.
## Run: godot --headless --path . res://tools/render_rain.tscn [-- --out=DIR]

const Rain := preload("res://audio/rain_bed.gd")
const Synth := preload("res://audio/music_synth.gd")


func _ready() -> void:
	var out_dir: String = DevHooks.get_s("out", "screenshots/rain")
	DirAccess.make_dir_recursive_absolute(out_dir if out_dir.begins_with("/") else ProjectSettings.globalize_path("res://" + out_dir))
	var cfg: Dictionary = Rain.load_cfg()
	var pcm: Dictionary = Rain.build_pcm(cfg)
	var far: PackedFloat32Array = pcm["far"]
	var near: PackedFloat32Array = pcm["near"]
	_save(out_dir, "rain_far", far)
	_save(out_dir, "rain_near", near)
	# --seeds=N: the patter from N other seeds too, to see that passing the check is not one seed's luck.
	for k: int in int(DevHooks.get_f("seeds", 0.0)):
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 + k * 77
		_save(out_dir, "rain_near_seed%d" % k, Rain.near_pcm(rng, float(cfg["drops_per_s"])))
	# A shower: 12 s building, 16 s steady, 12 s thinning.
	var rate: float = float(Rain.RATE)
	var mix := PackedFloat32Array()
	mix.resize(int(40.0 * rate))
	var gf: float = db_to_linear(float(cfg["far_db"]))
	var gn: float = db_to_linear(float(cfg["near_db"]))
	for i: int in mix.size():
		var t: float = float(i) / rate
		var g: Vector2 = Rain.gains(minf(1.0, minf(t / 12.0, (40.0 - t) / 12.0)), cfg)
		mix[i] = far[i % far.size()] * gf * g.x + near[i % near.size()] * gn * g.y
	_save(out_dir, "rain_shower", mix)
	get_tree().quit()


func _save(dir: String, nm: String, b: PackedFloat32Array) -> void:
	var peak: float = 0.0
	var sq: float = 0.0
	for v: float in b:
		peak = maxf(peak, absf(v))
		sq += v * v
	var path: String = dir.path_join(nm + ".wav")
	Synth.to_wav(b).save_to_wav(path if path.begins_with("/") else "res://" + path)
	print("[rain] %-12s %5.1f s  peak %6.1f dBFS  rms %6.1f dBFS" % [nm, b.size() / float(Rain.RATE), linear_to_db(maxf(peak, 1e-9)), linear_to_db(maxf(sqrt(sq / maxf(1.0, b.size())), 1e-9))])
