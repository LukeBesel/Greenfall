extends SceneTree
## Dev, headless: do robots stay out of Lumi, one another and solid things? A crew works in a base's yard
## while Lumi stands in its way and then walks to and fro through it. Every other frame the drawn body of
## each robot near him is held against Lumi, against the other robots and (asked of the physics engine, not
## of the crew's own circles) against walls, props, trash and bales. Also counted: what the crew got done,
## how long robots stood with somewhere to go, and how long Lumi walked without getting anywhere.
##   godot --headless --path . --fixed-fps 30 -s tools/bot_bodies.gd -- --fresh --quality=0 --orbit --no-intro \
##     --hop-skip --open-planets --planet-start=rime --orbit-planet=rime --save-dir=bodies_rime \
##     [--bodies-hubs=0,3] [--bodies-seconds=60] [--bodies-extra=6] [--bodies-why]
## Seconds are robot-seconds. No game class names here: a -s script compiles first.

const SHRINK := 0.85  # a touch is no overlap
const DEEP := 0.08  # and neither is a corner of the box that stands for its round body
const NEAR_M := 40.0
const LUMI_R := 0.42
## Drawn half width, front and back of each kind (m), measured from the models without their bales.
const DRAWN := {
	"scoopie": [0.42, 0.87, 0.49], "haulbug": [0.485, 0.74, 0.80], "multibot": [0.42, 0.75, 0.55],
	"finder": [0.42, 0.75, 0.5], "frost_plow": [0.52, 0.76, 0.53], "sand_sifter": [0.49, 0.75, 0.70],
	"scrap_cutter": [0.61, 0.98, 0.75], "dredger": [0.55, 0.96, 0.77], "skimmer": [0.45, 0.54, 0.6],
}
const MODES := ["go", "to_bale", "to_depot", "to_baler", "to_refill"]
var _hooks: Node
var _so: Node
var _crew: Node
var _stick: Object


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_run()


func _arg(k: String, d: String) -> String:
	return str(_hooks.call("get_s", k, d)) if _hooks.call("has", k) else d


func _find(n: Node, file: String) -> Node:
	if n.get_script() != null and str((n.get_script() as Script).resource_path).ends_with(file):
		return n
	for c: Node in n.get_children():
		var r: Node = _find(c, file)
		if r:
			return r
	return null


func _game(s: float) -> void:
	await create_timer(s, false).timeout


func _run() -> void:
	for k: int in 3:
		await process_frame
	seed(7)
	_hooks = root.get_node("DevHooks")
	while _so == null or _so.get("sites") == null or _so.sites.sm == null or _so.w.get("patch") == null or _so.get("crews") == null or _so.crews.get("crew") == null or _so.sites.sm.prefab(0) == null or not _so.sites.sm.prefab(0).is_built:
		await process_frame
		if _so == null:
			_so = _find(root, "/slice_orbit.gd")
	var loader: Object = root.get_node_or_null("Loader")
	while loader and loader.get("active"):
		await process_frame
	_crew = _so.crews.crew
	paused = false
	await _game(3.0)
	for h: String in _arg("bodies-hubs", "0").split(",", false):
		await _base(int(h))
	quit(0)
	await create_timer(2.0).timeout
	OS.kill(OS.get_process_id())


func _half(u: Dictionary) -> Array:
	return DRAWN.get(str(u["type"]), DRAWN["scoopie"])


## The gap (m) between a point's circle and a robot's drawn body: a rod along it as thick as it is wide.
func _gap(u: Dictionary, p: Vector3, radius: float) -> float:
	var b: Node3D = u["bot"]
	var h := _half(u)
	var w: float = float(h[0]) * SHRINK
	var l: Vector3 = b.global_transform.affine_inverse() * p
	var z := clampf(l.z, -(float(h[1]) * SHRINK - w), float(h[2]) * SHRINK - w)
	return Vector2(l.x, l.z - z).length() - w - radius


func _both(u: Dictionary, v: Dictionary) -> float:
	var h := _half(v)
	var w: float = float(h[0]) * SHRINK
	var b: Node3D = v["bot"]
	var out := INF
	for k: int in 3:
		var z := lerpf(-(float(h[1]) * SHRINK - w), float(h[2]) * SHRINK - w, k * 0.5)
		out = minf(out, _gap(u, b.global_transform * Vector3(0, 0, z), w))
	return out


func _what(o: Object) -> String:
	var n := o as Node
	var layer: int = (o as CollisionObject3D).collision_layer
	if layer & 64:
		return "trash"
	if layer & 4:
		return "bale"
	return ("prop " if layer & 32 else "wall ") + str(n.get_parent().name).rstrip("0123456789@") + "/" + str(n.name).rstrip("0123456789@")


