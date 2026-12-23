extends Node
## Dev: Ochre's lamp line without playing the story first (planet/planets/ochre/ochre_lamp_line.gd).
##   --ochre-lamp-walk[=roads]  from the act's first step: Lumi walks the card's marker and lights the
##                              roads (default 2), then stops; --autoplay does the walking.
##   --ochre-haul=60 (minutes)  every road lit and the switch thrown: the last order (ochre_last_haul.gd).
##   --ochre-haul-shots=DIR     pictures of the last order: a gate, a loading place, the last scene.
##   --ochre-lamp-shots=DIR     every road lit, at dusk: Lumi stands on four of them, a picture of each.
##   --ochre-switch[=DIR]       every road lit: Lumi stands at the tower and throws the switch; DIR
##                              (absolute) gets a picture a second.
## godot --headless --path . -- --fresh --save-dir=lamps --planet-start=ochre --orbit-planet=ochre \\
##     --orbit --no-intro --rocket --ochre-switch
## "[ochre-lamps] ok / FAIL" lines are its checks; it quits when they are done.

var line: OchreLampLine
var _shots: int = 0
var _fails: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var w: Node = get_parent()
	var tree: SceneTree = get_tree()
	while Loader.busy() or w.get("objectives") == null or w.get_node_or_null("SignalTower") == null or not line.ready_:
		await tree.process_frame
	for site: int in range(1, HubPlan.main_total("ochre")):  # the story's bases are awake
		HubPlan.state(site)["woken"] = true
		HubPlan.state(site)["seen"] = true
	var tower: SignalTower = w.get_node("SignalTower") as SignalTower
	while SignalTower.tier() < 3:
		tower.raise()
	var steps: Objectives = w.get("objectives") as Objectives
	steps.revealed = true
	for r: Dictionary in line.roads:
		var step: Dictionary = {}
		for d: Dictionary in steps.chain:
			if d.get("key") == r["key"]:
				step = d
		_say("%s: %d lamps, the card asks for %s" % [r["key"], r["n"], step.get("target")], int(step.get("target", 0)) == int(r["n"]))
	if DevHooks.has("ochre-lamp-walk"):
		await _walk(w, steps)
	elif DevHooks.has("ochre-haul-shots"):
		await _haul_shots(w, steps)
	elif DevHooks.has("ochre-haul"):
		await _haul(w, steps)
	elif DevHooks.has("ochre-lamp-shots"):
		await _stand(w)
	else:
		await _throw(w, steps, tower)
	print("[ochre-lamps] %s" % ("PASS" if _fails == 0 else "FAIL"))
	tree.quit(0 if _fails == 0 else 1)


func _to_step(steps: Objectives, id: String) -> void:
	steps.step = steps.chain.map(func(d: Dictionary) -> String: return str(d["id"])).find(id)
	GameState.flags["objective_step"] = steps.step


func _walk(w: Node, steps: Objectives) -> void:
	if steps.step < steps.chain.size() and str(steps.chain[steps.step].get("id")) == OchreLampLine.FIRST_STEP or not line.open():
		_to_step(steps, OchreLampLine.FIRST_STEP)  # else a save in the middle of the roads goes on
	var want: int = maxi(1, int(DevHooks.get_f("ochre-lamp-walk", 2.0)))
	var from: float = float(GameState.stats.get("playtime_s", 0.0))
	var last: String = ""
	var t: float = 0.0
	var done: int = 0
	while done < want and t < 3000.0:
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		var at: String = str(steps.current().get("id"))
		done = line.roads.filter(func(r: Dictionary) -> bool: return int(GameState.stats.get(r["key"], 0)) == int(r["n"])).size()
		var hex: int = line.trail_hex(steps.current())
		if hex >= 0 and int(t) % 10 == 0:
			var lumi: Patch = w.get("patch") as Patch
			print("[ochre-lamps] %.0f s  hex %d %.0f%% clean, chest %.0f of %.0f, carrying %d, %.1f m off" % [t, hex, 100.0 * w.field.removed_fraction(hex), lumi.compartment.fill, lumi.capacity(), lumi.carried.size(), w.field.hex_center(hex).distance_to(lumi.global_position)])
		if at != last or int(t) % 60 == 0:
			last = at
			var p: Node3D = w.get("patch") as Node3D
			print("[ochre-lamps] %.0f s  card %s  lamps %s  rocket at %d  %s" % [t, at, GameState.stats.get(OchreLampLine.TOTAL, 0), OrbitSites.of(w).rocket_site(), str(line.land.site_m(p.global_position.normalized()))])
	_say("%d roads lit on foot in %.1f minutes" % [done, t / 60.0], done >= want)


