extends "res://systems/fable/f181/west_bank.gd"
## F181. One hour of Verdance played along different spending paths on one
## wallet and one clock. The world, the crew, the prices and the payouts are
## the game's (see opening_loop.gd and west_bank.gd, copied unchanged from
## F011 and F012). This file adds three things:
##
## 1. A shopper who buys by family. "lumi": the hand upgrades whose effect
##    the loop carries (LUMI_ROWS). "scan": Juno's Hex Scanner and Auto-Scan.
##    "crew": Bot Bay robots and crew upgrades beyond the story's own.
##    A family can be switched off from a given minute (lumi_until_s) so the
##    question "from when is it better to stop buying Lumi upgrades" can be
##    asked by moving one number.
## 2. The scanner's Parts rule. While the story bill is short of Parts only,
##    a manual scan marks liftable metal in the scanned hexes with purple
##    diamonds (Objectives.parts_metal, GlimDirector.do_scan,
##    GlimScan.can_mark_metal). The loop's player takes marked metal first.
##    This is the scanner's BEST case: a player without it is assumed unable
##    to tell metal from other junk by eye.
## 3. A clock for how long the story bill waited on Parts alone and on cubes.
##
## Nothing is granted: every balance change still passes the F011 ledger.

## Hand upgrades the loop models: chest size, pieces per scoop, scoop rate,
## roll speed, bales per trip, bale value. Scoop Width, Scoop Reach, the
## Detector Coil and the Signal Finder change aiming and digging, which the
## loop does not simulate, so a shopper here never buys them.
const LUMI_ROWS: Array[String] = ["compartment_size", "multi_lock", "scoop_speed", "tread_speed", "carry_stack", "compactor_pressure"]
const SCAN_ROWS: Array[String] = ["glim_scan", "glim_auto"]
## Story jobs whose Parts bill lets a manual scan mark metal
## (Objectives.parts_scan_job), by this loop's stage names.
const SCAN_STAGES: Array[String] = ["haulbug", "base2", "west"]

var scans := 0
var idle_s := 0.0
var marked_taken := 0
var parts_short_s := 0.0
var cubes_short_s := 0.0
var spent := {"lumi": 0.0, "scan": 0.0, "crew": 0.0, "story": 0.0, "other": 0.0}

## State at fixed minutes of play, keyed by minute (policy "marks_min").
var marks: Dictionary = {}

var _marked: Dictionary = {}
var _scan_ok_t := 0.0
var _scan_hexes: Array[int] = []
var _scan_debt := 0.0


static func family(id: String) -> String:
	if id in LUMI_ROWS:
		return "lumi"
	if id in SCAN_ROWS:
		return "scan"
	if id.begins_with("build_") or id.begins_with("bot_") or id.begins_with("tier_"):
		return "crew"
	return "other"


func _wants(id: String) -> bool:
	match family(id):
		"lumi":
			return now() < float(_policy.get("lumi_until_s", 0.0)) and now() >= float(_policy.get("lumi_from_s", 0.0))
		"scan":
			if id == "glim_scan" and Glim.tier("scan") >= int(_policy.get("scan_max_tier", 99)):
				return false
			if id == "glim_auto" and not _policy.get("auto_scan", false):
				return false
			return now() >= float(_policy.get("scan_from_s", INF)) and now() < float(_policy.get("scan_until_s", INF))
		"crew":
			return _yard != null and now() >= float(_policy.get("crew_from_s", INF))
	return false


func _optional_rows() -> Array:
	var bill := _story_bill()
	var story_id := "build_" + str(bill.get("id", "")) if not bill.is_empty() else ""
	var rows: Array = []
	var shop: Array = BenchLists.upgrades(world)
	if _yard != null and BotBay.built():
		shop.append_array(BenchBots.rows(fleet, Callable()))
	for row: Dictionary in shop:
		var id := str(row["id"])
		if row.get("state", "") != "ready" or not row.has("act") or not (row["act"] is Callable) or id == story_id:
			continue
		if not _wants(id):
			continue
		if id in ["compartment_size", "baler"] and stage() in ["chest", "baler"]:
			continue  # the story purchase itself
		var price: Dictionary = row["price"]
		if _policy["protect_bill"] and not bill.is_empty() and not BillGuard.keeps(bill["cost"], price):
			continue
		var save := float(_policy.get("save_for_story", 0.0))
		if save > 0.0 and not bill.is_empty() and not GameState.can_afford_all(bill["cost"]):
			if float(price.get("cubes", 0.0)) > save * float(bill["cost"].get("cubes", 0.0)):
				continue
			if float(price.get("parts", 0.0)) > 0.0 and Currencies.missing("parts", float(bill["cost"].get("parts", 0.0))) > 0.0:
				continue
		rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["price"].get("cubes", 0.0)) < float(b["price"].get("cubes", 0.0)))
	return rows


func _spent(id: String, cost: Dictionary, story: bool) -> void:
	super(id, cost, story)
	var key := "story" if story else family(id)
	spent[key] = float(spent[key]) + float(cost.get("cubes", 0.0))


# --- the scanner's Parts rule ----------------------------------------------------

