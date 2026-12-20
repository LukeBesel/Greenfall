extends Node
## O203 / O205 probe (Opus worker, not part of the game). Run as the main scene:
##   godot --headless --fixed-fps 60 --path . res://tools/opus/o203/probe.tscn -- --fresh --orbit --no-intro --o203-mode=matrix
##   ... --o203-mode=trace [--o203-wall-ms=N]   (O205: identical game deltas, N ms of extra wall time per frame)
## It puts a Watcher on the root (it survives scene changes), boots the game the way --orbit does
## (Loader.goto slice.tscn) and drives the game's own screen / pause / loader APIs while it samples
## every progression clock once per frame. Prints "[o203]" lines and quits.

const HOLD: int = 120  # frames per state (2 game s at --fixed-fps 60 and time scale 1)


func _ready() -> void:
	# The global RNG (randf/randi in the crew) is seeded at random by the engine; seed it so two runs
	# differ only by what the experiment changes. --o203-seed=N, default 203.
	var sd := 203
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o203-seed="):
			sd = int(a.get_slice("=", 1))
	seed(sd)
	var w := Watcher.new()
	w.name = "O203Watcher"
	get_tree().root.add_child.call_deferred(w)
	Loader.goto.call_deferred("res://scenes/slice.tscn")


class Watcher extends Node:
	var mode: String = "matrix"
	var wall_ms: int = 0
	var frame: int = 0
	var ready_at: int = -1
	var rows: Array = []

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		for a: String in OS.get_cmdline_user_args():
			if a.begins_with("--o203-mode="):
				mode = a.get_slice("=", 1)
			elif a.begins_with("--o203-wall-ms="):
				wall_ms = int(a.get_slice("=", 1))
		print("[o203] watcher up: mode=%s wall_ms=%d time_scale=%.2f" % [mode, wall_ms, Engine.time_scale])
		_run.call_deferred()

	func world() -> Node:
		var sc: Node = get_tree().current_scene
		return sc if sc != null and sc.get("orbit") != null else null

	func crew() -> Object:
		var w := world()
		if w == null:
			return null
		var oc: Object = w.orbit.get("crews")
		return oc.get("crew") if oc != null else null

	func frames(n: int) -> void:
		for i: int in n:
			if wall_ms > 0:
				OS.delay_msec(wall_ms)
			await get_tree().process_frame

	## Every progression clock the probe can read without touching the game's code.
	func clocks() -> Dictionary:
		var d := {}
		d["play"] = float(GameState.stats.get("time_played", 0.0))
		var c: Object = crew()
		d["crew"] = float(c.get("_t")) if c != null else -1.0
		var hl := 0.0
		if c != null:
			for h: Variant in (c.get("hub_log") as Dictionary):
				hl += float((c.get("hub_log") as Dictionary)[h].get("t", 0.0))
		d["away_log"] = hl
		d["autosave"] = float(SaveManager.get("_timer"))
		var orders: Variant = GameState.flags.get("bay_orders_verdance", {})
		d["bay"] = float((orders as Dictionary).get("o203", {}).get("left", -1.0)) if orders is Dictionary else -1.0
		var w := world()
		var ev: Object = w.get("events") if w else null
		d["event"] = float((ev.get("active") as Dictionary).get("left", -1.0)) if ev != null and not (ev.get("active") as Dictionary).is_empty() else -1.0
		d["rocket"] = RocketTiers.recharge_left()
		d["scale"] = Engine.time_scale
		d["paused"] = 1.0 if get_tree().paused else 0.0
		d["loader"] = 1.0 if Loader.active else 0.0
		return d

	func hold(label: String, n: int = HOLD) -> void:
		var a := clocks()
		await frames(n)
		var b := clocks()
		var game_s: float = n / 60.0 * Engine.time_scale
		var parts: Array[String] = []
		for k: String in ["play", "crew", "away_log", "autosave", "bay", "event", "rocket"]:
			var dv: float = float(b[k]) - float(a[k])
			if k in ["bay", "event", "rocket"]:
				dv = -dv  # count-downs
			parts.append("%s=%.3f" % [k, dv])
		rows.append({"label": label, "a": a, "b": b, "game_s": game_s})
		print("[o203] %-34s paused=%d loader=%d scale=%.2f frame_s=%.3f | %s" % [label, int(b["paused"]), int(b["loader"]), b["scale"], game_s, " ".join(parts)])

	func _run() -> void:
		# Wait for the world, then let it settle.
		while world() == null or Loader.active or crew() == null:
			await get_tree().process_frame
			frame += 1
			if frame > 60 * 600:
				print("[o203] FAIL world never came up")
				get_tree().quit(1)
				return
		await frames(240)
		var w := world()
		print("[o203] world up after %d frames; time_played %.2f" % [frame, float(GameState.stats.get("time_played", 0.0))])
		# Fixtures on the fresh profile: one Bay order (60 s countdown), a rocket recharge, a world event.
		GameState.flags["bay_orders_verdance"] = {"o203": {"type": "scoopie", "paid": {}, "left": 600.0}}
		RocketTiers.mark_launched()
		if w.get("events") != null and mode != "reload_next":
			w.events.start("supply_drop", true)
		if mode == "trace":
			await _trace(w)
		elif mode == "reload_next":
			await _reload_next(w)
		elif mode == "reload_event":
			await _reload_event(w)
		else:
			await _matrix(w)
		print("[o203] done")
		get_tree().quit(0)

	func _matrix(w: Node) -> void:
		await hold("run")
		w.pause_menu.open_menu()
		await hold("pause_menu")
		w.pause_menu.close_menu()
		await hold("run_after_pause")
		w.upgrades.open_screen()
		await hold("workbench")
		w.upgrades.close_screen()
		w.codex.open_screen()
		await hold("codex")
		w.codex.close_screen()
		# Nested: workbench, then pause over it, pause closes first.
		w.upgrades.open_screen()
		w.pause_menu.open_menu()
		await hold("workbench+pause")
		w.pause_menu.close_menu()
		await hold("workbench(after pause closed)")
		w.upgrades.close_screen()
		# Nested, other order: pause, then the workbench over it, workbench closes first.
		w.pause_menu.open_menu()
		w.upgrades.open_screen()
		await hold("pause+workbench")
		w.upgrades.close_screen()
		await hold("pause(after workbench closed)")
		w.pause_menu.close_menu()
		# A pausing screen opened from the pause menu (the Keepsakes button: close_menu, then open).
		w.pause_menu.open_menu()
		await frames(10)
		w.pause_menu.close_menu()
		ExtrasPanel.open_for(w, "")
		var ex: Node = w.find_child("ExtrasPanel", true, false)
		await hold("keepsakes(from pause)" if ex and bool(ex.get("is_open")) else "keepsakes(none: no tab yet)")
		if ex and bool(ex.get("is_open")):
			ex.close_panel()
		# Photo mode over the pause menu (it restores the pause it found).
		var ph: Node = w.get("photo")
		if ph:
			w.pause_menu.open_menu()
			ph.open(true)
			await hold("pause+photo")
			ph.close()
			await hold("pause(after photo closed)")
			w.pause_menu.close_menu()
		# System map (pauses the tree).
		var sm: Node = w.orbit.layers.system_map if w.orbit.layers else null
		if sm:
			sm.open_map()
			await hold("system_map")
			sm.close_map()
		# A story film's pause (StoryPause: Engine.time_scale 0), alone and with the pause menu.
		var sp := StoryPause.new()
		w.add_child(sp)
		sp.set_paused(true)
		await hold("story_pause")
		w.pause_menu.open_menu()
		await hold("story_pause+pause_menu")
		sp.set_paused(false)
		await hold("pause_menu(after story resumed)")
		w.pause_menu.close_menu()
		sp.queue_free()
		await hold("run_after_story")
		# The loader flag over a live world (stages 6/3/4 of a real load: the new scene runs).
		Loader.active = true
		await hold("loader_active(flag)")
		Loader.active = false
		await hold("run_after_loader")
		# The launch flag (rocket.gd sets world.launching for the lift-off film).
		w.launching = true
		await hold("launching(flag)")
		w.launching = false
		await hold("run_after_launch")
		# A real reload: sample by loader stage until the new world is up.
		var before := clocks()
		var n := 0
		var by_stage := {}
		Loader.reload()
		var last_crew: Object = null
		var crew_ticks := 0.0
		while (Loader.active or world() == null) and n < 60 * 300:
			var c0: Object = crew()
			var t0: float = float(c0.get("_t")) if c0 else -1.0
			var p0: float = float(GameState.stats.get("time_played", 0.0))
			await get_tree().process_frame
			n += 1
			var st: int = int(Loader.get("_stage"))
			var c1: Object = crew()
			var dt_c: float = (float(c1.get("_t")) - t0) if c1 != null and is_same(c0, c1) else 0.0
			var e: Dictionary = by_stage.get(st, {"frames": 0, "play": 0.0, "crew": 0.0})
			e["frames"] += 1
			e["play"] += float(GameState.stats.get("time_played", 0.0)) - p0
			e["crew"] += dt_c
			by_stage[st] = e
		print("[o203] reload took %d frames; per loader stage: %s" % [n, str(by_stage)])
		await hold("run_after_reload")

	## O205: a fixed trace (no input; the crew and Lumi's world run) sampled at fixed game times.
	func _on_currency(id: String, amount: BigNum) -> void:
		var chain: Array[String] = []
		for f: Dictionary in get_stack().slice(1, 7):
			chain.append("%s@%s:%d" % [f["function"], str(f["source"]).get_file(), int(f["line"])])
		print("[o203] credit play=%.3f %s %+.4f now=%.4f via %s" % [float(GameState.stats.get("time_played", 0.0)), id, amount.to_float(), GameState.get_currency(id).to_float(), " < ".join(chain)])

	func _trace(_w: Node) -> void:
		EventBus.currency_changed.connect(_on_currency)
		var marks: Array = []
		var per: int = roundi(600.0 / maxf(Engine.time_scale, 0.0001))  # 10 game s per mark at --fixed-fps 60
		for k: int in 6:
			await frames(per)
			var c := clocks()
			var line := {"play": c["play"], "crew": c["crew"], "cubes": GameState.get_currency("cubes").to_float(),
				"parts": GameState.get_currency("parts").to_float(), "hexes": float(GameState.stats.get("hexes_cleaned", 0)),
				"bay": c["bay"], "rocket": c["rocket"], "event": c["event"], "autosave": c["autosave"]}
			marks.append(line)
			print("[o203] trace %d %s" % [k, JSON.stringify(line)])

	## A world event running when the game reloads (Continue / travel): its saved time left, and
	## what each loader stage takes from it before the player sees the world again.
	func _reload_event(w: Node) -> void:
		await hold("run")
		var ev: Object = w.get("events")
		var st0: Dictionary = (ev.call("persist_state") as Dictionary)
		print("[o203] before save: active.left=%.3f saved=%s next_in=%.3f" % [float(ev.get("active").get("left", -1.0)), str(st0.get("active", {}).get("left", "none")), float(st0.get("next_in", 0.0))])
		SaveManager.save_game()
		var saved_left: float = float((ev.call("persist_state") as Dictionary).get("active", {}).get("left", -1.0))
		var play0: float = float(GameState.stats.get("time_played", 0.0))
		Loader.reload()
		var n := 0
		var by_stage := {}
		var last_left: float = saved_left
		var first_seen := -1.0
		while (Loader.active or world() == null) and n < 60 * 300:
			await get_tree().process_frame
			n += 1
			var stg: int = int(Loader.get("_stage"))
			var sc: Node = get_tree().current_scene
			var e2: Object = sc.get("events") if sc != null and sc != w and is_instance_valid(sc) else null
			var left: float = -1.0
			if e2 != null and is_instance_valid(e2) and not (e2.get("active") as Dictionary).is_empty():
				left = float((e2.get("active") as Dictionary).get("left", -1.0))
				if first_seen < 0.0:
					first_seen = left
			var rec: Dictionary = by_stage.get(stg, {"frames": 0, "event_drain": 0.0})
			rec["frames"] += 1
			if left >= 0.0 and last_left >= 0.0 and first_seen >= 0.0:
				rec["event_drain"] += last_left - left
			if left >= 0.0:
				last_left = left
			by_stage[stg] = rec
		var e3: Object = world().get("events")
		var after: float = float((e3.get("active") as Dictionary).get("left", -1.0)) if not (e3.get("active") as Dictionary).is_empty() else -1.0
		var dplay: float = float(GameState.stats.get("time_played", 0.0)) - play0
		print("[o203] reload_event: saved left %.3f, first seen in the new world %.3f, left when the loader closed %.3f; play clock moved %.3f s; frames %d; per stage %s" % [saved_left, first_seen, after, dplay, n, str(by_stage)])
		print("[o203] RESULT event_lost_behind_loader=%.3f s (play clock %.3f s)" % [saved_left - after if after >= 0.0 else saved_left, dplay])
		await hold("run_after_reload")

	## No event running; the next random one is due in 0.3 s when a reload starts (a Continue, or a
	## travel). Does it start before the player sees the world?
	func _reload_next(_w: Node) -> void:
		await frames(30)
		var st: Dictionary = WorldEvents.persist_state()
		st["next_in"] = 0.3
		GameState.stats["hexes_cleaned"] = maxf(10.0, float(GameState.stats.get("hexes_cleaned", 0)))  # past schedule.min_hexes
		SaveManager.save_game()
		Loader.reload()
		var n := 0
		var started_at := -1
		var stage_at := -1
		while (Loader.active or world() == null) and n < 60 * 300:
			await get_tree().process_frame
			n += 1
			var sc: Node = get_tree().current_scene
			var e2: Object = sc.get("events") if sc != null and sc.get("orbit") != null else null
			if started_at < 0 and e2 != null and not (e2.get("active") as Dictionary).is_empty():
				started_at = n
				stage_at = int(Loader.get("_stage"))
		print("[o203] reload_next: next_in now %.3f" % float(WorldEvents.persist_state().get("next_in", -1.0)))
		print("[o203] reload_next: event started behind the loader: %s (frame %d of %d, loader stage %d, loader active %s); play clock %.3f" % [started_at >= 0, started_at, n, stage_at, Loader.active, float(GameState.stats.get("time_played", 0.0))])
		await hold("run_after_reload")
