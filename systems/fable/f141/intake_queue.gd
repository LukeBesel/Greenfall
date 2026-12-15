extends RefCounted
## F141 prototype. A bounded, powered intake queue for the Core Incinerator (automation/depot.gd
## today swallows and pays a bale the instant it touches the plate; there is no queue and no power).
##
## A bale is offered (a manual throw, or an automatic drop from a Haul Bug or the belt) and is
## either ACCEPTED into one of `capacity` places or REFUSED. A refused bale never enters the
## queue: it stays with whoever offered it (in Lumi's hands, on the fork, on the pad), so a full
## or unpowered incinerator cannot lose it. Accepted bales burn one at a time, `burn_ms` each,
## only while powered, and are paid when their burn completes, once.
##
## Time is whole milliseconds and mass is whole grams so the books close exactly. The price is
## quoted when the bale is accepted (value x the sale factor at that moment) and that quote is
## what is paid: an upgrade bought while a bale waits does not change what was promised.
##
## The whole queue is plain data (to_dict / from_dict), so it can live in the same save as the
## wallet. Paying is the caller's (`pay` gets the entry and must credit entry.quote): the tests
## credit the real wallet the way Depot._cash does.
##
## Not wired into the game. Integration points are listed in docs/fable/F141.md.

const MANUAL := "manual"
const AUTO := "auto"

var capacity: int = 4
var burn_ms: int = 300
var powered: bool = true
## "fifo" here; F144 adds the others (see systems/fable/f144/).
var discipline: String = "fifo"

var waiting: Array[Dictionary] = []
var burning: Dictionary = {}  # the entry in the chamber, with "left_ms"
var now_ms: int = 0
var peak: int = 0
var _seen: Dictionary = {}  # id -> "waiting" | "burning" | "paid" | "refused"
var ledger: Dictionary = {
	"offered_n": 0, "offered_g": 0, "accepted_n": 0, "accepted_g": 0, "refused_n": 0, "refused_g": 0,
	"paid_n": 0, "paid_g": 0, "quoted": 0.0, "paid": 0.0, "manual_paid_n": 0, "auto_paid_n": 0,
}


func occupancy() -> int:
	return waiting.size() + (0 if burning.is_empty() else 1)


func has_room() -> bool:
	return powered and occupancy() < capacity


## Offers one bale: {id, grams, value, source}. `factor` is the sale factor right now
## (Depot.sell_factor()). Returns true when accepted. An id is only ever accepted once: a bale
## that is offered again while it waits, burns, or after it was paid, is refused and counted
## as a repeat, not as new mass.
func offer(bale: Dictionary, factor: float = 1.0) -> bool:
	var id: String = str(bale["id"])
	var state: String = str(_seen.get(id, ""))
	if state == "waiting" or state == "burning" or state == "paid":
		ledger["repeat_n"] = int(ledger.get("repeat_n", 0)) + 1
		return false
	var grams: int = int(bale["grams"])
	if state == "":  # a bale refused before and offered again is the same mass, counted once
		ledger["offered_n"] += 1
		ledger["offered_g"] += grams
	if not has_room():
		if state == "":
			ledger["refused_n"] += 1
			ledger["refused_g"] += grams
			_seen[id] = "refused"
		ledger["refusals"] = int(ledger.get("refusals", 0)) + 1
		return false
	if state == "refused":
		ledger["refused_n"] -= 1
		ledger["refused_g"] -= grams
	var entry := {"id": id, "grams": grams, "value": float(bale["value"]), "source": str(bale.get("source", MANUAL)),
		"quote": float(bale["value"]) * factor, "at_ms": now_ms}
	_seen[id] = "waiting"
	ledger["accepted_n"] += 1
	ledger["accepted_g"] += grams
	ledger["quoted"] += float(entry["quote"])
	waiting.append(entry)
	peak = maxi(peak, occupancy())
	return true


## Several bales arriving in the same tick. The result does not depend on the order of the
## array: manual throws go first, then by id. Returns the ids that were refused.
func offer_many(bales: Array, factor: float = 1.0) -> Array[String]:
	var sorted: Array = bales.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var am: bool = str(a.get("source", MANUAL)) == MANUAL
		var bm: bool = str(b.get("source", MANUAL)) == MANUAL
		return str(a["id"]) < str(b["id"]) if am == bm else am)
	var refused: Array[String] = []
	for bale: Dictionary in sorted:
		if not offer(bale, factor):
			refused.append(str(bale["id"]))
	return refused


## Which waiting bale burns next. FIFO here.
func _next_index() -> int:
	return 0


