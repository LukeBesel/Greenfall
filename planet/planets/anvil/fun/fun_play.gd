extends Node
## Dev: walks one of Anvil's small surprises (anvil_fun.gd) in the real game.
##   godot --headless --path . -- --fresh --no-intro --planet-start=anvil --orbit-planet=anvil \
##       --hop-skip --save-dir=NAME --fun-play=PART[,PART]
##   --fun-at=N,N         site numbers (default 1); each part's play_through() runs at each
##   --fun-woken=0        leaves the bases asleep (default: they are awake)
##   --fun-clean=K        makes that share of each base's land clean first, 0..1 (default: as it is)
##   --fun-shots=DIR      absolute; rendered runs save DIR/<part>_<site>_<name>.png
##   --fun-reload=1       saves at the end, so that a second start with the same --save-dir and
##                        --planet-start=none, without --fresh, shows what came back
##                        (--planet-start=anvil always begins a new world)
## `[fun] ok / FAIL` lines; quits when done, 1 after a FAIL.

var _world: Node
var _fails: int = 0
var _label: String = ""


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	_world = get_parent()
	var tree: SceneTree = get_tree()
	while Loader.busy() or AnvilFun.of(_world) == null or AnvilFun.of(_world).purpose == null:
		await tree.process_frame
	var fun: AnvilFun = AnvilFun.of(_world)
	await tree.create_timer(2.0).timeout
	RenderingServer.render_loop_enabled = not _pictures()
	var tutorial: Tutorial = _world.get("tutorial") as Tutorial
	if tutorial and not tutorial.done():
		tutorial.skip()
	DevHooks.args["rocket-tier"] = str(RocketTiers.max_tier())
	for s: String in DevHooks.get_s("fun-at", "1").split(",", false):
		var i: int = int(s)
		if fun.purpose.site != i:
			_say("flown to site %d" % i, await fun.purpose.sites.hop_to(i))
		if DevHooks.get_f("fun-woken", 1.0) > 0.0 and i > 0 and not HubPlan.woken(i):
			HubPlan.state(i)["woken"] = true
			fun.purpose.sm.set_built(i)
			fun.purpose.sm.set_level(i, 3)
		if DevHooks.has("fun-clean"):
			_clean(fun, i, DevHooks.get_f("fun-clean", 0.0))
		for k: int in 600:
			if fun.site == i:
				break
			await tree.create_timer(0.5).timeout
		_say("site %d stands" % i, fun.site == i)
		await tree.create_timer(2.0).timeout
		for part: String in DevHooks.get_s("fun-play", "").split(",", false):
			_label = "%s_%d" % [part, i]
			if not fun.parts.has(part):
				_say("part %s exists" % part, false)
				continue
			var bad: Array[String] = await (fun.parts[part] as FunPart).play_through(i, _snap)
			_say("%s at site %d%s" % [part, i, "" if bad.is_empty() else ": " + ", ".join(bad)], bad.is_empty())
	if DevHooks.get_f("fun-reload", 0.0) > 0.0:
		_say("saved", SaveManager.save_game())
	print("[fun] %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	tree.quit(mini(_fails, 1))


func _say(what: String, ok: bool) -> void:
	print("[fun] %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


static func _clean(fun: AnvilFun, i: int, want: float) -> void:
	var land: SphereField = fun.field()
	var region: Array = Array(fun.purpose.sm.regions[i])
	var at: Vector3 = fun.pad(i)
	region.sort_custom(func(a: int, b: int) -> bool: return land.hex_center(a).distance_squared_to(at) < land.hex_center(b).distance_squared_to(at))
	var dev: GDScript = load("res://planet/sites/life_dev.gd") as GDScript
	dev.call("clean_cells", fun.purpose.so, PackedInt32Array(region.slice(0, int(region.size() * want))), 3)


func _pictures() -> bool:
	return DisplayServer.get_name() != "headless" and DevHooks.has("fun-shots")


## Only the pictured frames are drawn: a computer without a graphics card would need an hour for the rest.
func _snap(name_: String) -> void:
	if not _pictures():
		return
	RenderingServer.render_loop_enabled = true
	for k: int in 6:  # the camera and the light settle
		await RenderingServer.frame_post_draw
	var dir: String = DevHooks.get_s("fun-shots", "/tmp")
	DirAccess.make_dir_recursive_absolute(dir)
	DevHooks.save_viewport("%s/%s_%s.png" % [dir, _label, name_])
	RenderingServer.render_loop_enabled = false
	print("[fun] picture %s_%s" % [_label, name_])