## The last order from its first step; --autoplay does the walking.
func _haul(_w: Node, steps: Objectives) -> void:
	_light_all()
	GameState.flags[OchreLampLine.DONE] = true
	_to_step(steps, OchreLastHaul.FIRST_STEP)
	var haul: OchreLastHaul = line._haul
	print("[ochre-lamps] haul: %.0f m, stops %s, leaves %s, %d snags" % [haul._along[-1], haul._stop_m, haul._leave_m, haul._snags.size()])
	var last: String = ""
	var t: float = 0.0
	var minutes: float = maxf(DevHooks.get_f("ochre-haul", 40.0), 5.0)
	while t < minutes * 60.0 and str(steps.current().get("trail")) == "haul":
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		var at: String = str(steps.current().get("id"))
		if at != last or int(t) % 60 == 0:
			last = at
			print("[ochre-lamps] %.0f s  card %s  truck %.0f m, %.0f m from Lumi, speed %.1f, snag %d, fallen %.0f" % [t, at, haul._state["at"], haul.truck.global_position.distance_to(line.land.focus.global_position) if haul.truck != null else -1.0, haul._speed, haul._next_snag(), haul._state["off"]])
	_say("load 42 is delivered in %.1f minutes" % (t / 60.0), GameState.flags.get(OchreLastHaul.DONE, false))


func _haul_shots(w: Node, steps: Objectives) -> void:
	_light_all()
	GameState.flags[OchreLampLine.DONE] = true
	var haul: OchreLastHaul = line._haul
	var lumi: Patch = w.get("patch") as Patch
	var gate: int = 1
	haul._state["load_glass"] = "111111"
	# [step, metres on his road, camera from him (left, up, ahead), what it looks at]
	for shot: Array in [["ochre_haul_spring", float(haul._snags[gate]["m"]) - 14.0, Vector3(9, 4.5, -13), Vector3(0, 1.5, 12)], ["ochre_load_green", haul._leave_m[1], Vector3(13, 5.0, 12), Vector3(0, 1.5, 0)]]:
		_to_step(steps, shot[0])
		haul._state["at"] = shot[1]
		(haul._state["done"] as Array).clear()
		for i: int in haul._snags.size():
			if float(haul._snags[i]["m"]) < float(shot[1]):
				(haul._state["done"] as Array).append(i)
		_dusk(w, haul._frame_at(shot[1]).origin)
		var at: Transform3D = haul._beside(shot[1], Vector2(4.5, 8.0))
		lumi.place_on_sphere(at.origin + at.basis.y * 0.5, at.basis.z)
		haul._tend()
		haul.truck.global_transform = haul._frame_at(shot[1])
		haul._show_cargo()
		haul.set_process(false)
		for i: int in 4:
			await get_tree().create_timer(1.0).timeout
			haul._tend()
		await _shoot(w, haul._frame_at(shot[1]), shot[2], shot[3])
		haul.set_process(true)
	_to_step(steps, "ochre_garden")
	haul._state["load_green"] = "111111"
	haul._state["at"] = haul._along[-1]
	haul._state["garden"] = "111110"
	haul.truck.global_transform = haul._frame_at(haul._along[-1])
	OrbitSites.of(w).hop_to(5)
	for i: int in 90:
		await get_tree().create_timer(1.0).timeout
		if haul._things.has("garden:5") and not OrbitSites.of(w).hop.flying:
			break
	await get_tree().create_timer(4.0).timeout
	haul._plant(5)
	for i: int in 26:
		await _picture("ochre-haul-shots")


