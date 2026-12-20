extends Node
## O007 probe driver, added to the tree after the game boots (see order_probe.gd).
## On each planet of --o007-route (not Verdance) it replays one hub script:
##   --o007-seq=skip      enter+wake main order 3, then 2, then the rest in order
##   --o007-seq=optional  enter+wake the first optional hub, then the main path in order
##   --o007-seq=reverse   enter+wake the main path last to first
## --o007-mode=pre leaves the card where the landing left it (hub steps earned early);
## --o007-mode=hub puts the card on its first hub step first (Objectives.step);
## --o007-mode=late does every wake first, then moves the card to its first hub step and
## watches 12 s (hub steps earned before the card reaches them).
## After each action it samples the card 8 times, 0.25 s apart, then 3 s with no action.
## Lines: [o007] act ... / [o007] card ... / [o007] FLAG ... / [o007] DONE.

var _route: Array[int] = []
var _seq := "skip"
var _mode := "pre"
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _acts: Array = []
var _samples := 0
var _last_sig := ""
var _sigs: Array[String] = []
var _flags := 0
var _jumped := false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o007-route="):
			for s: String in a.trim_prefix("--o007-route=").split(","):
				_route.append(int(s))
		elif a.begins_with("--o007-seq="):
			_seq = a.trim_prefix("--o007-seq=")
		elif a.begins_with("--o007-mode="):
			_mode = a.trim_prefix("--o007-mode=")


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(get_tree().root.get_node("SaveManager").call("in_flight")):
				if _t > 3.0 and Homeward.current_planet() != _planet:
					_planet = Homeward.current_planet()
					_t = 0.0
					_phase = "settle" if _planet == 0 else "script"
			if _t > 600.0:
				print("[o007] FAIL timed out waiting for a world (%s)" % _phase)
				get_tree().quit(1)
		"settle":
			if _t > 8.0:
				_next_leg(w)
		"script":
			if _t > 8.0:
				_start(w)
				_phase = "act"
				_t = 0.0
		"act":
			if _acts.is_empty():
				if _mode == "late" and not _jumped:
					_jumped = true
					_to_first_hub_step(w)
					print("[o007] %s: every wake done before the card's hub steps; card moved to its first hub step" % _pid())
					_t = 0.0
				if _t > (12.0 if _mode == "late" else 3.0):
					_sample(w, "idle")
					print("[o007] %s: %d distinct card states, %d flags" % [_pid(), _sigs.size(), _flags])
					_next_leg(w)
				elif fmod(_t, 0.25) < delta:
					_sample(w, "idle")
				return
			if _samples == 0:
				_do(w, _acts[0])
				_samples = 1
				_t = 0.0
			elif _t >= 0.25 * _samples:
				_sample(w, str(_acts[0]))
				_samples += 1
				if _samples > 8:
					_acts.pop_front()
					_samples = 0


func _pid() -> String:
	return str(Homeward.planet_def(_planet)["id"])


func _next_leg(w: Node) -> void:
	if _leg >= _route.size():
		print("[o007] DONE seq=%s mode=%s" % [_seq, _mode])
		get_tree().quit(0)
		return
	var to := _route[_leg]
	_leg += 1
	var why := SystemMap.launch_blocker(w, to)
	if why != "":
		print("[o007] FAIL launch to %s blocked: %s" % [Homeward.planet_name(to), why])
		get_tree().quit(1)
		return
	HomewardDirector.launch_planet(w, to)
	_phase = "landing"
	_t = 0.0


