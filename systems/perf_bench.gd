class_name PerfBench
extends CanvasLayer

## [perf] The speed test: one key in play (F9, autoload/DevHooks.gd) or `--bench` on the command
## line runs a fixed route at the home base at the current quality and shows what the machine did:
## frames a second (average, the slowest 1%), the longest frame, draw calls, video memory, the
## preset, resolution, renderer and graphics card, and this session's load times. The numbers go to
## user://perf_report.json and one line of them to the clipboard, to paste to whoever asked.
##
## The route (ROUTE): stand, walk the yard in a circle, boost down the main street, look at the
## lake, scoop for ten seconds, open and close the map. It is played with the game's own input
## actions, so it costs what play costs.
##
## Nothing it does is kept. Before the route the whole game state is taken as a save in memory;
## after it that save is put back and the world is rebuilt from it (the loading screen), so cubes,
## junk, Lumi's place, the time of day and play time are what they were. The profile (what is kept
## across worlds) is taken and put back the same way. While it runs SaveManager.save_game() saves
## nothing (`active`), the profile is not written and Steam gets no unlock. tools/check_bench.sh compares the two.
##
## Vsync and the frame cap are off for the route (and put back), or every fast machine reads 60.
## Headless and software GL run it too; their numbers mean nothing and say so on the card.
## Shift+F9 (or --bench-late) is the same route in the heavy case: before it starts the start area
## is cleaned and grown to its top level and a full crew is put to work (LATE_CREW), in memory
## only; afterwards the game is put back like after the plain test.
##   --bench            run it once the game is up, print the report, quit (exit 1 if no frame was timed)
##   --bench-scale=F    route length x F (the check uses 0.25)
##   --bench-key        start it with a real F9 key event; --bench-control: one plain load first, then
##                      compare the state after the test with it (exit 1 on a difference); --bench-diff lists
##                      the keys; --bench-fault keeps what the route did (the check must fail);
##                      --bench-shot=PNG (rendered) saves the card

## [merge] The play clock runs for the frames between a load and the look; four checks at once on
## 4 cores (tools/check_exit.sh) stretch those past 2 s. Saves, Lumi and the world must still match.
const CLOCK_SLACK_S: float = 6.0

## True from the moment the state is taken until it is back: nothing may be saved meanwhile.
static var active: bool = false
static var _inst: PerfBench = null
## The last report (also in user://perf_report.json).
static var last_report: Dictionary = {}

const REPORT_PATH: String = "user://perf_report.json"
## Steps: [id, seconds, site-local start (x, z), heading (x, z)]; null: at the biggest trash pile near the yard.
const ROUTE: Array = [
	["stand", 8.0, Vector2(0.0, 7.0), Vector2(0.0, -1.0)],
	["walk_yard", 14.0, Vector2(6.0, 9.0), Vector2(-1.0, 0.0)],
	["boost_street", 14.0, Vector2(0.0, -14.0), Vector2(0.0, -1.0)],
	["look_lake", 8.0, Vector2(0.0, 13.0), Vector2(0.0, 1.0)],
	["scoop", 10.0, Vector2(13.0, 3.0), Vector2(1.0, 0.0)],
	["trash_pile", 14.0, null, null],
	["map", 8.0, Vector2(0.0, 7.0), Vector2(0.0, -1.0)],
]
const PILE_WITHIN_M: float = 90.0  # of the yard, so the town round it is loaded; else the nearest pile
const LONG_MS: float = 100.0       # a frame this long is named in the log: where it went, what was new
## Where the main thread's time goes, summed over a step (ms): the scripts' frame, the physics ticks,
## what runs between them (deferred calls, tweens, timers), the draw (which waits for the graphics
## chip when that is slower) and the physics engine's own step. Then the count of ticks, and what Godot measured for the picture itself: the processor's
## work to draw it, and the graphics chip's.
const PARTS: Array[String] = ["process", "physics", "between", "draw", "engine", "ticks", "render_cpu", "gpu"]
const HELD: Array[String] = ["move_forward", "boost", "scoop"]
## The late-game case: rings of hexes round the pad grown to level 5, and this crew at work.
const LATE_RINGS: int = 6
const LATE_CREW: Array = [["scoopie", 8], ["haulbug", 6], ["drip", 4], ["seedling", 4], ["multibot", 4]]

var _tree: SceneTree
var _quit: bool = false
var _late: bool = false
var _late_note: String = ""
var _scale: float = 1.0
var _stop: bool = false
var _going: bool = false          # from the start until the card is closed
var _sampling: bool = false
var _step: String = ""
var _frames: Dictionary = {}      # step -> PackedFloat32Array of frame times (ms)
var _draws: Dictionary = {}       # step -> PackedInt32Array, one a frame
var _prims: Dictionary = {}
var _last_us: int = 0
var _yaw_rate: float = 0.0
var _parts: Dictionary = {}       # step -> PackedFloat64Array, see PARTS
var _mark_us: int = 0             # when the part now running began
var _after_tick: bool = false
var _part_probes: Array[Node] = []
var _slow: float = DevHooks.get_f("bench-slow", 1.0)
var _load_ms: float = DevHooks.get_f("bench-load", 0.0)
var _parts_were := PackedFloat64Array()  # at the last frame, for the long ones
var _pipes_were: Array[int] = []
var _new_things: Array[String] = []      # what entered the scene since the last frame
var _banner: Label
var _card: PanelContainer
var _card_open: bool = false


