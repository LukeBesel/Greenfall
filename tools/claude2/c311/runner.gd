extends Node
## [C311-C315] Production calls on the loaded game, a census after each settled step.
## Args (after --): --c2-mode=hops|idle|story|worldtitle|bench  --c2-n=N  --c2-out=/abs.json
##   --c2-settle=300 (quiet frames)  --c2-wait=3 (s more)  --c2-deep (scene-wide duplicate scan)
## Modes are documented where they run. docs/claude2/C311.md.

const C := preload("res://systems/claude2/c311/census.gd")
const JUNK := "sphere_junk_view.gd"

var done := false
var out: Dictionary = {}
var samples: Array = []
var _args: Dictionary = {}
var _budget: Script = load("res://systems/build_budget.gd")


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--c2-"):
			_args[a.get_slice("=", 0).trim_prefix("--c2-")] = a.get_slice("=", 1) if a.contains("=") else "1"
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	return str(_args.get(k, d))


func _sites() -> OrbitSites:
	var sc := get_tree().current_scene
	return OrbitSites.of(sc) if sc else null


## Quiet: not the old scene, no BuildBudget, no loader, `settle` frames in a row; then `wait` s.
func _settle(old_id: int = 0) -> void:
	var settle := int(_arg("settle", "300"))
	var quiet := 0
	var guard := 0
	while quiet < settle and guard < 400000:
		await get_tree().process_frame
		guard += 1
		var sc: Node = get_tree().current_scene
		if sc == null or sc.get_instance_id() == old_id or _budget.get("current") != null or Loader.active:
			quiet = 0
		else:
			quiet += 1
	await get_tree().create_timer(float(_arg("wait", "3")), true, false, true).timeout
	await get_tree().process_frame
	await get_tree().process_frame


