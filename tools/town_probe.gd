class_name TownProbe
extends Node
## [perf] How smooth a hub town's build is in play, town by town (headless ok):
##     godot --headless --path . -- --fresh --orbit --no-intro --town-probe [--town-probe-hubs=1,9] [--town-probe-quit] [--town-probe-hitch[=ms]]
## After the load, with Lumi standing in the start yard, every listed hub's town is built the way
## the game builds it when Lumi walks up (SiteManager.build_hub under a play budget, a few ms of
## work a frame), one town at a time, and freed again. Per town it prints a `[town-probe]` line:
## frames the build took, the longest frame's main-thread CPU, frames over 33 ms and over 50 ms, and
## the longest stretch of build work between two yields with the yield it ended at (the step to
## split next). A summary line ends the run. The site streamer is held still meanwhile, so Lumi's
## own walk does not build or free anything. The frame numbers include the rest of a play frame
## (Lumi, the HUD, the junk streamer), as the player feels it.

var so: SliceOrbit
var _hubs: Array[int] = []


func setup(p_so: SliceOrbit) -> void:
	so = p_so
	name = "TownProbe"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var tree: SceneTree = get_tree()
	while BuildBudget.active():
		await tree.process_frame
	for k: int in 120:  # the start settles (streamer, junk fill)
		await tree.process_frame
	var sm: SiteManager = so.globe.site_manager
	if sm == null:
		print("[town-probe] no site manager")
		_done(1)
		return
	var arg: String = DevHooks.get_s("town-probe-hubs", "all") if DevHooks.has("town-probe-hubs") else "all"
	if arg == "" or arg == "all":
		for i: int in range(1, sm.sites.size()):
			_hubs.append(i)
	else:
		for s: String in arg.split(","):
			if s.is_valid_int() and int(s) > 0 and int(s) < sm.sites.size():
				_hubs.append(int(s))
	sm.set_process(false)
	if DevHooks.has("town-probe-hitch"):  # the long frames' lines, with what ran in them (systems/hitch.gd)
		Hitch.start(DevHooks.get_f("town-probe-hitch", 40.0) if DevHooks.get_f("town-probe-hitch", 40.0) > 1.0 else 40.0)
	var worst: float = 0.0
	var worst_at: String = ""
	var over33: int = 0
	var over50: int = 0
	for i: int in _hubs:
		sm.free_hub(i)
		for k: int in 10:
			await tree.process_frame
		var t0: int = Time.get_ticks_usec()
		var last_cpu: int = BuildBudget.cpu_us()
		var tb: int = Time.get_ticks_usec()
		var p: SitePrefab = sm.build_hub(i)
		var call_ms: float = (Time.get_ticks_usec() - tb) / 1000.0
		var b: BuildBudget = BuildBudget.current
		var frames: int = 0
		var mx: float = 0.0
		var n33: int = 0
		var n50: int = 0
		var cpu_sum: float = 0.0
		while is_instance_valid(p) and not p.is_built and frames < 6000:
			await tree.process_frame
			Hitch.frame("in hub %d's build" % i)
			var c: int = BuildBudget.cpu_us()
			var ms: float = (c - last_cpu) / 1000.0
			last_cpu = c
			frames += 1
			cpu_sum += ms
			mx = maxf(mx, ms)
			if ms > 33.0:
				n33 += 1
			if ms > 50.0:
				n50 += 1
		var slice: String = "%.0f ms at %s" % [b.longest_us / 1000.0, b.longest_at] if b else "-"
		var nm: String = str(sm.sites[i].get("name", "")) if sm.sites[i] is Dictionary else ""
		if nm == "" and HubPlan.has_plan(sm.planet_id):
			nm = str(HubPlan.entry(sm.planet_id, i).get("id", ""))
		print("[town-probe] hub %d %s: %d frames (%.1f s), longest frame %.0f ms, mean %.1f ms, over 33 ms %d, over 50 ms %d; longest build slice %s; build_hub call %.0f ms" % [
			i, nm, frames, (Time.get_ticks_usec() - t0) / 1e6, mx, cpu_sum / maxf(1.0, float(frames)), n33, n50, slice, call_ms])
		if mx > worst:
			worst = mx
			worst_at = "hub %d" % i
		over33 += n33
		over50 += n50
		sm.free_hub(i)
		for k: int in 20:
			await tree.process_frame
	sm.set_process(true)
	print("[town-probe] summary: %d towns, longest frame %.0f ms (%s), frames over 33 ms %d, over 50 ms %d" % [_hubs.size(), worst, worst_at, over33, over50])
	_done(0)


func _done(code: int) -> void:
	if DevHooks.has("town-probe-quit"):
		get_tree().quit(code)
