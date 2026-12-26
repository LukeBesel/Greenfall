class_name FxBurst
extends RefCounted
## [fx] Frame bursts of the core loop from the play camera, to LOOK at how the job feels
## (docs/archive/HELPERS.md track A5). A rendered run with --fixed-fps 30:
##   --fx-burst=/abs/dir [--fx-burst-only=scoop,bale,sell,hex,robot] [--fx-burst-every=3]
## plays each moment with real key events and saves every Nth frame as <seq>_NN.png:
##   scoop  Lumi walks into junk with the scoop held (pieces lift, fly in, the chest fills)
##   --fx-burst-close films the bale press near him, round from his face to the side he looks back over.
##   Headless with --audio-capture=DIR it saves no pictures but records the same moments' sound.
##   bale   a nearly full chest, the bale key: the press stroke and the bale coming out
##   sell   the bale picked up, carried and put on the scale
##   hex    a hex a few pieces short of clean: the last pieces go and the hex finishes
##   robot  a Scoopie working next to Lumi
##   guide  the one guide (beam, ring, arrows) seen from 40, 18 and 6 m (add --orbit-time=T for the hour)
##   mood   the reaction --machine-mood=ID of the bin, scale, bench or Bot Bay (story/machine_moods.gd), Lumi 3 m before it
## tools/fx_sheet.py makes contact sheets of the folder. Prints [fx-burst] lines.

const TAG: String = "[fx-burst]"

static var _dir: String = ""
static var _every: int = 3
static var _home := Vector3.ZERO  # where Lumi stood at the start (the open yard)
static var _silent: bool = false  # headless with --audio-capture: the same moments for their sound, no pictures
static var _cam: Camera3D         # --fx-burst-close
static var _cell: int = -1        # the open junk hex the moments are played in


## An open junk hex away from the yard's machines (--fx-burst-cell=N picks it): land, laid, not
## clean, with plenty Lumi can lift, 30-70 m from the scale. Lumi is put at its near edge.
static func _stage(skip: int = -1) -> int:
	var f: SphereField = WalkHome.so.globe.field
	var depot: Node3D = WalkHome.w.get("depot") as Node3D
	var best: int = int(DevHooks.get_f("fx-burst-cell", -1.0)) if skip < 0 else -1
	if best < 0:
		var bd: float = INF
		for c: int in f.hexes_near(_home, 8):
			if c == skip or f.materialized[c] == 0 or f.hex_water[c] == 1 or f.hex_clean[c] == 1 or f.hex_hub[c] == 1:
				continue
			var n: int = 0
			for pid: int in f.hex_pieces[c]:
				if f.piece_alive[pid] == 1 and Pace.can_lift(f, pid):
					n += 1
			var d: float = f.hex_center(c).distance_to(depot.global_position)
			var from: float = f.hex_center(c).distance_to(_cell_pos(skip)) if skip >= 0 else absf(d - 45.0)
			if n >= 50 and d > 30.0 and from < bd:
				bd = from
				best = c
	if best >= 0:
		WalkHome.p.global_position = _home if skip < 0 else WalkHome.p.global_position
		_stand_by(best, f.hex_size * 0.75)
	print("%s stage: cell %d" % [TAG, best])
	return best


static func _cell_pos(c: int) -> Vector3:
	return WalkHome.so.globe.field.hex_center(c) if c >= 0 else _home


static func run_dev(so: SliceOrbit) -> void:
	_dir = DevHooks.get_s("fx-burst", "")
	_silent = DisplayServer.get_name() == "headless"
	if _dir == "" or (_silent and not DevHooks.has("audio-capture")):
		print("%s needs a rendered run and a folder" % TAG)
		return
	DirAccess.make_dir_recursive_absolute(_dir)
	RenderingServer.render_loop_enabled = false  # drawn only for its bursts: far quicker without a graphics card
	_every = maxi(1, int(DevHooks.get_f("fx-burst-every", 3.0)))
	WalkHome._bind(so)
	await WalkHome.tree.create_timer(6.0).timeout
	if not await WalkHome._wait_world():
		print("%s FAIL: no world" % TAG)
		WalkHome.tree.quit(1)
		return
	WalkHome._base_state()
	var p: Patch = WalkHome.p
	for k: int in 240:
		if p.input.enabled:
			break
		await WalkHome.tree.create_timer(0.5).timeout
	_home = p.global_position
	var only: PackedStringArray = DevHooks.get_s("fx-burst-only", "scoop,bale,sell,hex,robot").split(",", false)
	await WalkHome._tap("tool_scoop")
	for seq: String in only:
		print("%s %s" % [TAG, seq])
		match seq:
			"scoop": await _scoop()
			"bale": await _bale()
			"sell": await _sell()
			"hex": await _hex()
			"robot": await _robot()
			"guide": await _guide()
			"hexline": await _hexline()
			"mood": await _mood()
	print("%s done" % TAG)
	WalkHome.tree.quit(0)


