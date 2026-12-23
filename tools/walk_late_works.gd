extends Node
## Plays the late works (systems/late/late_works.gd, docs/LATE_WORKS.md) on the real globe:
##   godot --headless --path . -- --fresh --orbit --no-intro --planet-start=ochre --orbit-planet=ochre --rocket \
##     --walk-late-works --save-dir=late            the offer, every purchase, the ground, the save
##   ... -- --orbit --no-intro --walk-late-works=reload --save-dir=late     what came back (same save, no --fresh)
##   ... =cut (as the first, own --save-dir) then =cutback (as reload): the game dies in a purchase film
##   ... -- --orbit --no-intro --open-planets --walk-late-works=trip --save-dir=late   away to another planet and back
## [walk-late] lines, exit 1 on a failure. Tools:
##   --late-works-shots=DIR   pictures from the play camera: each board, each stage by day, the last by night
##                            (rendered; with --late-works-shot-list=night_sun:4,... only those)
##   --late-works-beauty=DIR  every work finished, from the air, by day and night (cams: data/late_works.json "beauty")
##   --late-works-clip=DIR --late-works-clip-of=film:night_sun:4 | ride:long_slide [--fixed-fps 12]
##                            every frame of a purchase film or a ride as a .jpg
##   --late-works-probe       free ground round the home base for every work in the data, and what stands on its spot

const TAG := "[walk-late]"

static var _trip_from := ""      ## the planet the trip left (survives the change of world)
static var _trip_state: Dictionary = {}
static var _trip_fails: Array[String] = []

var late: LateWorks
var _w: Node
var _fails: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	_w = late.world
	while Loader.busy() or bool(_w.get("building")) or _w.get("objectives") == null or _w.get("fleet") == null:
		await get_tree().process_frame
	# Nothing is drawn while a picture run only waits (after the shader warm-up, which turns drawing back on): a frame
	# takes seconds without a graphics card.
	_draw(not (DevHooks.has("late-works-beauty") or DevHooks.has("late-works-clip")))
	await _wait(2.0)
	if DevHooks.has("late-works-probe"):
		await _probe()
		get_tree().quit()
		return
	if DevHooks.has("late-works-shots"):
		await _shots(DevHooks.get_s("late-works-shots", "/tmp/late"))
		get_tree().quit()
		return
	if DevHooks.has("late-works-beauty"):
		await _beauty(DevHooks.get_s("late-works-beauty", "/tmp/late"))
		get_tree().quit()
		return
	if DevHooks.has("late-works-clip"):
		await _clip(DevHooks.get_s("late-works-clip", "/tmp/late"), DevHooks.get_s("late-works-clip-of", "ride:long_slide"))
		get_tree().quit()
		return
	match DevHooks.get_s("walk-late-works", ""):
		"ride":
			await _rides()
		"reload":
			await _came_back("after a restart")
		"cut":
			await _cut()
			return
		"cutback":
			var cut_id: String = str(LateWorks.defs()[0]["id"])
			_check(LateWorks.stage(cut_id) == 1, "the game was killed in the film: %s keeps its first stage" % cut_id)
			_check(GameState.get_currency("cubes").to_float() < float(LateWorks.stages(cut_id)[0]["cost"]["cubes"]), "and it is paid")
			_check(await _until(func() -> bool: return is_instance_valid(late.works[cut_id]["root"]), 20.0) and not late.filming, "it stands, without a second film")
		"trip":
			await _trip()
			return
		_:
			await _play()
	_done()


func _done() -> void:
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	get_tree().quit(0 if _fails.is_empty() else 1)


# --- The offer and the purchases -----------------------------------------------------------------