## Why the test can't start now ("" when it can). Plain words: it is shown to the player.
static func blocked(tree: SceneTree) -> String:
	var w: Node = tree.current_scene
	var so: SliceOrbit = w.get("orbit") as SliceOrbit if w else null
	if so == null or w.get("patch") == null or w.get("building") == true or Loader.busy():
		return "The speed test starts in the game, once it has loaded."
	if tree.paused or so.any_screen_open():
		return "Close this screen first, then press F9 for the speed test."
	if w.get("launching") == true or SaveManager.in_flight():
		return "The speed test waits until the flight is over."
	var patch: Node3D = w.get("patch")
	if so.globe == null or so.globe.site_manager == null or so.globe.site_manager.prefab(0) == null \
			or patch.global_position.distance_to(so.globe.site_point(0, Vector3.ZERO)) > 300.0:
		return "The speed test runs at the home base. Fly home, then press F9."
	return ""


## F9 (or --bench): starts the test, stops a running one, closes the card.
static func toggle(tree: SceneTree, quit_after: bool = false, late: bool = false) -> void:
	if _inst != null and is_instance_valid(_inst):
		if _inst._card_open:
			_inst._close()
		else:
			_inst._stop = true
		return
	var b := PerfBench.new()
	b.name = "PerfBench"
	b.layer = 118
	b.process_mode = Node.PROCESS_MODE_ALWAYS
	b._tree = tree
	b._quit = quit_after or DevHooks.has("bench")
	b._late = late or DevHooks.has("bench-late")
	b._scale = clampf(DevHooks.get_f("bench-scale", 1.0), 0.05, 4.0)
	_inst = b
	tree.root.add_child(b)
	var why: String = blocked(tree)
	if why != "":
		print("[bench] not started: %s" % why)
		b._note(why)
		if quit_after:
			tree.quit(1)
		return
	b._run()


func _ready() -> void:
	_banner = Label.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.position.y = 18.0
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 20)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_banner.add_theme_constant_override("outline_size", 6)
	add_child(_banner)


func _exit_tree() -> void:
	if _inst == self:
		_inst = null


## Before the game sees it: the world is built anew at the end of the test, so it stands behind this
## node in the tree and was asked first. Esc opened the pause menu under the card.
func _input(event: InputEvent) -> void:
	if not (_card_open or _going):
		return
	if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause"):
		get_viewport().set_input_as_handled()
		if _card_open:
			_close()
		else:
			_stop = true