static func _mood() -> void:
	var id: String = DevHooks.get_s("machine-mood", "burp")
	var moods := MachineMoods.live
	moods._dev_t = INF
	var m: Node3D = WalkHome.w.get("depot") as Node3D
	if id in ["gnome", "duck", "spanner"]:
		m = moods._nearest("yard_bench", 200.0)
	elif id in ["knock", "claw"]:
		m = BotBay.of(WalkHome.w)
	var at: Vector3 = (m as Depot).bin_world() if m is Depot else m.global_position
	var front: Vector3 = (m.global_position - at).normalized() if m is Depot else m.global_basis.z.normalized()
	var side: Vector3 = front.cross(at.normalized())
	WalkHome._stand(at + front * 3.0 + side * 1.1, at + side * 1.1)  # beside it, so that he does not hide it
	_snap()
	await WalkHome.tree.create_timer(1.5).timeout
	moods.react(id, m)
	await _grab(id, int(DevHooks.get_f("fx-burst-frames", 50.0)))


## Saves `n` frames (every `_every`th rendered frame) as <name>_NN.png.
static func _grab(name: String, n: int) -> void:
	if _silent:
		await WalkHome.tree.create_timer(n / 30.0).timeout
		return
	if DevHooks.has("fx-burst-close"):
		_cam = Camera3D.new()
		_cam.fov = 30.0
		WalkHome.p.add_child(_cam)
		_cam.current = true
		(WalkHome.w.get("hud") as CanvasLayer).visible = false
	RenderingServer.render_loop_enabled = true
	for i: int in n:
		if _cam:
			for label: Node in WalkHome.tree.root.find_children("*", "Label3D", true, false):  # floating hints, not signs
				if (label as Label3D).billboard != BaseMaterial3D.BILLBOARD_DISABLED:
					(label as Label3D).visible = false
			# In front of him, and round to the side he looks back over once the bale is out.
			var yaw := lerpf(-0.2, 1.35, smoothstep(1.2, 1.9, i / 30.0))
			_cam.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.62, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0.45, -3.3))
			_cam.transform = _cam.transform.looking_at(Vector3(0, 0.6, 0.1))
		for k: int in _every:
			await RenderingServer.frame_post_draw
		var img: Image = WalkHome.tree.root.get_texture().get_image()
		img.save_png("%s/%s_%02d.png" % [_dir, name, i])
	RenderingServer.render_loop_enabled = false


## The junk hex nearest Lumi that still has liftable pieces; -1 if none.
static func _junk_hex(skip: int = -1) -> int:
	var f: SphereField = WalkHome.so.globe.field
	var p: Patch = WalkHome.p
	var best: int = -1
	var bd: float = INF
	for pid: int in f.pieces_within(p.global_position, 40.0):
		if f.piece_alive[pid] != 1 or not Pace.can_lift(f, pid) or f.piece_hex[pid] == skip:
			continue
		var d: float = f.piece_pos[pid].distance_to(p.global_position)
		if d < bd:
			bd = d
			best = f.piece_hex[pid]
	return best


## Lumi a few steps outside hex `h`, facing its centre.
static func _stand_by(h: int, back: float) -> void:
	var f: SphereField = WalkHome.so.globe.field
	var c: Vector3 = f.hex_center(h)
	var up: Vector3 = c.normalized()
	var away: Vector3 = WalkHome.p.global_position - c
	away = away - up * away.dot(up)
	away = away.normalized() if away.length() > 0.05 else -SphereGrid.frame(up).z
	WalkHome._stand(c + away * back, c)
	_snap()


