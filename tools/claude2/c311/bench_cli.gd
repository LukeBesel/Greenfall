extends SceneTree
## [C315] Offline growth verdicts from two runner JSON files (no game boot):
##   godot --headless --path . -s res://tools/claude2/c311/bench_cli.gd -- \
##     --control=/tmp/c311/ctl8.json --control-label=idle --loop=/tmp/c311/planets4.json --loop-label=home
## Prints one line per metric: verdict, noise bound, slope, per-metric FP bound; then the family bound.

const B := preload("res://systems/claude2/c311/bench.gd")


func _samples(path: String, label: String) -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		push_error("cannot read " + path)
		return []
	return ((d as Dictionary).get("samples", []) as Array).filter(func(s: Dictionary) -> bool: return s.get("label") == label)


func _init() -> void:
	var a: Dictionary = {}
	for x: String in OS.get_cmdline_user_args():
		var kv := x.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var ctl := _samples(a.get("control", ""), a.get("control-label", "idle"))
	var loop := _samples(a.get("loop", ""), a.get("loop-label", "home"))
	print("[bench] control n=%d loop n=%d" % [ctl.size(), loop.size()])
	var r: Dictionary = B.compare(ctl, loop, 3, float(a.get("margin", "1.0")))
	for k: String in B.METRICS:
		var v: Dictionary = r[k]
		print("[bench] %-18s %-11s noise %12.1f slope %+12.1f fp<=%.4f" % [k, v["verdict"], v["noise"], v["slope"], v["fp"]])
	print("[bench] family fp<=%.4f" % r["_family_fp"])
	quit(0)