func _play() -> void:
	var planet: String = PlanetCfg.current_or("verdance")
	var ids: Array = LateWorks.defs().map(func(d: Dictionary) -> String: return str(d["id"]))
	_money(1.0e12)
	await _wait(1.0)
	_check(not LateWorks.is_open() and ids.all(func(id: String) -> bool: return late.board(id) == null), "nothing is offered while bases sleep (%d of %d awake)" % [HubPlan.restored_main(planet), HubPlan.main_total(planet)])
	_check(LateWorks.rows(_w).is_empty() and not late.buy(ids[0]), "nor on the workbench, and it can't be bought")
	var last := 0
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_main(planet, int(e["site"])) and not HubPlan.is_home(planet, int(e["site"])):
			last = int(e["site"])
			HubPlan.state(last)["woken"] = true
	HubPlan.state(last)["woken"] = false
	await _wait(1.0)
	_check(not LateWorks.is_open(), "nor with one base still asleep")
	HubPlan.state(last)["woken"] = true
	_quiet_world()
	_money(0.0)
	await _wait(1.5)
	var first: Array = ids.filter(func(id: String) -> bool: return not LateWorks.def(id).has("needs"))
	_check(first.all(func(id: String) -> bool: return late.board(id) != null) and ids.all(func(id: String) -> bool: return id in first or late.board(id) == null), "all bases awake: a board on the pad for %s" % ", ".join(first))
	_check(LateWorks.rows(_w).size() == first.size() and LateWorks.rows(_w).all(func(r: Dictionary) -> bool: return r["state"] == "short"), "and as many rows on the workbench, not yet affordable")
	_check(not late.buy(first[0]) and LateWorks.stage(first[0]) == 0, "without the money it isn't sold")
	for id: String in first:
		_check(_open_ground(late.board(id).global_transform * Vector3(0, 0, 1.6)), "Lumi can stand before %s's board" % id)
	var before: Vector2i = _sm().planet_counts()
	var stats_before: int = GameState.flags.size()
	for id: String in ids:
		await _buy_all(id)
	var after: Vector2i = _sm().planet_counts()
	# A few may go: a hex wholly under a building becomes building ground when it is first laid (SiteManager), also without us.
	_check(after.y <= before.y and before.y - after.y <= 12, "the planet has as many hexes to clean as before (%d, was %d)" % [after.y, before.y])
	_check(after.x - before.x <= 80, "%d hexes under the works count as cleaned, %.3f points of the planet" % [after.x - before.x, 100.0 * (after.x - before.x) / maxf(1.0, after.y)])
	_check(LateWorks.rows(_w).is_empty() and ids.all(func(id: String) -> bool: return late.board(id) == null), "all bought: no row and no board is left")
	print("%s   %d flags before, %d after" % [TAG, stats_before, GameState.flags.size()])
	_ground_left()
	SaveManager.finish_write()
	_check(SaveManager.save_game(), "saved")
	SaveManager.finish_write()


func _buy_all(id: String) -> void:
	var n: int = LateWorks.stages(id).size()
	for k: int in range(1, n + 1):
		_money(float(LateWorks.cost(id)["cubes"]) - 1.0)
		_check(not late.buy(id), "%s %d: one short is not enough" % [id, k])
		_money(float(LateWorks.cost(id)["cubes"]) + 5.0)
		await _wait(1.0)
		var by_board: bool = k % 2 == 1
		var price: float = float(LateWorks.cost(id)["cubes"])
		var had := 0.0  # read right before the purchase: robots may sell something while this waits
		if by_board:
			var b: LateBoard = late.board(id)
			if b == null:
				_check(false, "%s %d has a board" % [id, k])
				return
			_lumi().place_on_sphere(b.global_transform * Vector3(0, 0.3, 1.6), -b.global_basis.z)
			await _wait(0.4)
			var ia: Interactables = _w.get("interactables")
			_check(ia.prompt(_lumi().global_position) == late._prompt(id), "%s %d: E at the board offers it: %s" % [id, k, ia.prompt(_lumi().global_position)])
			had = GameState.get_currency("cubes").to_float()
			ia.try_use(_lumi().global_position)
		else:
			var row: Array = LateWorks.rows(_w).filter(func(r: Dictionary) -> bool: return r["id"] == "late_" + id)
			_check(not row.is_empty() and row[0]["state"] == "ready", "%s %d: a row on the workbench" % [id, k])
			had = GameState.get_currency("cubes").to_float()
			if not row.is_empty():
				(row[0]["act"] as Callable).call()
		var paid: float = had - GameState.get_currency("cubes").to_float()
		_check(LateWorks.stage(id) == k and absf(paid - price) < 1.0, "%s %d: paid once, and the stage counts before the film (stage %d, paid %.0f of %.0f)" % [id, k, LateWorks.stage(id), paid, price])
		_check(not late.buy(id) or k < n and LateWorks.stage(id) == k, "%s %d: not sold twice" % [id, k])
		_check(await _until(func() -> bool: return late.filming, 20.0), "%s %d: the film starts" % [id, k])
		if k > 1:  # one whole film a work, the rest skipped
			await _wait(1.0)
			for c: Node in late.get_children():
				if c is Cine:
					(c as Cine).skipped = true
		_check(await _until(func() -> bool: return not late.filming and late._films.is_empty(), 90.0), "%s %d: and gives the game back" % [id, k])
		var root: Node3D = late.works[id]["root"]
		_check(is_instance_valid(root) and int(late.works[id]["stage"]) == k, "%s %d stands" % [id, k])
		_check((_lumi().input as PlayerInput).enabled and _w.hud.visible, "%s %d: Lumi moves again" % [id, k])
		if is_instance_valid(root):
			_solid(id, k)


