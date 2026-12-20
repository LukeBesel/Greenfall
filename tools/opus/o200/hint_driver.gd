extends Node
## O200 probe driver, added to the tree after the game boots (see hint_probe.gd).
## After each touchdown: sets the local wallet and the shared Parts to 0 (an arrival with an empty
## wallet), then for --o200-idle game seconds, with no input (Lumi idle), samples once per game
## second what the player is shown: the HUD objective card (ObjectiveCard.read(): title, why line,
## hint line + cost chips), the step's price and whether it is affordable. Prints a line whenever
## the shown text changes, and one "enum" line per step of the planet's card chain with the wallet
## still empty (fixture: Objectives.step set, current() + situation_hint() read, step restored in
## the same frame). Then flies on.

var _route: Array[int] = []
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _idle_s := 180.0
var _planet := -2
var _last := ""
var _next_sample := 0.0
var _ready_t := -1.0
var _holds: Array = []
var _hold_i := -1
var _keep_step := 0
var _far_site := -1
var _far_s := 60.0
var _far_rich := false


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o200-route="):
			for s: String in a.trim_prefix("--o200-route=").split(","):
				_route.append(int(s))
		elif a.begins_with("--o200-far="):
			_far_s = float(a.trim_prefix("--o200-far="))
		elif a.begins_with("--o200-idle="):
			_idle_s = float(a.trim_prefix("--o200-idle="))


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _card(n: Node) -> ObjectiveCard:
	if n is ObjectiveCard:
		return n
	for c: Node in n.get_children():
		var r := _card(c)
		if r:
			return r
	return null


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			var loading: bool = (load("res://systems/build_budget.gd") as Script).get("current") != null
			if loading:
				_ready_t = -1.0
			elif w != null and _ready_t < 0.0:
				_ready_t = _t
			if w != null and not loading and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(get_tree().root.get_node("SaveManager").call("in_flight")):
				if _ready_t >= 0.0 and _t - _ready_t > 3.0 and Homeward.current_planet() != _planet:
					_planet = Homeward.current_planet()
					print("[o200] %s %s ready %.1f s after the launch call (loader done %.1f s)" % ["boot on" if _phase == "boot" else "touchdown", Homeward.planet_name(_planet), _t, _ready_t])
					_empty()
					_t = 0.0
					_next_sample = 0.0
					_last = ""
					_phase = "idle"
			if _t > 900.0:
				print("[o200] FAIL timed out waiting for a world (%s)" % _phase)
				get_tree().quit(1)
		"idle":
			if _t >= _next_sample:
				_next_sample += 1.0
				_sample(w)
			if _t > _idle_s:
				_enumerate(w)
				_phase = "hold"
				_hold_i = -1
				_t = 99.0
		"hold":
			# Fixture in the live world: each priced step held on the card for 4 s, Parts 0 then Parts
			# plenty (a money-only shortfall), wallet 0. The card's own _process renders it.
			var ob := w.get("objectives") as Objectives
			if _t >= 4.0:
				if _hold_i >= 0:
					var h: Array = _holds[_hold_i]
					var card := _card(w)
					print("[o200] hold %s step=%d parts=%s id=%s shown=%s situation='%s'/%s" % [Homeward.planet_name(_planet), int(h[0]), str(h[1]),
						str(ob.current().get("id", "")), JSON.stringify(card.read() if card and card.visible else ["<no card>"]), ob.situation, ob.situation_kind])
				_hold_i += 1
				if _hold_i >= _holds.size():
					ob.step = _keep_step
					_empty()
					_hop_to_next(w)
					return
				var h2: Array = _holds[_hold_i]
				ob.step = int(h2[0])
				GameState.currencies["cubes"] = BigNum.zero()
				GameState.currencies["parts"] = BigNum.from_float(float(h2[1]))
				EventBus.currency_changed.emit("parts", GameState.currencies["parts"])
				_t = 0.0
		"hop":
			var os_ := OrbitSites.of(w)
			if not os_.hop.flying and _t > 3.0 and (os_.purpose == null or os_.purpose.site == _far_site or _t > 120.0):
				print("[o200] at far base %s site=%d (purpose site %d) %.1f s after hop call" % [HubPlan.hub_name(PlanetSteps.planet(), _far_site), _far_site, os_.purpose.site if os_.purpose else -9, _t])
				_empty()
				_phase = "far"
				_t = 0.0
				_next_sample = 0.0
				_last = ""
		"far":
			if _t >= _next_sample:
				_next_sample += 1.0
				_sample(w)
			if _t > _far_s and not _far_rich:
				_far_rich = true
				print("[o200] far: Parts set to 100000 (money-only shortfall)")
				GameState.currencies["parts"] = BigNum.from_float(100000.0)
				EventBus.currency_changed.emit("parts", GameState.currencies["parts"])
			if _t > 2.0 * _far_s:
				_far_rich = false
				_fly(w)


