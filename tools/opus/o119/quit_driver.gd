extends Node
## O119 driver: the body of tools/opus/o119/quit_probe.gd (loaded after the autoloads exist).

const GAME := "res://scenes/slice.tscn"
const TITLE := "res://scenes/main_menu.tscn"
const BUY := "compartment_size"

var _a := {}


func _ready() -> void:
	for s: String in OS.get_cmdline_user_args():
		if s.begins_with("--o119-"):
			_a[s.get_slice("=", 0).trim_prefix("--o119-")] = s.get_slice("=", 1) if "=" in s else "1"
	_run.call_deferred()


func _out(tag: String, d: Dictionary) -> void:
	print("O119_%s %s" % [tag, JSON.stringify(d)])


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null or s.scene_file_path != GAME or bool(s.get("building")):
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _wait_world(limit_s: float) -> Node:
	var t0 := Time.get_ticks_msec()
	while (Time.get_ticks_msec() - t0) < limit_s * 1000.0:
		await get_tree().process_frame
		if not get_tree().root.get_node("Loader").call("busy") and _world() != null:
			for i: int in 90:  # settle ~ a second and a half of frames
				await get_tree().process_frame
			return _world()
	return null


func _slot_stamp() -> Dictionary:
	var p: String = SaveManager.slot_path()
	return {"slot": SaveManager.slot, "exists": FileAccess.file_exists(p),
		"mtime": FileAccess.get_modified_time(p) if FileAccess.file_exists(p) else 0,
		"size": FileAccess.get_file_as_bytes(p).size() if FileAccess.file_exists(p) else 0,
		"saved_unix": float(SaveManager.read_world(p).get("saved_unix", 0.0)) if FileAccess.file_exists(p) else 0.0}


func _ledger() -> Dictionary:
	var w := get_tree().current_scene
	var os_ := OrbitSites.of(w) if w else null
	return {"planet": Homeward.current_planet(), "worlds": CradleMode.worlds().size(),
		"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"buy_level": GameState.level_of(BUY), "upgrades_bought": float(GameState.stats.get("upgrades_bought", 0.0)),
		"hub": os_.sm.nearest if os_ and os_.sm else -1, "rocket_site": os_.rocket_site() if os_ and os_.has_method("rocket_site") else -1,
		"intro_done": bool(GameState.flags.get("intro_done", false)), "arrived_from_rocket": bool(GameState.flags.get("arrived_from_rocket", false)),
		"scene": w.scene_file_path if w else "<none>", "stamp": _slot_stamp(), "slots": _slots(),
		"home": {"launched": bool(Homeward.state().get("launched", false)), "done": bool(Homeward.state().get("done", false))},
		"lumi": _lumi(w)}


## Lumi as the player sees him: visible, his physics on, metres above the ground.
func _lumi(w: Node) -> Dictionary:
	var p := w.get("patch") as Node3D if w else null
	var os_ := OrbitSites.of(w) if w else null
	if p == null or os_ == null:
		return {}
	return {"visible": p.is_visible_in_tree(), "physics": p.is_physics_processing(), "scale": snappedf(p.scale.x, 0.01),
		"alt": snappedf(os_.so.globe.terrain.altitude(p.global_position), 0.01)}


## What each world's file on disk holds: the wallet is per planet, so a purchase on Verdance is
## judged by Verdance's own file after a trip.
func _slots() -> Dictionary:
	var out := {}
	for wd: Dictionary in CradleMode.worlds():
		var slot := int(wd.get("slot", 0))
		var d: Dictionary = SaveManager.read_world(SaveManager.slot_path(slot))
		var cur: Dictionary = d.get("currencies", {})
		out[str(slot)] = {"planet": str(wd.get("planet", wd.get("id", "?"))), "readable": not d.is_empty(),
			"tmp": FileAccess.file_exists(SaveManager.slot_path(slot) + ".tmp"),
			"cubes": BigNum.from_serialized(cur["cubes"]).to_float() if cur.has("cubes") else -1.0,
			"buy_level": int((d.get("upgrades", {}) as Dictionary).get(BUY, 0)), "saved_unix": float(d.get("saved_unix", 0.0))}
	return out


