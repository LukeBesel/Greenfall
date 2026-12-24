extends Node
## Dev: Tidewell's animals at several bases in one run (hooks.gd adds it for --tw-fauna).
##   --tw-fauna=PREFIX      pictures PREFIX_<n>.png ("" or headless: none)
##   --tw-fauna-stops="BASE:PLACE[:key=value,..];..."   PLACE: yard, shore, sea (open water by the shore)
##       tod=0.5  local time      clean=8  rings of land cleaned round Lumi   lvl=3  their level
##       wait=8   seconds there   n=1      which shore, the nearest is 0      cam=8 pitch=-0.3  the camera
##       turn=0   degrees off     burst=0  more pictures, half a second apart
##       out=60   metres from the shore (sea)      (--fauna-planet=0.5: the planet's clean share)
##       look=best  Lumi stands where the most animals are in the picture
##       look=ID  Lumi and the camera turn to the nearest one, near=6 metres from it
##       flags=a+b  story flags or stats set to 1 first      woken=8  that base is awake
##       drive=9  Lumi glides ahead at so many metres a second while it waits and takes its pictures
##       close=a+b  a camera of its own beside the nearest of each, PREFIX_<n>_<id>.png; m=6.6 metres off, off=0.6 its
##                angle from Lumi's side of it (radians), high=0.25 its height, fov=38, shots=1 step=4 pictures and the frames between
##       watch=ID   prints what the first of that kind out on the sea does, twice a second for the wait
## Prints the wet and dry hexes round each base (--tw-fauna-map) and who is there after each wait.

var world: Node
var _so: Node


func _ready() -> void:
	_run()


func _run() -> void:
	var tree: SceneTree = get_tree()
	while world == null or world.get("fauna") == null or Loader.busy():
		await DevHooks.wait_wall_for(1.0)
		_so = tree.root.find_children("*", "SliceOrbit", true, false).front()
		world = _so.get("w") if _so else null
	await DevHooks.wait_wall_for(DevHooks.get_f("tw-fauna-start", 4.0))
	var globe: Node = _so.get("globe")
	if DevHooks.has("tw-fauna-map"):
		_map(globe)
	if DevHooks.has("no-hud"):
		_hide(tree.root)
	var k: int = 0
	for stop: String in DevHooks.get_s("tw-fauna-stops", "").split(";", false):
		await _stop(stop, k)
		k += 1
	tree.quit()