func _process(delta: float) -> void:
	if not _sampling:
		_last_us = 0
		return
	var now: int = Time.get_ticks_usec()
	if _last_us > 0 and _step != "":
		var ms: PackedFloat32Array = _frames.get(_step, PackedFloat32Array())  # (a copy: packed arrays are values)
		ms.append((now - _last_us) / 1000.0)
		_frames[_step] = ms
		var vp: RID = get_viewport().get_viewport_rid()
		_spent_on(6, RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu())
		_spent_on(7, RenderingServer.viewport_get_measured_render_time_gpu(vp))
		_count(_draws, RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		_count(_prims, RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		_name_long(ms[-1], ms.size())
	_last_us = now
	if _yaw_rate != 0.0:
		var so: SliceOrbit = _orbit()
		if so and so.cam:
			so.cam.add_yaw(_yaw_rate * delta / maxf(Engine.time_scale, 0.0001))


## A long frame's line: the parts it went to (PARTS), the pipelines compiled in it (canvas, mesh,
## surface, draw, specialization) and the last things that entered the scene.
func _name_long(ms: float, frame: int) -> void:
	var parts: PackedFloat64Array = _parts.get(_step, PackedFloat64Array())
	var pipes: Array[int] = _compiled()
	if ms >= LONG_MS and frame > 1 and _parts_were.size() == parts.size():
		var went: Array[String] = []
		for i: int in parts.size():
			if parts[i] - _parts_were[i] >= 1.0:
				went.append("%s %.0f" % [PARTS[i], parts[i] - _parts_were[i]])
		var made: Array[int] = []
		for i: int in pipes.size():
			made.append(pipes[i] - _pipes_were[i])
		print("[bench-long] at %d ms: %s frame %d: %.0f ms (%s), pipelines %s, new: %s" % [Time.get_ticks_msec(), _step, frame, ms, ", ".join(went), made, ", ".join(_new_things.slice(-12))])
	_parts_were = parts.duplicate()
	_pipes_were = pipes
	_new_things.clear()


static func _compiled() -> Array[int]:
	var out: Array[int] = []
	for kind: RenderingServer.RenderingInfo in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		out.append(int(RenderingServer.get_rendering_info(kind)))
	return out


func _on_new_node(n: Node) -> void:
	if n is VisualInstance3D or n is CanvasLayer or n is Control or n is AudioStreamPlayer:
		var of: Node = n.get_parent()
		_new_things.append("%s/%s" % [of.name if of else &"", n.name])


func _count(into: Dictionary, what: RenderingServer.RenderingInfo) -> void:
	var n: PackedInt32Array = into.get(_step, PackedInt32Array())
	n.append(int(RenderingServer.get_rendering_info(what)))
	into[_step] = n


static func _mean(n: PackedInt32Array) -> int:
	var sum: int = 0
	for v: int in n:
		sum += v
	return sum / maxi(n.size(), 1)


## First or last node of a frame or a physics tick: tells the test when it runs.
class Probe extends Node:
	var on_process := Callable()
	var on_physics := Callable()

	func _process(_delta: float) -> void:
		on_process.call()

	func _physics_process(_delta: float) -> void:
		on_physics.call()


func _watch_parts(on: bool) -> void:
	for p: Node in _part_probes:
		p.queue_free()
	_part_probes.clear()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)
	if RenderingServer.frame_pre_draw.is_connected(_on_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_draw)
		RenderingServer.frame_post_draw.disconnect(_on_drawn)
	if _tree.node_added.is_connected(_on_new_node):
		_tree.node_added.disconnect(_on_new_node)
	if not on:
		return
	_tree.node_added.connect(_on_new_node)
	for last: bool in [false, true]:
		var p := Probe.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		p.process_priority = 1 << 30 if last else -(1 << 30)
		p.process_physics_priority = p.process_priority
		p.on_process = _spent.bind(0 if last else 2)
		p.on_physics = _spent.bind(1 if last else 2)
		add_child(p)
		_part_probes.append(p)
	RenderingServer.frame_pre_draw.connect(_on_draw)
	RenderingServer.frame_post_draw.connect(_on_drawn)
	_mark_us = Time.get_ticks_usec()


func _on_draw() -> void:
	_spent(2)


func _on_drawn() -> void:
	_spent(3)


## The time since the last mark goes to this part.
func _spent(part: int) -> void:
	_act_slow(part)
	var now: int = Time.get_ticks_usec()
	_spent_on(4 if part == 2 and _after_tick else part, (now - _mark_us) / 1000.0)
	if part == 1:
		_spent_on(5, 1.0)
	_after_tick = part == 1
	_mark_us = now


## A fast computer stands in for a slow one. --bench-slow=4: all the processor's work takes four times
## as long, the physics ticks included. --bench-load=50: 50 ms more in every frame.
func _act_slow(part: int) -> void:
	var wait_us: float = 0.0
	if _slow > 1.0:
		var took: float = Time.get_ticks_usec() - _mark_us
		if part == 3:  # the draw also waits for the graphics chip: only the processor's share is slower
			took = minf(took, 1000.0 * (RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu()))
		wait_us = took * (_slow - 1.0)
	if part == 3:
		wait_us += _load_ms * 1000.0
	var until: float = Time.get_ticks_usec() + wait_us
	while wait_us > 0.0 and Time.get_ticks_usec() < until:
		pass


func _spent_on(part: int, amount: float) -> void:
	if _step == "":
		return
	var sums: PackedFloat64Array = _parts.get(_step, PackedFloat64Array())
	sums.resize(PARTS.size())
	sums[part] += amount
	_parts[_step] = sums


func _orbit() -> SliceOrbit:
	var w: Node = _tree.current_scene
	return w.get("orbit") as SliceOrbit if w else null


## A line at the top for a few seconds (why it did not start).
func _note(text: String) -> void:
	_banner.text = text
	await _tree.create_timer(4.0, true, false, true).timeout
	if not _sampling and not _card_open:
		queue_free()


func _wall(secs: float) -> void:
	var until: int = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until and not _stop:
		await _tree.process_frame


func _action(action: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _release_all() -> void:
	_yaw_rate = 0.0
	for a: String in HELD:
		_action(a, false)


func _place(so: SliceOrbit, at: Vector2, heading: Vector2) -> void:
	var g: OrbitPlanet = so.globe
	var p: Vector3 = g.site_point(0, Vector3(at.x, 0.0, at.y))
	var fwd: Vector3 = (g.site_point(0, Vector3(at.x + heading.x, 0.0, at.y + heading.y)) - p).normalized()
	var patch: Patch = so.w.get("patch")
	patch.place_on_sphere(p, fwd)
	if so.cam:
		so.cam.reset_frame(patch.forward())
		so.cam.snap()


static func _biggest_pile(so: SliceOrbit) -> TrashPiles.Pile:
	var f: SphereField = so.globe.field
	var yard: Vector3 = so.globe.site_point(0, Vector3.ZERO)
	var best: TrashPiles.Pile = null
	var nearest: TrashPiles.Pile = null  # the late game has cleaned all of them round the yard
	var least: float = INF
	for p: TrashPiles.Pile in f.all_piles:
		if p.left <= 0.9:
			continue
		var far: float = f.hex_center(p.cell).distance_to(yard)
		if far < PILE_WITHIN_M and (best == null or p.shape.w > best.shape.w):
			best = p
		if far < least:
			least = far
			nearest = p
	return best if best else nearest


## On the yard's side of the heap, looking at it.
func _place_at_pile(so: SliceOrbit, pile: TrashPiles.Pile) -> void:
	var f: SphereField = so.globe.field
	var at: Vector3 = f.pile_transform(pile.cell, pile.shape).origin
	var way: Vector3 = (so.globe.site_point(0, Vector3.ZERO) - at).slide(at.normalized()).normalized()
	var d: Vector3 = (at + way * (pile.shape.z + 2.6)).normalized()
	(so.w.get("patch") as Patch).place_on_sphere(d * (f.terrain.R + f.terrain.height(d) + 0.6), -way)
	so.cam.reset_frame(-way)
	so.cam.snap()
	print("[bench] biggest pile: %s, %.1f m high, %.1f m across, %d pieces" % [pile.kind, pile.shape.w, pile.shape.z * 2.0, pile.total])


## The state a test must leave as it found it, as text: the whole save (without its time stamp)
## and where Lumi stands.
static func fingerprint(tree: SceneTree) -> Dictionary:
	tree.call_group("persist", "persist_save")
	var save: Dictionary = GameState.to_dict().duplicate(true)
	save.erase("saved_unix")
	# The clocks run for the few frames between a load and this look: compared apart, within 2 s.
	var clock: float = float((save.get("stats", {}) as Dictionary).get("time_played", 0.0))
	for path: Array in CLOCKS:
		var d: Variant = save
		for i: int in path.size() - 1:
			d = (d as Dictionary).get(path[i], {}) if d is Dictionary else {}
		if d is Dictionary:
			(d as Dictionary).erase(path[path.size() - 1])
	var w: Node = tree.current_scene
	var patch: Node3D = w.get("patch") if w else null
	# The world itself, not only what a save says of it: dirty cells, grown hexes, robots, junk.
	var so: SliceOrbit = w.get("orbit") as SliceOrbit if w else null
	var world: String = "none"
	if so and so.globe:
		var dirty: int = 0
		for c: int in so.globe.grid.cells_around(so.globe.start_cell(), 8):
			dirty += 1 if so.globe.cells.is_dirty(c) else 0
		var hl: HexLevels = w.get("hex_levels") as HexLevels
		var alive: int = 0
		for a: int in so.globe.field.piece_alive:
			alive += a
		world = "dirty cells near home %d, hexes with a level %d, robots %d, junk pieces %d" % [dirty, hl.levels.size() if hl else -1,
			so.crews.crew.units.size() if so.crews and so.crews.crew else -1, alive]
	var prof: Dictionary = CradleMode.to_dict().duplicate(true)
	prof.erase("saved_unix")
	world += " | profile " + JSON.stringify(prof, "", true)
	return {"save": JSON.stringify(save, "", true), "lumi": str(patch.global_position.snappedf(0.05)) if patch else "none", "clock": clock, "world": world}


static func _walk_diff(at: String, x: Variant, y: Variant) -> void:
	if x is Dictionary and y is Dictionary:
		var keys: Dictionary = {}
		for k: Variant in x:
			keys[k] = true
		for k: Variant in y:
			keys[k] = true
		for k: Variant in keys:
			PerfBench._walk_diff("%s/%s" % [at, str(k)], (x as Dictionary).get(k), (y as Dictionary).get(k))
	elif JSON.stringify(x) != JSON.stringify(y):
		print("[bench] diff %s: %s -> %s" % [at, JSON.stringify(x).left(120), JSON.stringify(y).left(120)])


## Save keys that are clocks (they tick between a load and the look at it).
const CLOCKS: Array = [["stats", "time_played"], ["orbit", "day_t"], ["flags", "orbit_spin"], ["flags", "time_of_day"],
	["flags", "sky_turns_verdance"], ["orbit", "keep_t"],
	["flags", "banter", "t"], ["flags", "beetle_wait"], ["flags", "songs", "first_s"]]  # the night sky's turns, the keepers' tick, the small talk's clock, the beetles' wait and the first CD's run on the same way


## The heavy case, in memory only (the state was taken before): the start area clean and fully
## grown, a full crew working round the pad.
func _prepare_late(so: SliceOrbit) -> void:
	var g: OrbitPlanet = so.globe
	for n: Node in so.w.get_children():
		if n is CellVerdure:
			(n as CellVerdure).instant = true  # the green is there at once, not growing in during the route
	var core: Node = so.w.find_child("CoreCharge", true, false)
	if core:  # so much green at once owes its films: they took the picture and the controls mid-route
		core.process_mode = Node.PROCESS_MODE_DISABLED
	var grown: int = LifeDev.clean_cells(so, g.grid.cells_around(g.start_cell(), LATE_RINGS), 5)
	var crew: SphereCrew = so.crews.crew if so.crews else null
	var around: PackedInt32Array = g.grid.cells_around(g.start_cell(), 2)
	var k: int = 0
	if crew:
		for spec: Array in LATE_CREW:
			for i: int in int(spec[1]):
				crew.spawn(str(spec[0]), 0, around[(k + 1) % around.size()], g.start_cell(), "Bench-%d" % k)
				k += 1
	# So much cleaned at once sets off the game's own moments (a base levelling up, a story beat),
	# and they hold Lumi's controls. The route waits for them to end: it measures play, not a beat.
	var t0: int = Time.get_ticks_msec()
	var free_since: int = -1
	while Time.get_ticks_msec() - t0 < 90000 and not _stop:
		await _tree.process_frame
		var inp: Variant = (so.w.get("patch") as Node).get("input")
		var free: bool = inp != null and bool(inp.get("enabled")) and not so.any_screen_open() and not _tree.root.disable_3d
		if not free:
			free_since = -1
		elif free_since < 0:
			free_since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - free_since >= 3000:
			break
	_late_note = "%d hexes grown, %d robots" % [grown, k]
	print("[bench] late game: %s; Lumi's controls free after %.1f s" % [_late_note, (Time.get_ticks_msec() - t0) / 1000.0])


## Pieces of junk taken so far (the game's own count).
func _junk_taken() -> float:
	var n: float = 0.0
	for v: Variant in (GameState.stats.get("junk_removed", {}) as Dictionary).values():
		n += float(v)
	return n


## The whole game state as a save in memory.
func _take() -> Dictionary:
	_tree.call_group("persist", "persist_save")
	return GameState.to_dict().duplicate(true)


## Puts a taken state back and rebuilds the world from it (the loading screen).
func _restore(snap: Dictionary, prof: Dictionary = {}) -> void:
	# The world that goes must be gone before the old state is back: parts of it run even while the
	# game is paused (the achievements' once-a-second look found the late game's plants and wrote
	# them into the state that had just been put back). So: a black cover, the world freed, the
	# state back, then the loading screen builds the new world.
	var cur: Node = _tree.current_scene
	var path: String = cur.scene_file_path if cur and cur.scene_file_path != "" else "res://scenes/slice.tscn"
	var cover := ColorRect.new()
	cover.color = Color.BLACK
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(cover)
	move_child(cover, 0)
	await _tree.process_frame
	_tree.paused = false
	_tree.unload_current_scene()
	await _tree.process_frame
	# The profile too, only now: in the frame above the late game's world still ran and could
	# store its planet share there (system_pct 0 -> 6 in the next world's stats, seen on CI).
	if not prof.is_empty():
		CradleMode.profile = prof.duplicate(true)
	GameState.from_dict(snap)
	Pace.sync_flags()
	GameState.reload_in_memory = true
	Loader.goto(path)
	await _tree.process_frame
	await Loader.wait_done()
	cover.queue_free()
	# The same point after every load, however busy the machine: two seconds of GAME time (the
	# world's first refreshes, the yard's and the HUD's, run on game timers; a count of frames was
	# before them on a loaded box and after them on a quiet one), and a few frames on top.
	await _tree.create_timer(2.0, false).timeout
	for k: int in 8:
		await _tree.process_frame


func _run() -> void:
	var so: SliceOrbit = _orbit()
	var load_info: Dictionary = Loader.last_load.duplicate()
	# 1. The state, as a save in memory; from here on nothing is written to disk: not the save
	# (SaveManager), not the profile (the system's progress, worlds, relics: CradleMode), not Steam.
	active = true
	_going = true
	var profile_writes: bool = CradleMode.persist
	CradleMode.persist = false
	var control: bool = DevHooks.has("bench-control")
	if control:
		# The check (tools/check_bench.sh): what the test hands back must be what loading the same
		# save hands back. A game that was never loaded differs from its own save in keys a load
		# fills in, so the state is first put through one plain load; that is "before".
		_banner.text = "Speed test: control load"
		await _restore(_take())
		so = _orbit()  # the world was rebuilt
	var before: Dictionary = PerfBench.fingerprint(_tree)
	var snap: Dictionary = _take()
	var profile: Dictionary = CradleMode.profile.duplicate(true)
	if _late:
		_banner.text = "Speed test: setting up the late game"
		await _prepare_late(so)
	var vsync: int = DisplayServer.window_get_vsync_mode()
	var max_fps: int = Engine.max_fps
	var headless: bool = DisplayServer.get_name() == "headless"
	if not headless:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	print("[bench] start: %d steps, about %.0f s" % [ROUTE.size(), _route_seconds()])
	# 2. The route.
	var t0: int = Time.get_ticks_msec()
	var junk0: float = _junk_taken()
	var moved: float = 0.0
	var map_seen: bool = false
	_watch_parts(true)
	_sampling = true
	for st: Array in ROUTE:
		if _stop:
			break
		var step_was: String = _step
		_step = ""
		_release_all()
		so = _orbit()
		if so == null:
			break
		var pile: TrashPiles.Pile = null
		if st[2] != null:
			_place(so, st[2], st[3])
			await _wall(0.6 if step_was != "trash_pile" else 2.0)  # the camera settles; not counted
		else:
			pile = _biggest_pile(so)
			if pile == null:
				continue
			_place_at_pile(so, pile)
			await _wall(2.0)  # the junk round it comes in too
		var from: Vector3 = (so.w.get("patch") as Node3D).global_position
		_step = str(st[0])
		print("[bench-step] ", _step)
		var secs: float = float(st[1]) * _scale
		_banner.text = "Speed test: %s   (F9 or Esc stops it)" % _step.replace("_", " ")
		match _step:
			"stand":
				await _wall(secs)
			"walk_yard":
				_action("move_forward", true)
				_yaw_rate = TAU / 14.0  # one circle
				await _wall(secs)
			"boost_street":
				_action("move_forward", true)
				_action("boost", true)
				await _wall(secs)
			"look_lake":
				_yaw_rate = 0.25
				await _wall(secs * 0.5)
				_yaw_rate = -0.25
				await _wall(secs * 0.5)
			"scoop":
				_action("scoop", true)
				_action("move_forward", true)
				await _wall(secs)
			"trash_pile":  # stand looking at it, then clear it away piece by piece
				await _wall(secs * 0.4)
				var f: SphereField = so.globe.field
				var rest: Array = f.pieces_in(pile.cell).duplicate()
				var until: int = Time.get_ticks_msec() + int(secs * 600.0)
				while Time.get_ticks_msec() < until and not _stop and is_instance_valid(so.w):
					while not rest.is_empty():
						var pid: int = rest.pop_back()
						if f.piece_alive[pid] == 1 and f.pile_of(pid) == pile:
							so.collect_piece(pid)
							break
					await _wall(0.1)
			"map":
				await _wall(secs * 0.15)
				_action("open_globe", true)
				_action("open_globe", false)
				await _wall(secs * 0.6)
				map_seen = so.layers != null and so.layers.survey != null and so.layers.survey.is_open
				_action("open_globe", true)
				_action("open_globe", false)
				await _wall(secs * 0.25)
		if DevHooks.has("record-shaders"):
			ShaderPreheat.record_tree(_tree.root)
		if _orbit() == so:
			var d: float = (so.w.get("patch") as Node3D).global_position.distance_to(from)
			moved += d
			if DevHooks.has("bench-diff"):
				print("[bench]   %s: moved %.1f m, input on %s, screen open %s" % [str(st[0]), d, str((so.w.get("patch") as Node).get("input").get("enabled")), str(so.any_screen_open())])
	_step = ""
	_sampling = false
	_watch_parts(false)
	print("[bench] ended at %d physics ticks a second" % Engine.physics_ticks_per_second)
	print("[bench] route played: Lumi moved %.0f m, %d pieces of junk scooped, map opened %s" % [moved, int(_junk_taken() - junk0), str(map_seen)])
	_release_all()
	var ran_s: float = (Time.get_ticks_msec() - t0) / 1000.0
	var vmem: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))
	var tmem: int = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
	if not headless:
		DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps = max_fps
	_banner.text = "Speed test: putting the game back as it was"
	# 3. Everything back: the save from before, and the world rebuilt from it.
	so = _orbit()
	if so and so.layers and so.layers.survey and so.layers.survey.is_open:  # stopped with the map up
		_action("open_globe", true)
		_action("open_globe", false)
		await _tree.process_frame
	if DevHooks.has("bench-fault"):  # the check's own check: keep what the route did (must FAIL)
		snap = _take()
	CradleMode.profile = profile.duplicate(true)
	await _restore(snap, profile)
	CradleMode.profile = profile.duplicate(true)
	CradleMode.persist = profile_writes
	var after: Dictionary = PerfBench.fingerprint(_tree)
	active = false
	var same: bool = true
	if control:
		print("[bench] world before: %s" % before["world"])
		print("[bench] world after:  %s" % after["world"])
		same = before["save"] == after["save"] and before["lumi"] == after["lumi"] and before["world"] == after["world"] and absf(float(before["clock"]) - float(after["clock"])) < CLOCK_SLACK_S
		if not same:
			print("[bench] FAIL the state differs after the test: %s" % PerfBench._first_diff(before, after))
		else:
			print("[bench] PASS the save and Lumi's place after the test are those of a plain load (play time %.2f s -> %.2f s)" % [float(before["clock"]), float(after["clock"])])
	# 4. The numbers.
	var rep: Dictionary = _report(ran_s, vmem, tmem, load_info, vsync, headless)
	rep["stopped_early"] = _stop
	rep["scene"] = ("late game: " + _late_note) if _late else "as played"
	if control:
		rep["state_unchanged"] = same
	last_report = rep
	var f := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(rep, "  "))
		f.close()
	var line: String = PerfBench.summary(rep)
	if not headless:
		DisplayServer.clipboard_set(line)
	print("[bench] %s" % line)
	for id: String in (last_report["steps"] as Dictionary):
		print("[bench]   %s: %s" % [id, JSON.stringify(last_report["steps"][id])])
	print("[bench] saved to %s" % ProjectSettings.globalize_path(REPORT_PATH))
	_banner.text = ""
	_show_card(rep, line)
	if _quit:
		for k: int in 3:
			await _tree.process_frame
		print("[bench] card shown: %d labels, pause menu hint: %s" % [_card.find_children("*", "Label", true, false).size(), tr("F9: speed test")])
		_tree.quit(0 if same and rep["frames"] > 0 else 1)


