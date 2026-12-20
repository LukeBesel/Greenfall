extends Node
## [O230] Reboot (save, quit, Continue in a new process) with Lumi on the Wend Bridge, the narrow
## deck over the Bellford river whose support is switched by the bank restoration's repair
## (Bellford._fix: GameState.flags.bellford_bridge_fixed -> BellfordBridge.set_fixed, deck collider,
## Bellford.deck_at -> Patch._water_at land). Real game: boot.tscn, real Verdance seed, real save
## (SaveManager.save_game -> slot file under an isolated --save-dir), real load
## (SliceOrbit.build -> SaveManager.load_game -> restore_world -> Patch.place_on_sphere).
## After the reboot it measures where Lumi stands, the production water / hop / pocket gates
## (Patch._water_at, can_hop, _is_shut, TargetReach.shut_in) and then holds the stick along the
## bridge with production movement (Patch + SphereMotor), counting Patch.rescues.
## Prints "[o230] {json}" lines.

## Cases: fixed (bridge repaired before the save), x (bridge-local, 0..length; <0 = from water_a
## fraction), z (across, 0 = centre, +-3.5 = rail line), mounted (on the sled at save), dir (+1 east).
const CASES: Array[Dictionary] = [
	{"id": 0, "fixed": true, "xf": 0.5, "z": 0.0, "mounted": false, "dir": 1.0, "note": "mid-river, centre"},
	{"id": 1, "fixed": true, "xf": 0.5, "z": 2.6, "mounted": false, "dir": -1.0, "note": "mid-river, 0.9 m from rail"},
	{"id": 2, "fixed": true, "xf": 0.05, "z": -2.6, "mounted": false, "dir": 1.0, "note": "first water hex, rail side"},
	{"id": 3, "fixed": true, "xf": 0.9, "z": 1.0, "mounted": false, "dir": -1.0, "note": "near east water edge"},
	{"id": 4, "fixed": true, "xf": 0.3, "z": 0.0, "mounted": true, "dir": 1.0, "note": "on the sled on the deck"},
	{"id": 5, "fixed": false, "xf": 0.5, "z": 0.0, "mounted": true, "dir": -1.0, "note": "broken: sled over the gap"},
	{"id": 6, "fixed": false, "xf": 0.12, "z": 0.0, "mounted": true, "dir": -1.0, "note": "broken: sled on west stub over water"},
	{"id": 7, "fixed": true, "xf": 0.7, "z": -3.1, "mounted": false, "dir": 1.0, "note": "repaired: against the rail"},
]

var so: SliceOrbit
var w: Node
var p: Patch
var br: BellfordBridge
var phase: String = "read"
var case_i: int = 0
var inp: FeelProbe.FeelInput
var early: Array[Dictionary] = []


func start() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o230-phase="):
			phase = a.split("=")[1]
		elif a.begins_with("--o230-case="):
			case_i = int(a.split("=")[1])
	get_tree().physics_frame.connect(_watch)
	_run.call_deferred()


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


## Every physics tick from boot: where Lumi is relative to the deck (catches a fall during the load).
func _watch() -> void:
	if early.size() >= 4000:
		return
	if so == null:
		so = _find_so(get_tree().root)
		if so == null:
			return
	if so.w == null or so.w.get("patch") == null or not Bellford.active() or Bellford.inst.bridge == null:
		return
	var pt: Patch = so.w.get("patch")
	var b: BellfordBridge = Bellford.inst.bridge
	var l: Vector3 = b.global_transform.affine_inverse() * pt.global_position
	early.append({"x": l.x, "y": l.y, "z": l.z, "deck": b.deck_h(l.x), "g": pt.sphere_motor.grounded if pt.sphere_motor else false,
		"building": bool(so.w.get("building"))})


func _ticks(n: int) -> void:
	for k: int in n:
		await get_tree().physics_frame


func _run() -> void:
	var t0: int = Time.get_ticks_msec()
	for k: int in 2400:
		await get_tree().create_timer(0.25).timeout
		if so == null:
			so = _find_so(get_tree().root)
		if so != null and so.w != null:
			w = so.w
			if not bool(w.get("building")) and w.get("patch") != null and so.sites != null and w.get("hud") != null:
				break
	if so == null or w == null or not Bellford.active():
		print("[o230] FAIL world or Bellford did not come up")
		get_tree().quit(1)
		return
	p = w.get("patch")
	br = Bellford.inst.bridge
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	p.input = inp
	print("[o230] %s case %d world up in %d ms, fixed %s, bridge len %.1f width %.1f water %.1f..%.1f deck_y %.2f" % [phase, case_i, Time.get_ticks_msec() - t0,
		str(Bellford.bridge_fixed()), br.length, br.width, br.water_a, br.water_b, br.deck_y])
	if phase == "write":
		await _write()
	else:
		await _read()