## The collider is there, and the desk before it is not inside it.
func _solid(id: String, k: int) -> void:
	var body: StaticBody3D = late.works[id]["body"]
	var shapes: int = body.get_child_count() if is_instance_valid(body) else 0
	_check(shapes > 0, "%s %d has %d solid parts" % [id, k, shapes])
	if k < LateWorks.stages(id).size():
		var at: Transform3D = late.desk(id)
		_check(_open_ground(at * Vector3(0, 0, 1.6)), "%s %d: Lumi can stand at its next board" % [id, k])
	# A ray down on the solid thing from above finds it where the mesh is.
	var found := 0
	var space: PhysicsDirectSpaceState3D = late.get_world_3d().direct_space_state
	var xf: Transform3D = late.works[id]["frame"]
	var size: Array = late.works[id]["def"]["size"]
	for i: int in 81:
		var p := Vector3((i % 9 / 8.0 - 0.5) * float(size[0]), 0, (floorf(i / 9.0) / 8.0 - 0.5) * float(size[1]))
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(xf * (p + Vector3(0, 140, 0)), xf * (p + Vector3(0, -3, 0)), PhysLayers.SOLID))
		if not hit.is_empty() and body.is_ancestor_of(hit["collider"]) or hit.get("collider") == body:
			found += 1
	_check(found > 0, "%s %d holds: %d of 81 rays land on it" % [id, k, found])


func _open_ground(p: Vector3) -> bool:
	return not late.blocked(p) and _free_ground(p)


## Nothing solid but the ground itself where Lumi would stand at p.
func _free_ground(p: Vector3) -> bool:
	var ask := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.4
	ask.shape = ball
	ask.collision_mask = PhysLayers.SOLID
	var u: Vector3 = p.normalized()
	ask.transform = Transform3D(Basis(), (_w.get("orbit") as SliceOrbit).globe.terrain.ground(u) + u * 1.1)
	return late.get_world_3d().direct_space_state.intersect_shape(ask, 8).all(func(h: Dictionary) -> bool:
		return (h["collider"] as Node).is_in_group("ground") or h["collider"] is CharacterBody3D)


## No trash is left under a work, and no hex there is dirty with nothing to pick up.
func _ground_left() -> void:
	var globe: OrbitPlanet = (_w.get("orbit") as SliceOrbit).globe
	var f: SphereField = globe.field
	var keep: YardKeepOut = globe.outskirts_keep_out()
	for id: String in late.works:
		var loose := 0
		var stuck := 0
		for p: Array in LateWorks.plots(late.works[id]["def"]):
			var at: Vector3 = (late.works[id]["frame"] as Transform3D) * (p[0] as Vector3)
			for c: int in f.grid.cells_within(at.normalized(), (p[1] as Vector2).length()):
				if f.materialized[c] == 0:
					continue
				var alive := 0
				for pid: int in f.pieces_in(c):
					if f.piece_alive[pid] == 1:
						alive += 1
						if keep.bare_ground(f.piece_pos[pid].normalized()):
							loose += 1
				if alive == 0 and not f.is_clean(c) and f.hex_water[c] == 0 and f.hex_hub[c] == 0:
					stuck += 1
					print("%s   hex %d, %.1f m off its middle: left %.4f of %.4f, removed %.4f, sweep queue %d" % [TAG, c, f.grid.great_circle_m(at.normalized(), f.grid.centers[c]), f.hex_left[c], f.hex_total[c], f.removed_fraction(c), (_w.get("orbit") as SliceOrbit).sites._late_q.size()])
		_check(loose == 0, "%s: %d pieces of trash on its ground" % [id, loose])
		_check(stuck == 0, "%s: %d hexes left that nobody can clean" % [id, stuck])


