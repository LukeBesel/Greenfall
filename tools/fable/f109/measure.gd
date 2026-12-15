extends Node
## [F109] The clumping sweep: one JSON line per run.
##   godot --headless --path . res://tools/fable/f109/measure.tscn -- --f109-seeds=1-30 \
##       --f109-crew=4,1,0 --f109-tiles=24 --f109-out=/tmp/f109/c4h1t0.jsonl
## --f109-crew = cleaners,haulers,tier (tier 0 = Mk I). Every seed runs both shapes under both
## policies with the same debris and the same random stream.

const Probe := preload("res://tools/fable/f109/clump_probe.gd")


func _ready() -> void:
	var lo := 1
	var hi := 3
	var crew_spec := [4, 1, 0]
	var tiles := 24
	var out := "/tmp/f109.jsonl"
	for a: String in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a.begins_with("--f109-seeds="):
			lo = int(v.get_slice("-", 0))
			hi = int(v.get_slice("-", 1))
		elif a.begins_with("--f109-crew="):
			crew_spec = [int(v.get_slice(",", 0)), int(v.get_slice(",", 1)), int(v.get_slice(",", 2))]
		elif a.begins_with("--f109-tiles="):
			tiles = int(v)
		elif a.begins_with("--f109-out="):
			out = v
	var g := Probe.new_grid()
	var f := FileAccess.open(out, FileAccess.WRITE)
	for sd: int in range(lo, hi + 1):
		var sh: Dictionary = Probe.shapes(g, sd, tiles)
		if sh.is_empty():
			continue
		for shape: String in ["serpentine", "compact"]:
			for pol: String in ["head", "spread"]:
				var p := Probe.new()
				var crew := p.build(g, pol, 9000 + sd)
				add_child(crew)
				var blk: Array[int] = []
				blk.assign(sh[shape])
				p.lay_out(blk, sh["junk"], crew_spec[0], crew_spec[1], crew_spec[2])
				p.run(14400.0)
				var r: Dictionary = p.row()
				r["seed"] = sd
				r["shape"] = shape
				r["cleaners"] = crew_spec[0]
				r["haulers"] = crew_spec[1]
				r["tier"] = crew_spec[2]
				r["tiles"] = tiles
				r["mean_m"] = Probe.mean_dist_m(g, blk)
				f.store_line(JSON.stringify(r))
				remove_child(crew)
				crew.free()
	f.close()
	print("[f109] wrote %s" % out)
	get_tree().quit()