## Advances `ms` of time. `pay` is called once for each bale whose burn completes.
func step(ms: int, pay: Callable) -> void:
	var left: int = ms
	while left > 0:
		if not powered:
			now_ms += left
			return
		if burning.is_empty():
			if waiting.is_empty():
				now_ms += left
				return
			burning = waiting.pop_at(_next_index())
			burning["left_ms"] = burn_ms
			_seen[burning["id"]] = "burning"
		var use: int = mini(left, int(burning["left_ms"]))
		burning["left_ms"] = int(burning["left_ms"]) - use
		now_ms += use
		left -= use
		if int(burning["left_ms"]) <= 0:
			_pay(pay)


func _pay(pay: Callable) -> void:
	var entry: Dictionary = burning
	burning = {}
	if str(_seen.get(entry["id"], "")) == "paid":
		return  # never twice
	_seen[entry["id"]] = "paid"
	entry["paid_ms"] = now_ms
	ledger["paid_n"] += 1
	ledger["paid_g"] += int(entry["grams"])
	ledger["paid"] += float(entry["quote"])
	ledger["manual_paid_n" if entry["source"] == MANUAL else "auto_paid_n"] += 1
	pay.call(entry)


func held_grams() -> int:
	var g: int = 0 if burning.is_empty() else int(burning["grams"])
	for e: Dictionary in waiting:
		g += int(e["grams"])
	return g


func held_quote() -> float:
	var q: float = 0.0 if burning.is_empty() else float(burning["quote"])
	for e: Dictionary in waiting:
		q += float(e["quote"])
	return q


## The books, as sentences that are wrong (empty = they close).
##   offered = accepted + refused;  accepted = held + paid  (grams and count, exactly)
##   quoted = held quotes + paid   (cubes, to rounding)
func faults() -> Array[String]:
	var f: Array[String] = []
	if int(ledger["offered_g"]) != int(ledger["accepted_g"]) + int(ledger["refused_g"]):
		f.append("offered %d g is not accepted %d + refused %d" % [ledger["offered_g"], ledger["accepted_g"], ledger["refused_g"]])
	if int(ledger["offered_n"]) != int(ledger["accepted_n"]) + int(ledger["refused_n"]):
		f.append("offered %d bales is not accepted %d + refused %d" % [ledger["offered_n"], ledger["accepted_n"], ledger["refused_n"]])
	if int(ledger["accepted_g"]) != held_grams() + int(ledger["paid_g"]):
		f.append("accepted %d g is not held %d + paid %d" % [ledger["accepted_g"], held_grams(), ledger["paid_g"]])
	if int(ledger["accepted_n"]) != occupancy() + int(ledger["paid_n"]):
		f.append("accepted %d bales is not held %d + paid %d" % [ledger["accepted_n"], occupancy(), ledger["paid_n"]])
	if absf(float(ledger["quoted"]) - held_quote() - float(ledger["paid"])) > 1e-6 * maxf(1.0, float(ledger["quoted"])):
		f.append("quoted %.6f is not held %.6f + paid %.6f" % [ledger["quoted"], held_quote(), ledger["paid"]])
	if occupancy() > capacity or peak > capacity:
		f.append("%d bales in a queue of %d" % [maxi(occupancy(), peak), capacity])
	return f


func to_dict() -> Dictionary:
	return {"v": 1, "capacity": capacity, "burn_ms": burn_ms, "powered": powered, "discipline": discipline, "now_ms": now_ms,
		"peak": peak, "waiting": waiting.duplicate(true), "burning": burning.duplicate(true), "seen": _seen.duplicate(), "ledger": ledger.duplicate()}


func from_dict(d: Dictionary) -> void:
	capacity = int(d.get("capacity", capacity))
	burn_ms = int(d.get("burn_ms", burn_ms))
	powered = bool(d.get("powered", true))
	discipline = str(d.get("discipline", "fifo"))
	now_ms = int(d.get("now_ms", 0))
	peak = int(d.get("peak", 0))
	waiting.clear()
	for e: Variant in d.get("waiting", []):
		waiting.append(_entry(e))
	burning = _entry(d.get("burning", {}))
	_seen = (d.get("seen", {}) as Dictionary).duplicate()
	for k: String in d.get("ledger", {}):
		var v: Variant = d["ledger"][k]
		ledger[k] = float(v) if k in ["quoted", "paid"] else int(v)


## JSON turns whole numbers into floats: put an entry's whole numbers back.
static func _entry(e: Variant) -> Dictionary:
	if not (e is Dictionary) or (e as Dictionary).is_empty():
		return {}
	var out: Dictionary = (e as Dictionary).duplicate()
	for k: String in ["grams", "at_ms", "left_ms", "paid_ms"]:
		if out.has(k):
			out[k] = int(out[k])
	return out