## Lumi `back` m before the nearest liftable piece (of hex h, or any), facing it. False if none.
static func _stand_at_piece(back: float, h: int = -1) -> bool:
	var f: SphereField = WalkHome.so.globe.field
	var p: Patch = WalkHome.p
	var best: int = -1
	var bd: float = INF
	for pid: int in f.pieces_within(p.global_position, 60.0):
		if f.piece_alive[pid] != 1 or not Pace.can_lift(f, pid) or (h >= 0 and f.piece_hex[pid] != h):
			continue
		var d: float = f.piece_pos[pid].distance_to(p.global_position)
		if d < bd:
			bd = d
			best = pid
	if best < 0:
		return false
	var at: Vector3 = f.piece_pos[best]
	var up: Vector3 = at.normalized()
	var away: Vector3 = p.global_position - at
	away = away - up * away.dot(up)
	away = away.normalized() if away.length() > 0.05 else -SphereGrid.frame(up).z
	WalkHome._stand(at + away * back, at)
	return true


static func _scoop() -> void:
	_cell = _stage()
	if _cell < 0 or not _stand_at_piece(2.2, _cell):
		print("%s scoop: no junk near" % TAG)
		return
	_snap()
	WalkHome.p.compartment.take_all()
	await WalkHome._frames(40)
	WalkHome._send("scoop", true)
	await _grab("scoop", 12)  # standing: the first pieces come in
	WalkHome._send("move_forward", true)
	for k: int in 3:  # walking in: short steps, as a player sweeps (and so the chest never fills)
		await _grab("scoop%d" % (k + 1), 12)
		WalkHome.p.compartment.take_all()
	WalkHome._send("move_forward", false)
	await _grab("scoop4", 12)
	WalkHome._send("scoop", false)
	var tr: Node = WalkHome.p.pickup_fx.get_node_or_null("CleanTrail")
	if tr:
		print("%s trail: %d discs, under Lumi %.2f" % [TAG, int(tr.get("stamps")), float(tr.call("swept_at", WalkHome.p.global_position))])


static func _bale() -> void:
	var p: Patch = WalkHome.p
	var cap: float = p.capacity()
	p.compartment.take_all()
	p.compartment.add("metal", cap * 0.95)
	EventBus.compartment_changed.emit(p.compartment.fill, cap)
	p.model.set_fill(0.95, [0.9, 1.0])
	await WalkHome._frames(20)
	WalkHome._send("cube", true)
	await WalkHome._frames(3)
	WalkHome._send("cube", false)
	print("%s bale: %.3f s into the press, %.3f s into the sound" % [TAG, Patch.CUBE_TIME - p._cubing, _sound_s()])
	await _grab("bale", int(DevHooks.get_f("fx-burst-frames", 30.0)))


## How far a --audio-capture recording has got.
static func _sound_s() -> float:
	for n: Node in Audio.get_children():
		if n.has_method("_drain") and "_data" in n:
			n.call("_drain")
			return ((n.get("_data") as Dictionary)["master"] as PackedByteArray).size() / 4.0 / AudioServer.get_mix_rate()
	return 0.0