func _dusk(w: Node, at: Vector3) -> void:
	var sky: SkyDirector = w.get("sky_director") as SkyDirector
	sky.time_of_day = OchreLampSwitch.DUSK
	sky.spin = sky.phase_for(OchreLampSwitch.DUSK, at)
	sky.frozen = true


func _shoot(w: Node, f: Transform3D, from: Vector3, to: Vector3) -> void:
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 58.0
	cam.far = 7000.0
	cam.look_at_from_position(f * from, f * to, f.origin.normalized())
	cam.make_current()
	await get_tree().create_timer(1.0).timeout
	await _picture("ochre-haul-shots")
	cam.queue_free()


func _stand(w: Node) -> void:
	_light_all()
	var sky: SkyDirector = w.get("sky_director") as SkyDirector
	var lumi: Patch = w.get("patch") as Patch
	for r: int in [0, 1, 4, 6]:
		var k: int = int(line.roads[r]["from"]) + 6
		var ahead: Vector3 = line._xf[k + 1].origin - line._xf[k].origin
		var at: Vector3 = line._xf[k].origin - ahead * 0.25
		sky.time_of_day = OchreLampSwitch.DUSK
		sky.spin = sky.phase_for(OchreLampSwitch.DUSK, at)
		sky.frozen = true
		lumi.place_on_sphere(at + at.normalized() * 0.5, ahead.normalized())
		await get_tree().create_timer(4.0).timeout
		var shot: Camera3D = Camera3D.new()
		w.add_child(shot)
		var up: Vector3 = at.normalized()
		shot.fov = 58.0
		shot.far = 7000.0
		var side: Vector3 = ahead.normalized().cross(up)
		shot.look_at_from_position(lumi.global_position - ahead.normalized() * 7.0 + side * 2.5 + up * 3.0, lumi.global_position + ahead * 1.2 + up * 1.5, up)
		shot.make_current()
		await get_tree().create_timer(1.0).timeout
		await _picture("ochre-lamp-shots")
		shot.queue_free()


func _light_all() -> void:
	for i: int in line._lit.size():
		line._lit[i] = 1
	for r: int in line.roads.size():
		line._count(r)
		line._store(r)
	line._show_glow()


func _throw(w: Node, steps: Objectives, tower: SignalTower) -> void:
	_light_all()
	_to_step(steps, OchreLampSwitch.STEP)
	var wren: Wren = w.get("wren") as Wren
	for i: int in 60:  # the landing's banner and lines first
		await get_tree().create_timer(1.0).timeout
		if wren.queued() == 0 and i > 12:
			break
	_say("the card asks for the switch", str(steps.current().get("id")) == OchreLampSwitch.STEP)
	var to: Dictionary = steps.step_target(steps.current())
	_say("the marker stands on the tower", to.get("pos") is Vector3 and (to["pos"] as Vector3).distance_to(tower.global_position) < 0.5)
	var patch: Node3D = w.get("patch") as Node3D
	var up: Vector3 = tower.global_position.normalized()
	patch.global_position = tower.global_position + (patch.global_position - tower.global_position).slide(up).normalized() * 1.5 + up * 0.3
	for i: int in 3:
		await _picture()
	print("[ochre-lamps] prompt: ", (w.get("interactables") as Interactables).prompt(patch.global_position))
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = down
		Input.parse_input_event(ev)
		await get_tree().create_timer(0.15).timeout
	for i: int in 34:
		await _picture()
	_say("the switch is saved", GameState.flags.get(OchreLampLine.DONE, false))
	_say("the card moves on: %s" % steps.current().get("id"), str(steps.current().get("id")) != OchreLampSwitch.STEP)


func _picture(flag: String = "ochre-switch") -> void:
	await get_tree().create_timer(1.0).timeout
	var dir: String = DevHooks.get_s(flag, "")
	if dir.begins_with("/") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [dir, flag.trim_prefix("ochre-"), _shots])
		_shots += 1


func _say(what: String, ok: bool) -> void:
	_fails += 0 if ok else 1
	print("[ochre-lamps] %s %s" % ["ok  " if ok else "FAIL", what])
