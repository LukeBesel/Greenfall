extends Node
## Command-line hooks for automated verification. Pass after `--`, e.g.
##   godot --path . -- --fresh --shot=screenshots/slice.png --shot-delay=3 --quit-after=4
## Flags:
##   --fresh            ignore and don't write the save file
##   --nosave           don't write saves (but load if present)
##   --shot-after-load  count shot delay in gameplay seconds from the end of loading, exit after last shot
##   --shot=PATH        save a viewport PNG (res:// or relative to project) after --shot-delay seconds
##   --shots-drawn-only with it: draw nothing but the half second before each shot (a computer without a
##                      graphics card needs seconds for a frame, and the game stood nearly still between them)
##   --shots=N          take N screenshots spaced by --shot-every seconds (suffix _0, _1, ...)
##   --quit-after=S     quit after S seconds (game time)
##   --no-subs          [v7look] WREN's subtitles off (close-up shots)
##   [l10n] --locale=xx  force a locale (pseudo, de, es, en; not saved); --l10n-audit lists on-screen
##                      text that skipped tr() (screenshots/l10n_audit.txt, use with --locale=pseudo)
##   --autoplay         let tools/autoplay.gd drive Patch
##   --time-scale=X     Engine.time_scale
##   --seed=N           override the slice field seed
##   --cam=NAME         camera preset for screenshots (see CameraRig.apply_preset)
##   --give=N           start with N cubes (testing UI)
##   --open=NAME        open a UI screen on start (upgrades)
##   --quality=N        render quality preset 0..3 (Low..Ultra) for faster screenshots
##   --ui-scale=X       interface scale 0.8..1.5 for this run (not saved); --colorblind uses that palette
##   --tab=ID           upgrades screen starts on this tab (e.g. research)
##   --open=codex       open the Codex (--codex-tab=achievements|stats, --codex-sample fakes progress)
##   --give-data=N      start with N research Data; --research=a+b grants nodes;
##   --research-start=a+b starts/queues nodes (--research-elapsed=S backdates the start)
##   --robots=type:n,..  spawn test robots (slice.gd); any --robots run prints a [bots] report before quitting
##   --clean-hexes=N    pre-clean the N land hexes nearest the base
##   --bot-report       print the [bots] robot report before --quit-after
##   --orbit-far-crew[=N]  [orbC] round-planet crew checks (robots/sphere/sphere_crew_dev.gd)
##   --fabricator [--fabricator-build]  [orbC] unlock (and, on --orbit, build and fund) the Bot Fabricator
##   --trace-bot=NAME   print one robot's state every 2 s (target, hopper, stall timer, status)
##   --demo-scoop       Patch scoops the nearest junk nonstop (pickup animation shots; --demo-yaw, --demo-speed)
##   --spawn-egg=ID     put Patch next to an easter egg in this district (data/eggs.json ids);
##                      --egg-dist=M sets the distance, --egg-poke[=S] plays its reaction after S s
##                      [eggs2] --egg-use[=S] presses E on it after S s; --egg-parts=ID marks a collectible egg's parts
##                      collected; --tv-frame=N holds the TV broadcast on frame N, --tv-step=S advances it every S wall-clock s
##   [eggs2] Museum: --museum (unlocked), --museum-here (build site in this district), --museum-built, --museum-sample
##                      (a partly filled collection), --spawn-museum (--museum-dist/--museum-side/--museum-yaw)
##   --event=ID         [events] force a world event (supply_drop, rain_shower, robot_hiccup,
##                      wildlife_visit) --event-at=S wall-clock seconds after start (default 3);
##                      --event-land drops the supply crate from just above the junk, slowly (screenshots)
##   --event-look[=M]   with --event: put Patch M m from the event, facing it (screenshots)
##   --event-every=S    next random event in S seconds (ignores the min-hexes gate)
##   --streak=N         start with N cleaning-streak points (30 per tier)
##   --requests-done=N  N finished requests on the Requests reward track [money]; --trinkets=N grants N collectibles; --livery=ID equips one
##   [skins] --design=ID wear a design (unlocks it); --designs-all; --design-unlock=ID plays its unlock card
##           after --design-unlock-at=S s (systems/designs.gd)
##   --pad-audit        [deck] open every screen pad-only and check focus reachability + B to close
##   --scene-stats[=S]  [deck] print a geometry census (tools/scene_stats.gd) after S s (headless ok)
##   --tex-census[=S]   [mem] print a texture and memory census (tools/tex_census.gd) after S s (rendered for VRAM)
##   --objective=N --objective-clean=F --hints-full --requests-unlocked --signal-tower=N  [onboard] story objectives (shots)
##   --tab=contracts    with --open=upgrades: the Requests board and its reward track [money] (--contracts-sample fills it)
##   [hud] --lumi-level=N start at Lumi Level N; --lumi-xp=N grant N XP; --lumi-levelup=S level up S s after start
##         (holds the level-up moment for screenshots); --tool=plant|water; --hud-pad (pad glyphs);
##         --hud-mode=full|minimal|hidden; --hud-goals=expanded
##   --photo[=S]        [photo] open photo mode after S s; --photo-seq="pose=wave|filter=golden;..." captures each
##                      entry (--photo-first/--photo-every=S, --photo-open=lumi,look, --photo-copy=DIR); see ui/photo_mode.gd
##   --builder-sample   [drones] stocked builder parts bin; --builder-demo showcase builds on the robots;
##                      --builder-shot fixed camera (--bshot-cam=x,y,z --bshot-at=x,y,z --bshot-fov --bshot-nohud --bshot-lumi);
##                      --tab=builder [--builder-robot=N --builder-slot=ID --builder-opt=N] focuses a part
##   [ui2] --locker opens the workbench Locker before hub level 3 (--tab=locker; cosmetics/builder/trade map to locker/bots)
##   [vqa2] --no-junk-lod keeps all junk on its near mesh (A/B perf); --lod-debug prints junk LOD flips
##   --frontier=ID      [biomes] start in a frontier district (dust_flats, frozen_port, sunken_city, cradle_returns);
##                      --frontiers-open lets the rocket fly there without the unlocks; --storm[=S] sandstorm after S s
##                      (--storm-hold keeps it blowing); --thaw-all; --frontier-heaters=N; --frontier-greenhouses=N;
##                      --drain=N runs the Sunken City pumps N times; --frontier-done[=S] fires the Cradle hook;
##                      --frontier-cam=dist,pitch,yaw and --frontier-nohud for landscape screenshots
##   --planet-env=ID    [planet-rime] a wild district dressed by a campaign planet env (data/planets.json, e.g. rime);
##                      Rime: --rime-cam=dist,pitch,yaw[,fov] --rime-nohud --rime-restore=0..1 (holds restoration)
##   --demo             [steam] run as the Steam demo build (Demo.is_demo()); --no-steam skips Steam init
##   --no-physics-guard  the physics step waits for the workers again (systems/physics_guard.gd), to compare
##   --no-hud           [steam] hide HUD, toasts, subtitles and event banners (store screenshots, trailer)
##   --demo-end[=S]     [steam] show the end-of-demo screen after S seconds
##   [late] --post-finale (Verdance won), --world=N, --heirlooms=id:lv+.., --starseeds=N, --open=ark|garden,
##          --decor-sample, --new-world[=S], --no-banner; full list in systems/late_director.gd
##   [perf] --bench[=1] [--bench-scale=F]  the speed test (F9) once the game is up, then quit; --bench-shot=PNG shows its card and saves it
##   [perf] --tri-split[=DIR]  rendered: triangles and draw calls a group, picture and shadows apart, from the
##          play camera and a street (tools/tri_split.gd; --tri-views=yard,street,cars --tri-scale=0.67 --tri-census); headless lists the batches;
##          --no-auto-lod leaves out the far versions of meshes made in code (art/auto_lod.gd)
##   [perf] --pix-split[=DIR]  rendered: what a frame costs and whether by pixels, triangles, draw calls or scripts, one
##          thing switched at a time, both orders (tools/pix_split.gd; --pix-view=yard|street --pix-scale=F --pix-cases=a,b)
##   [kit] --kit-lineup  art kit lineup (docs/ART_KIT.md); with --out=PREFIX it renders every piece and quits

