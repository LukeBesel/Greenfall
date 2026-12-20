extends RefCounted
## Claude 2 C226-C230: experiments on top of restore_replay.gd (test support only).
## Every world is built, run and freed before the next: HexLevels reports through the one EventBus.

const H: Script = preload("res://systems/claude2/c226/restore_replay.gd")
const COMPARE: Array[String] = ["clean", "state", "level", "junk", "garden", "paid"]
## Junk left may differ by the grain of the pieces (a made cell holds 200 pieces, and a cell is
## remade from its fraction after a load): up to two pieces is reported as "junk~", more as "junk".
const JUNK_GRAIN: float = 0.0101

var max_junk_delta: float = 0.0

var host: Node
var runs: int = 0
var ops_run: int = 0


func _init(p_host: Node) -> void:
	host = p_host


## One world through one log. Returns its hashes, final text, violations and counters.
func run(ops: Array, eager: bool = false, p_seed: int = 1, check: bool = true, end_made: bool = false) -> Dictionary:
	var w: RefCounted = H.new()
	w.check_each = check
	w.build(host, eager, p_seed)
	w.run(ops)
	if end_made:
		for c: int in w.patch:
			w.field.materialize(c)
	var end := PackedStringArray()
	for v: String in w.check():
		if not v.begins_with("N"):
			end.append(v)
	var max_level: int = 0
	for c: int in w.patch:
		max_level = maxi(max_level, int(w.yard.hex_levels.levels.get(c, 0)))
	var jv := PackedFloat32Array()
	for c: int in w.patch:
		jv.append(w.cells.junk[c])
	var out: Dictionary = {"jv": jv, "stipend": float(GameState.stats.get("garden_stipend", 0.0)) + float(GameState.stats.get("wildlife_cubes", 0.0)), "comp": w.components(), "final": w.final_text(), "violations": w.violations.duplicate(), "notes": w.notes.duplicate(), "end": end,
		"log": w.log_hash(), "lines": w.lines.duplicate(), "units": w.units_baled, "left": w.junk_units_left(),
		"cleaned": w.field.cleaned_count, "first_events": w.first_events.duplicate(), "clean_events": w.clean_events.duplicate(),
		"max_level": max_level, "patch": w.patch.duplicate(), "cubes": str(GameState.currencies.get("cubes", "0")),
		"level_ups": float(GameState.stats.get("hex_level_ups", 0.0)), "sprouted": float(GameState.stats.get("plants_sprouted", 0.0))}
	w.dispose()
	runs += 1
	ops_run += ops.size()
	return out


func patch() -> PackedInt32Array:
	var w: RefCounted = H.new()
	w.build(host, false, 1)
	var p: PackedInt32Array = w.patch.duplicate()
	w.dispose()
	return p


func gen(n: int, p_seed: int, with_grow: bool = true) -> Array:
	var w: RefCounted = H.new()
	w.build(host, false, 1)
	var ops: Array = w.gen(n, p_seed, with_grow)
	w.dispose()
	return ops


static func junk_delta(a: Dictionary, b: Dictionary) -> float:
	var m: float = 0.0
	for i: int in (a["jv"] as PackedFloat32Array).size():
		m = maxf(m, absf(a["jv"][i] - b["jv"][i]))
	return m


func diff(a: Dictionary, b: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for k: String in COMPARE:
		if a["comp"][k] != b["comp"][k]:
			if k == "junk":
				var d: float = junk_delta(a, b)
				max_junk_delta = maxf(max_junk_delta, d)
				out.append("junk" if d > JUNK_GRAIN else "junk~")
			else:
				out.append(k)
	return out


static func with_split(ops: Array, k: int) -> Array:
	var out: Array = ops.duplicate()
	out.insert(k, H.op("split"))
	return out


## The log with a save and load before op k, for every k: which components differ from the unsplit run.
func split_sweep(ops: Array, p_seed: int = 1, eager: bool = false) -> Dictionary:
	var base: Dictionary = run(ops, eager, p_seed, false)
	var by_comp: Dictionary = {}
	var bad: Array = []
	for k: int in range(0, ops.size() + 1):
		var r: Dictionary = run(with_split(ops, k), eager, p_seed, false)
		var d: PackedStringArray = diff(base, r)
		if not d.is_empty():
			bad.append([k, d])
			for c: String in d:
				by_comp[c] = int(by_comp.get(c, 0)) + 1
	return {"points": ops.size() + 1, "diverged": bad.size(), "by_comp": by_comp, "bad": bad, "base": base}


## prefix + a + b against prefix + b + a.
func commute(prefix: Array, a: Dictionary, b: Dictionary, p_seed: int = 1, eager: bool = false) -> PackedStringArray:
	var ab: Dictionary = run(prefix + [a, b], eager, p_seed, false)
	var ba: Dictionary = run(prefix + [b, a], eager, p_seed, false)
	return diff(ab, ba)


## Delta debugging: a 1-minimal sub-log for which `pred` (Callable(Array) -> bool) still holds.
func ddmin(ops: Array, pred: Callable) -> Array:
	var cur: Array = ops.duplicate()
	var n: int = 2
	while cur.size() >= 2:
		var chunk: int = maxi(1, ceili(float(cur.size()) / float(n)))
		var reduced: bool = false
		var i: int = 0
		while i < cur.size():
			var cand: Array = cur.slice(0, i) + cur.slice(i + chunk)
			if not cand.is_empty() and bool(pred.call(cand)):
				cur = cand
				n = maxi(n - 1, 2)
				reduced = true
				break
			i += chunk
		if not reduced:
			if chunk == 1:
				break
			n = mini(n * 2, cur.size())
	return cur


func text(ops: Array, p: PackedInt32Array) -> String:
	var parts := PackedStringArray()
	for o: Dictionary in ops:
		parts.append(H.op_text(o, p))
	return " ".join(parts)


## Does the log break invariant `id` (at any op, or at the end)?
func breaks(ops: Array, id: String, eager: bool = false, p_seed: int = 1) -> bool:
	var r: Dictionary = run(ops, eager, p_seed, true)
	for v: String in r["violations"]:
		if v.get_slice("|", 1) == id:
			return true
	return false


## The stage ladder: Lumi clears one cell piece by piece, the crew a neighbour and the rest by
## catch-up, then the ground greens to its top level with rain on and off.
func ladder(p: PackedInt32Array, grow_ops: int = 100, dt: float = 10.0) -> Array:
	var ops: Array = []
	ops.append(H.op("crew_far", p[2], 31.0))
	for i: int in 230:
		ops.append(H.op("lumi_take", p[1]))
	ops.append(H.op("crew_far", p[2], 63.0))
	ops.append(H.op("catch_up", -1, 2000.0))
	for i: int in grow_ops:
		if i == 20:
			ops.append(H.op("rain", -1, 1.0))
		if i == 40:
			ops.append(H.op("rain", -1, 0.0))
		ops.append(H.op("grow", -1, dt))
	return ops
