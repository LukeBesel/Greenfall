class_name BaseShots
extends RefCounted
## [art-bases] Dev: --base-shots=PREFIX (a rendered run): the start yard at each build stage from
## the play camera, in one run. Stages: 0 landing (pod, broken bench, bin and scale), 1 bench fixed,
## 2 Shack + generator + lamps, 3 Bot Bay + Locker, 4 signal tower, 5 shuttle on the pad. Each stage
## saves its views at the times in --base-shots-times (default day; "day,dusk,night").
##   --base-shots-stages=0,5   which stages (default all)
##   --base-shots-buy              instead of stages: buys each machine for real and looks at it
##   --base-shots-start=S      wall seconds before the first frame (default 105)
##   --base-shots-views=wide,bench  only these views
##   --base-shots-also=nursery     more yard builds at stage 2 (the view "nursery" looks at the plot);
##                                 also scrubbers (all six), scope, fabricator, stations, each with its view
## Frames: PREFIX_s<stage>_<view>_<time>.png. tools/base_shots.sh runs it inside the render lock.

const TIMES: Dictionary = {"day": 0.5, "morning": 0.33, "dusk": 0.735, "night": 0.0}
## view -> [Lumi at (site-local m), looks at (site-local m), camera distance, pitch]
const VIEWS: Dictionary = {
	"first": [Vector3(2.8, 0, 7.4), Vector3(-8.0, 0, 4.2), 5.5, -0.22],  # a first frame with pod, bench and bin in it
	"wide": [Vector3(2.6, 0, 3.0), Vector3(-1.0, 0, -6.5), 8.5, -0.3],
	"south": [Vector3(-2.0, 0, -4.5), Vector3(1.0, 0, 9.8), 7.5, -0.26],
	"pod": [Vector3(2.4, 0, 6.2), Vector3(-0.6, 0, 9.8), 3.6, -0.14],
	"bench": [Vector3(-4.6, 0, 6.0), Vector3(-8.0, 0, 7.6), 3.0, -0.12],
	"bin": [Vector3(-4.6, 0, 1.6), Vector3(-8.0, 0, 0.2), 3.4, -0.14],
	"west": [Vector3(-1.5, 0, 4.0), Vector3(-8.0, 0, 4.4), 6.5, -0.2],
	"east": [Vector3(2.4, 0, 4.0), Vector3(8.4, 0, 4.2), 5.6, -0.18],
	"botbay": [Vector3(4.6, 0, 6.4), Vector3(8.0, 0, 7.6), 3.2, -0.1],
	"locker": [Vector3(5.6, 0, 4.8), Vector3(8.5, 0, 3.6), 2.8, -0.1],
	"tower": [Vector3(4.0, 0, -3.0), Vector3(9.4, 0, -7.5), 6.5, 0.02],
	"ship": [Vector3(4.4, 0, -2.4), Vector3(0.0, 0, -6.5), 5.0, -0.16],
	"nursery": [Vector3(-8.6, 0, -5.6), Vector3(-12.6, 0, -6.8), 5.0, -0.34],  # with --base-shots-also=nursery
	# with --base-shots-also=scrubbers,scope,fabricator,stations (dev: stood as built, not bought)
	"scrubbers": [Vector3(4.6, 0, -2.2), Vector3(8.8, 0, -3.3), 4.2, -0.2],
	"scope": [Vector3(3.4, 0, -3.4), Vector3(4.8, 0, -9.0), 5.5, -0.2],
	"fabricator": [Vector3(-3.6, 0, -4.4), Vector3(-6.0, 0, -9.6), 4.6, -0.2],
	"stations": [Vector3(10.6, 0, 1.5), Vector3(16.5, 0, 1.5), 7.0, -0.26],
	"shipwide": [Vector3(-5.0, 0, 3.0), Vector3(0.0, 0, -6.5), 9.5, -0.26],
}
const STAGE_VIEWS: Array = [
	["first", "wide", "south", "pod", "bench", "bin", "west"],
	["bench"],
	["wide", "bench", "west"],
	["east", "botbay", "locker", "south"],
	["tower", "wide"],
	["ship", "shipwide", "wide", "south", "west", "east", "tower"],
]


