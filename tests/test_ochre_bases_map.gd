extends GutTest
## A map of what stands round each of Ochre's bases, printed to lay out the clean marks. Goes again before the branch is
## handed in. One letter for 2 m: "." free, "," a little, ":" about a metre, 1..9 metres high, "r" road, "~" a race,
## "m" kept free for something else, "y" the yard's machines, "M" the Museum, "L" a late work, "w" water.

const HALF: int = 34  # letters to each side of the middle
const STEP: float = 2.0

var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, PlanetCfg.current, Economy.planet["name"]]
	_state = GameState.to_dict()
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = "ochre_map_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.enabled = true


func after_all() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().paused = false
	SaveManager.enabled = false
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	PlanetCfg.use_planet(_keep[7])
	Economy.planet["name"] = _keep[8]
	GameState.from_dict(_state)
	SteamService.detach()


func _until(ok: Callable, most_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(ok.call()):
		if Time.get_ticks_msec() - t0 > most_s * 1000.0:
			return false
		await get_tree().process_frame
	return true


func test_the_maps() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	Homeward.make_planet_world(Homeward.planet_index("ochre"))
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	CradleMode.profile["unlocked"] = true
	CradleMode.apply_current()
	CradleMode.prepare_new_world_state({"rocket_tier": 1})
	GameState.orbit["rocket_owned"] = true
	GameState.orbit["rocket_site"] = 0
	var t0: int = Time.get_ticks_msec()
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	assert_true(await _until(func() -> bool: return _world.get("orbit") != null and _world.get("planet") != null, 240.0), "the world opens")
	print("MAP the world is open after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var s: OrbitSites = OrbitSites.of(_world)
	var lumi := _world.get("patch") as Patch
	var land: OchreHinter = _world.find_children("*", "OchreHinter", true, false)[0]
	land._finish_plan()
	for i: int in s.sm.sites.size():
		var xf: Transform3D = s.sm.sites[i]["transform"]
		lumi.place_on_sphere(xf * Vector3(0.0, 1.0, 11.5), -xf.basis.z)
		var built: bool = await _until(func() -> bool:
			var p: SitePrefab = s.sm.prefab(i)
			return p != null and p.is_built and p.is_inside_tree(), 60.0)
		assert_true(built, "base %d is built" % i)
		if not built:
			continue
		if i > 0:
			await _until(func() -> bool: return FarYard.of(_world).layouts.has(i), 25.0)
		for lv: int in ([1, 2, 4] if i == 0 else [2, 4]):
			s.sm.prefab(i).set_state(lv, [0.0, 0.1, 0.25, 0.5, 0.8][lv])
			await _until(func() -> bool: return s.sm.prefab(i) != null and s.sm.prefab(i).is_built, 60.0)
			for k: int in 3:
				await get_tree().physics_frame
			_map(s, land, i, lv)
	print("MAP done after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))


func _map(s: OrbitSites, land: OchreHinter, i: int, lv: int) -> void:
	var xf: Transform3D = s.sm.sites[i]["transform"]
	var inv: Transform3D = xf.affine_inverse()
	var terrain: SphereTerrain = s.sm.terrain
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var over: Dictionary = _over(s, land, i, inv)
	print("MAP base %d %s level %d, x across from %d, z down" % [i, HubPlan.hub_name("ochre", i), lv, -HALF * STEP])
	var head: String = "MAP      "
	for ix: int in range(-HALF, HALF + 1):
		head += "|" if ix % 5 == 0 else " "
	print(head)
	for iz: int in range(-HALF, HALF + 1):
		var line: String = ""
		for ix: int in range(-HALF, HALF + 1):
			var x: float = ix * STEP
			var z: float = iz * STEP
			var h: float = 0.0
			for ox: float in [-0.66, 0.0, 0.66]:
				for oz: float in [-0.66, 0.0, 0.66]:
					var up: Vector3 = (xf * Vector3(x + ox, 0.0, z + oz)).normalized()
					var g: Vector3 = terrain.ground(up)
					var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(g + up * 30.0, g - up * 1.0, PhysLayers.SOLID))
					if not hit.is_empty():
						h = maxf(h, ((hit["position"] as Vector3) - g).dot(up))
			var key := Vector2i(ix, iz)
			if h >= 1.5:
				line += str(clampi(roundi(h), 1, 9))
			elif over.has(key):
				line += str(over[key])
			elif s.sm.cells.state[s.sm.grid.cell_at((xf * Vector3(x, 0.0, z)).normalized())] == 5:
				line += "w"
			else:
				line += "." if h < 0.3 else ("," if h < 0.75 else ":")
		print("MAP %4d %s" % [int(iz * STEP), line])


## What is no wall, by letter.
func _over(s: OrbitSites, land: OchreHinter, i: int, inv: Transform3D) -> Dictionary:
	var out: Dictionary = {}
	var r: float = s.sm.terrain.R
	var disc := func(at: Vector3, rad: float, letter: String) -> void:
		for ix: int in range(floori((at.x - rad) / STEP), ceili((at.x + rad) / STEP) + 1):
			for iz: int in range(floori((at.z - rad) / STEP), ceili((at.z + rad) / STEP) + 1):
				if absi(ix) <= HALF and absi(iz) <= HALF and Vector2(ix * STEP - at.x, iz * STEP - at.z).length() <= rad:
					out[Vector2i(ix, iz)] = letter
	var level: float = (s.sm.sites[i]["transform"] as Transform3D).origin.length()
	for road: PackedVector3Array in land.roads:
		for d: Vector3 in road:
			var p: Vector3 = inv * (d * level)
			if p.length() < 110.0:
				disc.call(p, OchreHinter.ROAD_W * 0.5 + 0.5, "r")
	var races := _world.get_node_or_null("Races") as Races
	if races != null:
		for def: Dictionary in races.defs:
			var way: Races.Way = races.way_of(def["id"])
			for m: int in range(0, int(way.length_m()), 2):
				var p: Vector3 = inv * (way.at(m) * level)
				if p.length() < 110.0:
					disc.call(p, 4.0, "~")
	var ko: YardKeepOut = s.so.globe.outskirts_keep_out()
	var seen: Dictionary = {}
	for list: Array in ko._world.values():
		for e: Array in list:
			var id: String = "%s %s" % [(e[0] as Transform3D).origin, e[1]]
			if seen.has(id):
				continue
			seen[id] = true
			var fr: Transform3D = inv * (e[0] as Transform3D).affine_inverse()
			if fr.origin.length() > 120.0:
				continue
			var rect: Rect2 = e[1]
			if rect.size.x < 200.0:
				print("MAP keeps free (%s): middle %.1f, %.1f, yaw %.0f, rect %s" % ["soft" if e[3] else "wall", fr.origin.x, fr.origin.z,
					rad_to_deg(atan2(fr.basis.z.x, fr.basis.z.z)), rect])
			for ix: int in range(-HALF, HALF + 1):
				for iz: int in range(-HALF, HALF + 1):
					var q: Vector3 = fr.affine_inverse() * Vector3(ix * STEP, fr.origin.y, iz * STEP)
					if rect.has_point(Vector2(q.x, q.z)):
						out[Vector2i(ix, iz)] = "m"
	if i > 0:
		var lay: Dictionary = FarYard.of(_world).layouts.get(i, {})
		for k: String in lay:
			if lay[k] is Transform3D:
				var o: Vector3 = (lay[k] as Transform3D).origin
				print("MAP yard %s at %.1f, %.1f" % [k, o.x, o.z])
				disc.call(o, FarYard.spot_r(k) + 0.8, "y")
		var pad: Vector3 = inv * s.sm.pad_xf(i).origin
		print("MAP rocket pad at %.1f, %.1f" % [pad.x, pad.z])
		disc.call(pad, 5.0, "y")
	else:
		var rect: Rect2 = Museum.ground("ochre")
		print("MAP museum %s" % rect)
		for ix: int in range(-HALF, HALF + 1):
			for iz: int in range(-HALF, HALF + 1):
				if rect.has_point(Vector2(ix * STEP, iz * STEP)):
					out[Vector2i(ix, iz)] = "M"
		var late: LateWorks = LateWorks.of(_world)
		if late != null:
			for d: Dictionary in LateWorks.defs():
				var fr: Transform3D = inv * late.frame_at(d["pos"])
				for plot: Array in LateWorks.plots(d):
					for ix: int in range(-HALF, HALF + 1):
						for iz: int in range(-HALF, HALF + 1):
							var q: Vector3 = fr.affine_inverse() * Vector3(ix * STEP, fr.origin.y, iz * STEP) - (plot[0] as Vector3)
							if absf(q.x) < (plot[1] as Vector2).x and absf(q.z) < (plot[1] as Vector2).y:
								out[Vector2i(ix, iz)] = "L"
	return out
