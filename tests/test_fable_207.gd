extends GutTest
## F207. Robot contact groups on the heading tape while mixed convoys cross
## (tools/fable/f207/seam_run.gd, systems/fable/f207/stable_clusters.gd; docs/fable/F207.md).

const Run := preload("res://tools/fable/f207/seam_run.gd")
const Stable := preload("res://systems/fable/f207/stable_clusters.gd")

var run: RefCounted


func after_each() -> void:
	if run:
		run.free_nodes()
		run = null


## The three-robot counterexample: one scene, two list orders, two different tapes.
func test_the_games_groups_depend_on_list_order() -> void:
	var a := [{"id": "A", "role": "clean", "angle": 0.0, "distance": 0.3}, {"id": "B", "role": "clean", "angle": 4.0, "distance": 0.4},
		{"id": "C", "role": "clean", "angle": 8.0, "distance": 0.5}]
	var b := [a[1], a[2], a[0]]
	assert_eq(Run.partition(Run.game_groups(a)), [["A", "B"], ["C"]])
	assert_eq(Run.partition(Run.game_groups(b)), [["A"], ["B", "C"]])
	var s1 := Stable.new()
	var s2 := Stable.new()
	assert_eq(Run.partition(s1.update(a)), Run.partition(s2.update(b)), "the candidate does not read the order")


func _measure(seeds: int, cam_degs: Array) -> Dictionary:
	var n := {"scans": 0, "copy_bad": 0, "robot_scans": 0, "g_unconserved": 0, "c_unconserved": 0, "g_order": 0, "c_order": 0,
		"g_changes": 0, "c_changes": 0, "g_flips": 0, "c_flips": 0, "g_jumps": 0, "c_jumps": 0, "leaves": 0, "g_groups": 0, "c_groups": 0,
		"c_id_changes": 0, "c_widest": 0.0, "g_widest": 0.0}
	var rng := RandomNumberGenerator.new()
	for s: int in seeds:
		for cam_deg: float in cam_degs:
			run = Run.new(self)
			run.scene(20700 + s)
			var stable := Stable.new()
			var hist := {"g": [], "c": []}   # last mates maps
			var last_angle := {"g": {}, "c": {}, "own": {}}
			var last_ids := {}
			var last_gid := {}
			for step: int in 300:  # 30 s
				run.place(step * 0.1)
				var contacts: Array = run.scan(cam_deg)
				var g: Array[Dictionary] = Run.game_groups(contacts)
				if not run.same_as_game(g):
					n.copy_bad += 1
				var c: Array[Dictionary] = stable.update(contacts)
				n.scans += 1
				var in_arc := 0
				var ids := {}
				for k: Dictionary in contacts:
					ids[k.id] = k
					if absf(float(k.angle)) <= 75.0:
						in_arc += 1
				n.robot_scans += in_arc
				for id: Variant in last_ids:
					if not ids.has(id):
						n.leaves += 1
				last_ids = ids
				var gs := 0
				for x: Dictionary in g:
					gs += int(x.n)
					n.g_widest = maxf(n.g_widest, _span(x, ids))
				var cs := 0
				for x: Dictionary in c:
					cs += int(x.n)
					n.c_widest = maxf(n.c_widest, _span(x, ids))
				if gs != in_arc:
					n.g_unconserved += 1
				# The candidate holds a robot two degrees past the end, so count what it was given.
				var c_expected := 0
				for k: Dictionary in contacts:
					if absf(float(k.angle)) <= 75.0 or (absf(float(k.angle)) <= 77.0 and last_gid.has(k.id)):
						c_expected += 1
				if cs != c_expected:
					n.c_unconserved += 1
				n.g_groups += g.size()
				n.c_groups += c.size()
				# Same scene, crew list in another order.
				rng.seed = 99 + step
				var shuffled := contacts.duplicate()
				for i: int in range(shuffled.size() - 1, 0, -1):
					var j := rng.randi_range(0, i)
					var tmp: Dictionary = shuffled[i]
					shuffled[i] = shuffled[j]
					shuffled[j] = tmp
				if Run.partition(Run.game_groups(shuffled)) != Run.partition(g):
					n.g_order += 1
				var twin := Stable.new()
				twin._last = stable._last.duplicate()  # same memory, other order
				var twin_prev := Stable.new()
				twin_prev._last = last_gid.duplicate()
				twin_prev._next = 1000000
				if Run.partition(twin_prev.update(shuffled)) != Run.partition(c):
					n.c_order += 1
				# Churn.
				for key: String in ["g", "c"]:
					var now: Dictionary = Run.mates(g if key == "g" else c)
					var h: Array = hist[key]
					if not h.is_empty():
						for id: Variant in now:
							if h[-1].has(id) and h[-1][id] != now[id]:
								n[key + "_changes"] += 1
								# A flip: the same mates as half a second ago, different in between.
								if h.size() >= 5 and h[-5].has(id) and h[-5][id] == now[id]:
									n[key + "_flips"] += 1
					h.append(now)
					if h.size() > 6:
						h.pop_front()
					# The dot a robot belongs to jumping while the robot barely moved.
					for x: Dictionary in (g if key == "g" else c):
						for id: Variant in x.members:
							if last_angle[key].has(id) and last_angle.own.has(id):
								var moved: float = absf(float(ids[id].angle) - float(last_angle.own[id]))
								if absf(float(x.angle) - float(last_angle[key][id])) > moved + 2.5:
									n[key + "_jumps"] += 1
					var la := {}
					for x: Dictionary in (g if key == "g" else c):
						for id: Variant in x.members:
							la[id] = x.angle
					last_angle[key] = la
				var own := {}
				for id: Variant in ids:
					own[id] = ids[id].angle
				last_angle.own = own
				var gid := {}
				for x: Dictionary in c:
					for id: Variant in x.members:
						if last_gid.has(id) and last_gid[id] != x.id:
							n.c_id_changes += 1
						gid[id] = x.id
				last_gid = gid
			run.free_nodes()
			run = null
	return n


