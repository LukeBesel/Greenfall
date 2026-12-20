extends GutTest
## O155: individual robot orders (Command's "send N to the selection", SphereCommand.send_to_selection
## and _send_closest, transcribed with in_signal/worker_visible = true) racing the crew's own
## nearest-by-travel zone dispatch (_assign_zones, zone_count) while capacity changes: the zone
## count is changed, robots are hired, moved to another base and back, saves round-trip.
## Built on the O041 ledger (tools/opus/o155/order_fuzz.gd, credited copy): L1-L5 every tick.
## Extra checks every tick:
##   D1 two cleaners hold the same job;
##   D2 more robots on a counted zone's tiles than its count (time over the count, per run);
##   D3 what becomes of a sent robot: works its target / its target was finished, erased or
##      cleaned by someone else / moved to another tile of the same zone / pulled out of the
##      zone while its target is still painted and dirty (diverted) / its target taken by another
##      robot while it still drives there (stolen);
##   D4 a send with free cleaners and reachable open zone tiles sends nobody (refused).
## Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o155/dispatch_fuzz.gd -gexit
## Env: O155_SEEDS (120), O155_CREW (base|o041).

const Fuzz := preload("res://tools/opus/o155/order_fuzz.gd")


class Dispatch extends "res://tools/opus/o155/order_fuzz.gd":
	var other := -1
	var sends := 0
	var sent := 0
	var refused := 0
	var watch := {}  # unit name -> {cell, t}
	var outcome := {"worked": 0, "target_done": 0, "same_zone": 0, "diverted": 0, "stolen": 0, "count_cut": 0, "reload_repick": 0, "moved": 0}
	var diverted_lines: Array[String] = []
	var dup_s := 0.0
	var over_s := 0.0
	var over_max_run := 0.0
	var _over_run := 0.0
	var away: Array[String] = []
	var count_now := 0
	var count_t := -1.0
	var reload_t := -1.0
	var sent_t := {}
	var over_lines: Array[String] = []
	var over_by := {}
	var fix := OS.has_environment("O155_FIX")

	func _dirty_in(z: Dictionary) -> int:
		var n := 0
		for c: int in z:
			if crew.cells.is_dirty(c):
				n += 1
		return n

	func _apply(op: Dictionary) -> void:
		if trace_every > 0.0:
			print("[o155op] t=%.2f %s" % [t, str(op["kind"])])
		var r := RandomNumberGenerator.new()
		r.seed = int(op["r"])
		match str(op["kind"]):
			"send":
				_send(r.randi_range(1, 3))
			"count":
				count_now = [0, 1, 1, 2, 2, 3][r.randi_range(0, 5)]
				crew.set_zone_count("clean", count_now, HUB)
				count_t = t
			"hire":
				var ring := grid.cells_around(HUB, 1)
				crew.spawn(["scoopie", "multibot"][r.randi_range(0, 1)], r.randi_range(0, 3), ring[r.randi_range(0, ring.size() - 1)], HUB, "", "clean")
			"away":
				var cl: Array[Dictionary] = []
				for u: Dictionary in crew.units:
					if u.role == "clean" and int(u.hub) == HUB:
						cl.append(u)
				if cl.size() > 1:
					var u: Dictionary = cl[r.randi_range(0, cl.size() - 1)]
					crew.transfer(u, other)
					away.append(str(u.name))
			"back":
				for u: Dictionary in crew.units:
					if int(u.hub) == other:
						crew.transfer(u, HUB)
						away.erase(str(u.name))
						break
			_:
				if str(op["kind"]) == "reload":
					reload_t = t
				super._apply(op)

	## SphereCommand.send_to_selection("clean") for HUB, as the Command panel does it.
	func _send(_n: int) -> void:
		sends += 1
		var area := crew.zone_for("clean", HUB)
		if area.is_empty():
			return
		var workers := crew.hub_robots(HUB)
		var limit := crew.zone_count("clean", HUB)
		var already := 0
		for u: Dictionary in workers:
			if u.role == "clean" and (area.has(int(u.job)) or (fix and limit > 0 and crew.is_called(u))):
				already += 1
		var available := workers.size() if limit == 0 else maxi(0, limit - already)
		var n := 0
		for i in available:
			var w := _send_closest(HUB, workers, area)
			if w.is_empty():
				break
			n += 1
			watch[str(w.name)] = {"cell": int(w.job), "t": t}
			sent_t[str(w.name)] = t
		sent += n
		if n == 0 and already == 0 and _could_send(workers, area):
			refused += 1

	func _send_closest(hub: int, workers: Array[Dictionary], area: Dictionary) -> Dictionary:
		var best: Dictionary = {}
		var target := -1
		var distance := SphereCrew.NO_ZONE_ROUTE_M
		var survey := crew._survey_for(hub)
		for u: Dictionary in workers:
			if is_same(u, crew.rescue) or u.role != "clean" or u.mode not in ["go", "work", "idle"]:
				continue
			if area.has(int(u.job)):
				continue
			var here := crew.unit_cell(u)
			for cell: int in area:
				if crew._claimed.has(cell) or not crew.wants("clean", cell):
					continue
				if grid.distance_m(here, cell) >= distance:
					continue
				if not crew._local_cell(hub, cell, crew.region_m() + 60.0, survey):
					continue
				if not crew.can_haul(hub, cell):
					continue
				var d := crew.zone_dist_m(u, {cell: true})
				if d < distance:
					distance = d
					best = u
					target = cell
		if not best.is_empty():
			crew.order(best, target)
			if int(best.job) != target:
				return {}
		return best

	func _could_send(workers: Array[Dictionary], area: Dictionary) -> bool:
		var free := false
		for u: Dictionary in workers:
			if u.role == "clean" and u.mode in ["go", "work", "idle"] and not area.has(int(u.job)):
				free = true
		if not free:
			return false
		for c: int in area:
			if not crew._claimed.has(c) and crew.wants("clean", c):
				return true
		return false

	var trace_every := 0.0
	var _next_trace := 0.0

	func tick() -> void:
		super.tick()
		if trace_every > 0.0 and t >= _next_trace:
			_next_trace = t + trace_every
			var zz := crew.zone_for("clean", HUB)
			var bits: Array[String] = []
			for u: Dictionary in crew.units:
				if u.role == "clean" and int(u.hub) == HUB:
					var j := int(u.job)
					bits.append("%s %s job %d%s junk %.2f called %s %s" % [u.name, u.mode, j, " (zone)" if zz.has(j) else "", crew.cells.junk[j] if j >= 0 else -1.0, str(crew.is_called(u)), "stay" if u.has("stay_at") else ("sweep" if u.has("sweep_near") else "-")])
			print("[o155trace] t=%.0f zone %d dirty %d count %d | %s" % [t, zz.size(), _dirty_in(zz), crew.zone_count("clean", HUB), " ; ".join(bits)])
		var zone := crew.zone_for("clean", HUB)
		var jobs := {}
		var on_zone := 0
		var dup := false
		for u: Dictionary in crew.units:
			if u.role != "clean":
				continue
			var j := int(u.job)
			if j >= 0:
				if jobs.has(j):
					dup = true
					_fault("D1 %s and %s both hold job %d" % [jobs[j], u.name, j])
				jobs[j] = str(u.name)
				if int(u.hub) == HUB and zone.has(j):
					on_zone += 1
		if dup:
			dup_s += STEP_S
		var limit := crew.zone_count("clean", HUB)
		if limit > 0 and on_zone > limit:
			var cls := "other"
			for u: Dictionary in crew.units:
				if u.role == "clean" and int(u.hub) == HUB and zone.has(int(u.job)) and not crew.is_called(u):
					if float(sent_t.get(str(u.name), -1000.0)) > t - 300.0:
						cls = "command"
					elif u.has("stay_at") or u.has("sweep_near"):
						if cls != "command":
							cls = "beside"
			over_by[cls] = float(over_by.get(cls, 0.0)) + STEP_S
			if _over_run == 0.0 and over_lines.size() < 3:
				var who: Array[String] = []
				for u: Dictionary in crew.units:
					if u.role == "clean" and int(u.hub) == HUB and zone.has(int(u.job)):
						who.append("%s(%s,%s,called=%s,sent=%s,%s)" % [u.name, u.mode, u.type, str(crew.is_called(u)), str(sent_t.get(str(u.name), -1.0)), "stay" if u.has("stay_at") else ("sweep" if u.has("sweep_near") else "-")])
				var free_other := 0
				for c: int in grid.cells_around(HUB, RINGS):
					if not zone.has(c) and crew.cells.is_dirty(c) and not crew._claimed.has(c):
						free_other += 1
				over_lines.append("t=%.1f limit %d on %d (count set %.1f, zone %d tiles, dirty %d, free work outside %d): %s" % [t, limit, on_zone, count_t, zone.size(), _dirty_in(zone), free_other, ", ".join(who)])
			over_s += STEP_S
			_over_run += STEP_S
			over_max_run = maxf(over_max_run, _over_run)
		else:
			_over_run = 0.0
		for name: String in watch.keys():
			var w: Dictionary = watch[name]
			var c := int(w["cell"])
			var u: Dictionary = {}
			for v: Dictionary in crew.units:
				if str(v.name) == name:
					u = v
			if u.is_empty():
				watch.erase(name)
				continue
			if int(u.hub) != HUB:
				outcome["moved"] += 1
				watch.erase(name)
				continue
			if int(u.job) == c:
				if str(u.mode) == "work":
					outcome["worked"] += 1
					watch.erase(name)
				elif crew._claimed.has(c) and str(crew._claimed[c]) != name:
					outcome["stolen"] += 1
					_fault("D3 %s drives to %d but %s holds the claim" % [name, c, crew._claimed[c]])
					watch.erase(name)
				continue
			# The robot no longer has its target.
			if not crew.cells.is_dirty(c) or not zone.has(c):
				outcome["target_done"] += 1
			elif zone.has(int(u.job)):
				outcome["same_zone"] += 1
			elif (limit > 0 and on_zone >= limit) or t - count_t <= 1.0:
				outcome["count_cut"] += 1
			elif t - reload_t <= 1.0:
				outcome["reload_repick"] += 1
			else:
				outcome["diverted"] += 1
				if diverted_lines.size() < 4:
					diverted_lines.append("t=%.1f %s sent to %d at %.1f now job %d mode %s idle '%s'" % [t, name, c, float(w["t"]), int(u.job), str(u.mode), str(u.get("idle", ""))])
			watch.erase(name)