## Objectives.parts_metal on this loop's state: a scanner, a job that
## allows it, a bill Lumi can pay but for its Parts (the Base level 2 job
## marks while Parts are short at all), empty hands and room in the chest.
func marks_metal() -> bool:
	if not _policy.get("use_scan", false) or Glim.tier("scan") < 1 or not Glim.is_found():
		return false
	var at := stage()
	if not (at in SCAN_STAGES) or not _carried.is_empty() or not _left.is_empty():
		return false
	if not player.compartment.can_accept(player.capacity()):
		return false
	var bill := _story_bill()
	if bill.is_empty():
		return false
	var cost: Dictionary = bill["cost"]
	if Currencies.missing("parts", float(cost.get("parts", 0.0))) <= 0.0:
		return false
	return at == "base2" or Objectives.parts_only_short(cost)


func _metal_kind() -> int:
	var metal: Dictionary = world.hub.data.get("materials", {}).get("metal", {})
	if metal.get("id") != "parts" or float(metal.get("per_unit", 0.0)) <= 0.0:
		return -1
	return Economy.junk_ids.find("metal")


## One manual scan from where Lumi stands: GlimDirector.scan_hexes and
## GlimScan.remaining with its marker budget, liftable metal only.
func _scan(at: Vector3) -> void:
	var ring := int(Glim.value("scan", "ring", 0.0))
	_scan_hexes = GlimDirector.scan_hexes(field, at, ring)
	_marked.clear()
	var kind := _metal_kind()
	for pid: int in GlimScan.remaining(field, _scan_hexes, GlimScan.MAX_MARKERS):
		if field.piece_type[pid] == kind and Pace.can_lift(field, pid):
			_marked[pid] = true
	var wait := maxf(0.0, _scan_ok_t - now() - _scan_debt)
	_scan_debt += wait + float(_policy.get("scan_s", 1.5))
	_scan_ok_t = now() + _scan_debt + Glim.value("scan", "cooldown", 8.0)
	scans += 1
	GameState.inc_stat("glim_scans")


func _pick() -> int:
	var normal := super()
	if normal < 0 or not marks_metal():
		return normal
	var here := field.piece_hex[normal]
	if not (here in _scan_hexes):
		_scan(field.piece_pos[normal])
	var best := -1
	var best_d := INF
	for pid: int in _marked:
		if field.piece_alive[pid] == 0:
			continue
		var d := field.piece_pos[pid].distance_squared_to(_at)
		if d < best_d:
			best_d = d
			best = pid
	if best < 0:
		return normal
	marked_taken += 1
	return best


func _field_trip() -> bool:
	var ok := super()
	if _scan_debt > 0.0:
		var debt := _scan_debt
		_scan_debt = 0.0
		wait_s += debt
		_advance(debt)
	return ok


# --- the clocks --------------------------------------------------------------------

func _advance(seconds: float) -> void:
	var bill := _story_bill()
	if not bill.is_empty():
		var cost: Dictionary = bill["cost"]
		var parts := Currencies.missing("parts", float(cost.get("parts", 0.0))) > 0.0
		var cubes := Currencies.missing("cubes", float(cost.get("cubes", 0.0))) > 0.0
		if parts and not cubes:
			parts_short_s += seconds
		elif cubes:
			cubes_short_s += seconds
	super(seconds)
	for minute: int in _policy.get("marks_min", []):
		if not marks.has(minute) and now() >= 60.0 * float(minute):
			marks[minute] = snapshot()


func snapshot() -> Dictionary:
	return {"t": now(), "stage": stage(), "west": west_clean(), "clean": int(GameState.stats["hexes_cleaned"]),
		"earned": BigNum.from_serialized(GameState.stats["cubes_earned_total"]).to_float(),
		"cubes": _wallet("cubes"), "parts": _wallet("parts"), "robots": fleet.robot_total() if fleet else 0,
		"lumi_spent": float(spent["lumi"]), "crew_spent": float(spent["crew"]), "scan_spent": float(spent["scan"]),
		"parts_short_s": parts_short_s, "cubes_short_s": cubes_short_s}


## The opening, then the West Bank, for `limit_s` of play (no hex target).
func run_hour(p: Dictionary) -> Dictionary:
	var first := run(p)
	if first["hired"]:
		attach_bellford()
		_note("west bank")
		var guard := 0
		while stage() != "bridged" and now() < float(_policy["limit_s"]) and guard < 20000:
			guard += 1
			var before := now()
			if not _field_trip():
				_note("out of junk")
				break
			# A player who works by hand only part of the time: the rest
			# of each trip's length passes with the scoop down.
			var hands := clampf(float(_policy.get("hands", 1.0)), 0.05, 1.0)
			if hands < 1.0:
				var rest := (now() - before) * (1.0 / hands - 1.0)
				idle_s += rest
				_advance(rest)
			_yard_visit()
	var r := report()
	r["idle_s"] = idle_s
	r["scans"] = scans
	r["marked_taken"] = marked_taken
	r["parts_short_s"] = parts_short_s
	r["cubes_short_s"] = cubes_short_s
	r["spent"] = spent.duplicate()
	r["end_s"] = now()
	r["marks"] = marks.duplicate(true)
	r["levels"] = {}
	for id: String in LUMI_ROWS:
		r["levels"][id] = int(GameState.level_of(id))
	r["scan_tier"] = Glim.tier("scan")
	var parts_in := {}
	for source: String in ledger:
		if float(ledger[source]["parts"]) > 0.0:
			parts_in[source] = float(ledger[source]["parts"])
	r["parts_in"] = parts_in
	return r