static func _first_diff(a: Dictionary, b: Dictionary) -> String:
	if a.get("save") == b.get("save") and a["lumi"] == b["lumi"] and a.get("world") == b.get("world"):
		return "only the play clock: %.1f s -> %.1f s" % [float(a.get("clock", 0.0)), float(b.get("clock", 0.0))]
	if a["lumi"] != b["lumi"]:
		return "Lumi %s -> %s" % [a["lumi"], b["lumi"]]
	if a.get("world") != b.get("world"):
		return "the world: %s -> %s" % [a.get("world"), b.get("world")]
	if DevHooks.has("bench-diff"):
		PerfBench._walk_diff("", JSON.parse_string(a["save"]), JSON.parse_string(b["save"]))
	var x: String = a["save"]
	var y: String = b["save"]
	var i: int = 0
	while i < mini(x.length(), y.length()) and x[i] == y[i]:
		i += 1
	return "save: …%s -> …%s" % [x.substr(maxi(0, i - 70), 150), y.substr(maxi(0, i - 70), 150)]


func _route_seconds() -> float:
	var s: float = 0.0
	for st: Array in ROUTE:
		s += float(st[1]) * _scale + 0.6
	return s


## Frames a second from a list of frame times (ms): [average, the slowest 1% (their mean), longest ms].
static func rates(ms: PackedFloat32Array) -> Array:
	if ms.is_empty():
		return [0.0, 0.0, 0.0]
	var sorted: PackedFloat32Array = ms.duplicate()
	sorted.sort()
	var total: float = 0.0
	for v: float in sorted:
		total += v
	var n: int = maxi(1, int(ceil(sorted.size() * 0.01)))
	var worst: float = 0.0
	for i: int in n:
		worst += sorted[sorted.size() - 1 - i]
	return [1000.0 * sorted.size() / maxf(total, 0.001), 1000.0 * n / maxf(worst, 0.001), sorted[sorted.size() - 1]]


