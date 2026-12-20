extends SceneTree
## O081: straight trips with the harness pilot (cross-check against F017's trip table).
## godot --headless --path . -s res://tools/opus/o081/trip_check.gd [-- trace=1:50]
func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var WL: GDScript = load("res://systems/opus/o081/workload.gd")
	var wl: RefCounted = WL.new()
	wl.call("open", root, 4471)
	var trace := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("trace="):
			trace = a.substr(6)
	if trace != "":
		var p := trace.split(":")
		print(wl.call("trip_s", float(p[1]), int(p[0]), {}, true, true))
	else:
		for d: float in [50.0, 65.0, 140.0, 300.0, 1000.0, 1900.0]:
			var line := "[trip] %5.0f m:" % d
			for tier: int in [0, 1, 2, 3]:
				var r: Dictionary = wl.call("trip_s", d, tier, {}, true)
				line += "  t%d %.2fs" % [tier, r["s"]]
			print(line)
	wl.call("close")
	quit()
