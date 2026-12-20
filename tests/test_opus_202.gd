extends GutTest
## O201/O202: the crew and Lumi's final-piece race (O046 rig) under changing
## frame times. docs/opus/O201.md. tools/opus/o202/race_dt.gd.

const Race := preload("res://tools/opus/o202/race_dt.gd")

var _g: SphereGrid
var _t: SphereTerrain
var _world_state: Dictionary


func before_all() -> void:
	var gt: Array = Race.new_globe()
	_g = gt[0]
	_t = gt[1]


func before_each() -> void:
	_world_state = GameState.world.duplicate(true)


func after_each() -> void:
	GameState.world = _world_state


func _race(p: Dictionary) -> Dictionary:
	return Race.new(_g, _t, self).run(p)


func _row(tag: String, p: Dictionary, r: Dictionary) -> void:
	print("[o202] %s %s -> fin=%.2f lumi=%s ru=%.4f lu=%.4f cr=%.4f calls=%d frames=%d faults=%s" % [tag, JSON.stringify(p), r["finish_t"], r["by_lumi"], r["robot_units"], r["lumi_units"], r["crumbs"], r["calls"], r["frames"], r["faults"]])


## O202: one long frame (0.5-60 s) dropped at 8 points of a visible robot's
## work, with and without Lumi scooping the same block. Ownership and the
## junk ledger must hold exactly as at a steady 1/60 s.
func test_long_frame_keeps_single_ownership() -> void:
	var n := 0
	var bad := 0
	for s: int in [1, 2, 3]:
		var base := {"seed": s, "pre": 0.6, "dt": 1.0 / 60.0}
		var r0 := _race(base)
		_row("steady", base, r0)
		assert_eq(r0["faults"], [])
		var fin: float = float(r0["finish_t"])
		for len_s: float in [0.5, 2.0, 5.0, 15.0, 60.0]:
			for k: int in 8:
				for lumi: bool in [false, true]:
					var p := base.duplicate()
					p["spike"] = [fin * float(k) / 8.0, len_s]
					if lumi:
						p["lumi_at"] = maxf(0.0, fin * float(k) / 8.0 - 2.0)
					var r := _race(p)
					n += 1
					if not (r["faults"] as Array).is_empty():
						bad += 1
						_row("FAULT", p, r)
	print("[o202] spikes runs=%d faulty=%d" % [n, bad])
	assert_eq(bad, 0)


## O201: the same race at 30/60/144 Hz and at seeded jittered frame times.
## Same frame times twice give the same result (replay is deterministic);
## different cadences all conserve junk and finish within a bounded spread.
func test_cadence_replay_and_spread() -> void:
	var cad: Array = [{"dt": 1.0 / 30.0}, {"dt": 1.0 / 60.0}, {"dt": 1.0 / 144.0}, {"jitter": [1.0 / 144.0, 1.0 / 20.0], "frame_seed": 7}, {"jitter": [1.0 / 144.0, 1.0 / 20.0], "frame_seed": 8}]
	for s: int in [1, 2, 3, 4]:
		var fins: Array[float] = []
		var splits: Array[float] = []
		for c: Dictionary in cad:
			var p: Dictionary = c.duplicate()
			p["seed"] = s
			p["pre"] = 0.6
			p["lumi_at"] = 20.0
			var r := _race(p)
			_row("cadence", p, r)
			assert_eq(r["faults"], [], "seed %d %s" % [s, c])
			fins.append(float(r["finish_t"]))
			splits.append(float(r["robot_units"]))
			if c.has("jitter"):
				var again := _race(p)
				assert_eq(again["finish_t"], r["finish_t"], "replay with the same frame seed")
				assert_eq(again["robot_units"], r["robot_units"], "replay with the same frame seed")
		print("[o201] seed %d finish %s robot units %s" % [s, fins, splits])
		assert_lt(fins.max() - fins.min(), 3.0, "finish spread across cadences")