## Buys the first stage and dies in the middle of its film, without a word to the save.
func _cut() -> void:
	_quiet_world()
	GameState.flags[LateWorks.OPEN] = true
	var id: String = str(LateWorks.defs()[0]["id"])
	_money(float(LateWorks.cost(id)["cubes"]) + 5.0)
	_check(late.buy(id), "bought %s" % id)
	_check(await _until(func() -> bool: return late.filming, 20.0), "its film runs")
	await _wait(2.5)
	print("%s killed in the film (filming %s)" % [TAG, late.filming])
	OS.kill(OS.get_process_id())


func _came_back(when: String) -> void:
	await _wait(2.0)
	for d: Dictionary in LateWorks.defs():
		var id: String = str(d["id"])
		var n: int = LateWorks.stages(id).size()
		_check(LateWorks.stage(id) == n, "%s: %s has its %d stages (%d)" % [when, id, n, LateWorks.stage(id)])
		_check(await _until(func() -> bool: return is_instance_valid(late.works[id]["root"]) and int(late.works[id]["stage"]) == n, 20.0), "%s: %s stands" % [when, id])
		if is_instance_valid(late.works[id]["root"]):
			_solid(id, n)
			if (late.works[id]["root"] as Node3D).has_method("ride_path"):
				_check(is_instance_valid(late.works[id]["ride"]), "%s: %s can be ridden" % [when, id])
	_check(not late.filming and late._films.is_empty(), "%s: no film plays again" % when)
	_check(LateWorks.rows(_w).is_empty(), "%s: nothing is sold twice" % when)
	_ground_left()


# --- Away and back ------------------------------------------------------------------------------

## Leaves for the planet before or after and flies back. The tool lives in each world anew; the statics carry it.
func _trip() -> void:
	var here: String = PlanetCfg.current_or("verdance")
	if _trip_from == "":
		_trip_from = here
		_trip_state = LateWorks.state().duplicate()
		_check(not _trip_state.is_empty(), "the save has works: %s" % str(_trip_state))
		_carry()
		var k: int = Homeward.planet_index(here)
		await _launch(k - 1 if k > 0 else k + 1)
	elif here != _trip_from:  # only where the other planet has works itself: else _watch_trip does it
		await _launch(Homeward.planet_index(_trip_from))
	else:
		_fails.append_array(_trip_fails)
		await _until(func() -> bool: return not (_w.get("orbit") as SliceOrbit).sites.hop.flying, 60.0)
		_check(LateWorks.state() == _trip_state, "back on %s with the same works: %s" % [here, str(LateWorks.state())])
		await _came_back("after the trip")
		_done()


func _carry() -> void:
	_trip_fails = _fails


func _launch(k: int) -> void:
	for j: int in Homeward.planets().size():  # been everywhere, with the drive for it
		Homeward.state()["pct"][str(Homeward.planet_def(j)["id"])] = 1.0
	Homeward.hud_override = 1.0
	Homeward.state()["drive"] = 7
	GameState.orbit["rocket_owned"] = true
	var so: SliceOrbit = _w.get("orbit")
	await _until(func() -> bool: return not so.sites.hop.flying and (_w.get("patch") as Patch).can_process(), 60.0)
	# The next world may have no works, so no tool of its own: this one waits outside the world.
	if LateWorks.defs(str(Homeward.planet_def(k)["id"])).is_empty():
		var wait := _Return.new()
		wait.fails = _trip_fails
		wait.to = Homeward.planet_index(_trip_from)
		wait.name = "LateTrip"
		get_tree().root.add_child(wait)
	print("%s launching for %s" % [TAG, Homeward.planet_name(k)])
	var ok: bool = await so.sites.launch_planet(Homeward.PLANET_BASE - k)
	if not ok:
		_trip_fails.append("launch refused: " + Homeward.departure_blocker(Homeward.current_planet()))
		_fails = _trip_fails
		_done()


