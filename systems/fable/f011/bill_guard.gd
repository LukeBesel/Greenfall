extends RefCounted
## F011. What an optional purchase would leave the player short of for a
## story bill he can pay right now. BenchLists._first_hire_budget asks the
## same question for Lumi's own rows and for cubes only. This answers it
## for any bench row (Juno's, the base's, the machines') and for Parts as
## well, so one rule can serve a note, a confirm step or a lock.
##
## Pure reads of GameState. Nothing here changes a balance.


## {} when `bill` is empty, cannot be paid now (nothing to protect) or can
## still be paid after `price`. Otherwise {currency: units short}.
static func shortfall(bill: Dictionary, price: Dictionary) -> Dictionary:
	var need := Currencies.fold(bill)
	if need.is_empty() or not GameState.can_afford_all(need):
		return {}
	var cost := Currencies.fold(price)
	var out := {}
	for id: String in Currencies.IDS:
		var both := float(need.get(id, 0.0)) + float(cost.get(id, 0.0))
		if float(need.get(id, 0.0)) <= 0.0 or float(cost.get(id, 0.0)) <= 0.0:
			continue
		var short := Currencies.missing(id, both)
		if short > 0.0:
			out[id] = short
	return out


## True when buying `price` keeps `bill` payable (or there is no payable
## bill to keep).
static func keeps(bill: Dictionary, price: Dictionary) -> bool:
	return shortfall(bill, price).is_empty()


## The ids of the ready rows that would put `bill` out of reach, with what
## each would leave short: {row id: {currency: units}}.
static func risky_rows(bill: Dictionary, rows: Array) -> Dictionary:
	var out := {}
	for row: Dictionary in rows:
		if row.get("state", "") != "ready":
			continue
		var short := shortfall(bill, row.get("price", {}))
		if not short.is_empty():
			out[str(row.get("id", ""))] = short
	return out