func _hide(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
		else:
			_hide(c)


func _map(globe: Node) -> void:
	var f: SphereField = globe.get("field")
	var sea := FaunaSea.of(f)
	for s: Dictionary in globe.get("sites"):
		var row: Array = []
		for ring: int in [2, 3, 4, 6, 10]:
			var n: Array[int] = [0, 0, 0]
			for c: int in f.grid.cells_around(int(s["cell"]), ring):
				n[0 if not f.is_water(c) else (1 if sea.is_sea(c, f.is_water, f.grid.neighbors) else 2)] += 1
			row.append("%d rings: land %d sea %d lagoon %d" % [ring, n[0], n[1], n[2]])
		print("[tw-fauna] base %d: %s" % [int(s["index"]), "; ".join(row)])


func _stop(stop: String, k: int) -> void:
	var globe: Node = _so.get("globe")
	var f: SphereField = globe.get("field")
	var at: PackedStringArray = stop.split(":")
	var o: Dictionary = {}
	for kv: String in (at[2] if at.size() > 2 else "").split(",", false):
		o[kv.get_slice("=", 0)] = kv.get_slice("=", 1)
	for fl: String in str(o.get("flags", "")).split("+", false):
		GameState.flags[fl] = true
		GameState.stats[fl] = 1
	if o.has("woken"):
		HubPlan.state(int(o["woken"]))["woken"] = true
	var hub: int = int(at[0])
	var here: int = int(globe.get("sites")[hub]["cell"])
	var up: Vector3 = f.grid.centers[here]
	var ahead: Vector3 = -SphereGrid.frame(up).z
	if at[1] != "yard":
		var found: Array = []
		for c: int in f.grid.cells_around(here, 14):
			if f.is_water(c) or f.hex_hub[c] != 0:
				continue
			for j: int in f.grid.neighbors(c):
				if f.is_water(j):
					found.append([f.grid.distance_m(here, c), c, j])
					break
		found.sort()
		var e: Array = found[clampi(int(o.get("n", 0)) * 4, 0, found.size() - 1)]
		var land: Vector3 = f.grid.centers[e[1]]
		var wet: Vector3 = f.grid.centers[e[2]]
		ahead = (wet - land).slide(land).normalized()
		up = land.slerp(wet, 0.42)
		if at[1] == "sea":
			up = (land * f.grid.radius_m + ahead * float(o.get("out", 60))).normalized()
			ahead = -ahead
	ahead = ahead.slide(up).rotated(up, deg_to_rad(float(o.get("turn", 0)))).normalized()
	var patch: Patch = world.get("patch")
	patch.place_on_sphere(f.terrain.ground(up), ahead)
	var cam: SphereCam = _so.get("cam")
	cam.distance = float(o.get("cam", 7.0))
	cam.pitch = float(o.get("pitch", -0.3))
	cam.reset_frame(ahead)
	cam.snap()
	_sky(patch, float(o.get("tod", 0.5)))
	if o.has("clean"):
		LifeDev.clean_cells(_so, f.grid.cells_around(f.grid.cell_at(up), int(o["clean"])), int(o.get("lvl", 3)))
	var left: float = 60.0
	while left > 0.0 and world.get("fauna") == null:  # the base is still being built
		left -= 1.0
		await DevHooks.wait_wall_for(1.0)
	_drive = float(o.get("drive", 0.0))
	_patch = patch
	var sea0: Node = get_tree().get_first_node_in_group("sea_life")
	var until: int = Time.get_ticks_msec() + int(float(o.get("wait", 8.0)) * 1000.0)
	var tally: Array[int] = [0, 0, 0, 0]
	while Time.get_ticks_msec() < until:
		await DevHooks.wait_wall_for(0.5)
		if DevHooks.has("tw-fauna-shore") and sea0:
			for one: RefCounted in sea0.get("ones"):
				if one.get("id") == "dolphin" and float(one.get("fade")) > 0.3:
					tally[0] += 1
					tally[1] += 1 if one.get("what") == "leap" else 0
					if not sea0.call("_deep", one.get("up"), 0.8):
						tally[2] += 1
						tally[3] += 1 if float(one.get("h")) > -1.2 else 0
		if o.has("watch") and sea0:
			_watch(sea0, str(o["watch"]))
	var fa: Fauna = world.get("fauna") as Fauna
	if DevHooks.has("tw-fauna-shore"):
		print("[tw-fauna] dolphins: %d looks, %d in a leap, %d by the land, %d of them in sight" % tally)
	print("[tw-fauna] stop %d %s: %s" % [k, stop, str(fa.census()) if fa else "no base near: no animals"])
	if DevHooks.has("tw-fauna-why") and fa:  # the ground near Lumi as the rules see it
		fa._rp_scan = null
		fa._rp_contexts()
		var sum: Dictionary = {}
		for c: Dictionary in fa._rp_ctxs:
			var what: String = "water" if c["water"] else ("yard" if c["hub"] else ("dirty" if not c["clean"] else "clean l%d area %.1f %s" % [c["level"], c["area"], "near" if fa._rp_fd[c["hex"]] < 55.0 else "far"]))
			sum[what] = int(sum.get(what, 0)) + 1
		print("[tw-fauna] stop %d ground: regions %s, spawned %d, waiting %d; %s" % [k, fa.regs, fa.animals.size(), fa._cooldown.size(), sum])
	if DevHooks.has("tw-fauna-why") and fa:
		var jobs: Node = globe.find_child("IslandJobs", true, false)
		for n: Node in (jobs.get_children() if jobs else [] as Array[Node]):
			if n is Node3D:
				var there: Vector3 = fa._l((n as Node3D).global_position)
				print("[tw-fauna] job thing %s %.0f m off: kept clear %s" % [n.name, there.distance_to(fa._lumi_pos), fa._props_blocked(there, 0.1)])
		print("[tw-fauna] jobs %s: %d things, props told %s" % [jobs, jobs.get_child_count() if jobs else -1, fa.space.by_node.keys().filter(func(q: String) -> bool: return "Net" in q or "Spot" in q)])
		var ray := PhysicsRayQueryParameters3D.new()
		ray.collision_mask = 1
		for a: Fauna.Animal in fa.animals:  # the drawn ground (the near chunks' collision) under each
			var here0: Vector3 = fa._w(a.pos)
			ray.from = here0 + here0.normalized() * 1.0
			ray.to = here0 - here0.normalized() * 2.0
			var hit: Dictionary = fa.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and fa._grounded(a) and absf((here0 - (hit["position"] as Vector3)).dot(here0.normalized())) > 0.04:
				print("[tw-fauna] %s %s stands %.2f m over the drawn ground, bank %.2f" % [a.sp, a.state, (here0 - (hit["position"] as Vector3)).dot(here0.normalized()), FaunaBank.of(f).dip(here0.normalized())])
		var bank := FaunaBank.of(f)
		var t2: int = Time.get_ticks_usec()
		for a: Fauna.Animal in fa.animals:
			fa._ground_y(a.pos)
		var us: int = Time.get_ticks_usec() - t2
		var low: Array = []
		for a: Fauna.Animal in fa.animals:
			var dip: float = bank.dip(fa._w(a.pos).normalized())
			if dip > 0.02:
				low.append("%s %.2f (off by %.2f)" % [a.sp, dip, a.pos.y - fa._ground_y(a.pos)])
		print("[tw-fauna] %d animals' ground: %d us; on the bank: %s" % [fa.animals.size(), us, low])
	var sea: Node = get_tree().get_first_node_in_group("sea_life")
	if sea:
		print("[tw-fauna] stop %d sea: %s" % [k, str(sea.call("census"))])
		if DevHooks.has("tw-fauna-cost"):
			var t0: int = Time.get_ticks_usec()
			var most: int = 0
			for i: int in 300:
				var t1: int = Time.get_ticks_usec()
				sea.call("_process", 0.0167)
				most = maxi(most, Time.get_ticks_usec() - t1)
			print("[tw-fauna] stop %d sea: %.2f ms a frame, %.2f the longest" % [k, (Time.get_ticks_usec() - t0) / 300000.0, most / 1000.0])
		if DevHooks.has("tw-fauna-open") and not (sea.get("_wet") as PackedInt32Array).is_empty():  # how much of the water round Lumi is free of floating trash
			for r: float in [0.6, 1.0, 1.5, 2.0, 3.0]:
				var wet: PackedInt32Array = sea.get("_wet")
				var n: int = 0
				for i: int in 400:
					n += 1 if sea.call("_open", sea.call("_in_cell", wet[randi() % wet.size()]), r) else 0
				print("[tw-fauna]   open within %.1f m: %d%% of %d cells" % [r, n / 4, wet.size()])
	if str(o.get("look", "")) == "whale" and sea:
		for i: int in 200:
			if sea.call("nearest", "whale") != Vector3.INF:
				break
			await DevHooks.wait_wall_for(0.5)
	if str(o.get("look", "")) == "best" and fa:
		await _best_view(fa, sea, patch, cam, f)
	elif o.has("look") and (fa or sea):
		await _turn_to(fa, sea, str(o["look"]), float(o.get("near", 6.0)), patch, cam, f)
	if o.has("close"):
		for id: String in str(o["close"]).split("+", false):
			await _close(id, o, fa, sea, k)
	for b: int in int(o.get("burst", 0)) + 1:
		if DisplayServer.get_name() != "headless":
			DevHooks.save_viewport("%s_%d%s.png" % [DevHooks.get_s("tw-fauna", "/tmp/tw"), k, "_b%d" % b if b > 0 else ""])
		for i: int in 5:
			await get_tree().process_frame


func _sky(patch: Patch, tod: float) -> void:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	if sky:
		sky.time_of_day = tod
		sky.spin = sky.phase_for(tod, patch.global_position)
		sky.frozen = true


## The place and heading, of a few hundred near Lumi, with the most animals 5 to 26 metres in front.
func _best_view(fa: Fauna, sea: Node, patch: Patch, cam: SphereCam, f: SphereField) -> void:
	var them: Array[Vector3] = []
	var worth: Array[float] = []
	for a: Fauna.Animal in fa.animals:
		if a.kind != "swarm" and a.kind != "school" and a.fade > 0.9:
			them.append(fa._w(a.pos))
			worth.append(2.5 if a.sp in ["flamingo", "pelican", "seal", "heron", "cormorant"] else 1.0)
	for one: RefCounted in (sea.get("ones") if sea else []):
		them.append(sea.call("_at", one))
		worth.append(1.0)
	var at0: Vector3 = patch.global_position
	var up0: Vector3 = at0.normalized()
	var fr: Basis = SphereGrid.frame(up0)
	var best: float = -1.0
	var pose: Array = []
	for i: int in 160:
		var ang: float = i * 2.4
		var p: Vector3 = f.terrain.ground((at0 + (fr.x * cos(ang) + fr.z * sin(ang)) * sqrt(i / 160.0) * 34.0).normalized())
		if f.is_water(f.grid.cell_at(p)) or f.hex_hub[f.grid.cell_at(p)] != 0 or fa._props_blocked(fa._l(p), 0.8):
			continue
		for h: int in 16:
			var way: Vector3 = fr.x.slide(p.normalized()).normalized().rotated(p.normalized(), h * TAU / 16.0)
			var score: float = 0.0
			for n: int in them.size():
				var to: Vector3 = them[n] - p
				var m: float = to.length()
				if m > 4.0 and m < 22.0 and to.normalized().dot(way) > 0.8:
					score += worth[n] * (0.4 + 6.0 / m)
			if score > best:
				best = score
				pose = [p, way]
	if pose.is_empty():
		return
	print("[tw-fauna] best view: %.1f" % best)
	patch.place_on_sphere(pose[0], pose[1])
	cam.reset_frame(pose[1])
	cam.snap()
	for i: int in 3:
		await get_tree().process_frame


func _turn_to(fa: Fauna, sea: Node, id: String, near: float, patch: Patch, cam: SphereCam, f: SphereField) -> void:
	var best := Vector3.INF
	for a: Fauna.Animal in (fa.animals if fa else [] as Array[Fauna.Animal]):
		if a.sp == id and (best == Vector3.INF or fa._w(a.pos).distance_to(patch.global_position) < best.distance_to(patch.global_position)):
			best = fa._w(a.pos)
	if best == Vector3.INF and sea:
		best = sea.call("nearest", id)
	if best == Vector3.INF:
		print("[tw-fauna] no %s to look at" % id)
		return
	var up: Vector3 = best.normalized()
	var from: Vector3 = (patch.global_position - best).slide(up).normalized()
	for t: int in 12:  # a place to stand that is not in a prop
		var way: Vector3 = from.rotated(up, float((t + 1) >> 1) * 0.5 * (1.0 if t % 2 == 0 else -1.0))
		var p: Vector3 = f.terrain.ground((best + way * near).normalized())
		if fa == null or not fa._props_blocked(fa._l(p), 0.6):
			patch.place_on_sphere(p, -way)
			cam.reset_frame(-way)
			cam.snap()
			break
	for i: int in 4:
		await get_tree().process_frame


## A lens for a picture of each from 6.6 metres (nearer than 6, Fauna shrinks a bird away).
const FOV: Dictionary = {"flamingo": 15.0, "pelican": 11.0, "cormorant": 11.0, "hooded_gull": 6.0, "oystercatcher": 6.0, "quay_sparrow": 3.2,
	"salt_lizard": 4.0, "shore_crab": 4.0, "gull": 8.0, "seal": 14.0, "heron": 11.0, "dolphin": 24.0, "sea_turtle": 17.0, "eagle_ray": 20.0, "reef_fish": 16.0, "tern": 10.0}

var _drive: float = 0.0
var _patch: Patch


func _process(_delta: float) -> void:
	if _drive > 0.0 and _patch != null and _patch.sphere_motor != null:
		_patch.sphere_motor.hv = _patch.forward() * _drive


func _watch(sea: Node, id: String) -> void:
	for one: RefCounted in sea.get("ones"):
		if one.get("id") == id:
			print("[tw-fauna] %.1f %s %s h %.2f speed %.1f %.0f m off" % [Time.get_ticks_msec() / 1000.0, id, one.get("what"), one.get("h"), one.get("speed"), sea.call("_gone_m", one)])
			return


## Where it is, up there, and the way it looks. [] when there is none.
func _find(id: String, fa: Fauna, sea: Node) -> Array:
	var best: Array = []
	var bd: float = INF
	for a: Fauna.Animal in (fa.animals if fa else [] as Array[Fauna.Animal]):
		var d: float = fa._w(a.pos).distance_to(_patch.global_position)
		if a.sp == id and d < bd and a.fade > 0.9 and a.state != Fauna.St.FLY:
			bd = d
			best = [fa._w(a.pos), fa.global_basis * Vector3(-sin(a.yaw), 0, -cos(a.yaw)), a.size]
	if best.is_empty() and sea:
		for one: RefCounted in sea.get("ones"):
			if one.get("id") == id and float(one.get("fade")) > 0.9 and one.get("what") != "wet":
				return [sea.call("_at", one), one.get("fwd"), one.get("size")]
		var p: Vector3 = sea.call("nearest", id)
		if p != Vector3.INF:
			return [p, SphereGrid.frame(p).x, 1.0]
	return best


func _close(id: String, o: Dictionary, fa: Fauna, sea: Node, k: int) -> void:
	var it: Array = _find(id, fa, sea)
	if it.is_empty():
		print("[tw-fauna] no %s for a close picture" % id)
		return
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = float(o.get("fov", FOV.get(id, 12.0)))
	cam.near = 0.05
	cam.far = 4000.0
	cam.make_current()
	for shot: int in int(o.get("shots", 1)):
		for i: int in int(o.get("step", 4)):
			it = _find(id, fa, sea)
			if it.is_empty():
				break
			var at: Vector3 = it[0]
			var up: Vector3 = at.normalized()
			var fwd: Vector3 = (it[1] as Vector3).slide(up).normalized()
			var way: Vector3 = fwd.rotated(up, float(o.get("off", 0.9)))
			var m: float = float(o.get("m", 6.6))
			cam.look_at_from_position(at + way * m + up * m * float(o.get("high", 0.25)), at + up * float(o.get("mid", 0.12)), up)
			await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			DevHooks.save_viewport("%s_%d_%s%s.png" % [DevHooks.get_s("tw-fauna", "/tmp/tw"), k, id, "_%d" % shot if shot > 0 else ""])
	cam.queue_free()
	await get_tree().process_frame
