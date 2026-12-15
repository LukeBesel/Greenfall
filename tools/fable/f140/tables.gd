extends SceneTree
## F140 tables: exact completion times of an 8-paint late set under each rule.
##   godot --headless --path . -s tools/fable/f140/tables.gd
## Tiles per find use the game's own late find curve (GlimHatFinds.chance(index, false)).

const Sets := preload("res://systems/fable/f140/paint_sets.gd")
const SETS := {
	"flat (8 equal)": [1, 1, 1, 1, 1, 1, 1, 1],
	"two tiers (5 common, 3 at 1/3)": [3, 3, 3, 3, 3, 1, 1, 1],
	"steep (4 common, 3 uncommon, 1 rare 1/12)": [12, 12, 12, 12, 4, 4, 4, 1],
}


func _initialize() -> void:
	for name: String in SETS:
		var w := PackedFloat32Array(SETS[name])
		print("\n[f140] set: %s" % name)
		print("[f140] rule | mean | median | p95 | p99 | done in 8 finds | rarest owned by find (median) | worst case")
		for row: Array in [[Sets.NAIVE, 0.0, 0], [Sets.EXCLUDE, 0.0, 0], [Sets.SOFT, 0.0, 0],
				[Sets.FLOOR, 0.25, 6], [Sets.FLOOR, 0.35, 4], [Sets.FLOOR, 0.5, 3], [Sets.FLOOR, 0.35, 2]]:
			var e: Dictionary = Sets.exact(w, row[0], row[1], row[2], 0.25, 2000)
			var d: PackedFloat64Array = e["done"]
			var label: String = row[0] if row[0] != Sets.FLOOR else "floor %.2f cap %d" % [row[1], row[2]]
			var worst := "none" if row[0] in [Sets.NAIVE, Sets.SOFT] else str(8 if row[0] == Sets.EXCLUDE else 8 * (int(row[2]) + 1))
			print("[f140] %s | %.1f | %d | %d | %d | %.1f%% | %d | %s" % [label, e["mean"], Sets.quantile(d, 0.5), Sets.quantile(d, 0.95), Sets.quantile(d, 0.99),
				d[8] * 100.0, Sets.quantile(e["rare_by"], 0.5, true), worst])
	# Tiles between finds under the game's late curve, by simulation.
	var finds_script: GDScript = load("res://systems/glim/glim_hat_finds.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 140
	var gaps: Array[int] = []
	for i: int in 4000:
		var idx := 0
		while true:
			idx += 1
			var c: float = finds_script.chance(idx, false)
			if c >= 1.0 or (c > 0.0 and rng.randf() < c):
				break
		gaps.append(idx)
	gaps.sort()
	var sum := 0
	for g: int in gaps:
		sum += g
	print("\n[f140] first-clean tiles between two late finds (game's hat curve, 4000 samples): mean %d, median %d, p95 %d, max %d" % [sum / gaps.size(), gaps[gaps.size() / 2], gaps[int(gaps.size() * 0.95)], gaps[-1]])
	quit(0)