func _local(v: Vector3) -> Vector3:
	return br.global_transform.affine_inverse() * v


func _case() -> Dictionary:
	return CASES[case_i]


func _write() -> void:
	await _ticks(120)
	var c: Dictionary = _case()
	if bool(c.fixed):
		if not Bellford.bridge_fixed():
			Bellford.inst._fix(true)  # the production repair, without its cost (instant: no animation)
	elif Bellford.bridge_fixed():
		print("[o230] FAIL fresh world already repaired")
		get_tree().quit(1)
		return
	await _ticks(10)
	var sled: HoverSled = so.sites.sled
	var x: float = lerpf(br.water_a, br.water_b, float(c.xf))
	var z: float = float(c.z)
	# Start on the west bank in line with the spot and get there with production movement (Patch +
	# SphereMotor, on foot or on the sled): place_on_sphere itself cannot put him on a raised deck.
	var bank: Vector3 = so.globe.terrain.ground((br.global_transform * Vector3(-6.0, 0, z)).normalized())
	if bool(c.mounted):
		if sled == null:
			print("[o230] FAIL no sled (needs --orbit-sled=1)")
			get_tree().quit(1)
			return
		if not sled.mounted:
			sled.mount()
	elif sled and sled.mounted:
		sled.dismount()
	p.place_on_sphere(bank, br.global_basis.x)
	await _ticks(60)
	var along: Vector3 = br.global_basis.x
	var deck_t: int = 0
	var deck_d: float = 0.0
	var prev: Vector3 = p.global_position
	for k: int in int(40.0 * Engine.physics_ticks_per_second):
		if _local(p.global_position).x >= x:
			break
		var u: Vector3 = p.up()
		inp.stick = (along - u * along.dot(u)).normalized()
		await get_tree().physics_frame
		var lx: Vector3 = _local(p.global_position)
		if lx.x > br.water_a + 1.0 and br.on_deck(p.global_position) and absf(lx.y - br.deck_h(lx.x)) < 0.3:
			deck_t += 1
			deck_d += prev.distance_to(p.global_position)
		prev = p.global_position
	inp.stick = Vector3.ZERO
	await _ticks(180)
	var l: Vector3 = _local(p.global_position)
	var ok: bool = SaveManager.save_game()
	SaveManager.finish_write()
	var row := {"phase": "write", "case": case_i, "note": c.note, "fixed": Bellford.bridge_fixed(), "mounted": sled.mounted if sled else false,
		"x": snappedf(l.x, 0.01), "z": snappedf(l.z, 0.01), "y_over_deck": snappedf(l.y - br.deck_h(l.x), 0.01),
		"on_deck": br.on_deck(p.global_position), "water_at": p._water_at(p.global_position), "grounded": p.sphere_motor.grounded,
		"saved": ok, "deck_walk_speed": snappedf(deck_d / maxf(deck_t / float(Engine.physics_ticks_per_second), 0.001), 0.01), "move_speed": p.stat("move_speed"), "slot": SaveManager.slot_path(), "lumi_at": (GameState.orbit.get("lumi", {}) as Dictionary).get("at", [])}
	print("[o230] " + JSON.stringify(row))
	get_tree().quit(0 if ok else 1)


