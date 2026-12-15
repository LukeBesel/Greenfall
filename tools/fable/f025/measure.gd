extends GutTest
## F025 numbers, on any commit:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f025/measure.gd -gexit
## Prints orphan claims per event mix: everything, then without direct orders.

const Replay := preload("res://tools/fable/f025/claim_replay.gd")
const Probe := preload("res://tools/fable/f021/dispatch_probe.gd")


func test_measure() -> void:
	var g := Probe.new_grid()
	for mix: Array in [["all events", []], ["no direct orders", [4, 11]]]:
		var events := 0
		var healed := 0
		var open := 0
		var worst := 0.0
		var what := ""
		var kinds := {}
		for s: int in 12:
			var r := Replay.new()
			add_child_autofree(r.build(g, 2500 + s))
			r.skip.assign(mix[1])
			r.staff()
			r.run(900.0, 4.0)
			events += r.events.size()
			healed += r.healed.size()
			open += r.open.size()
			for key: String in r.open:
				kinds[key.get_slice("|", 0)] = int(kinds.get(key.get_slice("|", 0), 0)) + 1
			if r.worst_s > worst:
				worst = r.worst_s
				what = r.worst_what
		print("[f025] %s: %d events, orphans healed %d, open at the end %d %s, longest %.2f s (%s)" % [mix[0], events, healed, open, kinds, worst, what])
	pass_test("measured")