## Outlives the world: on the other planet it checks that nothing of the works came along, and flies back.
class _Return extends Node:
	var to := 0
	var fails: Array[String]
	var _t := 0.0
	var _going := false

	func _process(delta: float) -> void:
		_t += delta
		if _t < 1.0 or _going:
			return
		_t = 0.0
		var w: Node = null
		for n: Node in get_tree().root.find_children("*", "Node", false, false):
			if n.get("orbit") is SliceOrbit:
				w = n
		if w == null or Homeward.current_planet() == to or Loader.busy() or bool(w.get("building")) or w.get("fleet") == null:
			return
		var so: SliceOrbit = w.get("orbit")
		if so.sites == null or so.sites.hop == null or so.sites.hop.flying or not (w.get("patch") as Patch).can_process():
			return
		_going = true
		await get_tree().create_timer(4.0).timeout
		print("[walk-late] on %s: no works, state %s" % [Homeward.planet_name(Homeward.current_planet()), str(GameState.flags.get(LateWorks.FLAG, {}))])
		if LateWorks.of(w) != null or not (GameState.flags.get(LateWorks.FLAG, {}) as Dictionary).is_empty():
			fails.append("the works came along to another planet")
		Homeward.hud_override = 1.0
		GameState.orbit["rocket_owned"] = true
		if not await so.sites.launch_planet(Homeward.PLANET_BASE - to):
			print("[walk-late] FAIL the flight back is refused: %s" % Homeward.departure_blocker(Homeward.current_planet()))
			get_tree().quit(1)
		queue_free()


# --- Where there is room --------------------------------------------------------------------------

func _probe() -> void:
	var o: SliceOrbit = _w.get("orbit")
	var home: Transform3D = o.globe.sites[0]["transform"]
	var sp: SitePrefab = _sm().prefab(0)
	for nm: String in sp.anchor_names():
		var a: Vector3 = sp.anchor_local(nm).origin
		print("[late-probe] anchor %s at %.1f, %.1f" % [nm, a.x, a.z])
	for z: int in range(-24, 27, 1):  # the pad from above: # is solid, . can be stood on (x and z from -26 to 26)
		var line_: String = ""
		for x: int in range(-26, 27):
			line_ += "." if _free_ground(late.frame_at([x, z]).origin) else "#"
		print("[late-probe] z %3d %s" % [z, line_])
	var mp: Variant = Museum.setting("pos", [0, 0])
	print("[late-probe] museum at %s, ground %s" % [str(mp), str(Museum.ground())])
	var line: Node = _w.get_node("Globe").find_child("OchreLampLine", true, false) if _w.has_node("Globe") else null
	if line == null:
		line = _w.find_child("OchreLampLine", true, false)
	if line != null:
		await _until(func() -> bool: return bool(line.get("ready_")), 60.0)
		var near: Array[String] = []
		for xf: Transform3D in line.get("_xf"):
			var q: Vector3 = home.affine_inverse() * xf.origin
			if Vector2(q.x, q.z).length() < 175.0:
				near.append("%.0f,%.0f" % [q.x, q.z])
		print("[late-probe] lamps within 175 m: %s" % " | ".join(near))
	for d: Dictionary in LateWorks.defs():
		print("[late-probe] %s where the data puts it: %s" % [d["id"], _room(d["pos"], LateWorks.plots(d))])
	_map(o)
	await _flights()
	for d: Dictionary in LateWorks.defs():
		if d.has("needs"):
			continue  # it stands with another work
		var plots: Array = LateWorks.plots(d)
		var rows: Array = []
		var reach: float = Vector2(float(d["size"][0]), float(d["size"][1])).length() * 0.5
		for r: float in range(maxi(40, int(reach) + 26), int(reach) + 92, 6):
			for deg: int in range(0, 360, 8):
				var pos: Array = [snappedf(sin(deg_to_rad(deg)) * r, 0.5), snappedf(cos(deg_to_rad(deg)) * r, 0.5)]
				var res: Dictionary = _room(pos, plots, false)
				rows.append([float(res["score"]), deg, r, pos, res])
			await get_tree().process_frame
		rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for i: int in mini(16, rows.size()):
			print("[late-probe] %s: %d deg %.0f m, pos %s: %s" % [d["id"], rows[i][1], rows[i][2], str(rows[i][3]), str(_room(rows[i][3], plots))])