func _span(group: Dictionary, ids: Dictionary) -> float:
	var lo := INF
	var hi := -INF
	for id: Variant in group.members:
		lo = minf(lo, float(ids[id].angle))
		hi = maxf(hi, float(ids[id].angle))
	return hi - lo


func test_crossing_convoys() -> void:
	# Camera bearings: north in the middle of the tape, north on its right end, north behind.
	var n := _measure(12, [0.0, -75.0, 180.0])
	print("[f207] %d scans of 0.1 s, %d robot-scans on the tape, %d robots left the 55 m range" % [n.scans, n.robot_scans, n.leaves])
	print("[f207] game:      order-dependent scans %d, mate changes %d, flips within 0.5 s %d, dot jumps over 2.5 deg %d, groups per scan %.2f, widest group %.1f deg, counts lost %d" % [
		n.g_order, n.g_changes, n.g_flips, n.g_jumps, float(n.g_groups) / n.scans, n.g_widest, n.g_unconserved])
	print("[f207] candidate: order-dependent scans %d, mate changes %d, flips within 0.5 s %d, dot jumps over 2.5 deg %d, groups per scan %.2f, widest group %.1f deg, counts lost %d, group id changes %d" % [
		n.c_order, n.c_changes, n.c_flips, n.c_jumps, float(n.c_groups) / n.scans, n.c_widest, n.c_unconserved, n.c_id_changes])
	assert_eq(n.copy_bad, 0, "the written-down grouping equals Navigator.groups() on every scan")
	assert_eq(n.g_unconserved, 0, "the game's groups count every robot on the tape")
	assert_eq(n.c_unconserved, 0)
	assert_gt(n.g_order, 0, "counterexample: the game's groups change with the crew list order")
	assert_eq(n.c_order, 0)
	assert_lt(n.c_flips, n.g_flips)
	assert_lt(n.c_jumps, n.g_jumps)
	assert_lte(n.c_widest, Stable.SPAN + 0.001)