func _one(g: SphereGrid, s: int, crew_kind: String) -> Dictionary:
	var f := Dispatch.new()
	if OS.has_environment("O155_TRACE"):
		f.trace_every = float(OS.get_environment("O155_TRACE"))
	var r := RandomNumberGenerator.new()
	r.seed = s * 7717 + 155
	var team: Array = []
	for i: int in r.randi_range(2, 5):
		team.append([["scoopie", "scoopie", "multibot"][r.randi_range(0, 2)], r.randi_range(0, 3)])
	var crew := f.build(g, s * 31 + 155, team, r.randi_range(0, 1), [0, 1, 2, 3][r.randi_range(0, 3)], false, crew_kind)
	add_child(crew)
	f.other = g.cell_at(-g.centers[Fuzz.HUB])
	crew.hubs = PackedInt32Array([Fuzz.HUB, f.other])
	f.count_now = crew.zone_count("clean", Fuzz.HUB)
	f.plan(r.randi_range(10, 24), 900.0, {"disjoint": 3, "touching": 2, "overlap": 1, "erase": 1, "lumi": 1, "reload": 1})
	for i: int in r.randi_range(12, 30):
		var kind: String = ["send", "send", "send", "count", "count", "hire", "away", "back"][r.randi_range(0, 7)]
		f.ops.append({"t": r.randf_range(0.0, 900.0), "kind": kind, "size": 0, "r": r.randi()})
	# A send right after a paint: the same tick as the zone's own dispatch.
	for i: int in f.ops.size():
		if str(f.ops[i]["kind"]) in ["disjoint", "touching", "overlap"] and r.randf() < 0.5:
			f.ops.append({"t": float(f.ops[i]["t"]) + [0.0, 0.25, 1.0][r.randi_range(0, 2)], "kind": "send", "size": 0, "r": r.randi()})
	f.ops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	f.run(10800.0)
	var end_lines: Array[String] = []
	if not f.painted.is_empty():
		var zone := crew.zone_for("clean", Fuzz.HUB)
		end_lines.append("count %d zone %d away %s" % [crew.zone_count("clean", Fuzz.HUB), zone.size(), str(f.away)])
		for u: Dictionary in crew.units:
			end_lines.append("%s %s hub %d mode %s job %d called %s idle '%s' keys %s" % [u.name, u.role, int(u.hub), u.mode, int(u.job), str(crew.is_called(u)), str(u.get("idle", "")), str(u.keys().filter(func(k: String) -> bool: return k in ["stay_at", "sweep_near", "return_to_orders", "last_local"]))])
		for line: String in end_lines:
			print("[o155end] seed %d %s" % [s, line])
	var out := {"faults": f.faults.duplicate(), "outcome": f.outcome.duplicate(), "sends": f.sends, "sent": f.sent, "refused": f.refused,
		"over_s": f.over_s, "over_max": f.over_max_run, "dup_s": f.dup_s, "orphans": f.orphans, "diverted": f.diverted_lines.duplicate(), "over_lines": f.over_lines.duplicate(), "over_by": f.over_by.duplicate(), "t": f.t}
	crew.free()
	return out


