extends Node
## Dev: the end of Tidewell's story (planet/planets/tidewell/harbour_answer.gd) without playing the
## story first. Added to the world by `--tw-answer[=DIR]`; DIR (absolute) gets a picture a second:
##   godot --headless --path . -- --fresh --save-dir=tw_answer --planet-start=tidewell \
##       --orbit-planet=tidewell --no-intro --tw-answer
## It builds the tower to Mk III, puts the card on the last step, stands Lumi at the tower and presses
## the use key. --tw-answer-back makes it a return visit: Rime has been reached and Lumi has its drive.
## `[tw-answer] ok / FAIL` lines are its checks; it quits when they are done.

var _shots: int = 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var w: Node = get_parent()
	var tree: SceneTree = get_tree()
	while Loader.busy() or w.get("objectives") == null or w.get_node_or_null("SignalTower") == null:
		await tree.process_frame
	await tree.create_timer(3.0).timeout
	var wren: Wren = w.get("wren") as Wren
	for i: int in 60:  # the landing's banner and lines first
		await tree.create_timer(1.0).timeout
		if wren.queued() == 0 and i > 20:
			break
	for site: int in range(1, HubPlan.main_total("tidewell")):  # the story's islands are awake
		HubPlan.state(site)["woken"] = true
	var steps: Objectives = w.get("objectives") as Objectives
	var tower: SignalTower = w.get_node("SignalTower") as SignalTower
	while SignalTower.tier() < 3:
		tower.raise()
	if DevHooks.has("tw-answer-back"):
		Homeward.state()["drive"] = 6
		(CradleMode.profile["worlds"] as Array).append({"index": 3, "planet": "rime", "seed": 1, "slot": 3})
		_say("this is a return visit", Goals.can_revisit(2))
	steps.revealed = true
	var ids: Array = steps.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	steps.step = ids.find("tw_answer")
	GameState.flags["objective_step"] = steps.step
	await tree.create_timer(2.0).timeout
	var patch: Node3D = w.get("patch") as Node3D
	var up: Vector3 = tower.global_position.normalized()
	var side: Vector3 = (patch.global_position - tower.global_position).slide(up).normalized()
	_say("the card asks for the reply", str(steps.current().get("id")) == "tw_answer")
	var target: Dictionary = steps.step_target(steps.current())
	_say("the marker stands on the tower", target.get("pos") is Vector3 and (target["pos"] as Vector3).distance_to(tower.global_position) < 0.5)
	patch.global_position = tower.global_position + side * 1.5 + up * 0.3
	for i: int in 3:
		await _picture()
	var use: Interactables = w.get("interactables") as Interactables
	print("[tw-answer] prompt: ", use.prompt(patch.global_position))
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = down
		Input.parse_input_event(ev)
		await tree.create_timer(0.15).timeout
	for i: int in 24:
		await _picture()
	_say("the reply is saved", GameState.flags.get("tw_harbour_answered", false))
	_say("the card moves on: %s" % steps.current().get("id"), str(steps.current().get("id")) != "tw_answer")
	tree.quit()


func _picture() -> void:
	await get_tree().create_timer(1.0).timeout
	var dir: String = DevHooks.get_s("tw-answer", "")
	if dir.begins_with("/") and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/answer_%02d.jpg" % [dir, _shots])
		_shots += 1


func _say(what: String, ok: bool) -> void:
	print("[tw-answer] %s %s" % ["ok  " if ok else "FAIL", what])
