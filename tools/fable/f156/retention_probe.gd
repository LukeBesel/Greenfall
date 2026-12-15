extends Node
## F156 retention probe. Boots the real game, then flies the real rocket hop to a far base and
## back, over and over, opening the Command view and dragging a selection at each end with a
## song on the radio. After every return it takes a census and at the end names whatever grew
## on every single return.
##
##   godot --headless --path . res://tools/fable/f156/retention.tscn -- --fresh --orbit \
##       --no-intro --no-steam --hop-skip --rocket --glim-music --save-dir=NEW \
##       [--f156-returns=12] [--f156-hub=1] [--f156-robots=6] [--f156-out=FILE] [--f156-no-command] [--f156-no-music]
##
## Census per return: engine totals (objects, nodes, orphan nodes, resources, static memory),
## nodes in the tree by script, orphan nodes by script, connections on every autoload signal by
## listener script, and the size of every Array / Dictionary held by an autoload or by the
## world's long-lived parts (two levels deep). A key "grows" when it is larger after every one
## of the measured returns (the first two returns are warm-up: caches fill once).
## Headless Linux numbers. Nothing here measures video memory or a Mac.

const Tally := preload("res://tools/fable/f156/growth.gd")
const WARM_UP := 2

var so: SliceOrbit
var world: Node
var lines: PackedStringArray = []
var _census: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(text: String) -> void:
	print("[f156] " + text)
	lines.append(text)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _find_world() -> bool:
	for n: Node in get_tree().root.find_children("*", "OrbitSites", true, false):
		so = (n as OrbitSites).so
		world = so.w if so else null
		return so != null and so.sites != null and so.sites.sm != null and so.crews != null and so.cam != null
	return false


func _tap(action: String) -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame


func _mouse(at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)
	await get_tree().process_frame


func _drag(from: Vector2, to: Vector2) -> void:
	await _mouse(from, true)
	for i: int in 8:
		var ev := InputEventMouseMotion.new()
		ev.position = from.lerp(to, float(i + 1) / 8.0)
		ev.global_position = ev.position
		ev.relative = (to - from) / 8.0
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(ev)
		await get_tree().process_frame
	await _mouse(to, false)


## The Command view as a player uses it: open, sweep a selection across the crew, close.
func _command() -> bool:
	await _tap("open_command")
	await _wait(0.4)
	var opened: bool = str(so.cam.view) == "command"
	var size: Vector2 = get_viewport().get_visible_rect().size
	await _drag(size * 0.3, size * 0.7)
	await _drag(size * 0.6, size * 0.4)
	await _wait(0.3)
	if str(so.cam.view) == "command":
		await _tap("open_command")
	await _wait(0.3)
	return opened and str(so.cam.view) != "command"


func _run() -> void:
	var deadline := Time.get_ticks_msec() + 240000
	while not _find_world() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	if so == null:
		_say("FAIL the world never came up")
		get_tree().quit(1)
		return
	await _wait(6.0)
	var returns: int = int(DevHooks.get_f("f156-returns", 12.0))
	var hub: int = int(DevHooks.get_f("f156-hub", 1.0))
	var want: int = int(DevHooks.get_f("f156-robots", 6.0))
	var crew: SphereCrew = so.crews.crew if "crew" in so.crews else null
	for n: Node in get_tree().root.find_children("*", "SphereCrew", true, false):
		crew = n as SphereCrew
		break
	if crew:
		for i: int in want:
			crew.spawn("scoopie" if i % 2 == 0 else "haulbug", 0, crew.hub_cell)
	var music := false
	if not DevHooks.has("f156-no-music"):
		# The game's own first find, then a second disc so shuffle has a pool to change tracks in.
		Tunes.find_first_cd()
		for id: String in Tunes.available():
			if Tunes.has_file(id) and not Tunes.is_found(id) and Tunes.found().size() < 3:
				Tunes.grant(id, true)
		music = Tunes.shuffle()
	_say("start: %d hubs, %d robots, music %s (%s), command %s" % [so.sites.sm.sites.size(), crew.units.size() if crew else 0,
		music, Tunes.now_playing(), not DevHooks.has("f156-no-command")])
	await _wait(3.0)
	var hops_ok := 0
	var commands_ok := 0
	for r: int in returns + 1:
		if r > 0:
			for to: int in [hub, 0]:
				if await so.sites.hop_to(to):
					hops_ok += 1
				await _wait(2.0)
				if not DevHooks.has("f156-no-command") and await _command():
					commands_ok += 1
				await _wait(1.0)
		# Let queue_free, tweens and deferred builds finish before counting.
		await _wait(4.0)
		var c: Dictionary = Tally.census(get_tree(), so)
		_census.append(c)
		_say("return %2d: objects %d, nodes %d, orphans %d, resources %d, static %.1f MB, playing %s" % [r, c["engine/objects"],
			c["engine/nodes"], c["engine/orphans"], c["engine/resources"], float(c["engine/static_bytes"]) / 1048576.0, Tunes.now_playing()])
		_junk_line(r)
	_say("hops %d/%d ok, command opened and closed %d/%d" % [hops_ok, returns * 2, commands_ok, 0 if DevHooks.has("f156-no-command") else returns * 2])
	var grown: Array = Tally.growing(_census, WARM_UP)
	_say("keys that grew on every one of the last %d returns: %d" % [returns - WARM_UP, grown.size()])
	for g: Dictionary in grown:
		_say("  GROWS %-70s %s -> %s  (+%.2f a return)" % [g.key, g.first, g.last, g.rate])
	var drift: Array = Tally.drifting(_census, WARM_UP)
	_say("keys larger at the end than after warm-up, not on every return: %d (top 25 by gain)" % drift.size())
	for g: Dictionary in drift.slice(0, 25):
		_say("  drift %-70s %s -> %s" % [g.key, g.first, g.last])
	var out: String = DevHooks.get_s("f156-out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0 if hops_ok == returns * 2 else 1)


## The junk view keeps every heap and wreck it ever built. How many it holds now, and how many
## the planet has in all (what a session that walks everywhere ends up holding).
func _junk_line(r: int) -> void:
	var view: Node = null
	for n: Node in get_tree().root.find_children("Junk", "", true, false):
		if n.has_method("mound_count"):
			view = n
			break
	if view == null or so.globe == null or so.globe.field == null:
		return
	var field: SphereField = so.globe.field
	var piles := 0
	var cells_with := 0
	for c: int in field.hex_piles.size():
		var k: int = (field.hex_piles[c] as Array).size()
		piles += k
		cells_with += 1 if k > 0 else 0
	var shown: int = (view.get("_shown_cells") as Dictionary).size()
	var kept: int = (view.get("_cell_mounds") as Dictionary).size()
	_say("          junk view: %d heaps and %d wrecks kept for %d cells, %d cells shown now | planet: %d heaps on %d cells, %d wrecks" % [
		view.call("mound_count"), view.call("landmark_count"), kept, shown, piles, cells_with, field.landmarks.size()])
