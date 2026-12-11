extends Node
## Renders the healing score (audio/heal_score.gd) offline: one phrase of every stage, by day and
## by night, to WAVs, and prints peak / RMS per phrase. Nobody can listen here, so the numbers and
## `python3 tools/check_audio.py --wav DIR/heal_*.wav` stand in for ears.
## Run: godot --headless --path . res://tools/render_heal_score.tscn [-- --out=DIR]

const Heal := preload("res://audio/heal_score.gd")
const Synth := preload("res://audio/music_synth.gd")


func _ready() -> void:
	var out_dir: String = "screenshots/heal_score"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out_dir) if not out_dir.begins_with("/") else out_dir)
	var cfg: Dictionary = Heal.load_cfg()
	var pcm: Dictionary = Heal.build_pcm()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var cursor: int = 0
	var count: int = 0
	for night: bool in [false, true]:
		for st: int in 4:
			for take: int in (3 if st >= 2 else 1):
				var ph: Dictionary = Heal.phrase(st, count, cursor, night, rng, cfg)
				cursor = int(ph["cursor"])
				count += 1
				var mix: PackedFloat32Array = Heal.render(ph, pcm, cfg, night)
				var peak: float = 0.0
				var sq: float = 0.0
				for v: float in mix:
					peak = maxf(peak, absf(v))
					sq += v * v
				var nm: String = "heal_%s%s_%d" % [Heal.STAGES[st], "_night" if night else "", take]
				var path: String = out_dir.path_join(nm + ".wav")
				Synth.to_wav(mix).save_to_wav(path if path.begins_with("/") else "res://" + path)
				var midi: Array = []
				for nt: Array in ph["notes"]:
					midi.append("%s%d@%.2f" % [str(nt[3])[0], int(nt[1]), float(nt[0])])
				print("[heal] %-26s %5.1f s  peak %6.1f dBFS  rms %6.1f dBFS  pads %d  notes %s" % [nm, float(ph["len"]),
					linear_to_db(maxf(peak, 1e-9)), linear_to_db(maxf(sqrt(sq / maxf(1.0, mix.size())), 1e-9)), (ph["pads"] as Array).size(), " ".join(midi)])
	get_tree().quit()