func _fly(w: Node) -> void:
	if _leg >= _route.size():
		print("[o200] DONE")
		get_tree().quit(0)
		return
	var to := _route[_leg]
	_leg += 1
	var why := SystemMap.launch_blocker(w, to)
	print("[o200] launch %s -> %s blocker='%s'" % [Homeward.planet_name(_planet), Homeward.planet_name(to), why])
	HomewardDirector.launch_planet(w, to)
	_phase = "landing"
	_t = 0.0
	_ready_t = -1.0


func _empty() -> void:
	for id: String in ["cubes", "parts"]:
		print("[o200] wallet %s %s -> 0" % [id, GameState.get_currency(id).to_float()])
		GameState.currencies[id] = BigNum.zero()
		EventBus.currency_changed.emit(id, GameState.currencies[id])


func _sample(w: Node) -> void:
	var ob := w.get("objectives") as Objectives
	var card := _card(w)
	if ob == null:
		return
	var d: Dictionary = ob.current()
	var price: Dictionary = ob._step_price()
	var shown: Array = card.read() if card and card.visible else ["<no card>"]
	var key := "%s|%s|%s|%s" % [str(d.get("id", "")), "|".join(shown), ob.situation, str(GameState.can_afford_all(price) if not price.is_empty() else "-")]
	if key == _last:
		return
	_last = key
	print("[o200] %s t=%.0f step=%d id=%s price=%s afford=%s wallet=%.1f parts=%.1f robots=%d shown=%s situation='%s'/%s" % [
		Homeward.planet_name(_planet), _t, ob.step, str(d.get("id", "")), JSON.stringify(price),
		str(GameState.can_afford_all(price)) if not price.is_empty() else "-",
		GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float(),
		int(GameState.stats.get("robots_built", 0)), JSON.stringify(shown), ob.situation, ob.situation_kind])


func _enumerate(w: Node) -> void:
	var ob := w.get("objectives") as Objectives
	if ob == null:
		return
	_empty()
	var keep := ob.step
	_keep_step = keep
	_holds.clear()
	for s: int in ob.chain.size() + 1:
		ob.step = s
		var d: Dictionary = ob.current()
		var price: Dictionary = ob._price_for(d)
		var hint := ob.situation_hint(0.0)
		if not price.is_empty() and s < ob.chain.size():
			_holds.append([s, 0])
			_holds.append([s, 100000])
		print("[o200] enum %s step=%d/%d id=%s text=%s desc=%s price=%s afford=%s hint='%s'" % [
			Homeward.planet_name(_planet), s, ob.chain.size(), str(d.get("id", "")), JSON.stringify(str(d.get("text", ""))),
			JSON.stringify(str(d.get("desc", ""))) + " value=%s/%s" % [ob.value_of(d) if not d.is_empty() else -1.0, ob.target_of(d) if not d.is_empty() else -1.0], JSON.stringify(price),
			str(GameState.can_afford_all(price)) if not price.is_empty() else "-", hint])
	ob.step = keep
	ob.situation = ob.situation_hint(0.0)
	var card := _card(w)
	if card:
		card.set("_displayed_step", "")


func _hop_to_next(w: Node) -> void:
	var p := PlanetSteps.planet()
	_far_site = -1
	for e: Dictionary in HubPlan.entries(p):
		var site := int(e["site"])
		if not HubPlan.is_home(p, site) and HubPlan.is_main(p, site):
			_far_site = site
			break
	var os_ := OrbitSites.of(w)
	print("[o200] hop %s -> %s (site %d, woken %s)" % [p, HubPlan.hub_name(p, _far_site), _far_site, str(HubPlan.woken(_far_site))])
	os_.hop_to(_far_site)
	_phase = "hop"
	_t = 0.0