static func _sell() -> void:
	var p: Patch = WalkHome.p
	var c: JunkCube = p.nearest_loose_cube()
	if c == null:
		print("%s sell: no bale to carry" % TAG)
		return
	var depot: Depot = WalkHome.w.get("depot") as Depot
	var pad: Vector3 = depot.global_position
	var up: Vector3 = pad.normalized()
	# E picks the bale up where it lies; then Lumi is put 6 m from the scale on the yard's side
	# and carries it in.
	var away: Vector3 = p.global_position - c.global_position
	away = (away - up * away.dot(up))
	away = away.normalized() if away.length() > 0.05 else SphereGrid.frame(up).x
	WalkHome._stand(c.global_position + away * 1.0, c.global_position)
	await WalkHome._frames(20)
	await WalkHome._tap("interact")
	await WalkHome._frames(20)
	# The bin's body is where a player walks to; the scale's plate takes the bale off his back.
	var bin: Variant = Objectives.bin_point(WalkHome.w)
	var goal: Vector3 = bin if bin is Vector3 else pad
	var gu: Vector3 = goal.normalized()
	var side: Vector3 = _home - goal
	side = (side - gu * side.dot(gu)).normalized()
	WalkHome._stand(goal + side * 7.0, goal)
	_snap()
	await WalkHome._frames(20)
	var cashed0: int = int(GameState.stats.get("cubes_cashed", 0))
	print("%s sell: carrying %d, %.1f m to the bin, %.1f m to the scale plate (radius %.1f)" % [TAG, p.carried.size(), p.global_position.distance_to(goal), p.global_position.distance_to(pad), depot.pad_radius])
	WalkHome._send("move_forward", true)
	await _grab("carry", 10)
	for k: int in 400:  # walk in until the scale takes the bale
		if int(GameState.stats.get("cubes_cashed", 0)) > cashed0 or p.carried.is_empty():
			break
		await WalkHome.tree.physics_frame
	WalkHome._send("move_forward", false)
	_every = 2
	await _grab("sell", 30)
	_every = maxi(1, int(DevHooks.get_f("fx-burst-every", 3.0)))
	print("%s sell: bales cashed %d" % [TAG, int(GameState.stats.get("cubes_cashed", 0)) - cashed0])


static func _hex() -> void:
	var f: SphereField = WalkHome.so.globe.field
	var p: Patch = WalkHome.p
	var h: int = _stage(_cell) if _cell >= 0 else _stage()
	if h < 0:
		print("%s hex: no junk near" % TAG)
		return
	# Down to its last pieces: everything Lumi can't lift, then all but the six nearest.
	var alive: Array[int] = []
	for pid: int in f.hex_pieces[h]:
		if f.piece_alive[pid] != 1:
			continue
		if Pace.can_lift(f, pid):
			alive.append(pid)
		else:
			WalkHome.so.collect_piece(pid)
	_stand_by(h, f.hex_size * 1.3)
	alive.sort_custom(func(a: int, b: int) -> bool: return f.piece_pos[a].distance_to(p.global_position) > f.piece_pos[b].distance_to(p.global_position))
	while alive.size() > 1 and f.removed_fraction(h) < 0.9:
		WalkHome.so.collect_piece(alive.pop_front())
	print("%s hex %d at %.0f%%, %d pieces left" % [TAG, h, f.removed_fraction(h) * 100.0, alive.size()])
	p.compartment.take_all()
	_stand_at_piece(2.0, h)
	_snap()
	await WalkHome._frames(30)
	WalkHome._send("scoop", true)
	# Piece by piece, as a player would, until the hex counts; then the frames of the finish.
	var n0: int = f.cleaned_count
	for k: int in 40:
		if f.cleaned_count > n0 or not _stand_at_piece(1.3, h):
			break
		p.compartment.take_all()
		if k < 1:
			await _grab("hexw", 8)
		for j: int in 40:
			await WalkHome.tree.physics_frame
			if f.cleaned_count > n0:
				break
	WalkHome._send("scoop", false)
	print("%s hex %d clean=%s after the scoops" % [TAG, h, str(f.cleaned_count > n0)])
	_every = 2
	await _grab("hex", 30)
	_every = maxi(1, int(DevHooks.get_f("fx-burst-every", 3.0)))


static func _robot() -> void:
	var yard: Vector3 = WalkHome.so.bench_position()
	WalkHome._stand(yard + WalkHome._north(yard) * 4.0, yard)
	# The near Scoopie that is working (or any near robot), after it had time to reach its hex.
	Engine.time_scale = 4.0
	await WalkHome.tree.create_timer(60.0).timeout
	Engine.time_scale = 1.0
	var r: SphereBot = null
	for n: Node in WalkHome.tree.root.find_children("*", "SphereBot", true, false):
		var b: SphereBot = n as SphereBot
		if r == null or (b.working and not r.working):
			r = b
	if r == null:
		print("%s robot: no SphereBot in the world" % TAG)
		return
	print("%s robot working=%s at %.0f m" % [TAG, str(r.working), r.global_position.distance_to(WalkHome.p.global_position)])
	var up: Vector3 = r.global_position.normalized()
	WalkHome._stand(r.global_position + SphereGrid.frame(up).x * 3.5, r.global_position)
	_snap()
	await _grab("robot", 40)



