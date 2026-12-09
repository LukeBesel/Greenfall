class_name FaunaTour
extends RefCounted
## [a6] Dev: every animal from the play camera in one rendered run (a globe load costs minutes).
##   --fauna-tour=PREFIX
##   --fauna-tour-list="cat,cat:sit,cat:sleep,pigeon,deer:graze,..."   species[:pose] (poses as --fauna-pose)
##   --fauna-tour-times=0.5,0.735        local times of day (noon, dusk)
##   --fauna-tour-start=S                wall seconds before the first stop (world settles)
##   --fauna-tour-burst=N                frames saved after the still, the animal let go (run with
##                                       --fixed-fps 10: each frame is 0.1 s of game time)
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
	await DevHooks.wait_wall(DevHooks.get_f("fauna-tour-start", 20.0))
	fa._hide_hud()
	var world: Node = fa.world
	var patch: Patch = world.get("patch")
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
	for ti: int in times.size():
		var tod: float = float(times[ti])
		var sky: Variant = world.get("sky_director")
		if sky is SkyDirector:
			(sky as SkyDirector).time_of_day = tod
			(sky as SkyDirector).spin = SkyDirector.spin_for_local_time(tod, patch.global_position)
			(sky as SkyDirector).frozen = true
		for item: String in list:
			var sid: String = item.get_slice(":", 0)
			var pose: String = item.get_slice(":", 1) if ":" in item else ""
			var a: Fauna.Animal = _nearest(fa, sid)
			var tag: String = "%s_%s_%d" % [sid, pose if pose != "" else "free", ti]
			if a == null:
				a = _conjure(fa, sid)
				if a:
					print("[tour] %s: none had come; one put down for the frame" % tag)
			if a == null:
				print("[tour] %s: none here (%s)" % [tag, str(fa.census())])
				continue
			a.hold = true
			if pose != "walk" and a.kind in ["bird", "heron"] and a.state in [Fauna.St.FLY, Fauna.St.LEAVE] and a.alt <= 0.05:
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
			for k: int in 16:
				var cand: Vector3 = a.pos + Vector3(cos(TAU * k / 16.0 + a.yaw), 0, sin(TAU * k / 16.0 + a.yaw)) * gap
				if not f.is_water(fa._hex_at(cand)) and not fa._props_blocked(cand, 0.6):
					lp = cand
					break
			lp.y = fa._ground_y(lp)
			var wp: Vector3 = fa._w(lp)
			var fwd: Vector3 = (fa._w(a.pos) - wp)
			fwd = (fwd - wp.normalized() * fwd.dot(wp.normalized())).normalized()
			patch.place_on_sphere(wp, fwd)
			cam.distance = 6.2
			cam.pitch = -0.32
			cam.reset_frame(fwd)
			cam.snap()
			(cam.get("camera") as Camera3D).current = true
			await _frames(tree, 6)
			print("[tour] %s: state %s, %.1f m from Lumi, pos %s, %s" % [tag, Fauna.St.keys()[a.state], a.pos.distance_to(fa._l(patch.global_position)), str(a.pos.snapped(Vector3(0.1, 0.1, 0.1))), _inside(fa, a)])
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
				close.fov = clampf(32.0 * (focus - eye).length() / back, 3.0, 32.0)
				eye = focus + (eye - focus).normalized() * back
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


static func _find_cam(n: Node) -> SphereCam:
	if n is SphereCam:
		return n as SphereCam
	for c: Node in n.get_children():
		var r: SphereCam = _find_cam(c)
		if r:
			return r
	return null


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
	if a.kind in ["school", "swim", "swarm"] or a.perch or a.state in [Fauna.St.FLY, Fauna.St.SOAR]:
		return "n/a (water / air / perch)"
	if fa._props_blocked(a.pos, r * 0.6):
		bits.append("IN A PROP (space grid)")
	if not fa._phys_clear(a.pos, r * 0.6):
		bits.append("IN A COLLIDER")
	return "clear" if bits.is_empty() else ", ".join(bits)
