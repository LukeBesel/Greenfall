extends Node
## Dev: plays one of Rime's story chapters (planet/planets/rime/tales/) from its first step to its
## last, without playing up to it. `--rime-tale=light|lake|hall`; the bases of the story count as awake.
## Lumi walks to each next move (tale.gd trail_bot) with the walking keys and presses E there.
##   godot --headless --path . -- --fresh --save-dir=rime_tale --planet-start=rime \
##       --orbit-planet=rime --no-intro --hop-skip --rocket-tier=9 --rime-tale=hall
## --rime-tale-from=STEP_ID    begins at that step (the ones before count as done)
## --rime-tale-save=N          saves after N moves (an E, or the card counting up) and quits; then the same line without --fresh
##                             and --planet-start (that one lands on a new Rime), with
##                             --rime-tale-resume, plays on from the save
## --rime-tale-shots=DIR       (rendered, xvfb) sets him down at each move instead of walking and
##                             takes a picture at every step and every 6th move; with
##                             --rime-tale-moves=N it stops after N moves
## with --autoplay             the soak's own bot (tools/autoplay.gd) plays the steps; this only watches
## `[rime-tale] ok / FAIL` lines are its checks, one line a step tells the minutes; quits when done, 1
## after a FAIL. Game time counts, so a slow computer gives the same minutes.

const LOST_S: float = 60.0
const DULL_S: float = 240.0  # a mark that moves with Lumi never looks stuck: then the card's count must move

var _fails: int = 0
var _world: Node
var _tales: Node
var _tale: Node
var _lumi: Patch
var _clock: float = 0.0
var _shots: int = 0
var _pressed: bool = false  # the last move was an E


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # an open page pauses the game: its clock stood, and no page was ever closed
	_go.call_deferred()


func _physics_process(delta: float) -> void:
	_clock += delta


func _go() -> void:
	_tales = get_parent()
	_world = _tales.get_parent()
	var trail: String = DevHooks.get_s("rime-tale", "")
	while Loader.busy() or _world.get("objectives") == null or OrbitSites.of(_world) == null or OrbitSites.of(_world).purpose == null:
		await get_tree().process_frame
	await _seconds(2.0)
	_lumi = _world.get("patch") as Patch
	_tale = _tales.tales.get(trail)
	if _tale == null:
		_say("there is a chapter '%s'" % trail, false)
		return _end()
	var card: Objectives = _world.get("objectives") as Objectives
	card.revealed = true
	if not DevHooks.has("rime-tale-resume"):
		for site: int in range(1, HubPlan.entries("rime").size()):
			HubPlan.state(site)["woken"] = true
			HubPlan.state(site)["seen"] = true
		var ids: Array = card.chain.map(func(d: Dictionary) -> String: return str(d.get("id")))
		var first: int = -1
		for i: int in card.chain.size():
			if str(card.chain[i].get("trail")) == trail:
				first = i
				break
		_say("the chapter is on the card", first >= 0)
		if first < 0:
			return _end()
		var from: int = ids.find(DevHooks.get_s("rime-tale-from", ids[first]))
		for i: int in range(first, from):
			GameState.stats[str(card.chain[i]["key"])] = int(card.chain[i]["target"])
		card.step = from
		GameState.flags["objective_step"] = from
	else:
		_say("the save is in the chapter (%s, %s)" % [card.current().get("id"), GameState.stats.get(str(card.current().get("key")), 0)], str(card.current().get("trail")) == trail)
	await _play(trail, card)
	_end()


