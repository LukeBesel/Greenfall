class_name AnvilOutskirtsShots
extends Node
## [anvil-land] Dev only: stands Lumi on a way between two bases and takes pictures of the foundry
## land on the real globe (anvil_outskirts_field.gd). Does nothing without its flags.
##   --anvil-land-goto=ALONG[,SIDE[,LINK]]  Lumi stands ALONG m from the way's first base, SIDE m
##                                          to the right of it (LINK 0 = Cinder Gate to its nearest)
##   --anvil-land-shots=DIR [--anvil-land-shots-wait=S]  a rendered tour (add --no-banner --no-hud
##       --life-grown): ground views walking out of the first base, flying views down the line and
##       the nearest piece of every kind; then the land along the way is cleaned for real
##       (LifeDev.clean_cells) and every view is taken again. PNGs in DIR, then the game quits.

##   --anvil-land-audit[=N]  headless: stands Lumi by the N pieces nearest the first base (and the
##       nearest of every kind), lays the junk of every hex round each and asks the game's own
##       leftover test (HexLeftovers) whether each junk piece can be found and taken: a hex that
##       could not reach its 95% is listed. `[anvil-land] audit` lines, exit 1 on a stuck hex.

var field: AnvilOutskirtsField
var host: Node3D
var _cam: Camera3D


static func attach(p_field: AnvilOutskirtsField, p_host: Node3D) -> void:
	if not (DevHooks.has("anvil-land-goto") or DevHooks.has("anvil-land-shots") or DevHooks.has("anvil-land-audit")):
		return
	var s := AnvilOutskirtsShots.new()
	s.name = "AnvilOutskirtsShots"
	s.field = p_field
	s.host = p_host
	p_field.add_child(s)


func _ready() -> void:
	if DevHooks.has("anvil-land-audit"):
		_audit.call_deferred()
	elif DevHooks.has("anvil-land-shots"):
		_tour.call_deferred()
	else:
		_goto_flag.call_deferred()


func _goto_flag() -> void:
	await get_tree().create_timer(DevHooks.get_f("anvil-land-goto-wait", 3.0)).timeout
	var a: PackedStringArray = DevHooks.get_s("anvil-land-goto", "200").split(",")
	stand(int(a[2]) if a.size() > 2 else 0, float(a[0]), float(a[1]) if a.size() > 1 else 0.0)
	var at: Vector3 = (field.focus as Node3D).global_position
	print("[anvil-land] Lumi stands at %.2f,%.2f,%.2f" % [at.x, at.y, at.z])


## Lumi on way `link`, looking along it, the game's own camera behind him.
func stand(link: int, along: float, side: float = 0.0, back: bool = false) -> void:
	var xf: Transform3D = field.way_point(link, along, side)
	var fwd: Vector3 = -xf.basis.x if back else xf.basis.x
	var lumi: Node3D = field.focus
	if lumi == null:
		return
	if lumi.has_method("place_on_sphere"):
		lumi.call("place_on_sphere", xf.origin + xf.basis.y * 0.6, fwd)
	else:
		lumi.global_position = xf.origin
	var so: Variant = host.get("orbit")
	if so != null and so.get("cam") != null:
		so.get("cam").call("reset_frame", fwd)
	if _cam:
		_cam.current = false


## A camera of our own: `up_m` above the way at `along`, looking at the way at `to_along`.
func fly(link: int, along: float, side: float, up_m: float, to_along: float, to_side: float = 0.0, to_up: float = 0.0) -> void:
	var from: Transform3D = field.way_point(link, along, side)
	var to: Transform3D = field.way_point(link, to_along, to_side)
	look(from.origin + from.basis.y * up_m, to.origin + to.basis.y * to_up)


func look(eye: Vector3, at: Vector3) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 4000.0
		_cam.fov = 60.0
		add_child(_cam)
	_cam.look_at_from_position(eye, at, eye.normalized())
	_cam.current = true


func _settle(max_s: float, rest_s: float = 5.0) -> void:
	var until: int = Time.get_ticks_msec() + int(max_s * 1000.0)
	await DevHooks.wait_wall_for(1.5)
	while (field._dirty or not field._warm.is_empty()) and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	await DevHooks.wait_wall_for(rest_s)


