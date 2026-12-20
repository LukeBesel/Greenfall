extends SceneTree
## O081/O087 sweep driver: godot --headless --path . -s res://tools/opus/o081/run.gd -- [args]
## args: modes=walk,sled1 levels=mid|entry seed=4471 cells=4 haul=60 gap=0 density=1 limit=3600 boost_scoop=0
## Prints one JSON line per run, tagged [o081].

const ENTRY := {"baler": 1, "lift_strength": 2}


func _init() -> void:
	_go.call_deferred()


func _arg(args: Dictionary, k: String, d: String) -> String:
	return str(args.get(k, d))


func _go() -> void:
	var WL: GDScript = load("res://systems/opus/o081/workload.gd")
	var args := {}
	for a: String in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var modes := _arg(args, "modes", "walk,boost,boostall,sled1,sled2,sled3,sledhaul1,sledhaul3,sweeper").split(",")
	var levels: Dictionary = WL.get("MID") if _arg(args, "levels", "mid") == "mid" else ENTRY
	var seeds := _arg(args, "seed", "4471").split(",")
	for sd: String in seeds:
		for mode: String in modes:
			var wl: RefCounted = WL.new()
			wl.call("open", root, int(sd), int(_arg(args, "level", "5")))
			var t0 := Time.get_ticks_msec()
			var over := {
				"cells": int(_arg(args, "cells", "4")), "haul_m": float(_arg(args, "haul", "60")),
				"gap_m": float(_arg(args, "gap", "0")), "density": float(_arg(args, "density", "1")),
				"limit_s": float(_arg(args, "limit", "3600")), "boost_scoop": _arg(args, "boost_scoop", "0") == "1",
			}
			var r: Dictionary = wl.call("run", mode, levels, over)
			r["seed"] = int(sd)
			r["opts"] = over
			r["levels"] = _arg(args, "levels", "mid")
			r["grid_level"] = int(_arg(args, "level", "5"))
			r["wall_ms"] = Time.get_ticks_msec() - t0
			print("[o081] ", JSON.stringify(r))
			wl.call("close")
			await process_frame
	quit()