func _play(trail: String, card: Objectives) -> void:
	var t0: float = _clock
	var step_t: float = _clock
	var last: Dictionary = card.current()
	var moves: int = 0
	var goal := Vector3.INF
	var best: float = INF
	var still: float = _clock
	var no_mark: float = 0.0
	var had: String = ""
	var had_t: float = _clock
	while true:
		await get_tree().physics_frame
		var def: Dictionary = card.current()
		if def.get("id") != last.get("id"):
			_say("%s: %.1f min" % [last.get("id"), (_clock - step_t) / 60.0], true)
			step_t = _clock
			still = _clock
			last = def
			await _picture(str(def.get("id")))
		if str(def.get("trail")) != trail:
			break
		if _busy():
			_steer(Vector3.ZERO)
			still = _clock
			if not get_tree().get_nodes_in_group(StoryScene.FILMS).is_empty():
				await _picture("film")
			if _clock - no_mark > 6.0 and _viewer_open():
				await _picture("page")
				(_world.get("doc_view") as DocumentView).close_doc()
				no_mark = _clock
			continue
		var stop: int = _tales.trail_site(def)
		if stop >= 0 and not DevHooks.has("autoplay"):
			_steer(Vector3.ZERO)
			_say("flown to base %d" % stop, await OrbitSites.of(_world).hop_to(stop))
			await _seconds(4.0)
			still = _clock
			continue
		var has: String = "%s %s" % [def.get("id"), GameState.stats.get(str(def.get("key")), 0)]
		if has != had:  # work that needs no E (skating a line) is a move too
			moves += 1 if had != "" and not _pressed else 0
			had = has
			had_t = _clock
			still = _clock
			if _saved_after(moves, card):
				return
		_pressed = false
		if DevHooks.has("autoplay") and _clock - had_t <= DULL_S:
			continue
		if _clock - still > LOST_S or _clock - had_t > DULL_S:
			print("[rime-tale] round him: %s" % [_round_him()])
			_say("%s: stuck for %.0f s, %.1f m from %s; Lumi at %s; state %s" % [def.get("id"), LOST_S, _lumi.global_position.distance_to(goal), goal, _lumi.global_position, str(_tale.state).left(600)], false)
			return
		var next: Dictionary = _tales.trail_bot(def)
		var mark: Variant = card.waypoint_target()
		if mark is Vector3:
			no_mark = _clock
		elif _clock - no_mark > 20.0:
			no_mark = INF
			_say("%s: the card shows no marker for 20 s" % def.get("id"), false)
		if not next.get("pos") is Vector3:
			_steer(Vector3.ZERO)
			continue
		var to: Vector3 = next["pos"]
		if to.distance_to(goal) > 0.5:
			goal = to
			best = INF
		var way: Vector3 = (to - _lumi.global_position).slide(_lumi.up())
		if way.length() < best - 0.3:
			best = way.length()
			still = _clock
		if way.length() > float(next.get("near", 2.0)):
			if _pictures() or way.length() > 60.0:  # a long walk over the trash is not what is tested here
				_steer(Vector3.ZERO)
				var short: Vector3 = to if _pictures() else to - way.normalized() * 16.0  # outside the bank: put down on the ground, he walks up it as a player does
				_lumi.place_on_sphere(short + short.normalized() * 2.5, way.normalized(), true)  # on top of an ice or its bank, never under it
				((_world.get("orbit") as SliceOrbit).cam as SphereCam).reset_frame(way.normalized())
				await _seconds(0.5)
			else:
				_steer(way.normalized() * clampf(way.length() / 2.5, 0.35, 1.0) * float(next.get("speed", 1.0)))
			continue
		if not bool(next.get("press", false)):
			_steer(way.normalized() * 0.4 if way.length() > 0.4 else Vector3.ZERO)
			continue
		_steer(Vector3.ZERO)
		await _seconds(0.15)
		var before: String = str(_tale.state) + str(GameState.stats.get(str(def.get("key")), 0))
		var prompt: String = _lumi.prompt
		await _press()
		await _seconds(0.5)
		if str(_tale.state) + str(GameState.stats.get(str(def.get("key")), 0)) != before:
			moves += 1
			_pressed = true
			still = _clock
			if moves % 6 == 1:
				await _picture("move_%03d" % moves)
		else:
			print("[rime-tale] E changed nothing at %s (prompt '%s')" % [to, prompt])
			await _seconds(1.0)
		if _saved_after(moves, card):
			return
		if DevHooks.has("rime-tale-moves") and moves >= int(DevHooks.get_f("rime-tale-moves", 50.0)):
			return
	_steer(Vector3.ZERO)
	_say("the chapter is played to its end: %.1f minutes, %d moves, then the card asks for %s" % [(_clock - t0) / 60.0, moves, card.current().get("id")], true)


func _saved_after(moves: int, card: Objectives) -> bool:
	if not DevHooks.has("rime-tale-save") or moves < int(DevHooks.get_f("rime-tale-save", 5.0)):
		return false
	SaveManager.save_game(true, true)
	print("[rime-tale] saved after %d moves on %s, %s" % [moves, card.current().get("id"), str(_tale.state).left(900)])
	return true


func _busy() -> bool:
	var sites: OrbitSites = OrbitSites.of(_world)
	return _viewer_open() or _lumi.cine_hold or (sites.hop != null and sites.hop.flying) or not get_tree().get_nodes_in_group(StoryScene.FILMS).is_empty()


func _viewer_open() -> bool:
	var viewer: DocumentView = _world.get("doc_view") as DocumentView
	return viewer != null and viewer.is_open


## The walking keys held toward a direction on the ground, length 0..1.
func _steer(dir: Vector3) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var up: Vector3 = _lumi.up()
	var ahead: Vector3 = (-cam.global_basis.z).slide(up).normalized() if cam != null else _lumi.forward()
	var side: Vector3 = ahead.cross(up)
	for pair: Array in [["move_forward", dir.dot(ahead)], ["move_back", -dir.dot(ahead)], ["move_right", dir.dot(side)], ["move_left", -dir.dot(side)]]:
		if float(pair[1]) > 0.05:
			Input.action_press(pair[0], float(pair[1]))
		else:
			Input.action_release(pair[0])


func _press() -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = down
		Input.parse_input_event(ev)
		await _seconds(0.12)


func _seconds(s: float) -> void:
	var until: float = _clock + s
	while _clock < until:
		await get_tree().physics_frame


func _pictures() -> bool:
	return DevHooks.has("rime-tale-shots") and DisplayServer.get_name() != "headless"


func _picture(name_: String) -> void:
	if not _pictures():
		return
	_shots += 1
	await _seconds(1.0)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [DevHooks.get_s("rime-tale-shots", "/tmp"), _shots, name_.validate_filename()])


func _say(what: String, ok: bool) -> void:
	print("[rime-tale] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _end() -> void:
	print("[rime-tale] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(mini(_fails, 1))


## What he may be caught on: every solid thing within 2 m of him, for the stuck line.
func _round_him() -> Array[String]:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 2.0
	q.shape = ball
	q.transform.origin = _lumi.global_position
	var out: Array[String] = []
	for hit: Dictionary in _lumi.get_world_3d().direct_space_state.intersect_shape(q, 24):
		out.append("%s #%d" % [(hit["collider"] as Node).get_path(), int(hit["shape"])])
	return out
