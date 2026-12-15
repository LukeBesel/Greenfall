extends "res://systems/fable/f141/intake_queue.gd"
## F142 prototype. Power interruptions for the F141 intake queue, and what a restart may do.
##
## Derived rules (tests/test_fable_142.gd shows each one's counterexample):
##  1. A power cut PAUSES the burn. The bale in the chamber keeps the time it has burned
##     (`resume` = "keep"). "restart" (burn it again from the start) also pays once but costs
##     up to one burn per cut; anything that pays on entry or pays again on restart duplicates.
##  2. A bale is paid in ONE step: it leaves the queue and the wallet is credited with no save
##     possible in between. settled() is false inside that step; a save must wait for it.
##     A save taken inside the step either loses the payout or pays it twice, depending only on
##     which of the two writes came first.
##  3. Without power nothing is taken that cannot be given back: a throw is refused and stays in
##     Lumi's hands. What happens to an automatic drop is the `outage` policy:
##       "refuse"     the Haul Bug keeps its fork (crew income stops for the whole outage)
##       "hold"       accepted while there is room, burned when power returns (stops when full)
##       "cold_sale"  sold at once at `cold_factor`, the plain price without the incinerator's
##                    bonus: what the game pays today when a robot sells. Nobody waits.
##     "cold_sale" is the only one that strands neither Lumi nor the crew.

var resume: String = "keep"
var outage: String = "cold_sale"
## The sale factor without the incinerator's own bonus (set by the caller from the Depot).
var cold_factor: float = 1.0
var cold_pay: Callable
var cuts: int = 0
var _in_step: bool = false


func set_power(on: bool) -> void:
	if on == powered:
		return
	powered = on
	if not on:
		cuts += 1
	elif resume == "restart" and not burning.is_empty():
		burning["left_ms"] = burn_ms


## False while a bale is between leaving the queue and reaching the wallet.
func settled() -> bool:
	return not _in_step


func has_room() -> bool:
	if powered:
		return occupancy() < capacity
	return outage == "hold" and occupancy() < capacity


func offer(bale: Dictionary, factor: float = 1.0) -> bool:
	if powered or outage != "cold_sale" or str(bale.get("source", MANUAL)) != AUTO:
		if not powered and str(bale.get("source", MANUAL)) == MANUAL:
			return _refuse(bale)
		return super.offer(bale, factor)
	# Unpowered, automatic, cold sale: paid now at the plain price, never queued.
	var id: String = str(bale["id"])
	var state: String = str(_seen.get(id, ""))
	if state == "waiting" or state == "burning" or state == "paid":
		ledger["repeat_n"] = int(ledger.get("repeat_n", 0)) + 1
		return false
	var grams: int = int(bale["grams"])
	if state == "":
		ledger["offered_n"] += 1
		ledger["offered_g"] += grams
	else:
		ledger["refused_n"] -= 1
		ledger["refused_g"] -= grams
	var entry := {"id": id, "grams": grams, "value": float(bale["value"]), "source": AUTO, "quote": float(bale["value"]) * cold_factor,
		"at_ms": now_ms, "cold": true}
	ledger["accepted_n"] += 1
	ledger["accepted_g"] += grams
	ledger["quoted"] += float(entry["quote"])
	ledger["cold_n"] = int(ledger.get("cold_n", 0)) + 1
	burning_cold = entry
	_settle(entry, cold_pay)
	burning_cold = {}
	return true


var burning_cold: Dictionary = {}


func _refuse(bale: Dictionary) -> bool:
	var was: bool = powered
	var keep: String = outage
	outage = "refuse"
	powered = false
	var ok: bool = super.offer(bale, 0.0)
	outage = keep
	powered = was
	return ok


func _pay(pay: Callable) -> void:
	var entry: Dictionary = burning
	burning = {}
	_settle(entry, pay)


## The one step of rule 2.
func _settle(entry: Dictionary, pay: Callable) -> void:
	if str(_seen.get(entry["id"], "")) == "paid":
		return
	_in_step = true
	_seen[entry["id"]] = "paid"
	entry["paid_ms"] = now_ms
	ledger["paid_n"] += 1
	ledger["paid_g"] += int(entry["grams"])
	ledger["paid"] += float(entry["quote"])
	ledger["manual_paid_n" if entry["source"] == MANUAL else "auto_paid_n"] += 1
	pay.call(entry)
	_in_step = false


func to_dict() -> Dictionary:
	var d: Dictionary = super.to_dict()
	d.merge({"resume": resume, "outage": outage, "cold_factor": cold_factor, "cuts": cuts})
	return d


func from_dict(d: Dictionary) -> void:
	super.from_dict(d)
	resume = str(d.get("resume", "keep"))
	outage = str(d.get("outage", "cold_sale"))
	cold_factor = float(d.get("cold_factor", 1.0))
	cuts = int(d.get("cuts", 0))
	for k: String in ["cold_n", "refusals", "repeat_n"]:
		if ledger.has(k):
			ledger[k] = int(ledger[k])
