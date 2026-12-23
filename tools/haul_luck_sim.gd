extends SceneTree
## How long the first Haul Bug's card stays short of Parts, before and after the floor under bad luck
## (systems/haul_luck.gd), with the game's own dice, chances and values.
##   godot --headless --path . -s res://tools/haul_luck_sim.gd
## Shortfalls: what the card asked for in the opening walks of 23 Dec 2026 that came up short.
## Finds a minute: 0.15 in those walks on average (43 in 289 minutes); 0.3 for a player who scoops more.
## Steady Parts (scooped metal, plastic and glass, clean hexes): 2 to 5 a minute in the walks that waited.

const RUNS := 20000
const MISSING: Array[int] = [32, 29, 18, 16, 30, 4, 21, 40]
const STEADY: Array[float] = [2.0, 3.0, 4.0, 5.0]


func _init() -> void:
	_go.call_deferred()


func _go() -> void:
	var tool: GDScript = load("res://tools/haul_luck_run.gd")
	for finds_min: float in [0.15, 0.3]:
		for floor_on: bool in [false, true]:
			seed(4471)
			var waits: Array[float] = []
			var parts := 0.0
			for i: int in RUNS:
				var got: Vector2 = tool.call("wait", float(MISSING[i % MISSING.size()]), finds_min, STEADY[(i / MISSING.size()) % STEADY.size()], floor_on)
				waits.append(got.x)
				parts += got.y
			waits.sort()
			var sum: float = waits.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
			print("[haul-luck] %.2f finds a minute, floor %s: mean %.1f min, median %.1f, 9 in 10 under %.1f, longest %.1f, over 3 min %.1f%%, Parts found while short %.1f" % [
				finds_min, "on " if floor_on else "off", sum / RUNS, waits[RUNS / 2], waits[RUNS * 9 / 10], waits[-1],
				100.0 * waits.filter(func(w: float) -> bool: return w > 3.0).size() / RUNS, parts / RUNS])
	quit()