func _base(i: int) -> void:
	var sm: Object = _so.sites.sm
	var lumi: CharacterBody3D = _so.w.get("patch")
	var r: float = _crew.surface.radius
	var pad: Transform3D = sm.pad_xf(i)
	if i != 0:
		lumi.call("place_on_sphere", _so.globe.terrain.ground(pad.origin.normalized()), -pad.basis.z)
	while sm.prefab(i) == null or not sm.prefab(i).is_built:
		await _game(0.5)
	await _game(3.0)
	for old: Dictionary in (_crew.units as Array).duplicate():
		if old["bot"] != null:
			_crew.call("_drop_job", old)
			(old["bot"] as Node).queue_free()
			_crew.call("_demote", old)
		(_crew.units as Array).erase(old)
	var hub := int(sm.sites[i].cell)
	var bin: Node3D = sm.prefab(i).call("anchor", "depot")
	if i != 0 and bin != null:
		_crew.depot_points[hub] = bin.global_position.normalized()
	var depot: Vector3 = _crew.call("drop_dir", hub)
	var types: Array = ["scoopie", "haulbug", "scoopie", "haulbug", "multibot", "scoopie", "scoopie", "haulbug"]
	for k: int in int(_arg("bodies-extra", "4")):
		types.append(["haulbug", "scoopie", "multibot"][k % 3])
	for t: Dictionary in root.get_node("Economy").robot_cfg["types"]:
		if t.get("planet", "") == sm.planet_id and t["role"] == "clean" and str(t["id"]) != "dredger":
			types.append_array([str(t["id"]), str(t["id"])])
	var side0: Vector3 = depot.cross(Vector3.UP if absf(depot.y) < 0.9 else Vector3.RIGHT).normalized()
	var mine: Array = []
	for k: int in types.size():
		var side: Vector3 = side0.rotated(depot, TAU * k / types.size())
		var at: Vector3 = _crew.call("_free_spot", depot.rotated(side, (30.0 if k % 2 == 1 else 5.0 + 1.5 * (k % 3)) / r))
		mine.append(_crew.call("spawn", types[k], 0, _crew.grid.cell_at(at), hub, "Body-%s-%d" % [types[k], k], "", at))
	var cells: PackedInt32Array = _crew.grid.cells_around(hub, 3)
	for k: int in 14:
		var c: int = cells[(5 + k * 5) % cells.size()]
		if _crew.cells.state[c] != 5:
			_bale(mine[0], c)
	if _stick == null:
		var s := GDScript.new()
		s.source_code = "extends InputSource\nvar world_space := true\nvar way := Vector3.ZERO\nfunc get_world_move(_y: float) -> Vector3:\n\treturn way\n"
		s.reload()
		_stick = s.new()
		lumi.set("input", _stick)
	var sold0 := float(root.get_node("GameState").call("stat", "cubes_cashed")) if root.get_node("GameState").has_method("stat") else 0.0
	for phase: String in ["stands", "walks"]:
		await _watch(i, phase, mine, lumi, depot, side0, r)
	await _shut_in(i, mine, lumi, depot, side0, r)
	var done := 0.0
	var junk := 0.0
	var hauled := 0.0
	var gave := 0
	for u: Dictionary in mine:
		done += float(u["log"].get("cells", 0.0))
		junk += float(u["log"].get("junk", 0.0))
		hauled += float(u["log"].get("hauled", 0.0))
		gave += int((u["log"] as Dictionary).get("unstuck", 0))
	print("[bodies] %s %d WORK: %.0f trash, %.0f hexes, %.0f bales hauled, %d jobs given up" % [sm.planet_id, i, junk, done, hauled, gave])


## Eight robots that do not budge stand close round him: how long until he is out, each of four ways.
func _shut_in(i: int, mine: Array, lumi: CharacterBody3D, depot: Vector3, side: Vector3, r: float) -> void:
	var ring: Array = mine.filter(func(u: Dictionary) -> bool: return u["bot"] != null).slice(0, 8)
	var post: Vector3 = _crew.call("_free_spot", depot.rotated(side, 9.0 / r))
	var out: PackedStringArray = []
	for turn: int in 4:
		_stick.way = Vector3.ZERO
		lumi.call("place_on_sphere", _so.globe.terrain.ground(post), side)
		var t := 0.0
		while t < 8.0:
			await process_frame
			t += 1.0 / 30.0
			for k: int in ring.size():
				var b: Node3D = ring[k]["bot"]
				if b == null:
					continue
				var way := side.rotated(post, TAU * k / ring.size())
				b.set_process(false)
				b.set("dir", post.rotated(way, 1.15 / r))
				b.set("heading", (way.cross(post)).normalized())
				b.call("step", 0.0)
			if t > 1.0:
				var up := lumi.global_position.normalized()
				var w := side.rotated(post, TAU * turn / 4.0 + 0.2).cross(post)
				_stick.way = (w - up * w.dot(up)).normalized()
			if lumi.global_position.normalized().angle_to(post) * r > 3.5:
				break
		out.append("%.1f" % (t - 1.0) if t < 8.0 else "NEVER")
	_stick.way = Vector3.ZERO
	for u: Dictionary in ring:
		if u["bot"] != null:
			(u["bot"] as Node).set_process(true)
	print("[bodies] %s %d SHUT IN by %d robots: out after %s s" % [_so.sites.sm.planet_id, i, ring.size(), ", ".join(out)])