func _shot(dir: String, name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DevHooks.save_viewport(dir.path_join(name + ".png"))


## The nearest standing piece of each kind to the first base.
func _nearest_of_each() -> Dictionary:
	var out: Dictionary = {}
	var from: Vector3 = field.hub_dirs[0] * field.terrain.R
	for p: AnvilOutskirtsField.Piece in field.all_pieces():
		if not out.has(p.piece) or p.xf.origin.distance_to(from) < (out[p.piece] as AnvilOutskirtsField.Piece).xf.origin.distance_to(from):
			out[p.piece] = p
	return out


## Lumi in front of a piece, our camera on the piece from its front corner.
func _frame_piece(p: AnvilOutskirtsField.Piece) -> void:
	var front: Vector3 = p.xf.basis.z
	var lumi: Node3D = field.focus
	var at: Vector3 = field.terrain.ground(p.xf.origin + front * (p.size.y * 0.5 + 5.0) + p.xf.basis.x * (p.size.x * 0.22))
	if lumi and lumi.has_method("place_on_sphere"):
		lumi.call("place_on_sphere", at + at.normalized() * 0.6, -front)
	var d: float = clampf(p.size.x * 0.5, 6.0, 13.0)
	var eye: Vector3 = field.terrain.ground(p.xf.origin + front * (p.size.y * 0.5 + d) - p.xf.basis.x * d * 0.7)
	look(eye + eye.normalized() * clampf(p.size.x * 0.12, 1.9, 3.4), p.xf.origin + p.xf.basis.y * clampf(p.size.x * 0.1, 1.0, 3.2))


func _clean(dirs: Array, r_m: float) -> void:
	var so: Variant = host.get("orbit")
	if so == null:
		return
	var seen: Dictionary = {}
	var list := PackedInt32Array()
	for d: Vector3 in dirs:
		for c: int in field.grid.cells_within(d.normalized(), r_m):
			if not seen.has(c):
				seen[c] = true
				list.append(c)
	print("[anvil-land] cleaned %d of %d cells" % [LifeDev.clean_cells(so, list, 3), list.size()])


func _tour() -> void:
	var dir: String = DevHooks.get_s("anvil-land-shots", "/tmp/anvil_land")
	await DevHooks.wait_wall_for(DevHooks.get_f("anvil-land-shots-wait", 150.0))
	var banner: Node = host.find_child("WorldBanner", true, false)
	if banner:
		banner.queue_free()
	var l: AnvilOutskirtsField.Link = field.links[0]
	var s0: float = field.hub_r[l.ia] + AnvilOutskirts.BASE_MARGIN_M
	field._finish(0)
	var kinds: Dictionary = _nearest_of_each()
	for look_name: String in ["derelict", "restored"]:
		if look_name == "restored":
			var dirs: Array = []
			for k: int in 18:
				dirs.append(field.way_point(0, s0 - 30.0 + k * 20.0).origin)
			_clean(dirs, 115.0)
			for kind: String in kinds:
				_clean([(kinds[kind] as AnvilOutskirtsField.Piece).xf.origin], 75.0)
		stand(0, s0 + 70.0, 2.0)
		await _settle(60.0, 10.0 if look_name == "restored" else 5.0)
		print("[anvil-land] %s %s" % [look_name, str(field.stats)])
		await _shot(dir, "play_camera_70m_out_" + look_name)
		for along: float in [-14.0, 70.0, 170.0]:
			stand(0, s0 + along, 2.0)
			fly(0, s0 + along - 9.0, 3.5, 2.8, s0 + along + 60.0, 4.0, 3.0)
			await _settle(40.0)
			await _shot(dir, "ground_%dm_%s" % [int(along + 14.0), look_name])
		stand(0, s0 + 120.0, 0.0)
		await _settle(40.0)
		fly(0, s0 - 30.0, 34.0, 20.0, s0 + 190.0, 0.0)
		await _shot(dir, "flying_down_the_line_" + look_name)
		fly(0, s0 + 120.0, 120.0, 34.0, s0 + 120.0, 0.0)
		await _shot(dir, "flying_side_on_" + look_name)
		fly(0, s0 + 330.0, -22.0, 16.0, s0 + 90.0, 6.0)
		await _shot(dir, "flying_back_to_the_base_" + look_name)
		for kind2: String in kinds:
			_frame_piece(kinds[kind2])
			await _settle(40.0, 4.0)
			await _shot(dir, "piece_%s_%s" % [kind2, look_name])
	print("[anvil-land] tour done")
	get_tree().quit()


func _audit() -> void:
	await DevHooks.wait_wall_for(DevHooks.get_f("anvil-land-audit-wait", 12.0))
	var so: Variant = host.get("orbit")
	var globe: Variant = so.get("globe") if so != null else null
	var f: SphereField = globe.get("field") if globe != null else null
	if f == null:
		print("[anvil-land] audit: no junk field")
		get_tree().quit(1)
		return
	for i: int in field.links.size():
		if field.links[i].ia == 0 or field.links[i].ib == 0:
			field._finish(i)
	var from: Vector3 = field.hub_dirs[0] * field.terrain.R
	var all: Array[AnvilOutskirtsField.Piece] = field.all_pieces()
	all.sort_custom(func(x: AnvilOutskirtsField.Piece, y: AnvilOutskirtsField.Piece) -> bool: return x.xf.origin.distance_to(from) < y.xf.origin.distance_to(from))
	var picks: Array[AnvilOutskirtsField.Piece] = []
	var n: int = int(DevHooks.get_f("anvil-land-audit", 40.0)) if DevHooks.get_f("anvil-land-audit", 40.0) > 1.0 else 40
	for p: AnvilOutskirtsField.Piece in all.slice(0, n):
		picks.append(p)
	var each: Dictionary = _nearest_of_each()
	for kind: String in each:
		if not picks.has(each[kind]) and (each[kind] as AnvilOutskirtsField.Piece).xf.origin.distance_to(from) < 700.0:
			picks.append(each[kind])
	# No outpost ruin may stand on a piece's ground (the outposts are placed after the land).
	var mgr: Outposts = Outposts.of(host)
	var clash: int = 0
	var n_out: int = 0
	if mgr != null:
		for o: Node3D in mgr.items:
			n_out += 1
			for p3: AnvilOutskirtsField.Piece in field.all_pieces():
				var lp2: Vector3 = p3.xf.affine_inverse() * o.global_position
				if absf(lp2.x) < p3.size.x * 0.5 + 3.0 and absf(lp2.z) < p3.size.y * 0.5 + 3.0:
					clash += 1
					print("[anvil-land] audit CLASH outpost %s stands on %s" % [o.name, p3.piece])
	print("[anvil-land] audit: %d outposts at this base, %d on a piece's ground" % [n_out, clash])
	var hl: HexLeftovers = HexLeftovers.for_world(host)
	hl.lumi = null
	var lumi: Node3D = field.focus
	var seen: Dictionary = {}
	var hexes: int = 0
	var stuck: int = clash
	var junk: int = 0
	var why_all: Dictionary = {}
	for p2: AnvilOutskirtsField.Piece in picks:
		var at: Vector3 = field.terrain.ground(p2.xf.origin + p2.xf.basis.z * (p2.size.y * 0.5 + 3.0))
		lumi.call("place_on_sphere", at + at.normalized() * 0.6, -p2.xf.basis.z)
		for k: int in 20:
			await get_tree().physics_frame
		field._rebuild(lumi.global_position)
		for k2: int in 4:
			await get_tree().physics_frame
		var bad_here: int = 0
		for c: int in field.grid.cells_within(p2.xf.origin.normalized(), p2.reach + 12.0):
			if seen.has(c) or f.hex_hub[c] == 1 or f.hex_clean[c] == 1 or f.hex_water[c] == 1:
				continue
			seen[c] = true
			f.materialize(c)
			f.relocate_blocked(c)
			hexes += 1
			var left: float = 0.0
			var whys: Dictionary = {}
			for pid: int in f.pieces_in(c):
				if f.piece_alive[pid] == 0:
					continue
				junk += 1
				var w: String = hl.why(pid, false)
				if w != "":
					left += f.piece_vol[pid]
					whys[w + " " + hl.last_hit if w in ["under", "inside"] else w] = true
					why_all[w] = int(why_all.get(w, 0)) + 1
			if left / maxf(f.hex_total[c], 0.001) > 1.0 - f.clean_threshold + 0.0005:
				stuck += 1
				bad_here += 1
				var lp: Vector3 = p2.xf.affine_inverse() * field.terrain.ground(field.grid.centers[c])
				print("[anvil-land] audit STUCK hex %d by %s (piece frame %.1f, %.1f): %.0f%% cannot be taken: %s" % [c, p2.piece, lp.x, lp.z, 100.0 * left / maxf(f.hex_total[c], 0.001), str(whys.keys())])
		print("[anvil-land] audit %s (seed %d) at %.0f m: boxes %d, stuck hexes %d" % [p2.piece, p2.seed_v % 4, p2.xf.origin.distance_to(from), int(field.stats["boxes"]), bad_here])
	print("[anvil-land] audit: %d pieces, %d hexes, %d junk pieces judged, %d stuck hexes, reasons %s: %s" % [picks.size(), hexes, junk, stuck, str(why_all), "PASS" if stuck == 0 else "FAIL"])
	get_tree().quit(0 if stuck == 0 else 1)