func _report(ran_s: float, vmem: int, tmem: int, load_info: Dictionary, vsync: int, headless: bool) -> Dictionary:
	var all := PackedFloat32Array()
	var steps: Dictionary = {}
	for st: Array in ROUTE:
		var id: String = str(st[0])
		var ms: PackedFloat32Array = _frames.get(id, PackedFloat32Array())
		all.append_array(ms)
		var r: Array = PerfBench.rates(ms)
		steps[id] = {"frames": ms.size(), "fps": snappedf(r[0], 0.1), "low1_fps": snappedf(r[1], 0.1), "longest_ms": snappedf(r[2], 0.1)}
		if _parts.has(id) and not ms.is_empty():
			var sums: PackedFloat64Array = _parts[id]
			for i: int in [0, 1, 4, 2, 3, 6, 7]:
				steps[id][PARTS[i] + "_ms"] = snappedf(sums[i] / ms.size(), 0.01)
			steps[id]["tick_ms"] = snappedf((sums[1] + sums[4]) / maxf(sums[5], 1.0), 0.01)
			steps[id]["draws"] = _mean(_draws.get(id, PackedInt32Array()))
			steps[id]["prims_k"] = _mean(_prims.get(id, PackedInt32Array())) / 1000
	var r_all: Array = PerfBench.rates(all)
	var d_sum: int = 0
	var d_max: int = 0
	var d_n: int = 0
	for n: PackedInt32Array in _draws.values():
		d_n += n.size()
		for v: int in n:
			d_sum += v
			d_max = maxi(d_max, v)
	var p_max: int = 0
	for n: PackedInt32Array in _prims.values():
		for v: int in n:
			p_max = maxi(p_max, v)
	var win: Vector2i = DisplayServer.window_get_size()
	var software: bool = headless or RenderingServer.get_video_adapter_name().to_lower().contains("llvmpipe")
	return {
		"version": 1,
		"game": str(ProjectSettings.get_setting("application/config/version", "")),
		"seconds": snappedf(ran_s, 0.1),
		"frames": all.size(),
		"fps": snappedf(r_all[0], 0.1),
		"low1_fps": snappedf(r_all[1], 0.1),
		"longest_ms": snappedf(r_all[2], 0.1),
		"steps": steps,
		"draw_calls_avg": int(d_sum / maxi(d_n, 1)),
		"draw_calls_max": d_max,
		"primitives_max": p_max,
		"video_mem_mb": int(vmem / 1048576.0),
		"texture_mem_mb": int(tmem / 1048576.0),
		"quality": ["Low", "Medium", "High", "Ultra"][clampi(Settings.quality, 0, 3)],
		"render_scale": Settings.render_scale,
		"window": "%dx%d" % [win.x, win.y],
		"screen_scale": snappedf(DisplayServer.screen_get_scale(), 0.01),
		"fullscreen": Settings.fullscreen,
		"vsync_setting": vsync != DisplayServer.VSYNC_DISABLED,
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"gpu": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"gpu_api": RenderingServer.get_video_adapter_api_version(),
		"cpu": OS.get_processor_name(),
		"cores": OS.get_processor_count(),
		"os": "%s %s" % [OS.get_name(), OS.get_version()],
		"memory_mb": int(OS.get_static_memory_usage() / 1048576.0),
		"load": load_info,
		"software_or_headless": software,
	}


