extends RefCounted
## [claude Q18] The steps of tools/claude/q18_probe.gd (a -s script cannot name autoloads).

const SETTLE_S: float = 2.5
const FAR_M: float = 150.0  # a site light farther than this from its site is not lighting the site  # street power attaches a few frames after a build and flickers on

var t: SceneTree
var sm: SiteManager
var flags: Array[String] = []


## Every light under root that gives light now: visible in the tree and with energy.
static func lit(root: Node) -> Array:
	var out: Array = []
	var all := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Light3D and not (n is DirectionalLight3D):
			all += 1
			var l: Light3D = n
			if l.is_visible_in_tree() and l.light_energy > 0.01:
				var r: float = 0.0
				if l is OmniLight3D:
					r = (l as OmniLight3D).omni_range
				elif l is SpotLight3D:
					r = (l as SpotLight3D).spot_range
				out.append({"node": l, "pos": l.global_position, "range": r, "energy": l.light_energy})
	return [out, all]


func _find_so() -> SliceOrbit:
	var stack: Array[Node] = [t.root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is SliceOrbit:
			return n
		stack.append_array(n.get_children())
	return null


func _await_built(p: SitePrefab) -> void:
	for k: int in 3000:
		if not is_instance_valid(p) or (p.is_built and p.content != null):
			break
		await t.process_frame
	await t.create_timer(SETTLE_S).timeout


func _name(i: int) -> String:
	var n: String = str(HubPlan.entry(sm.planet_id, i).get("name", "")) if HubPlan.has_plan(sm.planet_id) else ""
	return "%d %s" % [i, n if n != "" else str(sm.sites[i].get("id", "?"))]


func _origin(i: int) -> Vector3:
	# The site's transform is in the globe's frame; lights report world positions.
	var xf: Transform3D = sm.sites[i]["transform"]
	return (sm.globe.global_transform * xf).origin if sm.globe else xf.origin


## One site's lit lights: a line, and a flag when it is unpowered (level < 3, restoration < 0.5).
func _report(i: int, phase: String, p: SitePrefab) -> int:
	var res: Array = lit(p.content if p and p.content else p)
	var on: Array = res[0]
	for d: Dictionary in on:
		# The local transforms down from the prefab (a light's global_transform read stale here).
		var lt := Transform3D()
		var nn2: Node = d["node"]
		while nn2 and nn2 != p and nn2 is Node3D:
			lt = (nn2 as Node3D).transform * lt
			nn2 = nn2.get_parent()
		d["local"] = lt.origin
		d["pos"] = p.global_transform * lt.origin if p else d["pos"]
	var reach := 0.0
	var far_n := ""
	var centre: Vector3 = p.global_position if p and p.is_inside_tree() else _origin(i)
	for d: Dictionary in on:
		var rr: float = (d["pos"] as Vector3).distance_to(centre) + float(d["range"])
		if rr > reach:
			reach = rr
			far_n = "%s at %.0f m, range %.1f, %s" % [str((d["node"] as Node).name), (d["pos"] as Vector3).distance_to(centre), float(d["range"]), str(p.get_path_to(d["node"]))]
	var lvl: int = sm.levels[i]
	var rest: float = p.restoration if p else 0.0
	var unpowered: bool = lvl < 3 and rest < 0.5
	var names: Array[String] = []
	for d: Dictionary in on.slice(0, 6):
		names.append("%s(r %.0f)" % [(d["node"] as Node).name, float(d["range"])])
	print("[q18] %s hub %s: level %d, restoration %.2f, lit %d of %d lights, farthest reach %.1f m from the site centre%s%s" % [
		phase, _name(i), lvl, rest, on.size(), int(res[1]), reach, (" (" + far_n + ")") if far_n != "" else "",
		(": " + ", ".join(names)) if not names.is_empty() else ""])
	var stray := 0
	for d: Dictionary in on:
		if (d["pos"] as Vector3).distance_to(centre) > FAR_M:
			stray += 1
	if stray > 0:
		flags.append("%s hub %s: %d of %d lit lights stand over %.0f m from the site (%s)" % [phase, _name(i), stray, on.size(), FAR_M, far_n])
	if unpowered and on.size() > 0 and i != 0:
		flags.append("%s hub %s: %d lights lit while unpowered (level %d, restoration %.2f)" % [phase, _name(i), on.size(), lvl, rest])
	return on.size()


func _nearest(j: int, hubs: Array[int]) -> int:
	var best := -1
	var bd := INF
	for k: int in hubs:
		if k == j or k == 0:
			continue
		var d: float = _origin(j).distance_to(_origin(k))
		if d < bd:
			bd = d
			best = k
	return best


func _free(i: int) -> void:
	if i != 0:
		sm.free_hub(i)
		await t.process_frame


func run(tree: SceneTree) -> void:
	t = tree
	var so: SliceOrbit = null
	for k: int in 600:
		so = _find_so()
		if so != null and so.w != null and not bool(so.w.get("building")) and so.sites != null and so.globe != null and so.globe.site_manager != null:
			break
		await t.create_timer(0.5).timeout
	if so == null or so.globe == null or so.globe.site_manager == null:
		print("[q18] FAIL the world never came up")
		t.quit(1)
		return
	await t.create_timer(3.0).timeout
	sm = so.globe.site_manager
	sm.set_process(false)  # no streaming while probing: it frees far hubs under us
	var reload: bool = DevHooks.has("q18-reload")
	var hubs: Array[int] = []
	var only: String = DevHooks.get_s("q18-hubs", "")
	for i: int in sm.sites.size():
		if str(sm.sites[i].get("kind", "hub")) != "hub":
			continue
		if only == "" or str(i) in only.split(","):
			hubs.append(i)
	print("[q18] planet %s, %s, %d hubs: %s" % [sm.planet_id, "after reload" if reload else "new game", hubs.size(), str(hubs)])
	if reload:
		for i: int in hubs:
			var p: SitePrefab = sm.build_hub(i, not DevHooks.has("q18-async"))
			await _await_built(p)
			_report(i, "reload", p)
			await _free(i)
	else:
		# 1. Brand-new: every site as a new game builds it.
		for i: int in hubs:
			var p: SitePrefab = sm.build_hub(i, not DevHooks.has("q18-async"))
			await _await_built(p)
			_report(i, "new", p)
			await _free(i)
		# 2. After a nearby restoration: restore each site's nearest neighbour, then look again.
		for j: int in hubs:
			if j == 0:
				continue
			var k: int = _nearest(j, hubs)
			if k < 0:
				continue
			var pj: SitePrefab = sm.build_hub(j, true)
			var pk: SitePrefab = sm.build_hub(k, true)
			await _await_built(pj)
			await _await_built(pk)
			var keep: Array = [sm.levels[k], pk.stage, pk.restoration]
			sm.set_level(k, 5)
			pk.set_state(5, 1.0)
			await _await_built(pk)
			print("[q18] nearby: hub %s restored, %.0f m from hub %s" % [_name(k), _origin(j).distance_to(_origin(k)), _name(j)])
			_report(k, "restored", pk)
			_report(j, "nearby", pj)
			sm.set_level(k, int(keep[0]))
			pk.set_state(int(keep[1]), float(keep[2]))
			await _await_built(pk)
			await _free(j)
			await _free(k)
		# 3. Save with one site restored (its level; restoration follows its region on load), for the reload run.
		var r: int = -1
		for i: int in hubs:
			if i != 0:
				r = i
				break
		if r >= 0:
			sm.set_level(r, 5)
			var pr: SitePrefab = sm.build_hub(r, not DevHooks.has("q18-async"))
			await _await_built(pr)
			_report(r, "saved", pr)
			await _free(r)
		var ok: bool = SaveManager.save_game()
		print("[q18] saved (hub %d at level 5): %s" % [r, str(ok)])
	for f: String in flags:
		print("[q18] FLAG %s" % f)
	print("[q18] %s (%d flagged)" % ["PASS" if flags.is_empty() else "FAIL", flags.size()])
	t.quit(0 if flags.is_empty() else 1)
