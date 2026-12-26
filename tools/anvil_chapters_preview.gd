extends Node
## Dev: plays one of Anvil's two late chapters without playing up to it (docs/planets/ANVIL_CHAPTERS.md).
## Added to the world by `--anvil-chapter=rail|cast|night` (planet/planets/anvil/hooks.gd). It sets the card
## to the chapter's first step, sets Lumi down where the marker stands instead of walking him there,
## presses E, and lets the chapter's own test player work the machines (trail_play).
##   godot --headless --path . -- --fresh --save-dir=ch_rail --planet-start=anvil \
##       --orbit-planet=anvil --no-intro --rocket-tier=9 --anvil-chapter=rail
## `--chapter-from=ID`, `--chapter-to=ID`: the first and the last step played (steps before it count as
## met). `--chapter-save=ID:SECONDS`: saves that long into the step and quits; `--chapter-resume` on the
## same save folder, without --fresh and --planet-start (they begin a new game), goes on from there. `--chapter-shots=DIR` (absolute): a picture every
## `--chapter-shot-every` seconds of play (default 12), and he is set down there instead of flying. `[chapter] ok / FAIL` lines are the checks; it
## quits when they are done, 1 after a FAIL.

const STUCK_S: float = 240.0  # no step may stand still longer than this for a test player who knows the way

var _world: Node
var _trail: Node
var _lumi: Patch
var _card: Objectives
var _fails: int = 0
var _clock: float = 0.0
var _shots: int = 0
var _shot_at: float = 0.0


func _ready() -> void:
	_go.call_deferred()


func _physics_process(delta: float) -> void:
	_clock += delta


func _go() -> void:
	_world = get_parent()
	while Loader.busy() or PlanetSteps.trail(_world) == null or PlanetSteps.trail(_world).get("world") == null:
		await get_tree().process_frame
	await _seconds(3.0)
	_trail = PlanetSteps.trail(_world)
	_lumi = _world.get("patch") as Patch
	_card = _world.get("objectives") as Objectives
	var which: String = DevHooks.get_s("anvil-chapter", "rail")
	var ids: Array = _card.chain.map(func(d: Dictionary) -> String: return str(d["id"]))
	var mine: Array = _card.chain.filter(func(d: Dictionary) -> bool: return str(d.get("trail")) == which).map(func(d: Dictionary) -> String: return str(d["id"]))
	if mine.is_empty() or not (_trail.get("chapters") as Dictionary).has(which):
		_say("the chapter '%s' is in the route and has its node" % which, false)
		return _end()
	_card.revealed = true
	if DevHooks.has("chapter-resume"):
		_say("the card is still in the chapter after the load (%s)" % _card.current().get("id"), mine.has(str(_card.current().get("id"))))
		_say("Lumi stands free after the load", not bool(_trail.get("seat").call("taken")))
	else:
		var first: String = DevHooks.get_s("chapter-from", str(mine[0]))
		for id: String in mine.slice(0, mine.find(first)):
			var met: Dictionary = _card.chain[ids.find(id)]
			GameState.stats[str(met["key"])] = int(met["target"])
		_card.step = ids.find(first)
		GameState.flags["objective_step"] = _card.step
	await _seconds(2.0)
	var last: String = DevHooks.get_s("chapter-to", str(mine[mine.size() - 1]))
	var total: float = _clock
	while mine.has(str(_card.current().get("id"))) and mine.find(str(_card.current().get("id"))) <= mine.find(last):
		if not await _play_step():
			return _end()
	_say("played to the end in %.1f min" % ((_clock - total) / 60.0), true)
	await _seconds(4.0)
	while StoryScene.busy(_world):  # the home light's own film
		await get_tree().physics_frame
		await _picture("film")
	_say("Lumi stands free at the end", not bool(_trail.get("seat").call("taken")) or last != str(mine[mine.size() - 1]))
	_end()


func _play_step() -> bool:
	var def: Dictionary = _card.current()
	var id: String = str(def["id"])
	var t0: float = _clock
	var still: float = _clock
	var had: int = -1
	var save: PackedStringArray = DevHooks.get_s("chapter-save", "").split(":")
	print("[chapter] step %s: %s" % [id, _card.current().get("text")])
	while str(_card.current().get("id")) == id:
		await get_tree().physics_frame
		await _picture(id)
		if save.size() == 2 and save[0] == id and _clock - t0 > float(save[1]):
			SaveManager.save_game(true, true)
			print("[chapter] saved %.0f s into %s, at the controls: %s" % [_clock - t0, id, _trail.get("seat").call("taken")])
			return false
		var count: int = int(GameState.stats.get(str(def.get("key")), 0))
		if count != had:
			had = count
			still = _clock
		if _clock - still > STUCK_S:
			_say("%s stands still at %d of %s, Lumi at %s, marker %s" % [id, count, def.get("target"), _lumi.global_position, _trail.call("trail_target", def)], false)
			return false
		var viewer: DocumentView = _world.get("doc_view") as DocumentView
		if viewer != null and viewer.is_open:
			await _seconds(1.5)
			viewer.close_doc()
			await _seconds(0.5)
			continue
		if bool(_trail.call("trail_play", def, get_physics_process_delta_time())):
			continue
		if not is_instance_valid(_lumi) or get_tree().paused or bool(_world.call("any_screen_open")):
			continue
		var asked: Node = _trail if not DevHooks.has("chapter-shots") else (_trail.get("chapters") as Dictionary)[str(def["trail"])]
		var to: Variant = asked.call("trail_target", def)  # the trail itself shows the rocket when it is far
		if not to is Vector3:
			continue
		var site: int = int(_trail.call("trail_site", def))
		if site >= 0 and not DevHooks.has("chapter-shots"):  # a flight takes minutes to draw without a graphics card
			_say("%s: the card sends him to base %d, he flies" % [id, site], await OrbitSites.of(_world).hop_to(site))
			await _seconds(5.0)
			continue
		if _lumi.global_position.distance_to(to) > 2.2:
			var up: Vector3 = (to as Vector3).normalized()
			var reach: TargetReach = TargetReach.for_world(_world, true)
			var at: Vector3 = reach.open_spot(to) if reach != null else to
			_lumi.global_position = at + up * 0.6
			await _seconds(0.7)
		_trail.call("trail_press", def)
		await _press()
		await _seconds(0.6)
	_say("%s: %.1f min" % [id, (_clock - t0) / 60.0], true)
	return true


func _press() -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = down
		Input.parse_input_event(ev)
		await _seconds(0.12)


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


func _picture(name_: String) -> void:
	if not DevHooks.has("chapter-shots") or DisplayServer.get_name() == "headless" or _clock < _shot_at:
		return
	_shot_at = _clock + DevHooks.get_f("chapter-shot-every", 12.0)
	_shots += 1
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%03d_%s.png" % [DevHooks.get_s("chapter-shots", ""), _shots, name_])


func _say(what: String, ok: bool) -> void:
	print("[chapter] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _end() -> void:
	print("[chapter] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))
