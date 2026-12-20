extends AutoplayBot
## [X009] tools/autoplay.gd as shipped, plus the three things a player does at Bellford that the
## shipped bot has no code for (it never reads Bellford's crossing card):
##   1. "Repair the Wend Bridge" (card id wend_repair, Parts in hand): walk the guide's own leg to the
##      repair controls (Bellford.crossing_target bank "repair") and press E there (interact input);
##   2. "Clean the east bank" (wend_east): pick the nearest unclean east-bank block as the focus;
##   3. any walk whose target is on the other bank goes by the guide's bridge leg (Bellford.bank_leg),
##      as a player follows the beam over the deck (Lucas: walking round the Wend is allowed too).
## No state is written: all progress comes from input (move / scoop / E) and the shipped shopping.

var _x_card: String = ""
var _x_e_t: float = 0.0
var _x_marks: Dictionary = {}


func _x_mark(key: String, extra: String = "") -> void:
	if _x_marks.has(key):
		return
	_x_marks[key] = _now()
	print("[x009] %.1f min  %s  %s  hud=%.4f  cubes=%.0f parts=%d %s" % [_now() / 60.0, key, _planet_line(),
		Homeward.hud_fraction(false), GameState.get_currency("cubes").to_float(), int(GameState.get_currency("parts").to_float()), extra])


var _x_min: int = -1


func _x_minute() -> void:
	var m: int = int(_now() / 60.0)
	if m == _x_min:
		return
	_x_min = m
	var ob: Objectives = world.get("objectives") as Objectives
	var card: String = str(ob.current().get("id", "")) if ob else ""
	print("[x009-min] %d  hud=%.4f  card=%s  west=%.3f east=%.3f bridge=%s banks=%s cubes=%.0f parts=%.0f hop=%d task=%s" % [m, Homeward.hud_fraction(false), card,
		Bellford.share("west"), Bellford.share("east"), str(Bellford.bridge_fixed()), str(GameState.flags.get(Bellford.FLAG_BANKS, false)),
		GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float(), _hop_state, _task])
	if Homeward.hud_fraction(false) >= 0.15:
		_x_mark("hud_15pct")


func update(delta: float) -> void:
	super.update(delta)
	_x_minute()
	var p: Patch = world.patch
	if p == null or not Bellford.active():
		return
	var ob: Objectives = world.get("objectives") as Objectives
	var d: Dictionary = ob.current() if ob else {}
	var id: String = str(d.get("id", ""))
	if id != _x_card:
		_x_card = id
		print("[x009] %.1f min  card %s \"%s\"  have %s need %s  west %.3f east %.3f  hud=%.4f" % [_now() / 60.0, id, str(d.get("text", "")),
			str(d.get("have", "-")), str(d.get("need", "-")), Bellford.share("west"), Bellford.share("east"), Homeward.hud_fraction(false)])
	if Bellford.bridge_fixed():
		_x_mark("bridge_fixed")
	if bool(GameState.flags.get(Bellford.FLAG_BANKS, false)):
		_x_mark("banks_clean")
	if _hop_state != 0 or bool(world.get("launching")):
		return
	if id == "wend_repair" and not Bellford.bridge_fixed() and GameState.can_afford_all(Bellford.inst.cost()):
		_set_task("x_bridge")
		var spot: Vector3 = Bellford.repair_spot()
		var leg: Dictionary = Bellford.inst.crossing_target({"bank": "repair"}, p.global_position)
		var aim: Vector3 = leg.get("pos", spot)
		var left: float = OrbitUp.ground_dist(p.global_position, spot)
		_scoop = false
		if left > 1.0:
			_go_raw(p, aim if OrbitUp.ground_dist(p.global_position, aim) > 0.6 else spot, 0.5)
		else:
			_move = Vector3.ZERO
			if _now() - _x_e_t > 1.0:
				_x_e_t = _now()
				_interact = true
				print("[x009] %.1f min  E at the bridge controls (%.1f m)  prompt \"%s\"" % [_now() / 60.0, left, Bellford.inst.prompt(true)])


## The guide's bridge leg for any target on the other bank.
func _go(p: Patch, target: Vector3, stop_dist: float = 0.3) -> float:
	if Bellford.active() and Bellford.bridge_fixed() and (Bellford.on_east(p.global_position) != Bellford.on_east(target) or Bellford.deck_at(p.global_position)):
		var leg: Vector3 = Bellford.bank_leg(world, target)
		if leg.distance_to(target) > 0.5:
			_go_raw(p, leg, 0.6)
			return maxf(target.distance_to(p.global_position), stop_dist + 1.0)
	return super._go(p, target, stop_dist)


## East-bank card: the nearest unclean east block, as the card's outline asks.
func _pick_focus(p: Patch) -> int:
	if _x_card != "wend_east" or not Bellford.active():
		return super._pick_focus(p)
	var f: HexField = world.field
	if _focus_hex >= 0 and not f.is_clean(_focus_hex) and not _skip_hex.has(_focus_hex) and Bellford.inst.east_cells.has(_focus_hex):
		return _focus_hex
	var best: int = -1
	var best_s: float = INF
	for h: int in Bellford.inst.east_cells:
		if not _land(h) or f.is_clean(h) or _skip_hex.has(h) or f.locked.has(h):
			continue
		var s: float = f.hex_center(h).distance_to(p.global_position) - 25.0 * f.removed_fraction(h)
		if s < best_s:
			best_s = s
			best = h
	if best < 0:
		return super._pick_focus(p)
	_focus_hex = best
	return best
