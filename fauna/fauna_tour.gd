class_name FaunaTour
extends RefCounted
## [a6] Dev: every animal from the play camera in one rendered run (a globe load costs minutes).
##   --fauna-tour=PREFIX
##   --fauna-tour-list="cat,cat:sit,cat:sleep,pigeon,deer:graze,..."   species[:pose] (poses as --fauna-pose)
##       also asleep, drink, play, young, glide, tuck: waits for one that does it by itself (drink, glide: sends it)
##   --fauna-tour-times=0.5,0.735        local times of day (noon, dusk)
##   --fauna-tour-start=S                wall seconds before the first stop (world settles)
##   --fauna-tour-burst=N                frames saved after the still, the animal let go (run with
##                                       --fixed-fps 10: each frame is 0.1 s of game time)
##   --fauna-tour-settle=S               wall seconds at each new time of day before its first stop (they go to
##                                       sleep, wake, come out)
##   --fauna-tour-gap=M                  how far Lumi stands from the animal (default by kind)
## Per stop: Lumi is put GAP metres from the nearest animal of that species, facing it, the play
## camera behind him (PREFIX_<sp>_<pose>_<time>_play.png), then a close camera on the animal alone
## (.._close.png), then the burst from the play camera (.._b<k>.png). Prints a `[tour]` line per
## stop with the animal's state and what it stands in (FaunaSpace / colliders), and quits.
## Use with --life-clean=R,5 --life-grown --fauna-dense --fauna-lakes so everything is there.

const GAPS: Dictionary = {"cat": 3.0, "deer": 7.0, "quad": 5.5, "bird": 4.5, "heron": 6.0, "swim": 6.0, "school": 4.0,
	"hopper": 4.0, "frog": 2.6, "swarm": 2.8, "rat": 3.0}