## The play camera behind Lumi, looking where he looks (the camera keeps its own heading otherwise).
static func _snap() -> void:
	var p: Patch = WalkHome.p
	var cam: SphereCam = WalkHome.so.cam
	cam.frame = SphereMath.basis_from_up_fwd(p.global_position.normalized(), p.forward())
	cam.snap()


## The outline of the goal's hex ("Clean the glowing hex") from 25, 12 and 5 m outside its border.
static func _hexline() -> void:
	await WalkHome._goto("hex")
	var h: int = WalkHome.ob.target_hex
	if h < 0:
		print("%s hexline: the goal has no hex" % TAG)
		return
	var f: SphereField = WalkHome.so.globe.field
	var c: Vector3 = f.hex_center(h)
	var up: Vector3 = c.normalized()
	var side: Vector3 = _home - c
	side = side - up * side.dot(up)
	side = side.normalized() if side.length() > 0.5 else SphereGrid.frame(up).x
	for d: float in [25.0, 12.0, 5.0]:
		WalkHome._stand(c + side * (f.hex_size * 0.6 + d), c)
		_snap()
		await WalkHome.tree.create_timer(3.0).timeout
		var keep: int = _every
		_every = 1
		await _grab("hexline%02d" % int(d), 1)
		var ol: ObjectiveHex = WalkHome.ob.outline
		var mi: MeshInstance3D = ol.get("_mi")
		var cam: Camera3D = WalkHome.tree.root.get_camera_3d()
		var on: int = 0
		var all: int = 0
		var vp: Rect2 = WalkHome.tree.root.get_visible_rect()
		if mi and mi.mesh and cam:
			for v: Vector3 in mi.mesh.get_faces():
				all += 1
				var wp: Vector3 = mi.global_transform * v
				if not cam.is_position_behind(wp) and vp.has_point(cam.unproject_position(wp)):
					on += 1
		print("%s hexline %d m: outline hex %d visible %s alpha %.2f, %d of %d vertices on screen, mat alpha %s tint %s, Lumi %.1f m from the hex centre" % [TAG, int(d), ol.hex, str(ol.is_visible_in_tree()), float(ol.get("_alpha")), on, all,
			str((ol.get("_mat") as ShaderMaterial).get_shader_parameter("alpha")), str((ol.get("_mat") as ShaderMaterial).get_shader_parameter("tint")), WalkHome.p.global_position.distance_to(c)])
		_every = keep
	if DevHooks.has("fx-burst-xray"):  # the same view with the line drawn through everything: where is it?
		var m: ShaderMaterial = WalkHome.ob.outline.get("_mat")
		var sh := Shader.new()
		sh.code = m.shader.code.replace("depth_draw_never", "depth_draw_never, depth_test_disabled")
		m.shader = sh
		_every = 3
		await _grab("hexlinex", 1)
		var lp: Patch = WalkHome.p
		var mi2: MeshInstance3D = WalkHome.ob.outline.get("_mi")
		var lo: float = INF
		var hi: float = -INF
		for v: Vector3 in mi2.mesh.get_faces():
			var r: float = (mi2.global_transform * v).length()
			lo = minf(lo, r)
			hi = maxf(hi, r)
		print("%s xray: the line's height above Lumi's origin %.2f..%.2f m" % [TAG, lo - lp.global_position.length(), hi - lp.global_position.length()])
	print("%s hexline: hex %d at %.0f%%" % [TAG, h, f.removed_fraction(h) * 100.0])


static func _guide() -> void:
	var way: Variant = WalkHome.ob.waypoint_target()
	for k: int in 40:
		if way is Vector3:
			break
		await WalkHome.tree.create_timer(0.5).timeout
		way = WalkHome.ob.waypoint_target()
	if not (way is Vector3):
		print("%s guide: the goal has no place to point at" % TAG)
		return
	var at: Vector3 = way
	var up: Vector3 = at.normalized()
	var side: Vector3 = _home - at
	side = side - up * side.dot(up)
	side = side.normalized() if side.length() > 0.5 else SphereGrid.frame(up).x
	for d: float in [40.0, 18.0, 6.0]:
		WalkHome._stand(at + side * d, at)
		_snap()
		await WalkHome.tree.create_timer(3.0).timeout  # the guide holds, then fades in
		var keep: int = _every
		_every = 1
		await _grab("guide%02d" % int(d), 1)
		_every = keep
	print("%s guide: at %s" % [TAG, str(at)])

