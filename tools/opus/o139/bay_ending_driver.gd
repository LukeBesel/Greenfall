extends Node
## O139 driver (see bay_ending_probe.gd). Lines: [o139] ...

var _mode := "building"
var _kill := "never"
var _inspect := false
var _t := 0.0        # unscaled wall time of this driver (process_mode ALWAYS)
var _phase := "boot"
var _t0 := -1.0
var _done_at := -1.0
var _free_at := -1.0
var _tries := 0
var _last_log := -10.0
var _charged := {}
var _start_wallet := {}
var _paused_test := 0
var _left_at_pause := -1.0
var _released := 0
var _toasts: Array = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o139-kill="):
			_kill = a.trim_prefix("--o139-kill=")
		elif a.begins_with("--o139-mode="):
			_mode = a.trim_prefix("--o139-mode=")
		elif a == "--o139-inspect":
			_inspect = true
	EventBus.toast.connect(func(t: String, k: String) -> void:
		_toasts.append(t)
		print("[o139] toast t=%.1f (%s, cine %s, playing %s, paused %s): %s" % [_t, k, str(_cine_running()), str(Homecoming.playing), str(get_tree().paused), t]))


func _cine_running() -> bool:
	var w := _world()
	if w == null:
		return false
	for n: Node in w.find_children("*", "Cine", true, false):
		if (n as Cine).running:
			return true
	return false


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _fleet(w: Node) -> SphereFleet:
	return w.get("fleet") as SphereFleet if w and w.get("fleet") is SphereFleet else null


func _wallet() -> Dictionary:
	return {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}


func _ledger(w: Node, tag: String) -> void:
	var f := _fleet(w)
	var bay := BotBay.of(w, BotBay.HOME)
	var ob := w.get("objectives") as Objectives if w else null
	var cur: Dictionary = ob.current() if ob else {}
	var hub := f.here_hub() if f and f.crew else -9
	var at_hub := 0
	var scoopies := 0
	if f and f.crew:
		for u: Dictionary in f.crew.robots():
			if int(u["hub"]) == f.crew.hub_cell and str(u["role"]) == "clean":
				at_hub += 1
			if str(u["type"]) == "scoopie":
				scoopies += 1
	var sign := ""
	if bay and bay.get("_order_sign") != null and (bay.get("_order_sign") as Label3D).visible:
		sign = (bay.get("_order_sign") as Label3D).text
	print("[o139] %s t=%.1f: orders %s | wallet %s | clean@home %d cap %d crew_size(clean) %d here_hub %d home_hub %d scoopies %d robots %d robots_built %d | done %s launched %s playing %s launching %s paused %s time_scale %.2f cine %s | bloom_finale_seen %s credits_seen %s | card '%s' (%s) cue %s | sign '%s' | Lumi visible %s" % [
		tag, _t, JSON.stringify(f.bay_orders() if f else {}), JSON.stringify(_wallet()), at_hub, f.crew_cap() if f else -1,
		f.crew_size("clean") if f else -1, hub, f.crew.hub_cell if f and f.crew else -9, scoopies, f.robot_total() if f else -1,
		int(GameState.stats.get("robots_built", 0)), str(Homeward.done()), str(Homeward.state().get("launched", false)),
		str(Homecoming.playing), str(w.get("launching")), str(get_tree().paused), Engine.time_scale, str(_cine_running()),
		str(GameState.flags.get("bloom_finale_seen", false)), str(GameState.flags.get("credits_seen", false)),
		str(cur.get("text", "")), str(cur.get("id", "")), str(cur.get("cue", cur.get("_assembly", ""))), sign,
		str((w.get("patch") as Node3D).visible) if w.get("patch") else "?"])


