extends SceneTree
## How long the game stands still at moments that come late in a first game: the machines, the first
## night lamp, rain, the bridge, and every robot's four looks.
##   godot --path . --rendering-driver vulkan -s tools/later_stops.gd -- --fresh --no-intro --quality=0 --hitch=60
## With an empty save folder it is a first launch. `--only=rain,bridge` does some of them. Prints a
## table at the end; exit code 1 when a frame is over LIMIT_MS (never headless: it has no renderer).

const LIMIT_MS: float = 100.0
const SLOW_MS: float = 200.0
const SETTLE_S: float = 12.0
const WATCH_S: float = 5.0
const READY_MS: int = 150000
const PIPELINES: Array[String] = ["2D", "mesh", "surface", "draw", "special"]
const KINDS: Array[String] = ["scoopie", "haulbug", "seedling", "drip", "finder", "skimmer", "multibot"]
const STEPS: Array[String] = ["conveyor", "auto_baler", "recycler", "fabricator", "lamps", "rain", "bridge", "robots", "designs"]

var _world: Node
var _so: Object
var _rows: Array[String] = []
var _worst: float = 0.0
var _minutes: Dictionary = {}  # minute since the start -> [longest frame, frames over SLOW_MS]


func _initialize() -> void:
	await process_frame  # the autoloads are in
	seed(7)
	var loader: Node = root.get_node("Loader")
	loader.goto("res://scenes/slice.tscn")
	while loader.active:
		await process_frame
	_world = current_scene
	_so = _world.get("orbit")
	await _watch("play", SETTLE_S, false)
	# None of these can come this early in a real game: what is made after the start finishes first.
	var t0: int = Time.get_ticks_msec()
	while (root.has_node("ShaderPreheat") or root.has_node("RobotsAhead")) and Time.get_ticks_msec() - t0 < READY_MS:
		await _watch("made ahead", 5.0, false)
	print("[later-stops] made ahead after %.0f s more" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_give()
	var only: String = root.get_node("DevHooks").get_s("only", "") if root.get_node_or_null("DevHooks") else ""
	for step: String in STEPS:
		if only == "" or step in only.split(","):
			await call("_" + step)
	print("[later-stops] what | longest frame | the call itself | frames over 50 ms (pipelines asked for in them)")
	for row: String in _rows:
		print("[later-stops] | " + row)
	for m: int in _minutes:
		print("[later-stops] minute %d: longest frame %.0f ms, %d over %.0f ms" % [m, _minutes[m][0], _minutes[m][1], SLOW_MS])
	print("[later-stops] longest frame %.0f ms" % _worst)
	quit(1 if _worst > LIMIT_MS and DisplayServer.get_name() != "headless" else 0)


## Enough of everything, what the machines wait for, and weather that stays as it is.
func _give() -> void:
	var state: Node = root.get_node("GameState")
	for id: String in ["cubes", "parts"]:
		state.add_currency(id, load("res://core/big_num.gd").from_float(1e12))
	for id: String in ["conveyor", "auto_baler", "recycler"]:
		load("res://systems/research.gd").grant(id)
	_world.get("hub").level = 5
	var sky: Node = _world.get("sky_director")
	sky.weather_frozen = true
	sky.weather_grace = 0.0


func _conveyor() -> void:
	await _station("conveyor", "HOPPER_POS")


func _auto_baler() -> void:
	await _station("auto_baler", "")


func _recycler() -> void:
	await _station("recycler", "RECYCLER_POS")


func _station(id: String, at: String) -> void:
	var stations: Node3D = get_first_node_in_group("stations")
	var spot: Vector3 = stations.get(at) if at != "" else stations.frontier_pos()
	await _stand_by(stations.to_global(spot), "by the %s" % id)
	await _moment(id, func() -> bool: return stations.build(id), 8.0)


func _fabricator() -> void:
	var bf: GDScript = load("res://robots/fabricator/bot_fabricator.gd")
	await _stand_by(_so.yard_point("fabricator"), "by the fabricator")
	await _moment("fabricator", func() -> bool:
		bf.state(bf.planet_of(_world))["built"] = true
		var f: Node = bf.attach(_world)
		load("res://systems/camp/machine_reveal.gd").reveal(_world, "Bot Fabricator", f.model.global_position, false)
		return true, 8.0)


func _lamps() -> void:
	var builds: GDScript = load("res://systems/camp/yard_builds.gd")
	await _stand_by(_so.yard_point("lamps"), "by the lamp")
	await _moment("generator", func() -> bool:
		builds.mark_built("generator")
		builds.events.built.emit("generator")
		return true)
	await _moment("lamps", func() -> bool:
		builds.mark_built("lamps")
		builds.events.built.emit("lamps")
		return true)
	await _moment("night", func() -> bool:
		_world.get("sky_director").time_of_day = 0.0
		return true)
	_world.get("sky_director").time_of_day = 0.4
	await _watch("day again", WATCH_S)


func _rain() -> void:
	var sky: Node = _world.get("sky_director")
	await _moment("rain", func() -> bool:
		sky.clouds = 0.9
		sky.haze = 0.0
		return true, 10.0)
	sky.clouds = 0.2
	await _watch("rain ends", WATCH_S)


func _bridge() -> void:
	var town: Node = load("res://planet/bellford/bellford.gd").inst
	var span: Node3D = town.bridge
	var lumi: Node3D = _world.get("patch")
	lumi.place_on_sphere(span.to_global(Vector3(-6.0, 1.0, 0.0)), span.global_basis.x)
	await _watch("arriving at the bridge", 12.0, false)
	await _moment("bridge", func() -> bool:
		town._fix(false)
		return true, 6.0)
	var x: Array[float] = [-6.0]
	await _watch("crossing", 12.0, true, func(delta: float) -> void:
		x[0] = minf(x[0] + delta * 6.0, span.length + 8.0)
		lumi.place_on_sphere(span.to_global(Vector3(x[0], span.deck_h(x[0]) + 0.1, 0.0)), span.global_basis.x))


## The first Mk III earns a design, and its card only comes once there is a Locker.
func _robots() -> void:
	root.get_node("GameState").flags["locker_owned"] = true
	for id: String in ["bench", "bot_bay"]:
		load("res://systems/camp/yard_builds.gd").state()[id] = true
	var bays: GDScript = load("res://systems/camp/bot_bay.gd")
	bays.mark_built(bays.HOME)
	var bay: Node3D = bays.of(_world)
	await _stand_by(bay.global_position, "by the bay")
	var fleet: Node = _world.get("fleet")
	for kind: String in KINDS:
		await _moment("%s Mk I" % kind, func() -> bool:
			fleet._roll_out(kind, bay.build_point(), "")
			return true, 3.0)
		for mk: String in ["Mk II", "Mk III", "Mk IV"]:
			await _moment("%s %s" % [kind, mk], func() -> bool: return fleet.upgrade_tier(kind), 3.0)


## The picker at the Locker, then every design in it.
func _designs() -> void:
	var designs: GDScript = load("res://systems/designs.gd")
	print("[later-stops] designs earned so far: ", designs.unlocked())
	var panel: Control = load("res://ui/cosmetics_panel.gd").new()
	panel.size = Vector2(1080, 680)
	await _moment("design picker", func() -> bool:
		root.add_child(panel)
		return true, 2.0)
	for id: String in designs.ids():
		await _moment("picker %s" % id, func() -> bool:
			panel._show(id)
			return true, 1.5)
	panel.queue_free()


## Lumi a few steps from `at`, looking at it.
func _stand_by(at: Vector3, what: String) -> void:
	var up: Vector3 = at.normalized()
	var home: Vector3 = (_so.site_point() if _so.has_method("site_point") else _world.get("depot").global_position) - at
	var away: Vector3 = (home - up * home.dot(up))
	away = away.normalized() if away.length() > 1.0 else up.cross(Vector3.RIGHT).normalized()
	var spot: Vector3 = _so.globe.terrain.ground((at + away * 6.0).normalized())
	_world.get("patch").place_on_sphere(spot + up * 0.5, -away)
	await _watch(what, 6.0, false)


func _moment(what: String, act: Callable, seconds: float = WATCH_S) -> void:
	var t: int = Time.get_ticks_usec()
	var done: bool = act.call()
	var ms: float = (Time.get_ticks_usec() - t) / 1000.0
	if not done:
		push_error("[later-stops] %s did not happen" % what)
	await _watch(what, seconds, true, Callable(), ms)


func _watch(what: String, seconds: float, counts: bool = true, step: Callable = Callable(), call_ms: float = 0.0) -> void:
	var long := PackedStringArray()
	var worst: float = 0.0
	var t0: int = Time.get_ticks_usec()
	var last: int = t0 - int(call_ms * 1000.0)  # the call ran in the first of these frames
	var made: Array[int] = _made()
	var asked: Array[int] = made
	while last - t0 < seconds * 1e6:
		await process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - last) / 1000.0
		worst = maxf(worst, ms)
		var minute: Array = _minutes.get_or_add(now / 60000000 + 1, [0.0, 0])
		minute[0] = maxf(minute[0], ms)
		minute[1] += 1 if ms > SLOW_MS else 0
		var made_now: Array[int] = _made()
		if ms > 50.0:
			long.append("%.0f at %.1f s (%s)" % [ms, (now - t0) / 1e6, _more(made, made_now)])
		if step.is_valid():
			step.call(minf(ms, 100.0) / 1000.0)
		made = made_now
		last = now
	var row: String = "%s | %.0f | %.0f | %s | in all: %s" % [what, worst, call_ms, ", ".join(long.slice(0, 12)), _more(asked, made)]
	print("[later-stops] " + row)
	if counts:
		_rows.append(row)
		_worst = maxf(_worst, worst)


func _more(before: Array[int], after: Array[int]) -> String:
	var out := PackedStringArray()
	for i: int in before.size():
		if after[i] > before[i]:
			out.append("%s %d" % [PIPELINES[i], after[i] - before[i]])
	return " ".join(out)


## Pipelines asked for so far. "draw" are the ones the frame had to wait for.
func _made() -> Array[int]:
	var out: Array[int] = []
	for i: int in range(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION + 1):
		out.append(RenderingServer.get_rendering_info(i))
	return out