static func run_dev(so: Node) -> void:
	var tree: SceneTree = so.get_tree()
	var prefix: String = DevHooks.get_s("base-shots", "screenshots/bases/b")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(prefix.get_base_dir()))
	var times: PackedStringArray = DevHooks.get_s("base-shots-times", "day").split(",", false)
	var stages: PackedStringArray = DevHooks.get_s("base-shots-stages", "0,1,2,3,4,5").split(",", false)
	var only: PackedStringArray = DevHooks.get_s("base-shots-views", "").split(",", false)
	await DevHooks.wait_wall(DevHooks.get_f("base-shots-start", 105.0))
	while Loader.active:  # a cold shader cache: the loading screen can still be up
		await tree.process_frame
	await DevHooks.wait_wall_for(6.0)
	var w: Node = so.get("w")
	var os_: OrbitSites = OrbitSites.of(w)
	if DevHooks.has("base-shots-light-x"):  # test: every local light K times brighter (do the lamps reach the pad at all?)
		for l: Node in tree.root.find_children("*", "Light3D", true, false):
			if not (l is DirectionalLight3D):
				(l as Light3D).light_energy *= DevHooks.get_f("base-shots-light-x", 4.0)
	if DevHooks.has("base-shots-buy"):
		await _buy(so, w, os_, prefix)
		tree.quit()
		return
	var top: int = 0
	for s: String in stages:
		top = maxi(top, int(s))
	for st: int in top + 1:
		await _stage(w, os_, st)
		if not stages.has(str(st)):
			continue
		await DevHooks.wait_wall_for(4.0)  # YardSite polls the build state once a second
		for tm: String in times:
			_time(so, float(TIMES.get(tm, 0.5)))
			var views: Array = (STAGE_VIEWS[st] as Array).duplicate()
			if st == 2:  # --base-shots-also=nursery,radio: more yard builds at stage 2, each with its view if it has one
				for id: String in DevHooks.get_s("base-shots-also", "").split(",", false):
					if VIEWS.has(id):
						views.append(id)
			for v: String in views:
				if not only.is_empty() and not only.has(v):
					continue
				var d: Array = VIEWS[v]
				_stand(so, os_, d[0], d[1], float(d[2]), float(d[3]))
				await DevHooks.wait_wall_for(4.0)
				if DisplayServer.get_name() != "headless":
					await RenderingServer.frame_post_draw
				DevHooks.save_viewport("%s_s%d_%s_%s.png" % [prefix, st, v, tm])
				await tree.process_frame
				print("[base-shots] s%d %s %s" % [st, v, tm])
	if DevHooks.has("base-shots-lights"):  # how many local lights the frame asks for (Compatibility draws 32, 8 per mesh)
		var n_on: int = 0
		var near: Array = []
		var patch: Patch = w.get("patch")
		for l: Node in tree.root.find_children("*", "Light3D", true, false):
			if l is DirectionalLight3D or not (l as Light3D).is_visible_in_tree():
				continue
			n_on += 1
			var d: float = (l as Light3D).global_position.distance_to(patch.global_position)
			if d < 30.0:
				near.append("%s/%s e=%.1f d=%.0f" % [l.get_parent().name, l.name, (l as Light3D).light_energy, d])
		print("[base-shots] lights on: %d; within 30 m: %s" % [n_on, str(near)])
	if DevHooks.has("base-shots-glow"):  # what draws unlit or see-through near Lumi (who owns a glow in the frame)
		var lumi: Patch = w.get("patch")
		for n: Node in tree.root.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = n as MeshInstance3D
			if not m.is_visible_in_tree() or m.mesh == null or m.mesh.get_surface_count() == 0:
				continue
			if m.global_position.distance_to(lumi.global_position) > 45.0:
				continue
			var mat: Material = m.get_active_material(0)
			var why: String = ""
			if mat is BaseMaterial3D:
				var bm: BaseMaterial3D = mat as BaseMaterial3D
				if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
					why = "std %s" % str(bm.albedo_color)
			elif mat is ShaderMaterial and (mat as ShaderMaterial).shader:
				var code: String = (mat as ShaderMaterial).shader.code
				if code.contains("unshaded") or code.contains("blend_add"):
					why = "shader %s" % (mat as ShaderMaterial).shader.resource_path
			if why != "":
				print("[base-shots] glow %s size %s: %s" % [str(m.get_path()), str(m.get_aabb().size.snapped(Vector3.ONE * 0.1)), why])
	tree.quit()