func _take(label: String, cycle: int, extra: Dictionary = {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var s := C.sample(get_tree(), label, {"skip": [JUNK], "deep": _args.has("deep"), "containers": not _args.has("no-containers")})
	if _args.has("audit"):
		s["cache"] = C.cache_audit(get_tree())
	s["sample_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	s["cycle"] = cycle
	s.merge(extra)
	var st := _sites()
	if st and st.sm:
		s["site"] = st.sm.nearest
		s["planet"] = st.sm.planet_id
	samples.append(s)
	var au: Dictionary = s["audio"]
	print("[c2] %-10s c%02d objs %d nodes %d (outside junk %d) res %d orph %d static %.1f MB rss %.1f MB tweens %d timers %d listeners %d dups %d audio %d/%d playing holds %s hush %s film %s toasts_held %s" % [
		label, cycle, s["objects"], s["nodes"], s["nodes_outside_skip"], s["resources"], s["orphans"],
		s["mem_static"] / 1048576.0, s["rss"] / 1048576.0, s["tweens"], s["timers"], s["listeners_total"],
		(s["dup_listeners"] as Dictionary).size(), au["playing"], au["players"], str(au.get("world_holds")),
		str(au.get("hush_by")), str(au.get("film_plays")), str(au.get("film_holds_toasts"))])
	return s


func _home_site(planet: String) -> int:
	for e: Dictionary in HubPlan.entries(planet):
		if HubPlan.is_home(planet, int(e["site"])):
			return int(e["site"])
	return 0


func _site_of_order(planet: String, order: int) -> int:
	for e: Dictionary in HubPlan.entries(planet):
		if int(e.get("order", -1)) == order:
			return int(e["site"])
	return -1


func _hop(to: int) -> bool:
	var st := _sites()
	if st == null:
		return false
	var t0 := Time.get_ticks_msec()
	var ok: bool = await st.hop_to(to)
	print("[c2] hop -> %d %s in %d ms" % [to, "ok" if ok else "REFUSED", Time.get_ticks_msec() - t0])
	return ok


func _run() -> void:
	var mode := _arg("mode", "hops")
	var n := int(_arg("n", "6"))
	out["mode"] = mode
	out["n"] = n
	out["args"] = _args
	await _settle()
	_take("start", 0)
	match mode:
		"hops":
			await _mode_hops(n)
		"idle":
			for c: int in range(1, n + 1):
				await get_tree().create_timer(float(_arg("idle-s", "30"))).timeout
				await _settle()
				_take("idle", c)
		_:
			var m := "_mode_" + mode
			if has_method(m):
				await call(m, n)
			else:
				out["error"] = "unknown mode " + mode
	_end()


## C311. A cycle: home -> A -> B -> home (two different far hubs, plan orders `a` and `b`), through
## OrbitSites.hop_to (launch checkpoint, HubHop.hop_with, landing save). Samples at home only, so
## every home sample stands on the same spot. Junk-view subtrees are counted apart (O053 item 4).
func _mode_hops(n: int) -> void:
	var st := _sites()
	if st == null or st.sm == null:
		out["error"] = "no OrbitSites"
		return
	var planet: String = st.sm.planet_id
	var home := _home_site(planet)
	var a := _site_of_order(planet, int(_arg("a", "2")))
	var b := _site_of_order(planet, int(_arg("b", "3")))
	out["route"] = [home, a, b]
	print("[c2] hops on %s: home %d, a %d, b %d" % [planet, home, a, b])
	for c: int in range(1, n + 1):
		var t0 := Time.get_ticks_msec()
		for to: int in [a, b, home]:
			if not await _hop(to):
				out["error"] = "hop refused to %d at cycle %d" % [to, c]
				return
			await _settle()
		_take("home", c, {"cycle_ms": Time.get_ticks_msec() - t0})


func _in_game() -> bool:
	var s := get_tree().current_scene
	return s != null and s.scene_file_path == "res://scenes/slice.tscn" and not Loader.busy()


func _in_title() -> bool:
	var s := get_tree().current_scene
	return s != null and s.scene_file_path == "res://scenes/main_menu.tscn"


func _wait_until(cond: Callable, max_s: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not bool(cond.call()):
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > int(max_s * 1000.0):
			return false
	return true


func _pause_menu() -> PauseMenu:
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if n is PauseMenu:
			return n
	return null


## The player's own way to the title: pause menu, Quit to title (saves, Loader.goto the title).
func _quit_to_title() -> bool:
	var pm := _pause_menu()
	if pm == null:
		return false
	pm.open_menu()
	await get_tree().create_timer(0.5, true, false, true).timeout
	var old := get_tree().current_scene.get_instance_id()
	pm._quit_to_title()
	return await _wait_until(func() -> bool: return _in_title() and get_tree().current_scene.get_instance_id() != old, 600.0)


## Title (booted with --menu=round-continue): the title continues by itself one deferred call later.
func _continue_from_title() -> bool:
	var old := get_tree().current_scene.get_instance_id()
	var ok: bool = await _wait_until(func() -> bool: return _in_game() and get_tree().current_scene.get_instance_id() != old, 900.0)
	if ok:
		await _settle()
	return ok


func _to_world(i: int) -> bool:
	var old := get_tree().current_scene.get_instance_id()
	var t0 := Time.get_ticks_msec()
	var ok := CradleMode.switch_world(i, get_tree())
	if ok:
		await _settle(old)
	print("[c2] switch_world %d %s in %d ms" % [i, "ok" if ok else "REFUSED", Time.get_ticks_msec() - t0])
	return ok


## C314. Boot through the title (C2_BOOT="--menu=round-continue --no-intro" --c2-boot=title). A cycle:
## at home (Verdance) -> fly to Ochre (Homeward.travel_to_planet, first time makes its world) ->
## Quit to title -> Continue (lands on Ochre) -> CradleMode.switch_world(home) -> Quit to title ->
## Continue (home). Samples: "home" after the switch back, "game" after each Continue at home,
## "title" on each title. Listener counts per key must not grow across identical cycles.
func _mode_worldtitle(n: int) -> void:
	if not await _wait_until(_in_game, 900.0):
		out["error"] = "game never came up"
		return
	await _settle()
	_take("game", 0)
	var home_world: int = CradleMode.current_index()
	if Homeward.world_of(1) < 0:
		Homeward.make_planet_world(1)
		CradleMode.save_profile()
	var away: int = Homeward.world_of(1)
	out["worlds"] = [home_world, away]
	for c: int in range(1, n + 1):
		var t0 := Time.get_ticks_msec()
		if not await _to_world(away):
			out["error"] = "switch to away refused"
			return
		_take("away", c)
		if not await _quit_to_title():
			out["error"] = "no title (away)"
			return
		_take("title_away", c, {"deep": false})
		if not await _continue_from_title():
			out["error"] = "no continue (away)"
			return
		_take("away_cont", c)
		if not await _to_world(home_world):
			out["error"] = "switch home refused"
			return
		_take("home", c)
		if not await _quit_to_title():
			out["error"] = "no title (home)"
			return
		_take("title_home", c)
		if not await _continue_from_title():
			out["error"] = "no continue (home)"
			return
		_take("game", c, {"cycle_ms": Time.get_ticks_msec() - t0})


## C313. The opening film rewatched (Intro.replay: the Codex / pause-menu entry) and cancelled with
## Esc (Intro.skip) at a different moment each time, every third one paused first (StoryPause), the
## fourth watched to the end. A census after each (players anywhere, playing, Audio holds, hush,
## film_plays, toast hold, clock). Seeded skip times so a rerun is identical.
func _mode_story(n: int) -> void:
	var w: Node = get_tree().current_scene
	var intro: Intro = w.get("intro") as Intro if w else null
	if intro == null:
		out["error"] = "no Intro on the world"
		return
	GameState.stats["time_played"] = 60.0  # inside the rewatch window (Intro.REWATCH_S)
	var rng := RandomNumberGenerator.new()
	rng.seed = 311
	var times: Array = []
	for c: int in range(1, n + 1):
		var skip_at: float = -1.0 if c % 4 == 0 else rng.randf_range(0.3, 40.0)
		if c % 4 == 0 and c % 3 == 0:
			skip_at = rng.randf_range(0.3, 40.0)  # a paused film is skipped, never watched out
		var pause_first: bool = c % 3 == 0
		times.append([skip_at, pause_first])
		var t0 := Time.get_ticks_msec()
		if not intro.can_replay():
			print("[c2] story %d: can_replay false" % c)
		intro.replay()
		if not await _wait_until(func() -> bool: return intro.running, 30.0):
			out["error"] = "film did not start at %d" % c
			return
		var mid: Dictionary = {}
		var paused_done := false
		var guard := 0
		while intro.busy() and guard < 60000:
			await get_tree().process_frame
			guard += 1
			if not intro.running:
				continue
			var t: float = float(intro.get("_t"))
			if pause_first and not paused_done and t > maxf(0.2, skip_at - 0.5):
				paused_done = true
				var pz: StoryPause = intro.get("_pauser")
				if pz:
					pz.set_paused(true)
					for k: int in 10:
						await get_tree().process_frame
					mid = C.audio(get_tree())
					# Esc while paused (the clock is frozen, so _t would never reach skip_at)
					if intro.running:
						intro.skip()
					continue
			if skip_at >= 0.0 and t >= skip_at and intro.running:
				if mid.is_empty():
					mid = C.audio(get_tree())
				intro.skip()
		if mid.is_empty():
			mid = C.audio(get_tree())
		if intro.busy():
			out["error"] = "film %d still busy after %d frames" % [c, guard]
			print("[c2] " + out["error"])
		await _settle()
		_take("after", c, {"skip_at": skip_at, "paused": pause_first, "film_ms": Time.get_ticks_msec() - t0,
			"mid_players": mid.get("players"), "mid_playing": mid.get("playing"), "mid_holds": mid.get("world_holds")})
	out["times"] = times


## C312. Identical planet round trips (Verdance -> Ochre by Homeward.travel_to_planet, back by
## CradleMode.switch_world), the O053 loop, with a per-entry audit of every static/autoload container
## (--c2-audit): entries, entries naming a freed object, RefCounted values held only by the container.
func _mode_planets(n: int) -> void:
	if Homeward.world_of(1) < 0:
		Homeward.make_planet_world(1)
		CradleMode.save_profile()
	var home_world: int = CradleMode.current_index()
	for c: int in range(1, n + 1):
		var old_id: int = get_tree().current_scene.get_instance_id()
		var t0 := Time.get_ticks_msec()
		if not Homeward.travel_to_planet(1, get_tree()):
			out["error"] = "travel_to_planet refused at %d" % c
			return
		await _settle(old_id)
		_take("away", c, {"trip_ms": Time.get_ticks_msec() - t0})
		old_id = get_tree().current_scene.get_instance_id()
		t0 = Time.get_ticks_msec()
		if not CradleMode.switch_world(home_world, get_tree()):
			out["error"] = "switch_world home refused at %d" % c
			return
		await _settle(old_id)
		_take("home", c, {"trip_ms": Time.get_ticks_msec() - t0})


## C312 verdict per container over one label's series: entries / dead / only-here, each classified.
##   leak        dead entries rise (references to freed objects that can never be hit again)
##   leak?       entries rise linearly and nothing is dead (keys from fresh objects: check by hand)
##   cache       entries rose then flat (saturating), or flat
static func cache_verdicts(ser: Array) -> Dictionary:
	var keys: Dictionary = {}
	for s: Dictionary in ser:
		for k: Variant in (s.get("cache", {}) as Dictionary):
			keys[k] = true
	var out: Dictionary = {}
	for k: Variant in keys:
		var e: Array = ser.map(func(s: Dictionary) -> int: return int(((s.get("cache", {}) as Dictionary).get(k, [0, 0, 0]) as Array)[0]))
		var d: Array = ser.map(func(s: Dictionary) -> int: return int(((s.get("cache", {}) as Dictionary).get(k, [0, 0, 0]) as Array)[1]))
		var o: Array = ser.map(func(s: Dictionary) -> int: return int(((s.get("cache", {}) as Dictionary).get(k, [0, 0, 0]) as Array)[2]))
		var ce := C.classify(e, 0.0)
		var cd := C.classify(d, 0.0)
		var v := "cache"
		if cd == "linear" or (d[-1] > d[0] and cd != "flat"):
			v = "leak"
		elif ce == "linear" and C.classify(o, 0.0) == "linear":
			v = "leak (values held only here)"
		elif ce == "linear":
			v = "leak?"
		elif ce == "noisy":
			v = "noisy"
		if ce == "short":
			v = "short (needs n >= 5)"  # too few loops to tell; never report "cache" by default
		if ce == "flat" and cd == "flat":
			continue
		out[str(k)] = {"verdict": v, "entries": e, "dead": d, "only": o, "class": ce}
	return out


func _series(label: String) -> Array:
	return samples.filter(func(s: Dictionary) -> bool: return s["label"] == label)


func _end() -> void:
	var labels: Dictionary = {}
	for s: Dictionary in samples:
		labels[s["label"]] = true
	var rep: Dictionary = {}
	for lb: String in labels:
		var ser := _series(lb)
		if ser.size() < 2:
			continue
		var r: Dictionary = {}
		for k: String in ["objects", "nodes", "nodes_outside_skip", "resources", "orphans", "mem_static", "rss", "tweens", "timers", "listeners_total"]:
			var ys: Array = ser.map(func(s: Dictionary) -> float: return float(s.get(k, 0)))
			r[k] = {"ys": ys, "fit": C.fit(ys)}
		r["audio_players"] = ser.map(func(s: Dictionary) -> int: return int(s["audio"]["players"]))
		r["audio_playing"] = ser.map(func(s: Dictionary) -> int: return int(s["audio"]["playing"]))
		r["class_delta"] = C.hist_delta(ser[0]["by_class"], ser[-1]["by_class"])
		r["anchor_delta"] = C.hist_delta(ser[0]["by_anchor"], ser[-1]["by_anchor"])
		r["skipped_delta"] = C.hist_delta(ser[0]["skipped"], ser[-1]["skipped"])
		r["listener_delta"] = C.hist_delta(ser[0]["listeners"], ser[-1]["listeners"])
		r["audio_owner_delta"] = C.hist_delta(ser[0]["audio"]["by_owner"], ser[-1]["audio"]["by_owner"])
		r["dups_last"] = ser[-1]["dup_listeners"]
		r["scene_dups_last"] = ser[-1]["scene_dups"]
		if ser[0].has("containers"):
			r["container_delta"] = C.hist_delta(ser[0]["containers"], ser[-1]["containers"])
			r["container_class"] = C.classify_hist(ser, "containers", 0.0)
		r["listener_class"] = C.classify_hist(ser, "listeners", 0.0)
		r["anchor_class"] = C.classify_hist(ser, "by_anchor", 0.0)
		if ser[0].has("cache"):
			r["cache_verdicts"] = cache_verdicts(ser)
			for k: String in r["cache_verdicts"]:
				print("[c2]   CACHE %s %s" % [k, str(r["cache_verdicts"][k])])
		rep[lb] = r
		print("[c2] SERIES %s n=%d" % [lb, ser.size()])
		for k: String in ["objects", "nodes", "nodes_outside_skip", "resources", "orphans", "mem_static", "listeners_total", "timers", "tweens"]:
			print("[c2]   %-18s %s slope %+.2f" % [k, str((r[k]["ys"] as Array).map(func(v: float) -> int: return int(v))), r[k]["fit"]["slope"]])
		print("[c2]   audio players %s playing %s" % [str(r["audio_players"]), str(r["audio_playing"])])
		for k: String in ["class_delta", "anchor_delta", "skipped_delta", "listener_delta", "audio_owner_delta", "container_delta"]:
			print("[c2]   %s %s" % [k, str(r.get(k, []))])
		print("[c2]   dups_last %s scene_dups_last %s" % [str(r["dups_last"]), str(r["scene_dups_last"]).left(800)])
		print("[c2]   container_class %s" % str(r.get("container_class", {})).left(2000))
		print("[c2]   listener_class %s" % str(r["listener_class"]).left(1500))
		print("[c2]   anchor_class %s" % str(r["anchor_class"]).left(1500))
	out["report"] = rep
	var slim: Array = []
	for s: Dictionary in samples:
		var c: Dictionary = s.duplicate()
		c.erase("by_class")
		c.erase("cache")
		slim.append(c)
	out["samples"] = slim
	var path := _arg("out", "")
	if path != "":
		var fa := FileAccess.open(path, FileAccess.WRITE)
		if fa:
			fa.store_string(JSON.stringify(out, "\t"))
	print("[c2] done")
	SaveManager.finish_write()
	done = true
