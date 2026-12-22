extends Node
## [F231] Generates seeded traces, plays each on the real input code, and reduces the first trace of
## every fault kind to its fewest events.
##   godot --headless --fixed-fps 60 --path . res://tools/fable/f231/sweep.tscn -- --f231-n=200 --f231-len=14 [--f231-candidate] [--f231-seed0=1] [--f231-reduce=8]
## Prints one JSON line per trace with faults, one per reduced fault, and a summary.

const Model := preload("res://systems/fable/f231/trace_model.gd")
const Runner := preload("res://systems/fable/f231/trace_runner.gd")
const Probe := preload("res://tools/input_probe.gd")
const Candidate := preload("res://systems/fable/f231/sphere_input_candidate.gd")

var _runner: Runner
var _mode: bool


func _arg(name: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f231-" + name + "="):
			return a.get_slice("=", 1)
		if a == "--f231-" + name:
			return "1"
	return d


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	var n: int = int(_arg("n", "100"))
	var length: int = int(_arg("len", "14"))
	var seed0: int = int(_arg("seed0", "1"))
	var cand: bool = _arg("candidate", "0") == "1"
	var per_kind: int = int(_arg("reduce", "8"))
	var lumi: Patch
	if cand:
		lumi = Patch.new()
		lumi.input = Candidate.new()
		lumi.enable_sphere(SphereSurface.new(Probe.R), null)
		tree.root.add_child(lumi)
		lumi.place_on_sphere(Vector3(0, Probe.R, 0), Vector3(0, 0, -1))
		await Probe.ticks(tree, 4)
	else:
		lumi = await Probe.make_lumi(tree)
	var cam: SphereCam = Probe._cam(tree)
	_runner = Runner.new().setup(tree, lumi, cam, cand)
	var t0: int = Time.get_ticks_msec()
	var first := {}
	var tally := {}
	var failing: int = 0
	for i: int in n:
		var hold_mode: bool = i % 2 == 0
		var tr: Array[String] = Model.generate(seed0 + i, length, hold_mode)
		var r: Dictionary = await _runner.run(tr, hold_mode)
		if r.faults.is_empty():
			continue
		failing += 1
		for k: String in r.faults:
			tally[k] = int(tally.get(k, 0)) + 1
			if not first.has(k):
				first[k] = []
			if (first[k] as Array).size() < per_kind:
				(first[k] as Array).append({"seed": seed0 + i, "hold_mode": hold_mode, "trace": tr})
		print("[f231] " + JSON.stringify({"seed": seed0 + i, "hold_mode": hold_mode, "trace": " ".join(tr), "faults": r.faults}))
	var minima := {}
	for k: String in first:
		for f: Dictionary in first[k]:
			_mode = f.hold_mode
			var kind: String = k
			var small: Array = await Model.reduce(f.trace, func(t: Array) -> bool:
				var rr: Dictionary = await _runner.run(Model.legal(t, _mode), _mode)
				return rr.faults.has(kind))
			var key: String = "%s | %s | %s" % [k, "hold" if _mode else "toggle", " ".join(Model.legal(small, _mode))]
			minima[key] = int(minima.get(key, 0)) + 1
	var keys: Array = minima.keys()
	keys.sort()
	for key: String in keys:
		print("[f231] " + JSON.stringify({"min": key, "reduced_from": minima[key]}))
	print("[f231] " + JSON.stringify({"summary": true, "candidate": cand, "traces": n, "len": length, "failing": failing, "by_kind": tally,
		"steps": _runner.steps_run, "wall_s": (Time.get_ticks_msec() - t0) / 1000.0}))
	Probe.all_up()
	tree.quit(0)