func _watch(i: int, phase: String, mine: Array, lumi: CharacterBody3D, depot: Vector3, side: Vector3, r: float) -> void:
	var seconds := float(_arg("bodies-seconds", "60"))
	var body_s := 0.0
	var with_lumi := 0.0
	var with_bot := 0.0
	var things: Dictionary = {}
	var with_things := 0.0
	var stood := 0.0
	var going := 0.0
	var lumi_s := 0.0
	var lumi_held := 0.0
	var by_bot := 0.0
	var walked := 0.0
	var moved_by := 0.0
	var trail: Dictionary = {}
	var space := lumi.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1 | 4 | 32 | 64
	q.exclude = [lumi.get_rid()]
	# In the way: a few metres out from the scale, where the haulers come and go.
	var post: Vector3 = _crew.call("_free_spot", depot.rotated(side, 5.0 / r))
	lumi.call("place_on_sphere", _so.globe.terrain.ground(post), side)
	await _game(1.0)
	var t := 0.0
	var leg := 0.0
	var goal := post
	var was := lumi.global_position
	var step := 1.0 / 15.0
	var leg_n := 0
	while t < seconds:
		await process_frame
		await process_frame
		t += step
		var here := lumi.global_position
		var gone := here.distance_to(was)
		if phase == "walks":
			leg -= step
			if leg <= 0.0 or here.normalized().angle_to(goal) * r < 1.5:
				# Across the yard, at the robot that is furthest from him within reach.
				leg = 5.0
				leg_n += 1
				var pick: Dictionary = mine[leg_n % mine.size()]
				goal = _crew.call("unit_dir", pick)
				if goal.angle_to(depot) * r > 26.0:
					goal = depot.rotated(side.rotated(depot, leg_n * 2.1), 9.0 / r)
			var up := here.normalized()
			_stick.way = (goal - up * goal.dot(up)).normalized()
			walked += gone
			lumi_s += step
			if gone < 0.4 * step:
				lumi_held += step
				for hit: KinematicCollision3D in lumi.get("sphere_motor").hits:
					if hit.get_collider() is Node and (hit.get_collider() as Node).is_in_group("bot_solid"):
						by_bot += step
						break
		else:
			_stick.way = Vector3.ZERO
			moved_by += gone
		was = here
		for a: int in mine.size():
			var u: Dictionary = mine[a]
			var b: Node3D = u["bot"]
			if b == null or b.global_position.distance_to(here) > NEAR_M:
				trail.erase(u["name"])
				continue
			body_s += step
			if absf((here - b.global_position).dot(b.global_basis.y) - (float(b.get("visual").get("_floor_up")) if b.get("visual") != null else 0.0)) < 0.9 and _gap(u, here, LUMI_R * SHRINK) < 0.0:
				with_lumi += step
				if _hooks.call("has", "bodies-why"):
					print("[bodies]    lumi in %s %s speed %.1f" % [u["name"], u["mode"], b.get("moving_speed")])
			for c: int in range(a + 1, mine.size()):
				var other: Node3D = mine[c]["bot"]
				if other != null and other.global_position.distance_squared_to(b.global_position) < 5.0 and _both(u, mine[c]) < 0.0:
					with_bot += step
					if _hooks.call("has", "bodies-why"):
						print("[bodies]    %s %s %.1f in %s %s %.1f" % [u["name"], u["mode"], b.get("moving_speed"), mine[c]["name"], mine[c]["mode"], other.get("moving_speed")])
			var h := _half(u)
			box.size = Vector3(float(h[0]) * 2.0, 0.55, float(h[1]) + float(h[2])) * SHRINK
			q.transform = Transform3D(b.global_basis.orthonormalized(), b.global_transform * Vector3(0, 0.62 + (float(b.get("visual").get("_floor_up")) if b.get("visual") != null else 0.0), (float(h[2]) - float(h[1])) * 0.5))
			var met := false
			var deep := 0.0
			for hit: Dictionary in space.intersect_shape(q, 6):
				var o: Object = hit["collider"]
				if o == null or (o as Node).is_in_group("ground") or b.is_ancestor_of(o as Node) or (o as Node).is_in_group("bot_solid"):
					continue
				if not met:
					var pairs: PackedVector3Array = space.collide_shape(q, 8)
					for k: int in range(0, pairs.size(), 2):
						deep = maxf(deep, (pairs[k + 1] - pairs[k]).length())
				if deep < DEEP:
					break
				var name := _what(o)
				things[name] = float(things.get(name, 0.0)) + step
				if _hooks.call("has", "bodies-why") and not met:
					var inside: Vector3 = (_so.sites.sm.pad_xf(i) as Transform3D).affine_inverse() * b.global_position
					var hits: Array = []
					for z: float in [-0.7, 0.0, 0.6]:
						var top: Vector3 = b.global_transform * Vector3(0, 1.6, z)
						var ray: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(top, b.global_transform * Vector3(0, -0.3, z), 1 | 32 | 64))
						hits.append("%.2f" % (1.6 - top.distance_to(ray["position"])) if not ray.is_empty() else "-")
					var who: CollisionObject3D = o
					var part: Node = who.shape_owner_get_owner(who.shape_find_owner(int(hit["shape"])))
					print("[bodies]    tops %s lift %s shape %s %s" % [hits, b.get("visual").get("_floor_up") if b.get("visual") != null else "?", part.name if part != null else "", (part as CollisionShape3D).shape.get_debug_mesh().get_aabb() if part is CollisionShape3D and Engine.get_process_frames() % 20 < 2 else ""])
					print("[bodies]    %s %s %s at (%.0f, %.1f, %.0f) %.2f deep, speed %.2f held %.1f free %.1f in %s" % [phase, u["name"], u["mode"], inside.x, inside.y, inside.z, deep, b.get("moving_speed"), float(b.get("held_t")) if "held_t" in b else 0.0, float(b.get("free_t")) if "free_t" in b else 0.0, name])
				met = true
			if met:
				with_things += step
			if str(u["mode"]) in MODES and b.call("has_goal"):
				going += step
				var old: Array = trail.get(u["name"], [])
				old.append(b.get("dir"))
				trail[u["name"]] = old
				if old.size() > 45 and (old.pop_front() as Vector3).angle_to(b.get("dir")) * r < 0.3:
					stood += step
					if _hooks.call("has", "bodies-why"):
						print("[bodies]    stood %s %s goal %.1f m left %.1f points %d speed %.2f held %.1f free %.1f heaps %s" % [u["name"], u["mode"], (b.get("dir") as Vector3).angle_to(b.get("goal")) * r, b.call("distance_to_goal"), (b.get("path") as Array).size(), b.get("moving_speed"), b.get("held_t"), b.get("free_t"),
							(_crew.swarm.get("heaps") as Array).filter(func(h: Array) -> bool: return (h[0] as Vector3).angle_to(b.get("dir")) * r < float(h[1]) + 1.5).map(func(h: Array) -> String: return "%.1f of %.1f goal %.1f" % [(h[0] as Vector3).angle_to(b.get("dir")) * r, h[1], (h[0] as Vector3).angle_to(b.get("goal")) * r])])
			else:
				trail.erase(u["name"])
	_stick.way = Vector3.ZERO
	var names: Array = things.keys()
	names.sort_custom(func(x: String, y: String) -> bool: return things[x] > things[y])
	var most: PackedStringArray = []
	for n: String in names.slice(0, 7):
		most.append("%s %.1f" % [n, things[n]])
	print("[bodies] %s %d Lumi %s: %.0f robot-s; in Lumi %.1f, in a robot %.1f, in a thing %.1f (%s); stood %.1f of %.0f under way; Lumi %s" % [_so.sites.sm.planet_id, i, phase, body_s, with_lumi, with_bot, with_things, ", ".join(most), stood, going,
		"walked %.0f m, held %.1f of %.0f s (by a robot %.1f)" % [walked, lumi_held, lumi_s, by_bot] if phase == "walks" else "moved %.2f m" % moved_by])


func _bale(u: Dictionary, c: int) -> void:
	var fake: Dictionary = u.duplicate()
	fake["bot"] = null
	fake["rec"] = {"dir": _crew.grid.centers[c], "heading": Vector3.FORWARD, "cell": c}
	fake["log"] = (u["log"] as Dictionary).duplicate()
	fake["hopper"] = 100.0
	fake["carry"] = []
	_crew.call("_drop_bale", fake)