func _hire_clean(f: SphereFleet, n: int) -> void:
	for i: int in n:
		f.crew.spawn("scoopie", f.tier_of("scoopie"), f.crew.depot_of(f.crew.hub_cell), f.crew.hub_cell, "O139Hire%d" % i, "clean", Vector3.ZERO)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.001) if Engine.time_scale > 0.0 else 0.016
	_t += real
	var w := _world()
	match _phase:
		"boot":
			if w != null and _t > 4.0 and _fleet(w) is SphereFleet and BotBay.of(w, BotBay.HOME) != null and not bool(w.get("building")):
				_t = 0.0
				_ledger(w, "booted")
				_phase = "inspect" if _inspect else "setup"
			elif _t > 400.0:
				print("[o139] FAIL no world")
				get_tree().quit(1)
		"setup":
			var f := _fleet(w)
			if not BotBay.built(BotBay.HOME):
				BotBay.mark_built(BotBay.HOME)
				Research.grant("salvage_logic")
			var bay := BotBay.of(w, BotBay.HOME)
			if f == null or bay == null or f.crew == null:
				print("[o139] FAIL setup: fleet %s bay %s" % [str(f), str(bay)])
				get_tree().quit(1)
				return
			# fixture: clean crew at the yard to cap-1, wallet exactly two Scoopies
			var have := 0
			for u: Dictionary in f.crew.robots():
				if int(u["hub"]) == f.crew.hub_cell and str(u["role"]) == "clean":
					have += 1
			if have < f.crew_cap() - 1:
				_hire_clean(f, f.crew_cap() - 1 - have)
			GameState.currencies["cubes"] = f.build_cost("scoopie").mul_f(2.0)
			GameState.currencies["parts"] = f.build_parts("scoopie").mul_f(2.0)
			_start_wallet = _wallet()
			_ledger(w, "before order")
			var ok := f.start_order(bay, "scoopie")
			_charged = {"cubes": _start_wallet.cubes - _wallet().cubes, "parts": _start_wallet.parts - _wallet().parts}
			print("[o139] start_order -> %s, charged %s (build_cost %s, build_parts %s)" % [str(ok), JSON.stringify(_charged), f.build_cost("scoopie").to_float(), f.build_parts("scoopie").to_float()])
			print("[o139] second start_order same Bay -> %s" % str(f.start_order(bay, "scoopie")))
			_hire_clean(f, 1)  # another hire fills the last normal spot during assembly
			if _mode == "ready":
				f.advance_orders(60.0)
			elif _mode == "mid":  # ready about 30 s into the ending film
				f.advance_orders(30.0)
			_ledger(w, "order placed (%s), cap reached" % _mode)
			_phase = "launch"
			_t = 0.0
		"launch":
			if _t0 < 0.0 and HomewardDirector.home_ready(w) and _t >= 2.0 * _tries:
				_tries += 1
				print("[o139] launch_home try %d at %.1f -> %s" % [_tries, _t, str(HomewardDirector.launch_home(w))])
			if _t0 < 0.0 and (Homecoming.playing or bool(w.get("launching"))):
				_t0 = _t
				_ledger(w, "launch seen")
				_phase = "ending"
			if _t > 60.0 and _t0 < 0.0:
				_ledger(w, "FAIL no launch")
				get_tree().quit(1)
		"ending":
			if _t - _last_log >= 5.0:
				_last_log = _t
				_ledger(w, "ending +%.1f" % (_t - _t0))
			if Homeward.done() and _done_at < 0.0:
				_done_at = _t
				_ledger(w, "done set +%.1f" % (_t - _t0))
				if _kill == "done":
					_ledger(w, "KILL at done")
					OS.kill(OS.get_process_id())
			if _done_at >= 0.0 and get_tree().paused and _paused_test == 0:
				_paused_test = 1
				_left_at_pause = float(_fleet(w).bay_orders().get(BotBay.HOME, {}).get("left", -1.0))
				_ledger(w, "credits rolling (tree paused)")
				if _kill == "credits":
					_ledger(w, "KILL during credits")
					OS.kill(OS.get_process_id())
			if _paused_test == 1 and _t - _done_at > 8.0:
				_paused_test = 2
				_ledger(w, "credits +8s (left was %.2f at roll start)" % _left_at_pause)
				var roll := w.find_children("*", "CreditsRoll", true, false)
				if roll.size() > 0:
					(roll[0] as CreditsRoll).skip()
					print("[o139] skipped credits")
			if _done_at >= 0.0 and not Homecoming.playing and not get_tree().paused:
				_free_at = _t
				_ledger(w, "free play resumed +%.1f after launch" % (_t - _t0))
				_phase = "free"
			if _t - _t0 > 300.0:
				_ledger(w, "TIMEOUT")
				get_tree().quit(1)
		"free":
			var f := _fleet(w)
			var bay := BotBay.of(w, BotBay.HOME)
			var order: Dictionary = f.bay_orders().get(BotBay.HOME, {})
			if _t - _last_log >= 5.0:
				_last_log = _t
				_ledger(w, "free +%.1f" % (_t - _free_at))
			if _kill == "after" and _t - _free_at > 2.0:
				_ledger(w, "KILL 2 s into free play")
				OS.kill(OS.get_process_id())
			if _released == 0 and not order.is_empty() and float(order.left) <= 0.0:
				var w0 := _wallet()
				var r0 := f.robot_total()
				var a := f.release_order(bay, "scoopie")
				var b := f.release_order(bay, "scoopie")  # mash
				_released = 1
				print("[o139] release -> %s, mash -> %s, robots %d -> %d, wallet %s -> %s" % [str(a), str(b), r0, f.robot_total(), JSON.stringify(w0), JSON.stringify(_wallet())])
				_ledger(w, "after release")
				print("[o139] new order after release -> %s (%s)" % [str(f.start_order(bay, "scoopie")), f.build_block_reason("scoopie")])
				_ledger(w, "after second-order try")
				print("[o139] save_game -> %s" % str(SaveManager.save_game()))
			if _released == 1:
				_released = 2
				_t0 = _t
			if _released == 2 and _t - _t0 > 3.0:
				_ledger(w, "final before quit")
				OS.kill(OS.get_process_id())
			if _t - _free_at > 120.0:
				_ledger(w, "TIMEOUT free")
				get_tree().quit(1)
		"inspect":
			if _t > 12.0 and _tries == 0:
				_tries = 1
				_ledger(w, "after Continue (12 s)")
				var f := _fleet(w)
				var bay := BotBay.of(w, BotBay.HOME)
				var order: Dictionary = f.bay_orders().get(BotBay.HOME, {})
				if not order.is_empty():
					f.advance_orders(float(order.left))
					var w0 := _wallet()
					var r0 := f.robot_total()
					var a := f.release_order(bay, "scoopie")
					var b := f.release_order(bay, "scoopie")
					print("[o139] inspect release -> %s, mash -> %s, robots %d -> %d, wallet %s -> %s" % [str(a), str(b), r0, f.robot_total(), JSON.stringify(w0), JSON.stringify(_wallet())])
					_ledger(w, "inspect after release")
				print("[o139] home_ready %s" % str(HomewardDirector.home_ready(w)))
				get_tree().quit(0)