func _read() -> void:
	var c: Dictionary = _case()
	var sled: HoverSled = so.sites.sled
	# First recorded tick after the load, and the lowest point while the world came up / settled.
	await _ticks(240)
	var first: Dictionary = early[0] if not early.is_empty() else {}
	var min_over: float = 99.0
	var fell_tick: int = -1
	for i: int in early.size():
		var e: Dictionary = early[i]
		var o: float = float(e.y) - float(e.deck)
		if o < min_over:
			min_over = o
		if fell_tick < 0 and o < -0.5 and absf(float(e.x) - br.length * 0.5) < br.length * 0.5:
			fell_tick = i
	var l: Vector3 = _local(p.global_position)
	var t: TargetReach = TargetReach.for_world(w, true, p)
	var junk: Node = p._junk_node()
	var hex: int = w.field.hex_at_exact(p.global_position)
	var row := {"phase": "read", "case": case_i, "note": c.note, "fixed": Bellford.bridge_fixed(), "mounted": sled.mounted if sled else false,
		"sled_from_lumi_m": snappedf(sled.global_position.distance_to(p.global_position), 0.1) if sled else -1.0,
		"first_x": snappedf(float(first.get("x", 0.0)), 0.01), "first_z": snappedf(float(first.get("z", 0.0)), 0.01),
		"first_y_over_deck": snappedf(float(first.get("y", 0.0)) - float(first.get("deck", 0.0)), 0.01), "first_building": first.get("building", false),
		"min_y_over_deck": snappedf(min_over, 0.01), "fell_tick": fell_tick, "ticks_seen": early.size(),
		"x": snappedf(l.x, 0.01), "z": snappedf(l.z, 0.01), "y_over_deck": snappedf(l.y - br.deck_h(l.x), 0.01),
		"on_deck": br.on_deck(p.global_position), "deck_at": Bellford.deck_at(p.global_position),
		"water_at": p._water_at(p.global_position), "hex_water": w.field.is_water(hex), "grounded": p.sphere_motor.grounded,
		"can_hop": p.can_hop(), "is_shut": p._is_shut(), "shut_in": t.shut_in(p.global_position, junk, p.can_hover_water()),
		"why_ground": t.why_ground(p.global_position.normalized()), "rescues": p.rescues, "where": _where()}
	print("[o230] " + JSON.stringify(row))
	if "--o230-probe" in OS.get_cmdline_user_args():
		if "--o230-out-first" in OS.get_cmdline_user_args():
			await _walk_out()
		await _probe()
		if "--o230-resave" in OS.get_cmdline_user_args():
			var ok: bool = SaveManager.save_game()
			SaveManager.finish_write()
			print("[o230] resaved %s at %s" % [str(ok), str((GameState.orbit.get("lumi", {}) as Dictionary).get("at", []))])
		get_tree().quit(0)
		return
	await _walk_out()
	await _walk(float(c.dir), 14.0, "walk_dir")
	await _walk(0.0, 10.0, "walk_side")
	await _walk(-float(c.dir), 14.0, "walk_back")
	# Speed reference on the bank (land, off the deck).
	var land: Vector3 = so.globe.terrain.ground((br.global_transform * Vector3(-12.0, 0, 0)).normalized())
	if sled and sled.mounted:
		sled.dismount()
	p.place_on_sphere(land + land.normalized() * 0.3, -br.global_basis.x)
	await _ticks(60)
	await _walk(-1.0, 3.0, "land_ref")
	get_tree().quit(0)


## Every way a player can push: 8 stick directions (3 s each), then the same with the hop held
## (tap + hold), then 8 s of stick toward the bank (stall rescue window). Records movement, rescues.
func _probe() -> void:
	var hz: float = Engine.physics_ticks_per_second
	var r0: int = p.rescues
	var a0: Vector3 = p.global_position
	var far: float = 0.0
	var dirs: Array[String] = []
	for hop: bool in [false, true]:
		for i: int in 8:
			var ang: float = TAU * i / 8.0
			var d: Vector3 = br.global_basis.x * cos(ang) + br.global_basis.z * sin(ang)
			var s0: Vector3 = p.global_position
			for k: int in int(3.0 * hz):
				var u: Vector3 = p.up()
				inp.stick = (d - u * d.dot(u)).normalized()
				inp.jump = hop and k % 60 == 0
				inp.jump_hold = hop and k % 60 < 40
				await get_tree().physics_frame
				far = maxf(far, a0.distance_to(p.global_position))
			inp.jump = false
			inp.jump_hold = false
			dirs.append("%s%d:%.1f" % ["H" if hop else "", i * 45, s0.distance_to(p.global_position)])
	var bank: Vector3 = -br.global_basis.x
	for k: int in int(8.0 * hz):
		var u: Vector3 = p.up()
		inp.stick = (bank - u * bank.dot(u)).normalized()
		await get_tree().physics_frame
		far = maxf(far, a0.distance_to(p.global_position))
	inp.stick = Vector3.ZERO
	await _ticks(10)
	var l: Vector3 = _local(p.global_position)
	var t: TargetReach = TargetReach.for_world(w, true, p)
	print("[o230] " + JSON.stringify({"phase": "probe", "case": case_i, "moves_m": dirs, "farthest_m": snappedf(far, 0.01), "rescues": p.rescues - r0,
		"end": _where(), "x": snappedf(l.x, 0.01), "z": snappedf(l.z, 0.01), "y_over_deck": snappedf(l.y - br.deck_h(l.x), 0.01),
		"ground_alt": snappedf(so.globe.terrain.altitude(p.global_position) if so.globe.terrain.has_method("altitude") else -1.0, 0.01),
		"grounded": p.sphere_motor.grounded, "is_shut": p._is_shut(), "shut_in": t.shut_in(p.global_position, p._junk_node(), p.can_hover_water()),
		"why": t.why(p.global_position.normalized()), "can_hop": p.can_hop()}))


## Where Lumi stands, for "is he out": "deck" (on the deck top), "under" (below the deck over its
## footprint), "water" (a water hex, off the deck), "land".
func _where() -> String:
	var l: Vector3 = _local(p.global_position)
	var od: bool = l.x > -0.5 and l.x < br.length + 0.5 and absf(l.z) < br.width * 0.5 + 0.3
	if od and l.y - br.deck_h(l.x) > -0.4 and Bellford.bridge_fixed():
		return "deck"
	if od and l.y - br.deck_h(l.x) <= -0.4:
		return "under"
	if w.field.is_water(w.field.hex_at_exact(p.global_position)):
		return "water"
	return "land"


