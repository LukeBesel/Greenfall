extends RefCounted
## F095. One save and reload of the home walk, replayed on the real wallet with a robot payment
## and a manual sale landing at chosen offsets.
##
## The time line is in ticks of running game time (the closed game has none):
##   SNAP  the walk reads the card and the wallet (a)
##   WRITE the save is written (what Continue will load)
##   QUIT  the process leaves; a payment after WRITE and before QUIT is not in the save
##   then Continue: the wallet and stats come back from the save
##   UP    the world is up, the walk reads the wallet (cubes_loaded)
##   CMP   the card has faded in, the walk reads the card and the wallet (b)
## Payments go through GameState.add_crew_sale / add_currency, the save is the wallet and stats
## serialized as SaveManager does, the readings are GameState's. The caller restores GameState.
##
## `fault` makes the load itself wrong: "plus:N" / "minus:N" cubes that no payment explains
## (written straight into the wallet), "stale" leaves the card at its text from before the save.

const Money := preload("res://systems/fable/f095/reload_money.gd")
const SNAP := 4
const WRITE := 8
const QUIT := 10
const UP := 16
const CMP := 28
const LAST := 30


static func config(overrides: Dictionary = {}) -> Dictionary:
	var c := {"start": 200.0, "price": 900.0, "own": [0.0, "0 / 2"],
		"robot_at": -1, "robot": 0.0, "robot_hex": false, "sale_at": -1, "sale": 0.0, "fault": ""}
	c.merge(overrides, true)
	return c


## Runs the time line and returns the walk's observations plus the proposal's (see
## reload_money.gd), and `truth`: true when the load was honest.
static func run(overrides: Dictionary = {}) -> Dictionary:
	var c := config(overrides)
	GameState.currencies["cubes"] = BigNum.from_float(float(c["start"]))
	GameState.stats["cubes_earned_total"] = BigNum.from_float(float(c["start"]) + 1234.0).serialize()
	GameState.stats["hexes_cleaned"] = 7.0
	var o := {"price": float(c["price"]), "truth": str(c["fault"]) == ""}
	var file: Dictionary = {}
	var card_before: Array = []
	for t: int in LAST:
		if t == QUIT:
			# Continue: only what the save holds comes back.
			GameState.currencies["cubes"] = BigNum.from_serialized(file["cubes"])
			GameState.stats["cubes_earned_total"] = (file["earned"] as Array).duplicate()
			GameState.stats["hexes_cleaned"] = float(file["hexes"])
			var f: PackedStringArray = str(c["fault"]).split(":")
			if f[0] == "plus" or f[0] == "minus":
				var by: float = float(f[1]) * (1.0 if f[0] == "plus" else -1.0)
				var had: float = GameState.get_currency("cubes").to_float()
				GameState.currencies["cubes"] = BigNum.from_float(maxf(0.0, had + by))
				o["truth"] = GameState.get_currency("cubes").to_float() == had  # nothing to lose from an empty wallet
		if t == int(c["robot_at"]) and float(c["robot"]) > 0.0:
			GameState.add_crew_sale(BigNum.from_float(float(c["robot"])))
			if bool(c["robot_hex"]):
				GameState.stats["hexes_cleaned"] = float(GameState.stats["hexes_cleaned"]) + 1.0
		if t == int(c["sale_at"]) and float(c["sale"]) > 0.0:
			GameState.add_currency("cubes", BigNum.from_float(float(c["sale"])))
		var cubes: float = GameState.get_currency("cubes").to_float()
		if t == SNAP:
			o["a_cubes"] = cubes
			o["u_a"] = Money.unearned_now()
			o["own_a"] = c["own"]
			o["pa"] = Money.card_count(cubes, float(c["price"]), c["own"])
			card_before = o["pa"]
		elif t == WRITE:
			file = {"cubes": GameState.get_currency("cubes").serialize(), "earned": (GameState.stats["cubes_earned_total"] as Array).duplicate(),
				"hexes": float(GameState.stats["hexes_cleaned"])}
			o["cubes_file"] = cubes
			o["hexes_file"] = float(file["hexes"])
			o["u_file"] = Money.unearned(cubes, {"cubes_earned_total": file["earned"]})
		elif t == UP:
			o["cubes_loaded"] = cubes
			o["hexes_loaded"] = float(GameState.stats["hexes_cleaned"])
			o["u_loaded"] = Money.unearned_now()
		elif t == CMP:
			o["b_cubes"] = cubes
			o["u_b"] = Money.unearned_now()
			o["own_b"] = c["own"]
			var right: Array = Money.card_count(cubes, float(c["price"]), c["own"])
			o["pb"] = right
			if str(c["fault"]) == "stale":
				o["pb"] = card_before
				o["truth"] = str(card_before[1]) == str(right[1])  # a stale card that happens to be right is no fault
	return o


## Every offset of one robot payment (and optionally one manual sale) for each amount, start
## and fault. Returns the tallies of both rules and the first example of each kind of error.
static func sweep(amounts: Array, starts: Array, faults: Array, sale: float = 0.0) -> Dictionary:
	var out := {"runs": 0, "honest": 0, "faulty": 0,
		"walk_false_fail": 0, "walk_missed": 0, "state_false_fail": 0, "state_missed": 0,
		"first_false_fail": {}, "first_missed": {}, "false_fail_offsets": {}, "missed_by_fault": {}}
	var sale_offsets: Array = [-1] if sale <= 0.0 else range(SNAP - 1, CMP + 1, 3)
	for fault: String in faults:
		for start: float in starts:
			for amount: Array in amounts:
				for at: int in range(SNAP - 2, CMP + 2):
					for sale_at: int in sale_offsets:
						var cfg := {"start": start, "robot": float(amount[0]), "robot_hex": bool(amount[1]), "robot_at": at,
							"sale": sale, "sale_at": sale_at, "fault": fault}
						var o := run(cfg)
						var walk: Dictionary = Money.walk_rule(o)
						var state: Dictionary = Money.state_rule(o)
						out["runs"] += 1
						if bool(o["truth"]):
							out["honest"] += 1
							if not bool(walk["pass"]):
								out["walk_false_fail"] += 1
								out["false_fail_offsets"][at] = int(out["false_fail_offsets"].get(at, 0)) + 1
								if out["first_false_fail"].is_empty():
									out["first_false_fail"] = {"cfg": cfg, "seen": o}
							if not bool(state["pass"]):
								out["state_false_fail"] += 1
						else:
							out["faulty"] += 1
							if bool(walk["pass"]):
								out["walk_missed"] += 1
								out["missed_by_fault"][fault] = int(out["missed_by_fault"].get(fault, 0)) + 1
								if out["first_missed"].is_empty():
									out["first_missed"] = {"cfg": cfg, "seen": o, "why": walk["why"]}
							if bool(state["pass"]):
								out["state_missed"] += 1
	return out