## One line to paste.
static func summary(r: Dictionary) -> String:
	var l: Dictionary = r.get("load", {})
	return "Greenfall speed test%s: %.0f fps avg, %.0f fps 1%% low, longest frame %.0f ms | %s, %s, scale %.2f, %s | %s (%s) | draw calls %d avg / %d max, video memory %d MB | load %.1f s (build %.1f s, warm-up frame %.1f s)%s" % [
		" (late game)" if str(r.get("scene", "")).begins_with("late") else "",
		float(r.get("fps", 0.0)), float(r.get("low1_fps", 0.0)), float(r.get("longest_ms", 0.0)),
		str(r.get("quality", "?")), str(r.get("window", "?")), float(r.get("render_scale", 1.0)), str(r.get("renderer", "?")),
		str(r.get("gpu", "?")), str(r.get("os", "?")),
		int(r.get("draw_calls_avg", 0)), int(r.get("draw_calls_max", 0)), int(r.get("video_mem_mb", 0)),
		float(l.get("ready_ms", 0)) / 1000.0, float(l.get("build_ms", 0)) / 1000.0, float(l.get("warmup_longest_ms", 0)) / 1000.0,
		" | NOT a real graphics card: these numbers mean nothing" if bool(r.get("software_or_headless", false)) else ""]


