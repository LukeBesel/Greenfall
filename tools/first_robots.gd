extends SceneTree
## How long the game stands still when a robot of each kind first comes out of the Bot Bay.
##   godot --path . --rendering-driver vulkan -s tools/first_robots.gd -- --fresh --no-intro --quality=0
## With an empty save folder it is a first launch. Prints every frame over 50 ms in the seconds
## after each roll-out; exit code 1 when one is over LIMIT_MS (never headless: it has no renderer).

const LIMIT_MS: float = 100.0
const SETTLE_S: float = 12.0
const WATCH_S: float = 5.0
const READY_MS: int = 90000
const KINDS: Array[String] = ["scoopie", "scoopie", "haulbug", "seedling", "drip", "finder", "skimmer", "multibot"]


func _initialize() -> void:
	await process_frame  # the autoloads are in
	var loader: Node = root.get_node("Loader")
	loader.goto("res://scenes/slice.tscn")
	while loader.active:
		await process_frame
	var world: Node = current_scene
	await _watch("play", SETTLE_S)
	# No bay stands this early in a real game: let what is made after the start finish first.
	var t_ready: int = Time.get_ticks_msec()
	while (root.has_node("ShaderPreheat") or root.has_node("RobotsAhead")) and Time.get_ticks_msec() - t_ready < READY_MS:
		await _watch("made ahead", 5.0)
	print("[first-robots] made ahead after %.0f s more" % ((Time.get_ticks_msec() - t_ready) / 1000.0))
	for id: String in ["bench", "bot_bay"]:
		load("res://systems/camp/yard_builds.gd").state()[id] = true
	var bays: GDScript = load("res://systems/camp/bot_bay.gd")
	bays.mark_built(bays.HOME)
	var bay: Node3D = bays.of(world)
	var lumi: Node3D = world.get("patch")
	var at: Vector3 = bay.global_position + bay.global_basis.z * 5.0
	lumi.global_position = at + bay.global_basis.y
	await _watch("bay", WATCH_S)
	var worst: float = 0.0
	var fleet: Node = world.get("fleet")
	for kind: String in KINDS:
		var t: int = Time.get_ticks_usec()
		fleet._roll_out(kind, bay.build_point(), "")
		var ms: float = (Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, await _watch("%s (call %.0f ms, %s)" % [kind, ms, "near" if fleet.crew.units[-1]["bot"] else "FAR"], WATCH_S))
	print("[first-robots] longest frame %.0f ms" % worst)
	quit(1 if worst > LIMIT_MS and DisplayServer.get_name() != "headless" else 0)


func _watch(what: String, seconds: float) -> float:
	var long := PackedStringArray()
	var worst: float = 0.0
	var t0: int = Time.get_ticks_usec()
	var last: int = t0
	var made: Array[int] = _made()
	while last - t0 < seconds * 1e6:
		await process_frame
		var now: int = Time.get_ticks_usec()
		var ms: float = (now - last) / 1000.0
		worst = maxf(worst, ms)
		var made_now: Array[int] = _made()
		if ms > 50.0:
			var names: Array[String] = ["2D", "mesh", "surface", "draw", "special"]
			var what_for := PackedStringArray()
			for i: int in made.size():
				if made_now[i] > made[i]:
					what_for.append("%s %d" % [names[i], made_now[i] - made[i]])
			long.append("%.0f at %.1f s (%s)" % [ms, (now - t0) / 1e6, " ".join(what_for)])
		made = made_now
		last = now
	print("[first-robots] %s: worst %.0f ms; over 50: %s" % [what, worst, ", ".join(long)])
	return worst


## Pipelines asked for so far. "draw" are the ones the frame had to wait for.
func _made() -> Array[int]:
	var out: Array[int] = []
	for i: int in range(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION + 1):
		out.append(RenderingServer.get_rendering_info(i))
	return out
