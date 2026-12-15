extends Node
## Worker for compare.gd (loaded after the autoloads exist).

const Arena := preload("res://systems/fable/f007/yard_arena.gd")
const Demand := preload("res://systems/fable/f007/demand.gd")

const LAYOUTS := {
	"close yard": {"hubs": [100], "rings": 9, "dirt": {100: 8}},
	"far ring": {"hubs": [100], "rings": 12, "dirt": {100: 11}, "dirt_from": {100: 8}},
	"two yards, one with a pile": {"hubs": [100, 3000], "rings": 9, "dirt": {100: 2, 3000: 8}, "bales": {100: 60}},
}
const TOTAL_S := 5400.0
const EVERY_S := 120.0
const MAX_HIRES := 14
const STARTERS: Array = ["scoopie"]


static func policies() -> Dictionary:
	var allowed: Array[String] = ["scoopie", "haulbug"]
	var ratio := func(a: Arena, mix: Dictionary) -> String:
		var made := {}
		for u: Dictionary in a.crew.units:
			made[u.type] = int(made.get(u.type, 0)) + 1
		return BotFabricator.next_type(mix, made, allowed)
	# The game today: the mix, skipping a type with no reachable job (BotFabricator._mix_order).
	var gated := func(a: Arena, mix: Dictionary) -> String:
		var made := {}
		for u: Dictionary in a.crew.units:
			made[u.type] = int(made.get(u.type, 0)) + 1
		var choices := allowed.duplicate()
		var t := BotFabricator.next_type(mix, made, choices)
		while t != "" and not a.crew.can_employ(a.sites, t):
			choices.erase(t)
			t = BotFabricator.next_type(mix, made, choices)
		return t
	return {
		"fixed 2:1": ratio.bind({"scoopie": 2, "haulbug": 1}),
		"fixed 2:1 + work gate (game today)": gated.bind({"scoopie": 2, "haulbug": 1}),
		"fixed 3:1 + work gate": gated.bind({"scoopie": 3, "haulbug": 1}),
		"fixed 1:1 + work gate": gated.bind({"scoopie": 1, "haulbug": 1}),
		"demand estimator": func(a: Arena) -> String: return str(Demand.choose(a.crew, a.sites, allowed).type),
	}


func run_one(grid: SphereGrid, layout: Dictionary, policy: Callable, rng_seed: int = 7) -> Dictionary:
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState._income_log = []
	GameState.currencies = {"cubes": BigNum.from_float(0.0)}
	var a := Arena.new()
	var crew := a.build(grid, layout, rng_seed)
	add_child(crew)
	a.seed_bales(layout)
	var r := a.run(TOTAL_S, EVERY_S, MAX_HIRES, STARTERS, policy)
	crew.free()
	return r


const SEEDS := [7, 11, 23, 42, 77]


func report() -> void:
	var grid := Arena.new_grid()
	var keep := [GameState.flags, GameState.currencies, GameState.stats, GameState._income_log, GameState.upgrades]
	var all := policies()
	for name_: String in LAYOUTS:
		print("[f007] layout: %s  (%d s, a robot every %d s, up to %d hires, start %s, mean of %d seeds)" % [name_, TOTAL_S, EVERY_S, MAX_HIRES, STARTERS, SEEDS.size()])
		print("[f007]   %-36s %8s %8s %6s %6s %6s %5s %5s %7s %9s %10s  %s" % ["policy", "cashed", "avg", "done", "loose", "dirty", "S", "H", "spend", "idle r-s", "pile b-s", "order (first seed)"])
		for p: String in all:
			var sum := {}
			var order := ""
			var finished := 0
			var done_sum := 0.0
			for sd: int in SEEDS:
				var r := run_one(grid, LAYOUTS[name_], all[p], sd)
				if order == "":
					order = r.order
				if float(r.done_at) >= 0.0:
					finished += 1
					done_sum += float(r.done_at)
				for k: String in ["cashed", "avg_cashed", "loose", "dirty", "cleaners", "drivers", "spend", "idle_robot_s", "waiting_bale_s"]:
					sum[k] = float(sum.get(k, 0.0)) + float(r[k]) / float(SEEDS.size())
			print("[f007]   %-36s %8.1f %8.1f %4d/%d %6.0f %6.0f %5.1f %5.1f %7.0f %9.0f %10.0f  %s" % [p, sum.cashed, sum.avg_cashed, finished, SEEDS.size(),
				sum.loose, sum.dirty, sum.cleaners, sum.drivers, sum.spend, sum.idle_robot_s, sum.waiting_bale_s, order] + ("  finished at %.0f s" % (done_sum / float(finished)) if finished == SEEDS.size() else ""))
	GameState.flags = keep[0]
	GameState.currencies = keep[1]
	GameState.stats = keep[2]
	GameState._income_log = keep[3]
	GameState.upgrades = keep[4]