static func run(fa: Fauna) -> void:
	var tree: SceneTree = fa.get_tree()
	var prefix: String = DevHooks.get_s("fauna-tour", "screenshots/fauna_tour/t")
	var list: PackedStringArray = DevHooks.get_s("fauna-tour-list", "cat,pigeon,sparrow,rat,rabbit,deer,fox,bee,songbird,fish,duck,frog,heron").split(",", false)
	var times: PackedStringArray = DevHooks.get_s("fauna-tour-times", "0.5,0.735").split(",", false)
	var burst: int = int(DevHooks.get_f("fauna-tour-burst", 0.0))
	GameState.flags["core_beats"] = range(0, 101)  # no story film over the pictures
	tree.root.disable_3d = true  # nothing to look at while they settle: the animals live on, much faster
	await DevHooks.wait_wall(DevHooks.get_f("fauna-tour-start", 20.0))
	fa._hide_hud()
	var world: Node = fa.world
	var patch: Patch = world.get("patch")
	var home: Vector3 = patch.global_position
	var cam: SphereCam = _find_cam(tree.root)
	if cam == null:
		print("[tour] no SphereCam: the tour needs the globe (--orbit)")
		tree.quit()
		return
	var close := Camera3D.new()
	close.top_level = true
	close.near = 0.05
	close.fov = 32.0
	fa.add_child(close)
	var taken: Dictionary = {}  # tag -> stops with it so far (an animal may be on the list twice)
	for ti: int in times.size():
		var tod: float = float(times[ti])
		var sky: Variant = world.get("sky_director")
		if sky is SkyDirector:
			(sky as SkyDirector).time_of_day = tod
			(sky as SkyDirector).spin = (sky as SkyDirector).phase_for(tod, patch.global_position)
			(sky as SkyDirector).frozen = true
		if ti > 0:
			await DevHooks.wait_wall_for(DevHooks.get_f("fauna-tour-settle", 0.0))
		for item: String in list:
			var sid: String = item.get_slice(":", 0)
			var pose: String = item.get_slice(":", 1) if ":" in item else ""
			if sid == "view":  # what a player sees here, all round: view:3 is the third bearing of six
				tree.root.disable_3d = false
				patch.place_on_sphere(home, patch.global_basis.z)
				var vup: Vector3 = home.normalized()
				var vf: Vector3 = (patch.global_basis.z - vup * patch.global_basis.z.dot(vup)).normalized().rotated(vup, TAU * float(pose) / 6.0)
				patch.place_on_sphere(home, vf)
				cam.distance = 6.2
				cam.pitch = -0.26
				cam.reset_frame(vf)
				cam.snap()
				(cam.get("camera") as Camera3D).current = true
				await _frames(tree, 6)
				DevHooks.save_viewport("%s_view_%s_%d.png" % [prefix, pose, ti])
				print("[tour] view %s_%d: %s" % [pose, ti, str(fa.census())])
				continue
			var doing: bool = pose in ["asleep", "drink", "play", "young", "glide", "tuck"]
			tree.root.disable_3d = true
			if patch.global_position.distance_to(home) > 20.0:  # the last stop led away from the spot
				patch.place_on_sphere(home, patch.global_basis.z)
				await _frames(tree, 60)
			var a: Fauna.Animal = await _doing(fa, tree, sid, pose) if doing else _nearest(fa, sid)
			tree.root.disable_3d = false
			var tag: String = "%s_%s_%d" % [sid, pose if pose != "" else "free", ti]
			taken[tag] = int(taken.get(tag, 0)) + 1
			if taken[tag] > 1:
				tag += "x%d" % taken[tag]
			if a == null and not doing:
				a = _conjure(fa, sid)
				if a:
					print("[tour] %s: none had come; one put down for the frame" % tag)
			if a == null:
				print("[tour] %s: none here (%s)" % [tag, str(fa.census())])
				continue
			a.hold = true
			if pose != "walk" and not doing and a.kind in ["bird", "heron"] and a.state in [Fauna.St.FLY, Fauna.St.LEAVE] and a.alt <= 0.05:
				a.state = Fauna.St.IDLE  # frozen on the first frame of a take-off: show it standing
			match pose:
				"sit": a.state = Fauna.St.SIT
				"groom": a.state = Fauna.St.GROOM
				"sleep": a.state = Fauna.St.SLEEP
				"graze": a.state = Fauna.St.GRAZE
				"walk": a.hold = false
			var gap: float = DevHooks.get_f("fauna-tour-gap", float(GAPS.get(a.kind, 4.0)))
			# Lumi on dry, open ground GAP metres from the animal (16 bearings, the first that is land).
			var lp: Vector3 = a.pos + Vector3(gap, 0, 0)
			var f: HexField = world.field
			var best_open: float = -1.0
			for k: int in 16:
				var cand: Vector3 = a.pos + Vector3(cos(TAU * k / 16.0 + a.yaw), 0, sin(TAU * k / 16.0 + a.yaw)) * gap
				if not f.is_water(fa._hex_at(cand)) and not fa._props_blocked(cand, 0.6):
					# ... with nothing between the play camera, six metres behind him, and the animal.
					var out: Vector3 = (cand - a.pos).normalized()
					cand.y = fa._ground_y(cand)
					var open: float = fa._view_clear(fa._w(a.pos + Vector3(0, 0.8, 0)), fa._w(cand + out * 6.0 + Vector3(0, 2.6, 0)))
					if open > best_open:
						best_open = open
						lp = cand
			lp.y = fa._ground_y(lp)
			var wp: Vector3 = fa._w(lp)
			var fwd: Vector3 = (fa._w(a.pos) - wp)
			fwd = (fwd - wp.normalized() * fwd.dot(wp.normalized())).normalized()
			patch.place_on_sphere(wp, fwd)
			cam.distance = 6.2
			cam.pitch = -0.32
			cam.reset_frame(fwd.rotated(wp.normalized(), 0.34))  # a little past it: straight behind Lumi he hides it
			cam.snap()
			(cam.get("camera") as Camera3D).current = true
			await _frames(tree, 40 if a.perch else 6)  # (the trees round a Lumi put down here are planted again first)
			print("[tour] %s: state %s, %.1f m from Lumi, pos %s, %s" % [tag, Fauna.St.keys()[a.state], a.pos.distance_to(fa._l(patch.global_position)), str(a.pos.snapped(Vector3(0.1, 0.1, 0.1))), _inside(fa, a) + ", lifted %.3f m, over it %s" % [a.step, _tops(fa, a)]])
			DevHooks.save_viewport("%s_%s_play.png" % [prefix, tag])
			# Close: the animal alone, three-quarter front, a body length or two away.
			var size: float = maxf(fa._body_size(a), 0.25)
			var up: Vector3 = fa._w(a.pos).normalized()
			var focus: Vector3 = fa._w(a.pos) + up * size * 0.45
			var side: Vector3 = fwd.cross(up).normalized()
			var eye: Vector3 = focus - fwd * size * 3.2 + side * size * 2.0 + up * size * 1.1
			close.fov = 32.0
			if a.kind in Fauna.NEAR_CAM_KINDS:
				# Birds are not drawn within NEAR_CAM_M of a camera: stand back and zoom.
				var back: float = Fauna.NEAR_CAM_M + 3.6
				close.fov = clampf((60.0 if a.perch else 32.0) * (focus - eye).length() / back, 3.0, 32.0)
				eye = focus + (eye - focus).normalized() * back
				if a.perch:  # from under it, as a player looks up, on the side where no wall is in the way
					var open_m: float = -1.0
					for k: int in 12:
						var from: Vector3 = focus + fwd.rotated(up, TAU * k / 12.0) * (Fauna.NEAR_CAM_M + 1.0) - up * 0.9
						var clear: float = fa._view_clear(focus, from)
						if clear > open_m + 0.01:
							open_m = clear
							eye = from
					close.fov = clampf(rad_to_deg(size / (Fauna.NEAR_CAM_M + 1.0)) * 3.0, 6.0, 32.0)
			close.global_transform = Transform3D(Basis.looking_at(focus - eye, up), eye)
			close.current = true
			await _frames(tree, 3)
			DevHooks.save_viewport("%s_%s_close.png" % [prefix, tag])
			(cam.get("camera") as Camera3D).current = true
			a.hold = false
			for b: int in burst:
				await _frames(tree, 2)
				DevHooks.save_viewport("%s_%s_b%d.png" % [prefix, tag, b])
	tree.quit()


