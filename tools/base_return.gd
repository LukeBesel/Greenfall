extends "res://tools/ochre_signs_play.gd"
## Dev: how long the game stands still while a base goes up in front of Lumi. For each base of
## `--base-return=1,3,5` (site numbers; empty: all but home) it puts Lumi 60 m outside the distance at which the base is built, then just
## inside it, and watches the frames until the base stands and is checked. Works on any planet:
##   godot --headless --path . -- --orbit --no-intro --save-dir=NAME --base-return
## `--base-return-quit=N [--base-return-free]`: quits N frames into the first base's build instead.
## One `[base-return]` line a base: its time to build, the longest frames and what ran in them. Then the
## same jump again with the base standing: what the jump alone costs (land, trash, crews), not the base.

var _sm: SiteManager


func _go() -> void:
	var world: Node = get_parent()
	while Loader.busy() or OrbitSites.of(world) == null or OrbitSites.of(world).sm == null:
		await get_tree().process_frame
	_sm = OrbitSites.of(world).sm
	_lumi = world.get("patch") as Patch
	await get_tree().create_timer(5.0).timeout
	var which: PackedStringArray = DevHooks.get_s("base-return", "1").split(",", false)
	if which.size() == 1 and which[0] == "1" and not DevHooks.has("base-return-one"):
		which.clear()
		for i: int in range(1, _sm.sites.size()):
			which.append(str(i))
	for s: String in which:
		await _base(int(s))
	get_tree().quit()


func _put(i: int, m: float) -> void:
	var pad: Transform3D = _sm.sites[i]["transform"]
	var at: Vector3 = (pad * Vector3(0, 0, m)).normalized()
	_lumi.call("place_on_sphere", _sm.terrain.ground(at) + at * 0.6, (pad.origin - at * _sm.terrain.R).slide(at).normalized())


func _base(i: int) -> void:
	if _sm.prefab(i) != null:
		_sm.free_hub(i)
	_put(i, SiteManager.FREE_R + 40.0)
	for k: int in 120:
		await get_tree().process_frame
	_put(i, SiteManager.BUILD_R - 10.0)
	if DevHooks.has("base-return-quit"):  # leave the game that many frames into the build
		while _sm.prefab(i) == null:
			await get_tree().process_frame
		for k: int in int(DevHooks.get_f("base-return-quit", 10.0)):
			await get_tree().process_frame
		print("[base-return] base %d: quitting in its build (built %s, at %s)" % [i, _sm.prefab(i).is_built, BuildBudget.last_at])
		if DevHooks.has("base-return-free"):  # the base goes away first
			_sm.free_hub(i)
			for k: int in 60:
				await get_tree().process_frame
		get_tree().quit()
		await get_tree().create_timer(30.0).timeout
	var frames: Array = []
	var began: int = -1
	var t0: int = Time.get_ticks_usec()
	var after: int = 0
	var whole: int = -1  # the frame in which it is shown
	while after < 300 and Time.get_ticks_usec() - t0 < 60000000:
		var was: int = Time.get_ticks_usec()
		await get_tree().process_frame
		var p: SitePrefab = _sm.prefab(i)
		if p != null and began < 0:
			began = was
		if began >= 0:
			frames.append([(Time.get_ticks_usec() - was) / 1000.0, frames.size(), BuildBudget.last_at])
		if p != null and p.is_built and whole < 0:
			whole = frames.size()
		if p != null and _sm.probed.has(i):
			after += 1
	var total: float = (Time.get_ticks_usec() - began) / 1000.0
	var sum: float = 0.0
	if DevHooks.has("base-return-all"):  # every frame round the moment it is shown
		print("[base-return]   from #%d: %s" % [maxi(0, whole - 3), ", ".join(frames.slice(maxi(0, whole - 3), whole + 45).map(func(f: Array) -> String: return "%.0f" % f[0]))])
	frames.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for f: Array in frames.slice(0, 5):
		sum += f[0]
	print("[base-return] base %d (%s, stage %d): %d frames, %.0f ms, whole at #%d; longest %s" % [i, _sm.prefab(i).site_id if _sm.prefab(i) else "?", _sm.levels[i], frames.size(), total, whole,
		", ".join(frames.slice(0, 5).map(func(f: Array) -> String: return "%.0f ms (#%d %s)" % f))])
	_put(i, SiteManager.FREE_R - 20.0)
	for k: int in 120:
		await get_tree().process_frame
	_put(i, SiteManager.BUILD_R - 10.0)
	var alone: Array = []
	for k: int in 90:
		var was: int = Time.get_ticks_usec()
		await get_tree().process_frame
		alone.append([(Time.get_ticks_usec() - was) / 1000.0, k])
	alone.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("[base-return]   the jump alone: longest %s" % ", ".join(alone.slice(0, 5).map(func(f: Array) -> String: return "%.0f ms (#%d)" % f)))