func _start(w: Node) -> void:
	var p := _pid()
	var main: Array[int] = []
	var opt: Array[int] = []
	for e: Dictionary in HubPlan.entries(p):
		var s := int(e["site"])
		if HubPlan.is_home(p, s):
			continue
		if HubPlan.is_main(p, s):
			main.append(s)
		else:
			opt.append(s)
	var order: Array[int] = []
	match _seq:
		"skip":
			order = [main[1], main[0]]
			for i: int in range(2, main.size()):
				order.append(main[i])
		"optional":
			order = [opt[0]]
			order.append_array(main)
		"reverse":
			order = main.duplicate()
			order.reverse()
	_acts.clear()
	for s: int in order:
		_acts.append(s)
	_sigs.clear()
	_flags = 0
	_last_sig = ""
	var ob := w.get("objectives") as Objectives
	var before := _card(w)
	if _mode == "hub":
		_to_first_hub_step(w)
	_jumped = false
	var awake: Array[String] = []
	for s: int in main + opt:
		if HubPlan.woken(s):
			awake.append(HubPlan.hub_name(p, s))
	print("[o007] %s seq=%s mode=%s main=%s opt=%s awake before=%s; card at landing: %s" % [p, _seq, _mode, str(main), str(opt), str(awake), before])
	_sample(w, "start")


func _to_first_hub_step(w: Node) -> void:
	var ob := w.get("objectives") as Objectives
	if ob == null:
		return
	for i: int in ob.chain.size():
		if ob.chain[i] is Dictionary and PlanetSteps.is_hub_step(ob.chain[i]):
			ob.step = i
			return


func _do(w: Node, s: int) -> void:
	var os_ := OrbitSites.of(w)
	var hp := os_.purpose
	hp._enter(s, false)
	var ok := hp.wake(s, true)
	print("[o007] act %s: enter+wake %s (order %d, %s) -> %s; hubs_woken %d, hubs_seen %d, bases %d/%d" % [_pid(), HubPlan.hub_name(_pid(), s),
		int(HubPlan.entry(_pid(), s).get("order", 0)), "main" if HubPlan.is_main(_pid(), s) else "optional", str(ok),
		int(GameState.stats.get("hubs_woken", 0)), int(GameState.stats.get("hubs_seen", 0)), HubPlan.restored_main(_pid()), HubPlan.main_total(_pid())])


func _card(w: Node) -> String:
	var ob := w.get("objectives") as Objectives
	if ob == null:
		return "<no objectives>"
	var d: Dictionary = ob.current()
	if d.is_empty():
		return "<empty> step %d/%d" % [ob.step, ob.chain.size()]
	var pr: Array = ob.progress(false, d)
	var dest := ob.flight_destination(d)
	var v := ob.value_of(d)
	var price: Variant = ob.call("_step_price") if ob.has_method("_step_price") else {}
	return "step %d/%d %s '%s' value %s/%s progress '%s' dest '%s' price %s" % [ob.step, ob.chain.size(), str(d.get("id", "?")), tr(str(d.get("text", ""))),
		str(v), str(d.get("target", "")), str(pr[1]) if pr.size() > 1 else "", dest, str(price)]


func _sample(w: Node, tag: String) -> void:
	var ob := w.get("objectives") as Objectives
	var os_ := OrbitSites.of(w)
	var sig := _card(w) + " | local '" + str(os_.purpose.card_text).replace("\n", " / ") + "'"
	if sig == _last_sig:
		return
	if _sigs.has(sig) and tag == "idle":
		_flags += 1
		print("[o007] FLAG oscillation on %s: card returned to an earlier state with no action: %s" % [_pid(), sig])
	if ob != null:
		var d: Dictionary = ob.current()
		if d.is_empty() and ob.step < ob.chain.size():
			_flags += 1
			print("[o007] FLAG empty card on %s at step %d" % [_pid(), ob.step])
		elif str(d.get("key", "")) == "hubs_woken" and ob.value_of(d) < float(d.get("target", 0)):
			var dest := ob.flight_destination(d)
			var site := ob.plan_site(int(str(d.get("id", "_0_0")).get_slice("_", 2)))
			if dest == "" and site > 0 and HubPlan.woken(site):
				_flags += 1
				print("[o007] FLAG %s: card asks to wake %s but its planned base %s is already awake (no destination)" % [_pid(), str(d.get("id")), HubPlan.hub_name(_pid(), site)])
	_last_sig = sig
	_sigs.append(sig)
	print("[o007] card %s after %s at %.2f s: %s" % [_pid(), tag, _t, sig])
