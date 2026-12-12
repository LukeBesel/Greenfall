extends Node
## [Q05] Frame-cost sampler and landing-stutter run (docs/qa/claude/q05.md).
## --q05=bench: while the speed test samples (PerfBench), splits each frame's wall time into the
##   render part (RenderingServer frame_pre_draw -> frame_post_draw, main thread) and the rest
##   (process + physics + engine), per route step; viewport measured CPU / GPU render time too.
## --q05=land: late home (6 rings grown, LATE_CREW x --q05-crew-x), --q05-far-crew robots at each
##   target hub, then rocket hops to --q05-hubs; every frame over 30 ms in the first 20 s after
##   touchdown is listed (with --hitch the game's own [hitch] lines name what ran).

var _mode: String = ""
var _pre_us: int = 0
var _render_us: int = 0
var _last_us: int = 0
var _last_cpu: int = 0
var _stats: Dictionary = {}  # step -> {wall: PackedFloat32Array, render: ..., vcpu: ..., vgpu: ...}
var _was_sampling: bool = false
var _vp_rid: RID
var _paused_was: bool = false
# land mode
var _touch_us: int = -1
var _touch_hub: int = -1
var _land_frames: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_mode = DevHooks.get_s("q05", "bench")
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre_us = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: _render_us = Time.get_ticks_usec() - _pre_us)
	_vp_rid = get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp_rid, true)
	if _mode == "land":
		_land.call_deferred()


func _process(_d: float) -> void:
	var now: int = Time.get_ticks_usec()
	var wall: float = (now - _last_us) / 1000.0 if _last_us > 0 else 0.0
	var cpu_now: int = BuildBudget.cpu_us()
	var cpu: float = (cpu_now - _last_cpu) / 1000.0 if _last_cpu > 0 else 0.0
	_last_us = now
	_last_cpu = cpu_now
	if _mode == "bench":
		_bench_sample(wall)
	elif _touch_us > 0:
		var since: float = (now - _touch_us) / 1e6
		if since <= 20.0:
			_land_frames.append([_touch_hub, since, wall, cpu])


func _bench_sample(wall: float) -> void:
	var b: Variant = PerfBench._inst
	var sampling: bool = b != null and is_instance_valid(b) and bool(b.get("_sampling"))
	if sampling and get_tree().paused != _paused_was:  # the route measures play: a pause in it spoils the numbers
		_paused_was = get_tree().paused
		var so: Node = _orbit()
		var open: Array = []
		for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if (n as CanvasLayer).visible and n.process_mode == Node.PROCESS_MODE_ALWAYS or n.process_mode == Node.PROCESS_MODE_WHEN_PAUSED:
				open.append(str(n.name))
		print("[q05] tree paused %s during step %s (screen open %s; layers that run paused: %s)" % [_paused_was, str(b.get("_step")), str(so.call("any_screen_open")) if so else "?", ", ".join(open.slice(0, 12))])
	if sampling and wall > 0.0:
		var step: String = str(b.get("_step"))
		if step != "":
			var s: Dictionary = _stats.get(step, {"wall": PackedFloat32Array(), "render": PackedFloat32Array(), "vcpu": PackedFloat32Array(), "vgpu": PackedFloat32Array(), "draws": PackedInt32Array(), "prims": PackedInt32Array()})
			_push(s, "wall", wall)
			_push(s, "render", _render_us / 1000.0)
			_push(s, "vcpu", RenderingServer.viewport_get_measured_render_time_cpu(_vp_rid) + RenderingServer.get_frame_setup_time_cpu())
			_push(s, "vgpu", RenderingServer.viewport_get_measured_render_time_gpu(_vp_rid))
			var d: PackedInt32Array = s["draws"]
			d.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
			s["draws"] = d
			var p: PackedInt32Array = s["prims"]
			p.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)))
			s["prims"] = p
			_stats[step] = s
	if _was_sampling and not sampling:
		_print_bench()
	_was_sampling = sampling


func _push(s: Dictionary, k: String, v: float) -> void:
	var a: PackedFloat32Array = s[k]
	a.append(v)
	s[k] = a


static func _mean(a: Variant) -> float:
	var t: float = 0.0
	for v: float in a:
		t += v
	return t / maxf(1.0, float(a.size()))