## How low each ride comes over the real ground, and where Tidewell's mail boat goes near the base.
func _flights() -> void:
	for d: Dictionary in LateWorks.defs():
		var root: Node3D = (load(str(d["model"])) as GDScript).call("build", 1, {"low": true, "seed": 1})
		if root.has_method("ride_path"):
			var c: Curve3D = root.call("ride_path")
			var xf: Transform3D = late.frame_at(d["pos"])
			var out: Array[String] = []
			for s: float in range(0, int(c.get_baked_length()), 20):
				var g: Vector3 = xf * c.sample_baked(s)
				var land: Vector3 = (_w.get("orbit") as SliceOrbit).globe.terrain.ground(g.normalized())
				out.append("%d:%.1f%s" % [s, g.length() - land.length(), "~" if _wet(g) else ""])
			print("[late-probe] %s over the ground (metres along: height, ~ over water): %s" % [d["id"], " ".join(out)])
		root.free()
	for n: Node in _w.find_children("*", "Node3D", true, false):
		if n.has_method("landing_xf") and n.has_method("dock_xf") and await _until(func() -> bool: return bool(n.get("ready_")), 60.0):
			var inv: Transform3D = ((_w.get("orbit") as SliceOrbit).globe.sites[0]["transform"] as Transform3D).affine_inverse()
			for k: int in [0, 8]:
				print("[late-probe] mail boat stop %d at %s, landing %s" % [k, inv * n.dock_xf(k).origin, inv * n.landing_xf(k).origin])


func _wet(g: Vector3) -> bool:
	var f: SphereField = (_w.get("orbit") as SliceOrbit).globe.field
	return int(f.hex_water[f.grid.cell_at(g.normalized())]) > 0


## The land within 132 m of the pad from above, a sign every 6 m, x to the right, z down: # is built on, kept free or
## solid, ~ is water, o a hex of the base, a digit the height over the pad's plane in metres (- under it).
func _map(o: SliceOrbit) -> void:
	var inv: Transform3D = (o.globe.sites[0]["transform"] as Transform3D).affine_inverse()
	for z: int in range(-132, 133, 6):
		var row := ""
		for x: int in range(-132, 133, 6):
			var at: Array = [x, z]
			var res: Dictionary = _room(at, [[Vector3.ZERO, Vector2(2.5, 2.5)]], false)
			var g: Vector3 = late.frame_at(at).origin
			var up: float = (inv * g).y  # over the pad's plane: a base stands on a flat plateau
			if int(res["built"]) + int(res["solid"]) > 0:
				row += "#"
			elif int(res["wet"]) > 0:
				row += "~"
			elif int(res["hub"]) > 0:
				row += "o"
			else:
				row += "-" if up < -0.5 else str(clampi(roundi(up), 0, 9))
		print("[late-map] z %4d %s" % [z, row])


## What stands on a spot: built = samples in a building or on a road, solid = samples with something
## solid over the ground, drawn = batched props (no collider), wet = water, step = height range (m).
func _room(pos: Array, plots: Array, props: bool = true) -> Dictionary:
	var o: SliceOrbit = _w.get("orbit")
	var keep: YardKeepOut = o.globe.outskirts_keep_out()
	var f: SphereField = o.globe.field
	var xf: Transform3D = late.frame_at(pos)
	var space: PhysicsDirectSpaceState3D = late.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.9
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.collision_mask = PhysLayers.SOLID
	var built := 0
	var solid := 0
	var wet := 0
	var hub := 0
	var clean := 0
	var n := 0
	var lo := INF
	var hi := -INF
	var what: Dictionary = {}
	for p: Array in plots:
		var half: Vector2 = p[1]
		for ix: int in range(-6, 7):
			for iz: int in range(-6, 7):
				var g: Vector3 = xf * ((p[0] as Vector3) + Vector3(ix / 6.0 * half.x, 0, iz / 6.0 * half.y))
				var u: Vector3 = g.normalized()
				g = o.globe.terrain.ground(u)
				n += 1
				var y: float = (xf.affine_inverse() * g).y
				lo = minf(lo, y)
				hi = maxf(hi, y)
				if keep and keep.blocks(u):
					built += 1
				var c: int = f.grid.cell_at(u)
				wet += int(f.hex_water[c])
				hub += int(f.hex_hub[c])
				clean += int(f.is_clean(c))
				ask.transform = Transform3D(Basis(), g + u * 1.6)
				for h: Dictionary in space.intersect_shape(ask, 4):
					var b: Node = h["collider"]
					if b.is_in_group("ground"):
						continue
					solid += 1
					what[str(b.get_parent().name) + "/" + str(b.name)] = true
					break
	var drawn := 0
	for m: Node in _w.find_children("*", "MultiMeshInstance3D", true, false) if props else []:
		var mm := (m as MultiMeshInstance3D).multimesh
		if mm == null or not (m as Node3D).is_visible_in_tree() or not (str(_w.get_path_to(m)).contains("Sites") or str(_w.get_path_to(m)).contains("Land") or str(_w.get_path_to(m)).contains("Outskirts") or str(_w.get_path_to(m)).contains("Lamp")):
			continue
		var inv: Transform3D = xf.affine_inverse() * (m as Node3D).global_transform
		for i: int in mm.instance_count:
			var q: Vector3 = inv * mm.get_instance_transform(i).origin
			if absf(q.y) > 12.0:
				continue
			for p: Array in plots:
				var c: Vector3 = p[0]
				if absf(q.x - c.x) < (p[1] as Vector2).x and absf(q.z - c.z) < (p[1] as Vector2).y:
					drawn += 1
					what[str(m.name)] = true
	return {"score": built * 3 + solid * 3 + wet * 5 + drawn + (hi - lo) * 4.0, "built": built, "solid": solid, "drawn": drawn, "wet": wet, "hub": hub, "clean": clean, "of": n, "step": snappedf(hi - lo, 0.01), "what": what.keys()}