## An animal of the species that is doing it now, by itself; waits up to 40 s of game time.
static func _doing(fa: Fauna, tree: SceneTree, sid: String, pose: String) -> Fauna.Animal:
	var until: float = fa.age + 40.0
	while _nearest(fa, sid) == null:
		if fa.age > until - 20.0:
			return null
		await tree.process_frame
	while fa.age < until:
		for a: Fauna.Animal in fa.animals:
			if a.sp != sid or a.state == Fauna.St.LEAVE or a.pos.distance_to(fa._lumi_pos) > 60.0:
				continue
			match pose:
				"asleep":
					if a.act == "sleep" and a.act_t < -4.0:
						return a
				"young":
					if a.young and a.guide != null:
						return a
				"play":
					if a.act in ["chase", "flee_play"]:
						return a
				"tuck":
					a.state = Fauna.St.TUCK
					return a
				"glide":
					if a.state == Fauna.St.FLY and a.alt > 0.5 and a.pos.distance_to(a.target) > 5.0:
						return a
					if a.state == Fauna.St.PERCH:
						FaunaLife.glide(fa, a)
				"drink":
					if a.act == "drink" and a.act_t < 3.5:
						return a
					if a.act == "" and not a.young and not a.state in FaunaLife.BUSY:
						var w: Vector3 = FaunaLife.water_spot(fa, a)
						if w != Vector3.INF:
							FaunaLife._go(a, "to_drink", w, 26.0)
		await tree.process_frame
	return null


