extends Node
## O141 probe driver (see legacy_probe.gd). Lines: [o141] ...
## Legacy scripts per planet (wrong towns credited on base 6762a034, see docs/opus/O007.md):
##   ochre    optional town, then main order 2       (2 wakes: "Wake base 3" ticks with base 3 asleep)
##   tidewell main order 3 only (skips order 2)      (1 wake: "Wake base 2" ticks by the wrong town)
##   rime     two optional towns, then main order 2  (3 wakes: up to "Wake base 4" ticks)
##   anvil    one optional + every main but the last (every hub step ticks, last base asleep)

var _route: Array[int] = []
var _phase_arg := "make"
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _acts: Array = []
var _saved_steps := {}
var _min_step := 0
var _fails := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o141-route="):
			for s: String in a.trim_prefix("--o141-route=").split(","):
				_route.append(int(s))
		elif a.begins_with("--o141-phase="):
			_phase_arg = a.trim_prefix("--o141-phase=")


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _pid() -> String:
	return str(Homeward.planet_def(_planet)["id"])


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(get_tree().root.get_node("SaveManager").call("in_flight")):
				if _t > 3.0 and Homeward.current_planet() != _planet:
					_planet = Homeward.current_planet()
					_t = 0.0
					_phase = "arrive"
			if _t > 600.0:
				print("[o141] FAIL timed out waiting for a world (%s)" % _phase)
				get_tree().quit(1)
		"arrive":
			# The card as Continue/arrival leaves it: objectives ran _catch_up in _ready.
			if _t > 1.0:
				var ob := w.get("objectives") as Objectives
				print("[o141] %s %s arrival: saved step %s, %s" % [_phase_arg, _pid(), str(GameState.flags.get("objective_step", "?")), _card(w)])
				_min_step = ob.step if ob else 0
				if _planet == 0:
					_phase = "settle"
				else:
					_phase = "act0"
				_t = 0.0
		"settle":
			if _t > 6.0:
				_next_leg(w)
		"act0":
			if _t > 6.0:
				_start(w)
				_phase = "act"
				_t = 0.0
		"act":
			if _t < 1.5 or (_acts.is_empty() and _t < 12.0):
				_watch(w)
				return
			if _acts.is_empty():
				_finish(w)
				_phase = "save" if _phase_arg == "make" else "settle"
				_t = 0.0
				return
			_do(w, int(_acts.pop_front()))
			_t = 0.0
		"save":
			if _t > 3.0:
				var ob := w.get("objectives") as Objectives
				var sm := get_tree().root.get_node("SaveManager")
				var ok: bool = sm.call("save_game")
				Homeward.save()
				print("[o141] make %s saved (ok %s) at step %d/%d: %s" % [_pid(), str(ok), ob.step, ob.chain.size(), _card(w)])
				_t = 0.0
				_phase = "settle"


func _next_leg(w: Node) -> void:
	if _leg >= _route.size():
		print("[o141] DONE phase=%s fails=%d" % [_phase_arg, _fails])
		get_tree().quit(0 if _fails == 0 else 1)
		return
	var to := _route[_leg]
	_leg += 1
	if to == _planet:
		_phase = "arrive"
		_planet = -2
		_t = 0.0
		return
	var why := SystemMap.launch_blocker(w, to)
	if why != "":
		print("[o141] FAIL launch to %s blocked: %s" % [Homeward.planet_name(to), why])
		get_tree().quit(1)
		return
	HomewardDirector.launch_planet(w, to)
	_phase = "landing"
	_t = 0.0


func _sites(p: String, main: bool) -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in HubPlan.entries(p):
		var s := int(e["site"])
		if not HubPlan.is_home(p, s) and HubPlan.is_main(p, s) == main:
			out.append(s)
	return out