# --- Pictures ------------------------------------------------------------------------------------

func _shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_quiet_world()
	GameState.flags[LateWorks.TOLD] = true
	GameState.flags[LateWorks.OPEN] = true
	late._look()
	var want: PackedStringArray = DevHooks.get_s("late-works-shot-list", "").split(",", false)
	var sky: SkyDirector = _w.get("sky_director")
	sky.frozen = true
	for d: Dictionary in LateWorks.defs():
		var id: String = str(d["id"])
		if d.has("needs"):  # what it stands on
			LateWorks.state()[str(d["needs"]["work"])] = LateWorks.stages(str(d["needs"]["work"])).size()
		if late.board(id) != null and (want.is_empty() or id + ":0" in want):
			var b: Transform3D = late.board(id).global_transform
			await _hour(sky, 0.42, b.origin)
			await _shot(dir, id + "_board", b * Vector3(1.2, 0, 3.4), b.origin)
		for k: int in range(1, LateWorks.stages(id).size() + 1):
			LateWorks.state()[id] = k
			late._clear_ground(id, k == 1)
			late._look()
			if not want.is_empty() and not "%s:%d" % [id, k] in want:
				continue
			var xf: Transform3D = late.works[id]["frame"]
			var far: float = float(d["size"][1]) * 0.5
			await _hour(sky, 0.42, xf.origin)
			await _shot(dir, "%s_%d_near" % [id, k], xf * Vector3(9, 0, far + 26.0), xf.origin)
			await _shot(dir, "%s_%d_pad" % [id, k], late.frame_at([0, 0]).origin, xf.origin)
			if k == LateWorks.stages(id).size():
				await _hour(sky, 0.92, xf.origin)
				await _shot(dir, "%s_%d_night" % [id, k], xf * Vector3(-9, 0, far + 26.0), xf.origin)


func _hour(sky: SkyDirector, t: float, at: Vector3) -> void:
	sky.spin = sky.phase_for(t, at)
	await _wait(0.3)