static func _stage(w: Node, os_: OrbitSites, st: int) -> void:
	var camp: Camp = Camp.of(w)
	match st:
		1:
			if DevHooks.has("base-shots-fix") and camp:  # the fix as the game plays it: frames across the lamps' warm-up
				await _fix_frames(w, os_, camp)
			Camp.set_bench_ok(true)
			if camp:
				camp.call("_apply_bench", true, false)
		2:
			for id: String in ["shack", "generator", "lamps"] + Array(DevHooks.get_s("base-shots-also", "").split(",", false)):
				match id:
					"scrubbers":
						GameState.world["hub_scrubbers"] = 6
					"scope":
						GameState.world["telescope"] = {"built": true}
					"fabricator":
						BotFabricator.state(BotFabricator.planet_of(w))["built"] = true
					"stations":
						GameState.world["stations"] = {"conveyor": true, "recycler": true, "baler": {"pos": [0.0, 0.0]}}
					_:
						YardBuilds.mark_built(id)
						YardBuilds.events.built.emit(id)
		3:
			for id: String in ["bot_bay", "locker"]:
				YardBuilds.mark_built(id)
				YardBuilds.events.built.emit(id)
		4:
			var tw: Node = w.get_node_or_null("SignalTower")
			GameState.flags["signal_tower"] = maxi(1, int(DevHooks.get_f("base-shots-tower", 1.0)))
			if tw:
				tw.call("_build")
				tw.call("_show_built")
		5:
			YardBuilds.mark_built("shuttle")
			GameState.orbit["rocket_owned"] = true
			os_._sync_rocket()
	if not DevHooks.has("base-shots-reveal"):  # the build's reveal pillar, trail and name: not in these frames
		for r: Node in w.get_children():
			if r is MachineReveal:
				r.queue_free()


static func _time(so: Node, t: float) -> void:
	var sky: Variant = so.get("w").get("sky_director")
	var patch: Patch = so.get("w").get("patch")
	if sky is SkyDirector:
		(sky as SkyDirector).time_of_day = t
		(sky as SkyDirector).spin = (sky as SkyDirector).phase_for(t, patch.global_position)
		(sky as SkyDirector).frozen = true


static func _stand(so: Node, os_: OrbitSites, off: Vector3, look_at: Vector3, dist: float, pitch: float) -> void:
	var globe: OrbitPlanet = so.get("globe")
	var patch: Patch = so.get("w").get("patch")
	var cam: SphereCam = so.get("cam")
	var p: SitePrefab = os_.sm.prefab(0)
	var xf: Transform3D = p.global_transform
	var at: Vector3 = globe.terrain.ground((xf * off).normalized())
	var up: Vector3 = at.normalized()
	var look: Vector3 = xf * look_at - at
	look = (look - up * look.dot(up)).normalized()
	patch.place_on_sphere(at, look)
	cam.distance = dist
	cam.pitch = pitch
	cam.reset_frame(look)
	cam.snap()


