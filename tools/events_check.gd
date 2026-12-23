extends Node
## [events] Plays every world event to its end in a real slice (headless) and checks the outcome:
##   godot --headless --path . res://tools/events_check.tscn -- --fresh
## Prints PASS/FAIL per check and exits 1 on any failure.

var _fails: int = 0
var s: Node


func _check(name_: String, ok: bool, detail: String = "") -> void:
	print("[events-check] %s %s %s" % ["PASS" if ok else "FAIL", name_, detail])
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _ready() -> void:
	await get_tree().process_frame
	SaveManager.enabled = false
	s = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(s)
	await _frames(5)
	var ev: WorldEvents = s.events
	GameState.flags["seeds_unlocked"] = true
	GameState.flags["intro_done"] = true
	# --- Supply drop: clearing the junk around the crate opens it.
	var bolts0: float = GameState.get_currency("bolts").to_float()
	_check("supply_start", ev.start("supply_drop", true))
	ev.active["left"] = 999.0
	ev._supply_landed()
	for pid: int in ev.active["zone"]:
		if s.field.piece_alive[pid] == 1:
			s.collect_piece(pid)
	await _frames(3)
	_check("supply_opened", ev.active.is_empty(), "bolts %.0f -> %.0f" % [bolts0, GameState.get_currency("bolts").to_float()])
	_check("supply_paid", GameState.get_currency("bolts").to_float() > bolts0)
	# --- The 3x Salvage Surge is gone (owner, 8 Dec 2026): it cannot start, and a bale gets no
	# surge share; the streak still adds its bonus.
	_check("surge_gone", not ev.start("salvage_surge", true))
	ev.streak = Streak.new(WorldEvents.cfg()["streak"])
	ev._bale_vol = 0.0
	ev.on_patch_take(-1, 2.0)
	var info: Dictionary = ev.apply_bale_bonus({"value": BigNum.from_float(100.0)})
	_check("plain_bale_unchanged", absf((info["value"] as BigNum).to_float() - 100.0) < 0.01, str((info["value"] as BigNum).to_float()))
	ev.streak.add_scoop(65.0)  # tier 2
	var info2: Dictionary = ev.apply_bale_bonus({"value": BigNum.from_float(100.0)})
	_check("streak_bonus_on_bale", absf((info2["value"] as BigNum).to_float() - 106.0) < 0.01, str((info2["value"] as BigNum).to_float()))
	# --- Rain: clean ground greens faster while it rains (the player no longer plants or waters;
	# with planting by hand turned back on, dry plants get watered instead).
	var g: Garden = s.garden
	_check("rain_start", ev.start("rain_shower", true))
	if AutoGrow.on():
		await _frames(3)
		_check("rain_greens_faster", is_equal_approx(g.rain_mult, WorldEvents.RAIN_GROW), str(g.rain_mult))
	else:
		var slot: int = g.slot_species.find(-1)
		_check("rain_has_soil", slot >= 0, "%d slots" % g.slot_species.size())
		if slot >= 0:
			g.slot_species[slot] = 0
			g.slot_water[slot] = 0.0
			ev._tick_t = 2.0
			await _frames(3)
			_check("rain_waters", g.slot_water[slot] > 20.0, str(g.slot_water[slot]))
	ev.active["left"] = 0.0
	await _frames(2)
	_check("rain_ends", ev.active.is_empty())
	_check("rain_growth_back_to_normal", is_equal_approx(g.rain_mult, 1.0), str(g.rain_mult))
	# --- Robot hiccup: the robot freezes, E fixes it.
	var r: Robot = s.fleet.spawn("scoopie", 0, Vector3(3, 0.2, 3), 0.0, "Hic")
	await _frames(2)
	_check("hiccup_start", ev.start("robot_hiccup", true))
	var bot: Robot = ev.active["robot"]
	_check("hiccup_frozen", not bot.is_physics_processing())
	ev._fix_hiccup()
	_check("hiccup_fixed", bot.is_physics_processing() and ev.active.is_empty())
	r.queue_free()
	# --- Wildlife: a photo goes into the Collection.
	_check("wildlife_start", ev.start("wildlife_visit", true))
	var aid: String = str(ev.active["animal_id"])
	ev._photo()
	_check("wildlife_photo", Collection.has("photo_" + aid) and ev.active.is_empty(), aid)
	# --- Scheduler: with the gate met, a random event starts by itself.
	GameState.stats["hexes_cleaned"] = 10
	for e: Dictionary in WorldEvents.defs():  # [qafix] [pace] events wait for unlocks (has_baler, ...): open them all
		var fl: String = str((e.get("requires", {}) as Dictionary).get("flag", ""))
		if fl != "":
			GameState.flags[fl] = true
	# Nothing is planted in a fresh slice, crates no longer drop by themselves and no crew is hired:
	# a hex grown to level 4 meets the wildlife visit's gate.
	var hl: HexLevels = s.hex_levels
	hl.levels[0] = 4
	WorldEvents.persist_state()["next_in"] = 0.05
	await _frames(10)
	_check("scheduler_starts_event", not ev.active.is_empty(), str(ev.active.get("id", "")) if not ev.active.is_empty() else str(WorldEvents.eligible_ids(ev.context())))
	ev.cancel()
	hl.levels.erase(0)
	_check("next_delay_set", float(WorldEvents.persist_state()["next_in"]) >= 200.0)
	print("[events-check] %s (%d failures)" % ["OK" if _fails == 0 else "FAILED", _fails])
	get_tree().quit(1 if _fails > 0 else 0)