## The game starts itself again with the first when its loader stands still; the second lets a tester see that.
const PLAYERS_START: Array[String] = ["--no-first-picture", "--stuck-loader"]
var args: Dictionary = {}
var _elapsed: float = 0.0
var _shots_taken: int = 0
var _play_seconds: float = 0.0
var _perf_t: float = 0.0
var _start_ms: int = Time.get_ticks_msec()
## [v7look] Flags that make a run leave user://settings.cfg alone (Settings.no_write).
const NO_SETTINGS_WRITE: Array[String] = ["fresh", "nosave", "ui-scale", "locale", "quality", "ui-audit", "colorblind", "no-subs", "menu"]
var _frames: int = 0
var _perf_frames: int = 0
var _perf_wall: float = 0.0
var _stats_done: bool = false  # [deck]
var _garden_done: bool = false  # [green]
var _tex_done: bool = false  # [mem]
var _nan_t: float = 0.0  # [v7play] --nan-probe


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	args = read(OS.get_cmdline_user_args())
	if has("fresh") or has("nosave"):
		SaveManager.enabled = false
	for f: String in NO_SETTINGS_WRITE:  # [v7look] these runs never write the player's settings file
		if has(f):
			Settings.no_write = true
	if has("quality"):
		Settings.quality = clampi(int(get_f("quality", 2.0)), 0, 3)
	if has("ui-scale"):
		Settings.ui_scale = get_f("ui-scale", 1.0)
		Settings.apply_ui_scale()
	if has("colorblind"):
		Settings.colorblind = true
	if has("ui-audit-still"):  # the 3D world is never drawn (tools/ui_audit_run.gd puts a picture behind)
		get_tree().root.disable_3d = true
	if has("no-subs"):  # [v7look] close-up shots: WREN's lines off (toasts still show)
		Settings.subtitles_enabled = false
	if has("deterministic"):  # [O111] replay runs: fixed work slices, seeded RNGs (systems/build_budget.gd)
		BuildBudget.deterministic = true
	if has("time-scale"):
		Engine.time_scale = float(args["time-scale"])
		# [pace2] Keep each physics step as short as at 4x: at 16x a 120 Hz tick is 0.13 s of game
		# time and Lumi wedges into props and heaps, which skews fast-forward pacing runs.
		if Engine.time_scale > 4.0:
			var base_hz: int = int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 120))
			Engine.physics_ticks_per_second = int(ceil(base_hz * Engine.time_scale / 4.0))
			Engine.max_physics_steps_per_frame = maxi(Engine.max_physics_steps_per_frame, 8 * int(ceil(Engine.time_scale / 4.0)))
	if has("l10n-audit"):  # [l10n] untranslated on-screen text (tools/l10n_audit.gd), use with --locale=pseudo
		var au: Node = DevHooks.tool("l10n_audit").new()
		au.name = "L10nAudit"
		add_child(au)
	if has("quality-probe"):  # [v1menu] times quality preset switches (tools/quality_switch_probe.gd)
		add_child(load("res://tools/quality_switch_probe.gd").new())
	if has("pause-audio-probe"):  # [v8pause] what still sounds in the pause menu (tools/pause_audio_probe.gd)
		add_child(load("res://tools/pause_audio_probe.gd").new())
	if has("parts-log"):
		add_child(DevHooks.tool("parts_log").new())
	if has("pad-audit"):  # [deck] controller-only screen audit (tools/pad_audit.gd)
		add_child(DevHooks.tool("pad_audit").new())
	if has("no-hud"):  # [steam] store/trailer shots without HUD, toasts and subtitles
		add_child(load("res://steam/store_shots.gd").new())
	if has("demo-end"):  # [steam] open the end-of-demo screen after S seconds (screenshots)
		get_tree().create_timer(get_f("demo-end", 5.0)).timeout.connect(func() -> void: Demo.show_end_screen("auto"))
	if has("kit-lineup"):  # [kit] art kit lineup (art/kit/kit_lineup.gd; --out=PREFIX renders and quits)
		get_tree().change_scene_to_file.call_deferred("res://art/kit/kit_lineup.tscn")
	if not args.is_empty():
		print("[DevHooks] args: ", args)