func measure(seeds: int, crew_kind: String, report: bool) -> Dictionary:
	var g := Fuzz.new_grid()
	var tot := {"runs": 0, "faulty": 0, "sends": 0, "sent": 0, "refused": 0, "over_s": 0.0, "over_max": 0.0, "over_runs": 0, "orphans": 0, "lines": [], "diverted": [], "over": []}
	var outc := {}
	var overc := {}
	var classes := {}
	for s: int in range(1, seeds + 1):
		if OS.has_environment("O155_ONLY") and s != int(OS.get_environment("O155_ONLY")):
			continue
		var o := _one(g, s, crew_kind)
		tot["runs"] += 1
		for k: String in ["sends", "sent", "refused", "orphans"]:
			tot[k] += int(o[k])
		tot["over_s"] += float(o["over_s"])
		tot["over_max"] = maxf(float(tot["over_max"]), float(o["over_max"]))
		if float(o["over_s"]) > 0.0:
			tot["over_runs"] += 1
		for k: String in o["over_by"]:
			overc[k] = float(overc.get(k, 0.0)) + float(o["over_by"][k])
		for k: String in o["outcome"]:
			outc[k] = int(outc.get(k, 0)) + int(o["outcome"][k])
		for d: String in o["over_lines"]:
			if (tot["over"] as Array).size() < 10:
				(tot["over"] as Array).append("seed %d %s" % [s, d])
		for d: String in o["diverted"]:
			if (tot["diverted"] as Array).size() < 8:
				(tot["diverted"] as Array).append("seed %d %s" % [s, d])
		if not (o["faults"] as Array).is_empty():
			tot["faulty"] += 1
			for line: String in o["faults"]:
				var cls := line.split(" ")[1] if line.split(" ").size() > 1 else line
				classes[cls] = int(classes.get(cls, 0)) + 1
			if (tot["lines"] as Array).size() < 10:
				(tot["lines"] as Array).append("seed %d: %s" % [s, " | ".join((o["faults"] as Array).slice(0, 3))])
	tot["outcome"] = outc
	tot["over_by"] = overc
	tot["classes"] = classes
	if report:
		print("[o155] %s runs %d faulty %d sends %d sent %d refused %d orphans %d over-count runs %d (%.0f s total, longest %.1f s)" % [crew_kind, tot["runs"], tot["faulty"], tot["sends"], tot["sent"], tot["refused"], tot["orphans"], tot["over_runs"], tot["over_s"], tot["over_max"]])
		print("[o155] %s%s outcomes %s fault classes %s over-count seconds by cause %s" % [crew_kind, " fix" if OS.has_environment("O155_FIX") else "", str(outc), str(classes), str(overc)])
		for line: String in tot["lines"]:
			print("[o155fault] " + line)
		for line: String in tot["diverted"]:
			print("[o155div] " + line)
		for line: String in tot["over"]:
			print("[o155over] " + line)
	return tot


func test_dispatch() -> void:
	var kind := OS.get_environment("O155_CREW") if OS.has_environment("O155_CREW") else "base"
	measure(int(OS.get_environment("O155_SEEDS")) if OS.has_environment("O155_SEEDS") else 120, kind, true)
	pass_test("measured")
