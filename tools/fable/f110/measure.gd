extends Node
## [F110] The sweep: one JSON line per run.
##   godot --headless --path . res://tools/fable/f110/measure.tscn -- --f110-out=/tmp/f110/a.jsonl \
##       --f110-cleaners=3 --f110-tier=0
## For each repair time (12 values, 300 s to 465 s, so the repair falls anywhere in a tile's work)
## and each west-bank case (work everywhere / nothing else to do / six tiles), all three policies.

const Probe := preload("res://tools/fable/f110/bridge_probe.gd")


func _ready() -> void:
	var out := "/tmp/f110.jsonl"
	var cleaners := 3
	var tier := 0
	for a: String in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a.begins_with("--f110-out="):
			out = v
		elif a.begins_with("--f110-cleaners="):
			cleaners = int(v)
		elif a.begins_with("--f110-tier="):
			tier = int(v)
	var f := FileAccess.open(out, FileAccess.WRITE)
	for i: int in 12:
		for west: int in [-1, 0, 6]:
			for pol: String in ["head", "recall_all", "recall_free"]:
				var p := Probe.new()
				p.build(self, pol, 7000 + i)
				p.repair_at = 300.0 + 15.0 * i
				p.lay_out(4, west, cleaners, 1, tier)
				p.run(p.repair_at + 2400.0)
				var r: Dictionary = p.row()
				r["repair_at"] = p.repair_at
				r["west"] = "work" if west < 0 else ("none" if west == 0 else "six")
				r["tier"] = tier
				f.store_line(JSON.stringify(r))
				p.finish()
	f.close()
	print("[f110] wrote %s" % out)
	get_tree().quit()
