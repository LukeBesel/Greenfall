extends Node
## Dev: Tidewell's animals at several bases in one run (hooks.gd adds it for --tw-fauna).
##   --tw-fauna=PREFIX      pictures PREFIX_<n>.png ("" or headless: none)
##   --tw-fauna-stops="BASE:PLACE[:key=value,..];..."   PLACE: yard, shore, sea (open water by the shore)
##       tod=0.5  local time      clean=8  rings of land cleaned round Lumi   lvl=3  their level
##       wait=8   seconds there   n=1      which shore, the nearest is 0      cam=8 pitch=-0.3  the camera
##       turn=0   degrees off     burst=0  more pictures, half a second apart
##       out=60   metres from the shore (sea)      planet=0.5  the planet's clean share, as the rules see it
##       look=ID  Lumi and the camera turn to the nearest one, near=6 metres from it
##       flags=a+b  story flags or stats set to 1 first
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
	if o.has("planet"):
		FaunaRules.planet_clean = float(o["planet"])
	if o.has("clean"):
		LifeDev.clean_cells(_so, f.grid.cells_around(f.grid.cell_at(up), int(o["clean"])), int(o.get("lvl", 3)))
	var left: float = 60.0
	while left > 0.0 and world.get("fauna") == null:  # the base is still being built
		left -= 1.0
		await DevHooks.wait_wall_for(1.0)
	await DevHooks.wait_wall_for(float(o.get("wait", 8.0)))
	var fa: Fauna = world.get("fauna") as Fauna
	print("[tw-fauna] stop %d %s: %s" % [k, stop, str(fa.census()) if fa else "no base near: no animals"])
	var sea: Node = get_tree().get_first_node_in_group("sea_life")
	if sea:
		print("[tw-fauna] stop %d sea: %s" % [k, str(sea.call("census"))])
	if o.has("look") and (fa or sea):
		await _turn_to(fa, sea, str(o["look"]), float(o.get("near", 6.0)), patch, cam, f)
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