## The flags as name -> value. Any flag makes a developer's run (straight past the title, no quality offer),
## so those of a player's own start are left out: autoload/FirstPicture.gd reads them itself.
static func read(user: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	for a: String in user:
		if a.begins_with("--") and not a in PLAYERS_START:
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else "1"
	return out


## [O111] rng.randomize(), except in a replay run (--deterministic): a seed from --seed and salt, so
## world events, Requests and finds roll the same on every run.
func seed_rng(rng: RandomNumberGenerator, salt: String) -> void:
	if has("deterministic"):
		rng.seed = hash("%s|%s" % [get_s("seed", "0"), salt])
	else:
		rng.randomize()


## A developer tool's script, tools/NAME.gd, read only when a flag asks for it. The game never names a
## tool's class: one name makes the engine compile that tool, and all it names, at every start.
func tool(file: String) -> Variant:
	return load("res://tools/%s.gd" % file)


func has(flag: String) -> bool:
	return args.has(flag)


func get_f(flag: String, default: float) -> float:
	return float(args.get(flag, default))


func get_s(flag: String, default: String) -> String:
	return str(args.get(flag, default))


## [perf] F9 in play: the speed test (systems/perf_bench.gd). A plain key, not an action: it is a
## diagnostic the owner runs when asked, and must not take a slot in the controls list.
func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_F9:
		get_viewport().set_input_as_handled()
		PerfBench.toggle(get_tree(), false, k.shift_pressed)  # Shift+F9: the late-game case


var _bench_t: float = -1.0  # [perf] --bench: when the game was first seen ready


func _process(delta: float) -> void:
	# Wall-clock time (frame delta is clamped by the engine on very slow frames).
	_elapsed = (Time.get_ticks_msec() - _start_ms) / 1000.0
	_frames += 1
	if (has("bench") or has("bench-shot")) and _bench_t > -2.0:  # [perf] once, 2 s after the game is up
		if PerfBench.blocked(get_tree()) != "":
			_bench_t = -1.0
		elif _bench_t < 0.0:
			_bench_t = _elapsed
		elif _elapsed - _bench_t >= 2.0:
			_bench_t = -3.0
			if has("bench-key"):  # the real key, as a player presses it (the check)
				for down: bool in [true, false]:
					var ev := InputEventKey.new()
					ev.keycode = KEY_F9
					ev.physical_keycode = KEY_F9
					ev.pressed = down
					ev.shift_pressed = has("bench-late")
					Input.parse_input_event(ev)
			else:
				PerfBench.toggle(get_tree(), has("bench"))
	if has("shot"):
		var count: int = int(get_f("shots", 1.0))
		var delay: float = get_f("shot-delay", 2.0)
		var every: float = get_f("shot-every", 1.0)
		var after_load := has("shot-after-load")
		if after_load and not Loader.busy() and not get_tree().paused:
			var scene := get_tree().current_scene
			if scene and scene.get("patch") != null and not scene.get("building"):
				_play_seconds += delta
		var clock := _play_seconds if after_load else _elapsed
		if after_load and clock > 0.0 and has("shots-drawn-only"):
			RenderingServer.render_loop_enabled = clock >= delay + every * _shots_taken - 0.5
		if _shots_taken < count and clock >= delay + every * _shots_taken and (not after_load or clock > 0.0):
			_take_shot(count)
			if after_load and _shots_taken == count:
				get_tree().quit()
	if has("perf"):
		# Wall clock too: on software rendering the clamped delta never adds up to 3 s.
		_perf_t = maxf(_perf_t + delta, _elapsed - _perf_wall)
		_perf_frames += 1
		if _perf_t >= 3.0:
			print("[perf] t=%.0fs frames=%d game_fps=%.2f draw_calls=%d objects=%d prims=%d" % [_elapsed, _frames, _perf_frames / _perf_t,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			_perf_t = 0.0
			_perf_wall = _elapsed
			_perf_frames = 0
	if has("scene-stats") and _elapsed >= get_f("scene-stats", 4.0) and not _stats_done:  # [deck] geometry census
		_stats_done = true
		DevHooks.tool("scene_stats").print_census(get_tree().current_scene)
	if has("tex-census") and _elapsed >= get_f("tex-census", 60.0) and not _tex_done:  # [mem] texture / memory census
		_tex_done = true
		DevHooks.tool("tex_census").print_census(get_tree().root)
	if has("garden-report") and _elapsed >= get_f("garden-report", 4.0) and not _garden_done:  # [green]
		_garden_done = true
		if get_tree().current_scene and get_tree().current_scene.get("garden") != null:
			GardenDev.report(get_tree().current_scene)
	if has("nan-probe") and _elapsed >= get_f("nan-probe", 30.0) and _elapsed - _nan_t >= 10.0:  # [v7play] nodes placed at NaN/inf
		_nan_t = _elapsed
		_nan_probe(get_tree().root)
	if has("quit-after") and _elapsed >= get_f("quit-after", 5.0):
		print("[DevHooks] quitting after %.1fs" % _elapsed)
		if has("report"):
			print("[report] cubes=%s stats=%s parts=%d" % [GameState.get_currency("cubes").format(), JSON.stringify(GameState.stats), GameState.parts.size()])
		if has_node("L10nAudit"):  # [l10n]
			get_node("L10nAudit").call("report")
		get_tree().quit()


## [v7look] Waits until S seconds of wall clock since start (what --shot-delay counts): a game-time
## timer runs slow on software rendering, so a dev hook timed for a shot never ran before it.
func wait_wall(s: float) -> void:
	while (Time.get_ticks_msec() - _start_ms) / 1000.0 < s:
		await get_tree().process_frame


## [v7look] Waits `s` seconds of wall clock from now.
func wait_wall_for(s: float) -> void:
	var until: int = Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


func _take_shot(count: int) -> void:
	var path: String = get_s("shot", "screenshots/shot.png")
	if count > 1:
		path = path.get_basename() + "_%d.png" % _shots_taken
	_shots_taken += 1
	save_viewport(path)


func save_viewport(path: String) -> void:
	var abs_path: String = path if path.begins_with("res://") or path.begins_with("user://") or path.begins_with("/") \
		else ProjectSettings.globalize_path("res://" + path)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var img: Image = get_viewport().get_texture().get_image()
	var err: Error = img.save_png(abs_path)
	print("[DevHooks] screenshot -> %s (%s)" % [abs_path, error_string(err)])


## [v7play] Dev: --nan-probe=S prints every Node3D whose global transform is not finite (the
## engine's "!v.is_finite()" at instance_set_transform), every 10 s from S s on.
## Then tools/nan_scan.gd's report on every MultiMesh buffer (rendered runs; NANSCAN_ROWS=1 lists each).
func _nan_probe(root: Node) -> void:
	var n: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		if nd is Node3D and (nd as Node3D).is_inside_tree():
			var xf: Transform3D = (nd as Node3D).global_transform
			if not xf.is_finite():
				n += 1
				if n <= 12:
					var par: Node = nd.get_parent()
					print("[nan] %s (%s) local %s parent %s finite=%s" % [nd.get_path(), nd.get_class(), str((nd as Node3D).transform), str(par.get_path()) if par else "-",
						str((par as Node3D).global_transform.is_finite()) if par is Node3D else "-"])
		for c: Node in nd.get_children():
			stack.append(c)
	print("[nan] %d non-finite Node3D at %.0f s" % [n, _elapsed])
	DevHooks.tool("nan_scan").print_report(root)  # instance buffers too: not finite, absurdly far, or hidden with no size under a shader that divides by it
