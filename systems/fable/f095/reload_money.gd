extends RefCounted
## F095. Two ways to judge the money side of a save and reload in tools/walk_home.gd (_reload).
##
## walk_rule() is today's rule, copied line for line from _reload (tests/test_fable_095.gd fails
## if those lines change in the walk). It compares the card before the save with the card after
## the load and explains differences from four wallet readings: at the snapshot, in the save
## file, as the world comes up, and at the comparison. Robot income lands between those readings
## at times the walk does not control, so the same game can pass or fail by scheduling.
##
## state_rule() is the proposal. It reads one saved quantity at the same four moments:
##     unearned = cubes in the wallet - stats.cubes_earned_total
## Every payment the game makes (GameState._credit_currency, refunds aside) raises both by the
## same amount, whenever it lands, and nothing in the reload window spends cubes. So unearned is
## the same at all four moments whatever the robots earn, and any cube a save or load makes up
## or loses changes it. The card is then checked against the state it stands on (the price line
## its own wallet implies), not against the card from before the save.
##
## Nothing here is looser than the walk's rule: the 6% band on a price line and the "a hex was
## finished meanwhile" excuse are gone, and a made-up cube is refused from 0.01.

const TOLERANCE := 0.01


## What the wallet holds that no payment explains. Constant while cubes are only earned.
static func unearned(cubes: float, stats: Dictionary) -> float:
	return cubes - BigNum.from_serialized(stats.get("cubes_earned_total", [0.0, 0])).to_float()


static func unearned_now() -> float:
	return unearned(GameState.get_currency("cubes").to_float(), GameState.stats)


## From a save as SaveManager.read_dict returns it.
static func unearned_of_save(sv: Dictionary) -> float:
	var cubes: float = BigNum.from_serialized((sv.get("currencies", {}) as Dictionary).get("cubes", [0.0, 0])).to_float()
	return unearned(cubes, sv.get("stats", {}))


## The card's count while Lumi saves up for a step's price, and `own` (the step's own count)
## once the price is covered: what Objectives.progress() shows for a priced step.
static func card_count(cubes: float, price: float, own: Array) -> Array:
	if price > 0.0 and cubes < price:
		return [cubes / price, "%s / %s" % [Currencies.have_text(cubes), Settings.fmt(BigNum.from_float(price))]]
	return own


## Today's rule. `o`: a_cubes, cubes_file, cubes_loaded, b_cubes, price, hexes_file,
## hexes_loaded, pa, pb (each [fraction, text]). Returns {pass, why}.
static func walk_rule(o: Dictionary) -> Dictionary:
	var pa: Array = o["pa"]
	var pb: Array = o["pb"]
	var pc: float = float(o["price"])
	var cubes_loaded: float = float(o["cubes_loaded"])
	var cubes_file: float = float(o["cubes_file"])
	var kept_money: bool = absf(cubes_loaded - cubes_file) <= 1.0 or float(o["hexes_loaded"]) > float(o["hexes_file"])
	var earned: bool = pc > 0.0 and float(o["b_cubes"]) >= pc and float(o["a_cubes"]) < pc and kept_money
	var saving: bool = pc > 0.0 and absf(cubes_loaded - cubes_file) <= 1.0 and float(o["b_cubes"]) > cubes_loaded + 0.5 and float(o["b_cubes"]) < pc \
		and str(pb[1]) == "%s / %s" % [Currencies.have_text(float(o["b_cubes"])), Settings.fmt(BigNum.from_float(pc))]
	if earned:
		return {"pass": true, "why": "earned"}
	elif saving:
		return {"pass": true, "why": "saving"}
	elif absf(float(pa[0]) - float(pb[0])) > 0.06 or (float(pa[0]) < 0.0 and str(pa[1]) != str(pb[1])):
		return {"pass": false, "why": "count"}
	return {"pass": true, "why": "same"}


## The proposal. `o` as above plus u_a, u_file, u_loaded, u_b (unearned at the four moments) and
## own_a, own_b (the step's own count before and after). Returns {pass, faults[]}.
static func state_rule(o: Dictionary) -> Dictionary:
	var faults: Array[String] = []
	var u: float = float(o["u_a"])
	for key: String in ["u_file", "u_loaded", "u_b"]:
		if absf(float(o[key]) - u) > TOLERANCE:
			faults.append("%s: %.2f cubes no payment explains" % [key.trim_prefix("u_"), float(o[key]) - u])
	var want: Array = card_count(float(o["b_cubes"]), float(o["price"]), o["own_b"])
	var pb: Array = o["pb"]
	if str(pb[1]) != str(want[1]) or absf(float(pb[0]) - float(want[0])) > 1e-6:
		faults.append("card shows %s, its wallet says %s" % [str(pb[1]), str(want[1])])
	var own_a: Array = o["own_a"]
	var own_b: Array = o["own_b"]
	if absf(float(own_a[0]) - float(own_b[0])) > 0.06 or (float(own_a[0]) < 0.0 and str(own_a[1]) != str(own_b[1])):
		faults.append("the step's count %s became %s" % [str(own_a[1]), str(own_b[1])])
	return {"pass": faults.is_empty(), "faults": faults}