func _phase_now() -> Dictionary:
	var ld: Node = get_tree().root.get_node("Loader")
	var w := get_tree().current_scene
	return {"loader": bool(ld.call("busy")), "stage": int(ld.get("_stage")), "in_flight": SaveManager.in_flight(),
		"launching": w != null and w.get("launching") == true, "scene": w.scene_file_path if w else "<none>",
		"save_enabled": SaveManager.enabled}


func _run() -> void:
	await get_tree().process_frame
	var phase := str(_a.get("phase", ""))
	if not CradleMode.persist:
		push_error("[o119] pass --save-dir")
		get_tree().quit(3)
		return
	if phase == "continue" or phase == "case":
		var saved := CradleMode.read_continue_save()
		if saved.is_empty():
			_out("CONTINUE", {"offered": false})
			get_tree().quit(4)
			return
		if not CradleMode.select_world(CradleMode.current_index()):
			_out("CONTINUE", {"offered": true, "select": false})
			get_tree().quit(5)
			return
	SaveManager.enabled = true
	get_tree().root.get_node("Loader").call("goto", GAME)
	var w := await _wait_world(240.0)
	if w == null:
		_out("ERR", {"why": "no world", "phase": _phase_now()})
		get_tree().quit(6)
		return
	match phase:
		"seed":
			GameState.add_currency("cubes", BigNum.from_float(5000.0))
			var ok := SaveManager.save_game()
			_out("SEED", {"saved": ok, "ledger": _ledger()})
			get_tree().quit(0 if ok else 7)
		"continue":
			_out("CONTINUE", {"offered": true, "ledger": _ledger()})
			get_tree().quit(0)
		"case":
			await _case(w)


func _case(w: Node) -> void:
	var before := _ledger()
	var bought := Economy.buy_upgrade(BUY, 1)
	var after_buy := _ledger()
	var t := str(_a.get("t", "none"))
	var at := int(_a.get("at", "1"))
	var started := true
	var os_ := OrbitSites.of(w)
	match t:
		"title":
			SaveManager.save_game()  # ui/pause_menu.gd _quit_to_title
			get_tree().root.get_node("Loader").call("goto", TITLE)
		"reload":
			get_tree().root.get_node("Loader").call("reload")
		"hop":
			var to := 1 if os_.sm.nearest != 1 else 0
			os_.hop_to(to)  # coroutine: runs on while we count frames
		"launch":
			# The map gate (discovery, rocket tier) is progression, not the transition under test:
			# when it blocks, bypass only first_launch_allowed with the game's own dev flag and call
			# the same rocket path HomewardDirector._launch calls (OrbitSites.launch_planet).
			var why: String = SystemMap.launch_blocker(w, 1)
			if why != "":
				DevHooks.args["orbit-planet-hop"] = true
				_out("NOTE", {"gate_bypassed": why})
			os_.launch_planet(Homeward.PLANET_BASE - 1)  # coroutine: runs on while we count frames
			started = bool(w.get("launching"))
		"homecoming":
			os_.launch_home()  # coroutine: the home launch and the Homecoming film (no gate of its own)
		"none":
			pass
	var phases: Array = []
	for i: int in at:
		await get_tree().process_frame
		if i % 30 == 0:
			phases.append(_phase_now())
	var at_quit := _phase_now()
	var stamp0 := _slot_stamp()
	get_tree().root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)  # what the OS close does; SaveManager saves here
	SaveManager.finish_write()
	var stamp1 := _slot_stamp()
	_out("CASE", {"t": t, "at": at, "bought": bought, "started": started, "before": before, "after_buy": after_buy,
		"at_quit": at_quit, "quit_wrote": stamp1["saved_unix"] != stamp0["saved_unix"] or stamp1["mtime"] != stamp0["mtime"] or stamp1["size"] != stamp0["size"],
		"ledger_at_quit": _ledger(), "trace": phases})
	get_tree().quit(0)
