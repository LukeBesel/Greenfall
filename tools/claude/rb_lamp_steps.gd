extends RefCounted
## Steps for rb_lamp_probe.gd. Prints [rblamp] lines: the lamp's energy and visibility at noon and
## at midnight (SkyDirector time set and frozen as q12_steps._time does), OrbitDay's process flag,
## SkyDirector.night_dark and grade keys, and WorldLookView's own look.

const TAG := "[rblamp]"
var tree: SceneTree
var so: Node
var w: Node


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for k: int in 900:
		so = _find_so(tree.root)
		if so != null and so.get("w") != null:
			break
		await tree.create_timer(0.5).timeout
	if so == null:
		print("%s FAIL no SliceOrbit" % TAG)
		tree.quit(2)
		return
	w = so.w
	for k: int in 900:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active() and not Loader.active:
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	if tree.paused:
		print("%s tree paused (arrival document?): unpausing" % TAG)
		tree.paused = false
	var day: Node = so.get("day")
	var sky: SkyDirector = w.get("sky_director") as SkyDirector
	print("%s planet %s glim_found %s lamp %s day_process %s" % [TAG, SkyDirector.current_planet_id(), str(Glim.is_found()), str(day.get("lamp") != null), str(day.is_processing())])
	print("%s sky night_dark %.2f grade_keys %d" % [TAG, sky.night_dark if sky else -1.0, sky.grade.size() if sky else -1])
	var wlv: Node = (w as Node).get_node_or_null("WorldLookView")
	if wlv:
		var look: Dictionary = wlv.get("look")
		print("%s WorldLookView look night_dark %s grade_keys %d" % [TAG, str(look.get("night_dark", "-")), (look.get("grade", {}) as Dictionary).size()])
	else:
		print("%s no WorldLookView" % TAG)
	for t: float in [0.5, 0.0, 0.5]:
		sky.time_of_day = t
		sky.spin = SkyDirector.spin_for_local_time(t, (w.get("patch") as Node3D).global_position)
		sky.frozen = true
		await tree.create_timer(3.0).timeout
		var lamp: OmniLight3D = day.get("lamp")
		var env: Environment = (w as Node3D).get_world_3d().environment
		print("%s time %.2f daylight %s lamp_e %s lamp_visible %s exp %.2f amb %.2f" % [TAG, t, str(sky.get("daylight")), ("%.2f" % lamp.light_energy) if lamp else "-", str(lamp.is_visible_in_tree()) if lamp else "-", env.tonemap_exposure if env else -1.0, env.ambient_light_energy if env else -1.0])
	print("%s done" % TAG)
	tree.quit(0)


func _find_so(n: Node) -> Node:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: Node = _find_so(c)
		if r:
			return r
	return null
