extends RefCounted
## [todo-qa] GF-026 check: the ship never flies through buildings and never flies backwards.
## Flies the real hop (no --hop-skip) between every pair of neighbouring bases on one planet,
## 0 -> 1 -> 2 ... -> last -> 0, and reads HubHop's own flight samples: the least clearance over
## what stands under the ship away from the pads (clear_min, must stay above 0) and the least
## nose-along-path heading once it has turned (nose_dot_min, 1 = nose first, must stay > 0.9).
## godot --headless --path . -- --fresh --orbit --no-intro --orbit-planet=rime --hop-audit --save-dir=hop_rime
## ([hopaudit] lines; exit 1 when any leg fails or is refused.) --hop-audit=3,7 flies only those legs' ends.

const TAG := "[hopaudit]"


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await WalkPlanets._ready(so)
	await WalkTravel._wait(tree, 3.0)
	var os_: OrbitSites = so.sites
	var hop: HubHop = os_.hop
	var n: int = os_.sm.sites.size()
	var order: Array[int] = []
	var arg: String = str(DevHooks.args.get("hop-audit", "1"))
	if arg.contains(","):
		for s: String in arg.split(","):
			order.append(clampi(int(s), 0, n - 1))
	else:
		for i: int in range(1, n):
			order.append(i)
		order.append(0)
	var fails: int = 0
	var worst_clear: float = INF
	var worst_nose: float = 1.0
	for to_i: int in order:
		var from_i: int = os_.sm.nearest
		if to_i == from_i:
			continue
		var ok: bool = await os_.hop_to(to_i)
		for f: int in 600:  # the landing settles Lumi and the camera
			if not hop.flying:
				break
			await tree.process_frame
		var clear: float = hop.clear_min
		var nose: float = hop.nose_dot_min
		var good: bool = ok and not hop._skipped and (is_inf(clear) or clear > 0.0) and nose > 0.9
		if not good:
			fails += 1
		if not is_inf(clear):
			worst_clear = minf(worst_clear, clear)
		worst_nose = minf(worst_nose, nose)
		print("%s %s %d -> %d %s: clearance %s, heading %.3f%s" % [TAG, os_.sm.planet_id, from_i, to_i,
			"ok" if good else "FAIL", "n/a" if is_inf(clear) else "%.1f m" % clear, nose,
			" (diversion)" if hop._divert else ""])
		await WalkTravel._wait(tree, 2.0)
	print("%s RESULT %s legs=%d fail=%d least_clearance=%.1f least_heading=%.3f" % [TAG, os_.sm.planet_id,
		order.size(), fails, worst_clear, worst_nose])
	tree.quit(1 if fails > 0 else 0)