func _show_card(r: Dictionary, line: String) -> void:
	# The game's one panel look (ui/inst.gd): a graphite plate, a header, cream text, quiet notes.
	_card = PanelContainer.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_card.add_theme_stylebox_override("panel", Inst.panel(20))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	_card.add_child(vb)
	vb.add_child(Inst.header("Speed test: late game" if _late else "Speed test"))
	var l: Dictionary = r.get("load", {})
	var rows: Array = [
		["Route", "stopped early" if bool(r.get("stopped_early", false)) else "%.0f seconds" % float(r["seconds"])],
		["Frames a second", "%.0f average,  %.0f in the slowest 1%%" % [float(r["fps"]), float(r["low1_fps"])]],
		["Longest frame", "%.0f ms" % float(r["longest_ms"])],
		["Draw calls", "%d average,  %d at most" % [int(r["draw_calls_avg"]), int(r["draw_calls_max"])]],
		["Video memory", "%d MB  (textures %d MB)" % [int(r["video_mem_mb"]), int(r["texture_mem_mb"])]],
		["Quality", "%s,  %s,  render scale %.2f" % [str(r["quality"]), str(r["window"]), float(r["render_scale"])]],
		["Renderer", "%s  (%s)" % [str(r["renderer"]), str(r["driver"])]],
		["Graphics card", str(r["gpu"])],
		["Loading this game", "%.1f s  (build %.1f s, longest warm-up frame %.1f s)" % [float(l.get("ready_ms", 0)) / 1000.0, float(l.get("build_ms", 0)) / 1000.0, float(l.get("warmup_longest_ms", 0)) / 1000.0]],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 5)
	vb.add_child(grid)
	for row: Array in rows:
		grid.add_child(Inst.text(str(row[0]), 18, Inst.MUTED))
		grid.add_child(Inst.text(str(row[1]), 18, Inst.CREAM, Inst.strong()))
	var parts: PackedStringArray = []
	for id: String in (r["steps"] as Dictionary):
		parts.append("%s %.0f" % [id.replace("_", " "), float(r["steps"][id]["fps"])])
	var notes: PackedStringArray = ["By part (frames a second):  " + ",  ".join(parts)]
	if _late:
		notes.append("Late game: %s (set up for the test only)." % _late_note)
	if bool(r.get("software_or_headless", false)):
		notes.append("No real graphics card here: these numbers mean nothing.")
	if not bool(r.get("state_unchanged", true)):
		notes.append("The game could not be put back exactly. Please report this.")
	notes.append("Your game is as it was before the test.")
	notes.append("A summary is on the clipboard: paste it to us.  Also saved as %s." % REPORT_PATH.get_file())
	if not _late:
		notes.append("Shift+F9: the same test as the late game (the town grown, 26 robots at work).")
	notes.append("F9 or Esc closes this.")
	for n: String in notes:
		var nl: Label = Inst.text(n, 15, Inst.MUTED)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size.x = 640.0
		vb.add_child(nl)
	add_child(_card)
	_card_open = true
	if DevHooks.has("bench-shot"):
		for k: int in 6:
			await _tree.process_frame
		DevHooks.save_viewport(DevHooks.get_s("bench-shot", "screenshots/bench_card.png"))
		_tree.quit(0)


func _close() -> void:
	_card_open = false
	queue_free()
