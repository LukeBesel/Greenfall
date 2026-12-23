extends Node
## Dev: Ochre's lamp line without playing the story first (planet/planets/ochre/ochre_lamp_line.gd).
##   --ochre-lamp-walk[=roads]  from the act's first step: Lumi walks the card's marker and lights the
##                              roads (default 2), then stops; --autoplay does the walking.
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


func _throw(w: Node, steps: Objectives, tower: SignalTower) -> void:
	for i: int in line._lit.size():
		line._lit[i] = 1
	for r: int in line.roads.size():
		line._count(r)
		line._store(r)
	line._show_glow()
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


func _picture() -> void:
	await get_tree().create_timer(1.0).timeout
	var dir: String = DevHooks.get_s("ochre-switch", "")
	if dir.begins_with("/") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/switch_%02d.jpg" % [dir, _shots])
		_shots += 1


func _say(what: String, ok: bool) -> void:
	_fails += 0 if ok else 1
	print("[ochre-lamps] %s %s" % ["ok  " if ok else "FAIL", what])