# --- [fx] --fx-walk: the clean trail and the hex's wipe, played with real keys (headless) ----------
## Lumi scoops in an open junk hex: the ground map is swept where a piece was taken and not where
## junk still lies; then a hex is finished: the wipe starts at that hex and ends. [fx-walk] lines,
## exit 1 on a failure. In tools/check_exit.sh.

static var _fails: int = 0


static func _check(ok: bool, what: String) -> void:
	print("[fx-walk] %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		_fails += 1


## --fx-outline-probe (headless): where the goal hex's outline is drawn against where Lumi stands.
static func run_outline_probe(so: SliceOrbit) -> void:
	WalkHome._bind(so)
	await WalkHome.tree.create_timer(6.0).timeout
	await WalkHome._wait_world()
	WalkHome._base_state()
	_home = WalkHome.p.global_position
	await WalkHome._goto("hex")
	var ob: Objectives = WalkHome.ob
	var f: SphereField = so.globe.field
	var h: int = ob.target_hex
	var c: Vector3 = f.hex_center(h)
	var up: Vector3 = c.normalized()
	var side: Vector3 = _home - c
	side = (side - up * side.dot(up)).normalized()
	WalkHome._stand(c + side * (f.hex_size * 0.6 + 5.0), c)
	await WalkHome.tree.create_timer(3.0).timeout
	var ol: ObjectiveHex = ob.outline
	var mi: MeshInstance3D = ol.get("_mi")
	var ab: AABB = mi.mesh.get_aabb() if mi and mi.mesh else AABB()
	var lumi_y: float = (ol.global_transform.affine_inverse() * WalkHome.p.global_position).y
	print("[outline] hex %d want %d shown %d visible %s in_tree_visible %s alpha %.2f hud %s" % [h, int(ol.get("_want")), ol.hex, str(ol.visible), str(ol.is_visible_in_tree()), float(ol.get("_alpha")), str(WalkHome.w.hud.visible)])
	print("[outline] mesh y %.2f..%.2f (its frame), Lumi's feet at y %.2f, size %s, hub hex %s, hex at home %d" % [ab.position.y, ab.end.y, lumi_y, str(ab.size), str(f.hex_hub[h]), f.hex_at(_home)])
	WalkHome.tree.quit(0)


static func run_walk(so: SliceOrbit) -> void:
	WalkHome._bind(so)
	await WalkHome.tree.create_timer(6.0).timeout
	if not await WalkHome._wait_world():
		print("[fx-walk] FAIL: no world")
		WalkHome.tree.quit(1)
		return
	WalkHome._base_state()
	var p: Patch = WalkHome.p
	for k: int in 240:
		if p.input.enabled:
			break
		await WalkHome.tree.create_timer(0.5).timeout
	_home = p.global_position
	await WalkHome._tap("tool_scoop")
	var f: SphereField = so.globe.field
	var tr: CleanTrail = p.pickup_fx.get_node_or_null("CleanTrail") as CleanTrail
	_check(tr != null, "Lumi's pickup node carries the clean trail")
	var mat: ShaderMaterial = so.globe.streamer.material as ShaderMaterial
	_cell = _stage()
	_check(_cell >= 0 and _stand_at_piece(1.4, _cell), "an open junk hex with pieces to lift (cell %d)" % _cell)
	for k: int in 600:  # the map is drawn round Lumi over a few frames
		if tr.swept_at(p.global_position) >= 0.0:
			break
		await WalkHome.tree.process_frame
	_check(tr.swept_at(p.global_position) >= 0.0 and float(mat.get_shader_parameter("trail_size")) > 0.0, "the ground reads a trail map round Lumi")
	# The piece in front of him, and one of the same hex far from it that stays.
	var near: int = -1
	var far: int = -1
	for pid: int in f.hex_pieces[_cell]:
		if f.piece_alive[pid] != 1:
			continue
		var d: float = f.piece_pos[pid].distance_to(p.global_position)
		if Pace.can_lift(f, pid) and (near < 0 or d < f.piece_pos[near].distance_to(p.global_position)):
			near = pid
		if far < 0 or d > f.piece_pos[far].distance_to(p.global_position):
			far = pid
	_check(tr.swept_at(f.piece_pos[near]) < 0.05, "before the scoop the ground under the piece is as it lay (%.2f)" % tr.swept_at(f.piece_pos[near]))
	# Hold the scoop until a piece of this hex is gone (big ones go in bites): that one is watched.
	var was: Dictionary = {}
	for pid: int in f.hex_pieces[_cell]:
		if f.piece_alive[pid] == 1:
			was[pid] = true
	var seen: int = 0
	var gone: int = -1
	WalkHome._send("scoop", true)
	for k: int in 900:
		await WalkHome.tree.physics_frame
		seen = maxi(seen, p.pickup_fx.active_count())
		for pid: int in was:
			if f.piece_alive[pid] == 0:
				gone = pid
		if gone >= 0:
			break
		if k % 120 == 119:
			p.compartment.take_all()
	WalkHome._send("scoop", false)
	await WalkHome._frames(10)
	var near_at: Vector3 = f.piece_pos[gone] if gone >= 0 else f.piece_pos[near]
	_check(gone >= 0 and seen > 0, "the held scoop takes a piece (it flies in: %d in the air at most)" % seen)
	for k: int in 60:  # [merge] the sweep paints over a few frames; a busy runner needs more of them
		if tr.swept_at(near_at) > 0.9:
			break
		await WalkHome._frames(5)
	_check(tr.swept_at(near_at) > 0.9, "where it lay the ground is swept (%.2f)" % tr.swept_at(near_at))
	_check(f.piece_alive[far] == 1 and tr.swept_at(f.piece_pos[far]) < 0.5, "junk still lying %.0f m off keeps its dirt (%.2f)" % [f.piece_pos[far].distance_to(near_at), tr.swept_at(f.piece_pos[far])])
	# Finish the hex: everything but a few pieces goes (dev), Lumi takes the last ones.
	for pid: int in f.hex_pieces[_cell]:
		if f.piece_alive[pid] == 1 and not Pace.can_lift(f, pid):
			so.collect_piece(pid)
	var alive: Array[int] = []
	for pid: int in f.hex_pieces[_cell]:
		if f.piece_alive[pid] == 1:
			alive.append(pid)
	while alive.size() > 1 and f.removed_fraction(_cell) < 0.9 and f.hex_clean[_cell] == 0:
		so.collect_piece(alive.pop_back())
	var wiped: Array = [-1.0]
	EventBus.hex_cleaned.connect(func(hid: int, _c: Vector3, _b: BigNum) -> void:
		if hid == _cell:
			wiped[0] = float(mat.get_shader_parameter("reveal_cell")), CONNECT_ONE_SHOT)
	WalkHome._send("scoop", true)
	for k: int in 60:
		if f.hex_clean[_cell] == 1 or not _stand_at_piece(1.3, _cell):
			break
		p.compartment.take_all()
		for j: int in 40:
			await WalkHome.tree.physics_frame
			if f.hex_clean[_cell] == 1:
				break
	WalkHome._send("scoop", false)
	_check(f.hex_clean[_cell] == 1, "Lumi's last scoops finish the hex")
	await WalkHome.tree.process_frame
	_check(int(float(mat.get_shader_parameter("reveal_cell"))) == _cell or int(float(wiped[0])) == _cell, "the finished hex starts its wipe (cell %d)" % int(float(mat.get_shader_parameter("reveal_cell"))))
	await WalkHome.tree.create_timer(4.0).timeout
	_check(float(mat.get_shader_parameter("reveal_cell")) < 0.0, "the wipe ends")
	print("[fx-walk] %s" % ("PASS" if _fails == 0 else "FAIL (%d)" % _fails))
	WalkHome.tree.quit(0 if _fails == 0 else 1)