## Lumi on the ground at p, looking at `to`, the play camera behind him.
func _shot(dir: String, id: String, p: Vector3, to: Vector3) -> void:
	var u: Vector3 = p.normalized()
	var face: Vector3 = (to - p).slide(u).normalized()
	_lumi().place_on_sphere(p + u * 0.3, face)
	var cam: Node = (_w.get("orbit") as SliceOrbit).cam
	cam.reset_frame(face)
	cam.set("pitch", 0.1 if p.distance_to(to) > 15.0 else -0.2)  # up at what is tall, as a player would look
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	await _wait(DevHooks.get_f("late-works-settle", 3.0))
	late._dim()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, id])
	print("%s %s/%s.png, daylight %.2f, %d draws, %dk triangles" % [TAG, dir, id, (_w.get("sky_director") as SkyDirector).daylight, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


## Every work of the planet with all its stages, none of the films.
func _all_built() -> void:
	_quiet_world()
	GameState.flags[LateWorks.TOLD] = true
	GameState.flags[LateWorks.OPEN] = true
	for d: Dictionary in LateWorks.defs():
		LateWorks.state()[str(d["id"])] = LateWorks.stages(str(d["id"])).size()
		late._clear_ground(str(d["id"]), true)
	late._look()


func _beauty(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	_all_built()
	var sky: SkyDirector = _w.get("sky_director")
	sky.frozen = true
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.far = 5000.0
	add_child(cam)
	cam.current = true
	var n := 0
	for b: Dictionary in LateWorks.planet_cfg().get("beauty", []):
		var xf: Transform3D = late.works[str(b["work"])]["frame"]
		var f: Array = b["from"]
		var a: Array = b["at"]
		await _hour(sky, float(b.get("hour", 0.42)), xf.origin)
		cam.fov = float(b.get("fov", 60.0))
		cam.look_at_from_position(xf * Vector3(f[0], f[1], f[2]), xf * Vector3(a[0], a[1], a[2]), xf.basis.y)
		await _wait(DevHooks.get_f("late-works-settle", 3.0))
		cam.current = true
		late._dim()
		_draw(true)
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [dir, n, b["work"]], 0.92)
		_draw(false)
		print("%s beauty %d %s" % [TAG, n, b["work"]])
		n += 1


func _clip(dir: String, what: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var id: String = what.get_slice(":", 1)
	var sky: SkyDirector = _w.get("sky_director")
	_all_built()
	var ride: bool = what.begins_with("ride")
	if ride:
		sky.frozen = true
		sky.spin = sky.phase_for(DevHooks.get_f("late-works-hour", 0.42), (late.works[id]["frame"] as Transform3D).origin)
		await _wait(1.0)
		var r: Node3D = late.works[id]["ride"]
		_lumi().place_on_sphere((r.get_node("RideFoot") as Node3D).global_position, _lumi().forward())
		await _wait(1.0)
		_check(r.start(), "%s starts" % id)
		await _frames(dir, r.busy)
	else:
		LateWorks.state()[id] = int(what.get_slice(":", 2)) - 1
		late._look()
		_lumi().place_on_sphere(late.frame_at([0, 6]).origin, _lumi().forward())
		_money(1.0e12)
		await _wait(1.0)
		_check(late.buy(id), "bought")
		await _until(func() -> bool: return late.filming, 10.0)
		await _frames(dir, func() -> bool: return late.filming)


func _frames(dir: String, on: Callable) -> void:
	var n := 0
	_draw(true)
	while on.call() and n < 1200:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/f%04d.jpg" % [dir, n], 0.88)
		n += 1
		await get_tree().process_frame
	print("%s %d frames" % [TAG, n])


## Every ride of the planet, as a player takes it: E at the lift, up, down, and off at the end; then ended early.
func _rides() -> void:
	_all_built()
	await _wait(1.0)
	for id: String in late.works:
		var r: Node3D = late.works[id]["ride"]
		if r == null:
			continue
		for early: bool in [false, true]:
			_lumi().place_on_sphere((r.get_node("RideFoot") as Node3D).global_position, _lumi().forward())
			await _wait(1.0)
			var use: Interactables = _w.get("interactables")
			_check(use.try_use(_lumi().global_position) and r.busy(), "%s: E at the start begins the ride" % id)
			await _wait(4.0)
			_check(r.busy(), "%s: he is on his way" % id)
			SaveManager.save_game()
			if early:
				r.finish()
			_check(await _until(func() -> bool: return not r.busy(), 90.0), "%s: the ride ends%s" % [id, " when asked" if early else ""])
			await _wait(1.0)
			var l: Patch = _lumi()
			var up: float = l.global_position.length() - (_w.get("orbit") as SliceOrbit).globe.terrain.ground(l.global_position.normalized()).length()
			_check(absf(up) < 3.0, "%s: he stands %.1f m over the ground" % [id, up])
			_check((l.input as PlayerInput).enabled if l.input is PlayerInput else true, "%s: the keys are his again" % id)
			var from: Vector3 = l.global_position
			Input.action_press("move_forward")
			await _wait(1.5)
			Input.action_release("move_forward")
			_check(l.global_position.distance_to(from) > 1.5, "%s: he walks off, %.1f m" % [id, l.global_position.distance_to(from)])


# --- Small things ---------------------------------------------------------------------------------

func _sm() -> SiteManager:
	return (_w.get("orbit") as SliceOrbit).globe.site_manager


func _lumi() -> Patch:
	return _w.get("patch") as Patch


func _money(v: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(v)
	EventBus.currency_changed.emit("cubes", GameState.currencies["cubes"])


## The landing's own lines and lessons are over, so no other scene holds the screen.
func _quiet_world() -> void:
	Camp.stage_bin(_w)
	YardBuilds.state()["bench"] = true
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()


func _until(ok: Callable, most_s: float) -> bool:
	var t: float = 0.0
	while t < most_s:
		if ok.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return bool(ok.call())


func _draw(on: bool) -> void:
	get_viewport().disable_3d = not on


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)