## --base-shots-buy: every machine is paid for and built by the call its Build button makes, from a
## full purse at base level 5, then photographed where the game put it: PREFIX_buy_<id>.png.
static func _buy(so: Node, w: Node, os_: OrbitSites, prefix: String) -> void:
	Camp.set_bench_ok(true)
	var hub: Hub = w.get("hub") as Hub
	hub.level = 5
	GameState.world["hub_level"] = 5
	GameState.flags["fabricator_unlocked"] = true
	GameState.flags["research"] = {"done": ["conveyor", "auto_baler", "recycler", "observatory"]}
	for c: String in GameState.currencies:
		GameState.currencies[c] = BigNum.from_float(9.0e6)
	_time(so, float(TIMES["day"]))
	var st: Stations = Stations.of(w)
	var scope: Telescope = Telescope.of(w)
	var bought: Array = []  # [id, a node of it]
	for id: String in ["conveyor", "recycler", "auto_baler"]:
		var why: String = st.block_reason(id) if st else "no Stations here"
		var ok: bool = st != null and st.build(id)
		print("[base-shots] buy %s: %s" % [id, "ok" if ok else "FAILED (%s)" % why])
		if ok:
			bought.append([id, {"conveyor": st.conveyor, "recycler": st.recycler, "auto_baler": st.baler}[id]])
	var scope_why: String = scope.block_reason() if scope else "no Telescope here"
	var scope_ok: bool = scope != null and scope.build()
	print("[base-shots] buy telescope: %s" % ("ok" if scope_ok else "FAILED (%s)" % scope_why))
	if scope_ok:
		bought.append(["telescope", scope])
	var fab_why: String = BotFabricator.block_reason(w)
	var fab_ok: bool = BotFabricator.build(w)
	print("[base-shots] buy fabricator: %s" % ("ok" if fab_ok else "FAILED (%s)" % fab_why))
	if fab_ok:
		bought.append(["fabricator", w.get_meta("builder_table", null)])
	print("[base-shots] buy scrubber: %s" % ("ok" if hub.build_scrubber() and hub.build_scrubber() else "FAILED"))
	var yard: Node = so.get_tree().root.find_child("YardSite", true, false)
	await so.get_tree().create_timer(5.0).timeout  # game time: the build-ins, and YardSite's look at the state once a second
	if yard:
		bought.append(["scrubber", yard.get_node_or_null("Yard_scrubber0")])
	for r: Node in w.get_children():
		if r is MachineReveal:
			r.queue_free()
	var inv: Transform3D = os_.sm.prefab(0).global_transform.affine_inverse()
	for b: Array in bought:
		var n := b[1] as Node3D
		if n == null:
			print("[base-shots] shot %s: nothing stands" % b[0])
			continue
		var box := AABB()
		var any: bool = false
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var part: AABB = (inv * mi.global_transform) * mi.mesh.get_aabb()
			box = box.merge(part) if any else part
			any = true
		if not any:
			print("[base-shots] shot %s: nothing visible" % b[0])
			continue
		var mid: Vector3 = box.get_center() * Vector3(1, 0, 1)
		var from: Vector3 = (-mid).normalized() if mid.length() > 0.5 else Vector3.BACK
		_stand(so, os_, mid + from.rotated(Vector3.UP, 0.5) * (maxf(box.size.x, box.size.z) * 0.5 + 2.6), mid, 5.0, -0.24)
		await DevHooks.wait_wall_for(3.0)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			DevHooks.save_viewport("%s_buy_%s.png" % [prefix, b[0]])
		var plot := AABB(prefab_at(os_, "nursery") - Vector3(1.7, 0, 2.5), Vector3(3.4, 3.0, 5.0))  # 5.0 x 3.4 m, turned
		if box.intersects(plot):
			var both: AABB = box.intersection(plot)
			print("[base-shots] %s stands on the nursery's plot: %.1f x %.1f m" % [b[0], both.size.x, both.size.z])
		print("[base-shots] shot %s at %s size %s" % [b[0], str(mid.snapped(Vector3.ONE * 0.1)), str(box.size.snapped(Vector3.ONE * 0.1))])
		await so.get_tree().process_frame


static func prefab_at(os_: OrbitSites, anchor: String) -> Vector3:
	return os_.sm.prefab(0).anchor_local(anchor).origin


## --base-shots-fix[=view]: at night, from `view` (default west), the bench is fixed the way the game
## does it (Camp._apply_bench(true, true)) and every rendered frame of the next 2.2 game seconds is
## saved as PREFIX_fix_<ms>.png (ms of game time since the fix).
static func _fix_frames(w: Node, os_: OrbitSites, camp: Camp) -> void:
	var so: Node = os_.so
	var tree: SceneTree = so.get_tree()
	var prefix: String = DevHooks.get_s("base-shots", "screenshots/bases/b")
	var d: Array = VIEWS[DevHooks.get_s("base-shots-fix", "west") if VIEWS.has(DevHooks.get_s("base-shots-fix", "west")) else "west"]
	_time(so, float(TIMES["night"]))
	_stand(so, os_, d[0], d[1], float(d[2]), float(d[3]))
	await DevHooks.wait_wall_for(5.0)
	camp.call("_apply_bench", true, true)
	var t: float = 0.0
	while t < 2.2:
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_fix_%04d.png" % [prefix, int(t * 1000.0)])
		await tree.process_frame
		t += tree.root.get_process_delta_time()
	print("[base-shots] fix frames saved")