## After the reboot: holds the stick toward the nearer bank (bridge axis) up to 30 s, then toward the
## bank and away from the deck (diagonal) up to 30 s more. Stops on "land" or "deck".
func _walk_out() -> void:
	var l0: Vector3 = _local(p.global_position)
	var bank: float = -1.0 if l0.x < br.length * 0.5 else 1.0
	var r0: int = p.rescues
	var hz: float = Engine.physics_ticks_per_second
	var start: String = _where()
	var out_k: int = -1 if start != "land" and start != "deck" else 0
	var k: int = 0
	var leg2: Vector3 = (br.global_basis.x * bank + br.global_basis.z * (1.0 if l0.z >= 0.0 else -1.0)).normalized()
	while out_k < 0 and k < int(60.0 * hz):
		var along: Vector3 = br.global_basis.x * bank if k < int(30.0 * hz) else leg2
		var u: Vector3 = p.up()
		inp.stick = (along - u * along.dot(u)).normalized()
		await get_tree().physics_frame
		k += 1
		var wh: String = _where()
		if wh == "land" or wh == "deck":
			out_k = k
	inp.stick = Vector3.ZERO
	await _ticks(10)
	var lf: Vector3 = _local(p.global_position)
	print("[o230] " + JSON.stringify({"phase": "read", "case": case_i, "walk": "walk_out", "start": start, "bank": bank,
		"out_s": snappedf(out_k / hz, 0.01) if out_k >= 0 else -1.0, "end": _where(), "rescues": p.rescues - r0,
		"end_x": snappedf(lf.x, 0.1), "end_z": snappedf(lf.z, 0.1), "end_y_over_deck": snappedf(lf.y - br.deck_h(lf.x), 0.01)}))


## Holds the stick along the bridge (dir +1 = east) for secs; production movement and pocket rescue.
func _walk(dir: float, secs: float, tag: String) -> void:
	var along: Vector3 = br.global_basis.x * dir if dir != 0.0 else br.global_basis.z
	var r0: int = p.rescues
	var a0: Vector3 = p.global_position
	var prev: Vector3 = a0
	var max_step: float = 0.0
	var deck_ticks: int = 0
	var deck_dist: float = 0.0
	var water_ticks: int = 0
	var off_deck_low: int = 0
	var n: int = int(secs * Engine.physics_ticks_per_second)
	var reached: int = -1
	var x_end: float = br.length + 2.0 if dir > 0.0 else -2.0
	for k: int in n:
		var u: Vector3 = p.up()
		inp.stick = (along - u * along.dot(u)).normalized()
		await get_tree().physics_frame
		var step: float = prev.distance_to(p.global_position)
		max_step = maxf(max_step, step)
		var l: Vector3 = _local(p.global_position)
		if br.on_deck(p.global_position) and l.y - br.deck_h(l.x) > -0.3:
			deck_ticks += 1
			deck_dist += step
		elif l.x > br.water_a and l.x < br.water_b:
			off_deck_low += 1
		if p._water_at(p.global_position):
			water_ticks += 1
		if reached < 0 and ((dir > 0.0 and l.x > x_end) or (dir < 0.0 and l.x < x_end) or (dir == 0.0 and absf(l.z) > br.width * 0.5 + 1.5)):
			reached = k
		prev = p.global_position
	inp.stick = Vector3.ZERO
	await _ticks(10)
	var lf: Vector3 = _local(p.global_position)
	var hz: float = Engine.physics_ticks_per_second
	var row := {"phase": "read", "case": case_i, "walk": tag, "dir": dir, "secs": secs, "rescues": p.rescues - r0,
		"max_tick_jump_m": snappedf(max_step, 0.01), "walked_m": snappedf(a0.distance_to(p.global_position), 0.1),
		"deck_s": snappedf(deck_ticks / hz, 0.01), "deck_speed": snappedf(deck_dist / maxf(deck_ticks / hz, 0.001), 0.01),
		"avg_speed": snappedf(a0.distance_to(p.global_position) / secs, 0.01),
		"water_s": snappedf(water_ticks / hz, 0.01), "under_deck_s": snappedf(off_deck_low / hz, 0.01),
		"reached_end_s": snappedf(reached / hz, 0.01) if reached >= 0 else -1.0,
		"end_x": snappedf(lf.x, 0.1), "end_z": snappedf(lf.z, 0.1), "end_y_over_deck": snappedf(lf.y - br.deck_h(lf.x), 0.01),
		"end_water": p._water_at(p.global_position), "end_hex_water": w.field.is_water(w.field.hex_at_exact(p.global_position)), "move_speed": p.stat("move_speed")}
	print("[o230] " + JSON.stringify(row))
