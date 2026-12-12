extends RefCounted
## [claude Q16] The steps of tools/claude/q16_probe.gd (a -s script cannot name autoloads).

const STATES: Array = [["broken", 1, 0.0], ["repairing", 3, 0.5], ["restored", 5, 1.0]]

var t: SceneTree


static func count(root: Node) -> Dictionary:
	var c: Dictionary = {"meshes": 0, "surfaces": 0, "multimesh": 0, "mm_instances": 0, "lights": 0, "particles": 0, "materials": 0, "shadow_casters": 0}
	var mats: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is GeometryInstance3D and not (n as GeometryInstance3D).is_visible_in_tree():
			continue
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi: MeshInstance3D = n
			c["meshes"] += 1
			var sc: int = mi.mesh.get_surface_count()
			c["surfaces"] += sc
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				c["shadow_casters"] += 1
			for s: int in sc:
				var m: Material = mi.material_override
				if m == null:
					m = mi.get_surface_override_material(s)
				if m == null:
					m = mi.mesh.surface_get_material(s)
				if m != null:
					mats[m.get_instance_id()] = true
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			c["multimesh"] += 1
			var vis: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			c["mm_instances"] += vis
			if mm.mesh != null and vis > 0:
				c["surfaces"] += mm.mesh.get_surface_count()
				for s: int in mm.mesh.get_surface_count():
					var m2: Material = (n as MultiMeshInstance3D).material_override
					if m2 == null:
						m2 = mm.mesh.surface_get_material(s)
					if m2 != null:
						mats[m2.get_instance_id()] = true
		elif n is Light3D and (n as Light3D).is_visible_in_tree():
			c["lights"] += 1
		elif (n is GPUParticles3D or n is CPUParticles3D) and (n as Node3D).is_visible_in_tree():
			c["particles"] += 1
	c["materials"] = mats.size()
	return c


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
			return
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
		print("[q16] FAIL the world never came up")
		t.quit(1)
		return
	await t.create_timer(3.0).timeout
	var sm: SiteManager = so.globe.site_manager
	sm.set_process(false)  # no streaming while probing: it frees far hubs (FREE_R) under us
	var hubs: Array[int] = []
	var only: String = DevHooks.get_s("q16-hubs", "")
	for i: int in sm.sites.size():
		if str(sm.sites[i].get("kind", "hub")) != "hub":
			continue
		if only == "" or str(i) in only.split(","):
			hubs.append(i)
	print("[q16] planet %s, %d hub sites: %s" % [sm.planet_id, hubs.size(), str(hubs)])
	var rows: Array = []
	for i: int in hubs:
		var p: SitePrefab = sm.build_hub(i, true)
		await _await_built(p)
		var keep: Array = [p.stage, p.restoration]
		for st: Array in STATES:
			var t0: int = Time.get_ticks_msec()
			p.set_state(int(st[1]), float(st[2]))
			await _await_built(p)
			for f: int in 3:
				await t.process_frame
			var c: Dictionary = count(p.content)
			var ms: int = Time.get_ticks_msec() - t0
			var id: String = "%s/%s" % [str(sm.sites[i].get("id", "?")), str(sm.sites[i].get("name", HubPlan.entry(sm.planet_id, i).get("name", "") if HubPlan.has_plan(sm.planet_id) else ""))]
			rows.append({"hub": i, "id": id, "state": st[0], "c": c, "ms": ms})
			print("[q16] hub %d %s %s: surfaces %d, meshes %d, multimeshes %d (%d instances), materials %d, shadow casters %d, lights %d, particles %d, re-dress %d ms" % [
				i, id, st[0], c["surfaces"], c["meshes"], c["multimesh"], c["mm_instances"], c["materials"], c["shadow_casters"], c["lights"], c["particles"], ms])
		p.set_state(int(keep[0]), float(keep[1]))
		await _await_built(p)
		if i != 0:
			sm.free_hub(i)
			await t.process_frame
	# Outliers: the largest of each count, and the biggest jump from broken to restored.
	for key: String in ["surfaces", "materials", "lights", "particles", "mm_instances"]:
		var best: Dictionary = {}
		for r: Dictionary in rows:
			if best.is_empty() or int(r["c"][key]) > int(best["c"][key]):
				best = r
		if not best.is_empty():
			print("[q16] most %s: hub %d %s %s (%d)" % [key, best["hub"], best["id"], best["state"], best["c"][key]])
	for i: int in hubs:
		var a: Dictionary = {}
		var b: Dictionary = {}
		for r: Dictionary in rows:
			if int(r["hub"]) == i and r["state"] == "broken":
				a = r
			if int(r["hub"]) == i and r["state"] == "restored":
				b = r
		if not a.is_empty() and not b.is_empty():
			print("[q16] hub %d %s broken -> restored: surfaces %+d, materials %+d, lights %+d, particles %+d" % [i, a["id"],
				int(b["c"]["surfaces"]) - int(a["c"]["surfaces"]), int(b["c"]["materials"]) - int(a["c"]["materials"]),
				int(b["c"]["lights"]) - int(a["c"]["lights"]), int(b["c"]["particles"]) - int(a["c"]["particles"])])
	print("[q16] DONE")
	t.quit(0)