static func _find_cam(n: Node) -> SphereCam:
	if n is SphereCam:
		return n as SphereCam
	for c: Node in n.get_children():
		var r: SphereCam = _find_cam(c)
		if r:
			return r
	return null


## The solid tops over the land right where it stands: height and node.
static func _tops(fa: Fauna, a: Fauna.Animal) -> String:
	var out: PackedStringArray = []
	var skip: Array[RID] = []
	for k: int in 6:
		var q := PhysicsRayQueryParameters3D.create(fa._w(a.pos + Vector3(0, 1.5, 0)), fa._w(a.pos - Vector3(0, 0.3, 0)), PhysLayers.WORLD | PhysLayers.PROP)
		q.exclude = skip
		var hit: Dictionary = fa.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			break
		skip.append(hit["rid"])
		out.append("%.3f %s" % [fa._l(hit["position"]).y - a.pos.y, str((hit["collider"] as Node).get_path()).right(70)])
	return "[" + "; ".join(out) + "]"


static func _frames(tree: SceneTree, n: int) -> void:
	for i: int in n:
		await tree.process_frame


static func _nearest(fa: Fauna, sid: String) -> Fauna.Animal:
	var best: Fauna.Animal = null
	for a: Fauna.Animal in fa.animals:
		if a.sp == sid and a.state != Fauna.St.LEAVE and (best == null or a.pos.distance_to(fa._lumi_pos) < best.pos.distance_to(fa._lumi_pos)):
			best = a
	return best


## None of that species came by itself (deer want the edge of a wide clean area, herons a shore):
## the spawner is asked for one on a hex near Lumi, by its own rules for where it may stand.
static func _conjure(fa: Fauna, sid: String) -> Fauna.Animal:
	for ring: int in 7:
		for k: int in 8:
			var p: Vector3 = fa._lumi_pos + Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0)) * (6.0 + 8.0 * ring)
			var h: int = fa._hex_at(p)
			if h >= 0 and fa._spawn("tour_%s_%d_%d" % [sid, ring, k], {"sp": sid, "hex": h}):
				var a: Fauna.Animal = fa.animals[-1]
				a.hold = true  # the planner would send it away at once (it did not come by the rules)
				return a
	return null


## What the animal stands in, if anything: the prop grid and the physics world.
static func _inside(fa: Fauna, a: Fauna.Animal) -> String:
	var r: float = FaunaSpace.radius_of(a.sp, a.kind)
	var bits: PackedStringArray = []
	if a.perch:
		return "%.1f m up, %s" % [a.pos.y - fa._ground_y(a.pos), _under(fa, a)]
	if a.kind in ["school", "swim", "swarm"] or a.state in [Fauna.St.FLY, Fauna.St.SOAR]:
		return "n/a (water / air / perch)"
	if fa._props_blocked(a.pos, r * 0.6):
		bits.append("IN A PROP (space grid)")
	if not fa._phys_clear(a.pos, r * 0.6):
		bits.append("IN A COLLIDER")
	return "clear" if bits.is_empty() else ", ".join(bits)


## What a perched bird sits on, as it is drawn now: the nearest bough of a tree.
static func _under(fa: Fauna, a: Fauna.Animal) -> String:
	var best: float = INF
	var what: String = "no tree"
	for n: Node in fa.world.find_children("tree_*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		var bs: Array[Vector4] = FaunaSpace.boughs(mm.mesh)
		for i: int in mm.visible_instance_count:
			var xf: Transform3D = mm.get_instance_transform(i)
			if xf.basis.get_scale().y < 0.05:
				continue
			for b: Vector4 in bs:
				var d: float = fa._l((n as Node3D).global_transform * (xf * Vector3(b.x, b.y, b.z))).distance_to(a.pos)
				if d < best:
					best = d
					what = "%.2f m from a bough of a %s" % [d, n.name]
	return what
