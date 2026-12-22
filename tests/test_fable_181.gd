extends GutTest
const Paths := preload("res://systems/fable/f181/hour_paths.gd")
var _loop: Paths

func after_each() -> void:
	if _loop:
		_loop.close()
		_loop = null
	await get_tree().process_frame

const BASE := {"dig": "never", "protect_bill": true, "save_for_story": 0.25, "limit_s": 7200.0, "marks_min": [30, 60, 90, 120]}
const NOVICE := {"reaction_ms": 600.0, "reaction_sigma": 0.5, "lapse": 0.2, "early": 0.15, "walk": 0.8, "shop_s": 12.0}

func _play(name: String, more: Dictionary, world_seed: int) -> Dictionary:
	if _loop:
		_loop.close()
		await get_tree().process_frame
	_loop = Paths.new()
	_loop.open(self, world_seed)
	await get_tree().process_frame
	var p: Dictionary = BASE.duplicate()
	p.merge(more, true)
	p["name"] = name
	p["seed"] = world_seed
	var r := _loop.run_hour(p)
	var st := {}
	for k: String in r["stage_t"]:
		st[k] = snappedf(float(r["stage_t"][k]) / 60.0, 0.1)
	var line := {"name": name, "seed": world_seed, "stage": r["stage"], "end_min": snappedf(float(r["end_s"]) / 60.0, 0.1), "stage_min": st, "marks": {}, "bad": r["bad_credits"].size(), "low": r["lowest"], "levels": r["levels"], "scans": r["scans"], "marked": r["marked_taken"], "finds": r["finds"], "spent": r["spent"]}
	for m: int in r["marks"]:
		var s: Dictionary = r["marks"][m]
		line["marks"][str(m)] = {"stage": s["stage"], "west": s["west"], "clean": s["clean"], "earned": roundi(s["earned"]), "cubes": roundi(s["cubes"]), "parts": roundi(s["parts"]), "robots": s["robots"], "lumi": roundi(s["lumi_spent"]), "crew": roundi(s["crew_spent"]), "scan": roundi(s["scan_spent"]), "pshort": roundi(s["parts_short_s"]), "cshort": roundi(s["cubes_short_s"])}
	print("[f181] ", JSON.stringify(line))
	return r

const SEEDS: Array[int] = [4471, 7, 90210, 11, 2024, 313]

func test_sweep() -> void:
	var part := OS.get_environment("F181_SWEEP")
	if part == "":
		pending("set F181_SWEEP")
		return
	for world_seed: int in SEEDS:
		for who: String in ["skilled", "novice"]:
			var base := NOVICE.duplicate() if who == "novice" else {}
			if part.begins_with("h"):
				var hands := float(part.substr(1))
				for until: float in [0.0, 6.5, 15.0, 20.0, 22.5, 25.0, 27.5, 30.0, 35.0, 40.0, 1e6]:
					var p := base.duplicate()
					p.merge({"lumi_until_s": until * 60.0, "crew_from_s": 0.0, "hands": hands}, true)
					await _play("%s|crew|hands %s|until %s" % [who, str(hands), str(until)], p, world_seed)
			if part == "scan":
				var kinds := {"none": {}, "scan1": {"scan_from_s": 0.0, "use_scan": true, "scan_max_tier": 1},
					"scan2": {"scan_from_s": 0.0, "use_scan": true, "scan_max_tier": 2},
					"scan2_auto": {"scan_from_s": 0.0, "use_scan": true, "scan_max_tier": 2, "auto_scan": true}}
				for context: String in ["story", "crew", "lumi30_crew"]:
					for kind: String in kinds:
						var p := base.duplicate()
						p.merge(kinds[kind], true)
						if context != "story":
							p["crew_from_s"] = 0.0
						if context == "lumi30_crew":
							p["lumi_until_s"] = 1800.0
						await _play("%s|%s|%s" % [who, context, kind], p, world_seed)
	assert_true(true)