func _start(w: Node) -> void:
	var p := _pid()
	var main := _sites(p, true)
	var opt := _sites(p, false)
	_acts.clear()
	if _phase_arg == "make":
		var ob := w.get("objectives") as Objectives
		for i: int in ob.chain.size():
			if ob.chain[i] is Dictionary and PlanetSteps.is_hub_step(ob.chain[i]):
				ob.step = i
				GameState.flags["objective_step"] = i
				break
		match p:
			"ochre":
				_acts = [opt[0], main[0]]
			"tidewell":
				_acts = [main[1]]
			"rime":
				_acts = [opt[0], opt[1], main[0]]
			"anvil":
				_acts = [opt[0]]
				for i: int in main.size() - 1:
					_acts.append(main[i])
		print("[o141] make %s script %s from step %d" % [p, str(_acts.map(func(s: int) -> String: return HubPlan.hub_name(p, s))), ob.step])
	else:
		for s: int in main:
			if not HubPlan.woken(s):
				_acts.append(s)
		var awake: Array[String] = []
		for s: int in main + opt:
			if HubPlan.woken(s):
				awake.append("%s (%s)" % [HubPlan.hub_name(p, s), "main" if HubPlan.is_main(p, s) else "optional"])
		print("[o141] load %s awake %s, bases %d/%d; waking the sleeping main bases %s" % [p, str(awake), HubPlan.restored_main(p), HubPlan.main_total(p),
			str(_acts.map(func(s: int) -> String: return HubPlan.hub_name(p, s)))])


func _do(w: Node, s: int) -> void:
	var hp := OrbitSites.of(w).purpose
	hp._enter(s, false)
	var ok := hp.wake(s, true)
	print("[o141] %s act %s: wake %s (order %d, %s) -> %s; hubs_woken %d, bases %d/%d" % [_phase_arg, _pid(), HubPlan.hub_name(_pid(), s),
		int(HubPlan.entry(_pid(), s).get("order", 0)), "main" if HubPlan.is_main(_pid(), s) else "optional", str(ok),
		int(GameState.stats.get("hubs_woken", 0)), HubPlan.restored_main(_pid()), HubPlan.main_total(_pid())])


## Every 0.25 s: the step never goes back; a hub step on the card that is not met names a sleeping base.
func _watch(w: Node) -> void:
	if fmod(_t, 0.25) > get_process_delta_time():
		return
	var ob := w.get("objectives") as Objectives
	if ob == null:
		return
	if ob.step < _min_step:
		_fail("%s: card went back from step %d to %d (%s)" % [_pid(), _min_step, ob.step, _card(w)])
	_min_step = maxi(_min_step, ob.step)
	var d: Dictionary = ob.current()
	if str(d.get("key", "")) in ["hubs_woken", "hubs_seen"] and ob.value_of(d) < float(d.get("target", 0)):
		var site := ob.plan_site(int(str(d.get("id", "_0_0")).get_slice("_", 2)))
		if site > 0 and HubPlan.woken(site):
			_fail("%s: card asks for %s but its base %s is already awake" % [_pid(), str(d.get("id")), HubPlan.hub_name(_pid(), site)])


func _finish(w: Node) -> void:
	var ob := w.get("objectives") as Objectives
	var p := _pid()
	var open: Array[String] = []
	var last_hub := -1
	for i: int in ob.chain.size():
		var d: Dictionary = ob.chain[i]
		if str(d.get("key", "")) in ["hubs_woken", "hubs_seen"]:
			last_hub = i
			if ob.value_of(d) < float(d.get("target", 0)):
				open.append(str(d["id"]))
	print("[o141] %s %s end: bases %d/%d, step %d (last hub step %d), open hub steps %s, card %s" % [_phase_arg, p, HubPlan.restored_main(p), HubPlan.main_total(p),
		ob.step, last_hub, str(open), _card(w)])
	if _phase_arg == "load":
		if not open.is_empty():
			_fail("%s: hub steps %s open with every main base awake" % [p, str(open)])
		if ob.step < ob.chain.size() and str((ob.chain[ob.step] as Dictionary).get("key", "")) in ["hubs_woken", "hubs_seen"]:
			_fail("%s: card still on hub step %s with every main base awake" % [p, str(ob.chain[ob.step].get("id", ""))])


func _fail(msg: String) -> void:
	_fails += 1
	print("[o141] FAIL " + msg)


func _card(w: Node) -> String:
	var ob := w.get("objectives") as Objectives
	if ob == null:
		return "<no objectives>"
	var d: Dictionary = ob.current()
	if d.is_empty():
		return "<empty> step %d/%d" % [ob.step, ob.chain.size()]
	var pr: Array = ob.progress(false, d)
	return "step %d/%d %s '%s' value %s/%s progress '%s' dest '%s'" % [ob.step, ob.chain.size(), str(d.get("id", "?")), tr(str(d.get("text", ""))),
		str(ob.value_of(d)), str(d.get("target", "")), str(pr[1]) if pr.size() > 1 else "", ob.flight_destination(d)]