static func _pct(a: PackedFloat32Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var s: PackedFloat32Array = a.duplicate()
	s.sort()
	return s[clampi(int(q * (s.size() - 1)), 0, s.size() - 1)]


func _print_bench() -> void:
	var robots: int = 0
	var crew: Array = get_tree().root.find_children("SphereCrew", "", true, false)
	if not crew.is_empty():
		robots = (crew[0].get("units") as Array).size()
	print("[q05] bench split (ms a frame; render = pre_draw..post_draw on the main thread; rest = wall - render), robots %d, %s" % [robots, RenderingServer.get_video_adapter_name()])
	print("[q05] step          frames  wall_mean  wall_p99  wall_max  render_mean  rest_mean  vp_cpu  vp_gpu  draws_mean  draws_max  prims_mean")
	var all := {"wall": PackedFloat32Array(), "render": PackedFloat32Array(), "vcpu": PackedFloat32Array(), "vgpu": PackedFloat32Array()}
	var dall := PackedInt32Array()
	var pall := PackedInt32Array()
	for step: String in _stats:
		var s: Dictionary = _stats[step]
		for k: String in all:
			var a: PackedFloat32Array = all[k]
			a.append_array(s[k])
			all[k] = a
		dall.append_array(s["draws"])
		pall.append_array(s["prims"])
		_line(step, s["wall"], s["render"], s["vcpu"], s["vgpu"], s["draws"], s["prims"])
	_line("ALL", all["wall"], all["render"], all["vcpu"], all["vgpu"], dall, pall)


func _line(step: String, wall: PackedFloat32Array, render: PackedFloat32Array, vcpu: PackedFloat32Array, vgpu: PackedFloat32Array, draws: PackedInt32Array, prims: PackedInt32Array) -> void:
	var dmax: int = 0
	for v: int in draws:
		dmax = maxi(dmax, v)
	print("[q05] %-13s %6d  %9.2f  %8.2f  %8.1f  %11.2f  %9.2f  %6.2f  %6.2f  %10.0f  %9d  %10.0f" % [step, wall.size(), _mean(wall), _pct(wall, 0.99), _pct(wall, 1.0),
		_mean(render), _mean(wall) - _mean(render), _mean(vcpu), _mean(vgpu), _mean(draws), dmax, _mean(prims)])


# ---- landing ----

func _orbit() -> Node:
	for n: Node in get_tree().root.find_children("*", "SliceOrbit", true, false):
		return n
	return null


func _land() -> void:
	var so: Node = null
	while true:
		await get_tree().process_frame
		so = _orbit()
		if so != null and so.get("w") != null and not bool(so.get("w").get("building")) and so.get("sites") != null and so.get("crews") != null:
			break
	await get_tree().create_timer(3.0).timeout
	var g: OrbitPlanet = so.get("globe")
	var t0: int = Time.get_ticks_msec()
	var crew_x: float = DevHooks.get_f("q05-crew-x", 1.0)
	var grown: int = 0
	if crew_x >= 0.0 and not DevHooks.has("q05-no-grow"):
		grown = LifeDev.clean_cells(so, g.grid.cells_around(g.start_cell(), PerfBench.LATE_RINGS), 5)
	var crew: SphereCrew = (so.get("crews") as OrbitCrews).crew
	var around: PackedInt32Array = g.grid.cells_around(g.start_cell(), 2)
	var k: int = 0
	for spec: Array in PerfBench.LATE_CREW:
		for i: int in int(round(float(spec[1]) * crew_x)):
			crew.spawn(str(spec[0]), 0, around[(k + 1) % around.size()], g.start_cell(), "Q05-%d" % k)
			k += 1
	var hubs: PackedStringArray = DevHooks.get_s("q05-hubs", "1,2,3").split(",", false)
	var far_n: int = int(DevHooks.get_f("q05-far-crew", 8.0))
	var sm: SiteManager = (so.get("sites") as OrbitSites).sm
	var far: int = 0
	for h: String in hubs:
		var hc: int = int(sm.sites[int(h)]["cell"])
		var ar: PackedInt32Array = g.grid.cells_around(hc, 2)
		for i: int in far_n:
			crew.spawn(["scoopie", "haulbug", "scoopie", "multibot"][i % 4], 0, ar[(i + 1) % ar.size()], hc, "Q05f-%s-%d" % [h, i])
			far += 1
	print("[q05] late set-up: %d hexes grown, %d robots home, %d at the far hubs (%d ms)" % [grown, k, far, Time.get_ticks_msec() - t0])
	# The moments the cleaning sets off hold Lumi's controls; wait for them (as PerfBench._prepare_late).
	var t1: int = Time.get_ticks_msec()
	var free_since: int = -1
	while Time.get_ticks_msec() - t1 < 90000:
		await get_tree().process_frame
		var inp: Variant = (so.get("w").get("patch") as Node).get("input")
		var free: bool = inp != null and bool(inp.get("enabled")) and not bool(so.call("any_screen_open")) and not get_tree().root.disable_3d
		if not free:
			free_since = -1
		elif free_since < 0:
			free_since = Time.get_ticks_msec()
		elif Time.get_ticks_msec() - free_since >= 3000:
			break
	print("[q05] controls free after %.1f s; units in the crew %d" % [(Time.get_ticks_msec() - t1) / 1000.0, crew.units.size()])
	await get_tree().create_timer(10.0).timeout
	var sites: OrbitSites = so.get("sites")
	# Each listener of `hopped` timed (they run in the touchdown frame).
	for c: Dictionary in sites.hop.hopped.get_connections():
		var cb: Callable = c["callable"]
		sites.hop.hopped.disconnect(cb)
		var label: String = "%s.%s" % [str(cb.get_object().get_script().resource_path.get_file()) if cb.get_object() and cb.get_object().get_script() else "?", cb.get_method()]
		sites.hop.hopped.connect(func(to_hub: int) -> void:
			var t: int = Time.get_ticks_usec()
			cb.call(to_hub)
			print("[q05]   hopped listener %s: %.1f ms" % [label, (Time.get_ticks_usec() - t) / 1000.0]))
	sites.hop.hopped.connect(func(to_hub: int) -> void:
		_touch_us = Time.get_ticks_usec()
		_touch_hub = to_hub
		print("[q05] touchdown hub %d at hitch t=%.1fs" % [to_hub, (_touch_us - Hitch._t0) / 1e6 if Hitch.on else 0.0]))
	for h: String in hubs:
		var th: int = Time.get_ticks_usec()
		print("[q05] hop to hub %s starts at hitch t=%.1fs" % [h, (th - Hitch._t0) / 1e6 if Hitch.on else 0.0])
		var ok: bool = await sites.hop_to(int(h))
		print("[q05] hop to hub %s: %s, took %.1f s" % [h, ok, (Time.get_ticks_usec() - th) / 1e6])
		await get_tree().create_timer(5.0).timeout
		print("[q05] 5 s after touchdown")
		await get_tree().create_timer(17.0).timeout
	# Per hub: frames in the first 20 s after touchdown, by wall and by main-thread CPU, in windows.
	for h: String in hubs:
		var hub: int = int(h)
		print("[q05] hub %d after touchdown (wall ms / main-thread cpu ms):" % hub)
		for win: Array in [[0.0, 1.0], [1.0, 5.0], [5.0, 10.0], [10.0, 20.0]]:
			var n: int = 0
			var w30: int = 0
			var c30: int = 0
			var c100: int = 0
			var wsum: float = 0.0
			var csum: float = 0.0
			var wmax: float = 0.0
			var cmax: float = 0.0
			for f: Array in _land_frames:
				if int(f[0]) != hub or float(f[1]) < win[0] or float(f[1]) >= win[1]:
					continue
				n += 1
				wsum += f[2]
				csum += f[3]
				wmax = maxf(wmax, f[2])
				cmax = maxf(cmax, f[3])
				w30 += 1 if f[2] > 30.0 else 0
				c30 += 1 if f[3] > 30.0 else 0
				c100 += 1 if f[3] > 100.0 else 0
			print("[q05]   +%2.0f..%2.0f s: %4d frames, mean wall %6.1f cpu %6.1f, max wall %6.0f cpu %6.0f, wall>30 %4d, cpu>30 %4d, cpu>100 %3d" % [win[0], win[1], n, wsum / maxf(1, n), csum / maxf(1, n), wmax, cmax, w30, c30, c100])
		var worst: Array = _land_frames.filter(func(f: Array) -> bool: return int(f[0]) == hub)
		worst.sort_custom(func(a: Array, b: Array) -> bool: return a[3] > b[3])
		for f: Array in worst.slice(0, 6):
			print("[q05]   worst cpu: +%.2f s  wall %.0f ms  cpu %.0f ms" % [f[1], f[2], f[3]])
	get_tree().quit()
