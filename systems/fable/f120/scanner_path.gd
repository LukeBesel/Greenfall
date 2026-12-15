extends RefCounted
## [f120] What the personal scanner upgrades (Detector Coil levels, Signal Finder) buy, at the
## game's own prices, measured by hunting buried parts on a real HexField with the detector's
## own rules (HexField.nearest_part inside Economy.stat("detector_range"), dig range and dig time
## from data/parts.json, RobotParts.value per rarity). Nothing is credited: the wallet, the save
## and the field's found flags are left as they were. docs/fable/F120.md has the tables.

const COIL: String = "detector_range"
const FINDER: String = "signal_finder"
const STEP_S: float = 0.1
const GLOBE_PITCH_M: float = 17.0  # GlobeSpec.HEX_M: the spacing of Verdance's hexes


## A field of buried parts at the globe's density: hexes GLOBE_PITCH_M apart, the real burying.
static func make_field(seed_v: int, rings: int = 14) -> HexField:
	var probe := HexField.new(2, 10.0, seed_v)
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	probe.generate(types, Vector2i(40, 50))
	var gap: float = INF
	for i: int in range(1, probe.hex_count()):
		gap = minf(gap, probe.hex_center(0).distance_to(probe.hex_center(i)))
	var f := HexField.new(rings, 10.0 * GLOBE_PITCH_M / gap, seed_v)
	f.generate(types, Vector2i(40, 50))
	f.bury_parts(Economy.parts)
	return f


static func range_at(level: int) -> float:
	return Economy.stat(COIL, {COIL: level})


## Cubes for Detector Coil levels 1..level, plus the Signal Finder if asked.
static func price_to(level: int, finder: bool = false) -> float:
	var total: float = 0.0
	for l: int in level:
		total += Economy.upgrade_cost(COIL, l).to_float()
	if finder:
		total += Economy.upgrade_cost(FINDER, 0).to_float()
	return total


## Lumi does nothing but follow the detector for `minutes`: walk at the nearest reading in
## range, dig it, go on; with no reading, walk straight and turn back at the field's edge.
## Returns Parts a minute and how the time went.
static func hunt(field: HexField, level: int, minutes: float, start_angle: float = 0.0) -> Dictionary:
	var found_before: PackedByteArray = field.part_found.duplicate()
	var det: Dictionary = Economy.parts.get("detector", {})
	var reach: float = range_at(level)
	var dig_m: float = float(det.get("dig_range", 1.4))
	var dig_s: float = float(det.get("dig_time", 1.3))
	var speed: float = Economy.stat("move_speed", {})
	var edge: float = 0.0
	for i: int in field.hex_count():
		edge = maxf(edge, Vector2(field.hex_center(i).x, field.hex_center(i).z).length())
	var pos := Vector3.ZERO
	var heading := Vector3(cos(start_angle), 0.0, sin(start_angle))
	var t: float = 0.0
	var blind_s: float = 0.0
	var dig_left: float = 0.0
	var digging: int = -1
	var parts: float = 0.0
	var dug: int = 0
	var by_rarity: Array = [0, 0, 0, 0, 0]
	while t < minutes * 60.0:
		t += STEP_S
		if digging >= 0:
			dig_left -= STEP_S
			if dig_left <= 0.0:
				field.part_found[digging] = 1
				parts += RobotParts.value(field.part_rarity[digging])
				by_rarity[field.part_rarity[digging]] += 1
				dug += 1
				digging = -1
			continue
		var target: int = field.nearest_part(pos, reach)
		if target < 0:
			blind_s += STEP_S
			pos += heading * speed * STEP_S
			if Vector2(pos.x, pos.z).length() > edge:
				heading = (-pos.normalized()).rotated(Vector3.UP, 0.6)
			continue
		var to: Vector3 = field.part_pos[target] - pos
		to.y = 0.0
		if to.length() <= dig_m:
			digging = target
			dig_left = dig_s
			continue
		heading = to.normalized()
		pos += heading * minf(speed * STEP_S, to.length())
	var left: int = 0
	for i: int in field.part_found.size():
		left += int(field.part_found[i] == 0)
	field.part_found = found_before
	# Parts by count at the mean payout: one Legendary (200) in a short run would otherwise
	# outweigh the range being measured. `parts_paid` is what this run's rarities really paid.
	return {"level": level, "range_m": reach, "parts_per_min": float(dug) / minutes * mean_part_value(), "parts_paid": parts, "dug": dug, "by_rarity": by_rarity,
		"blind_share": blind_s / (minutes * 60.0), "left_buried": left}


## What one buried part pays on average (rarity weights and payouts from data/parts.json).
static func mean_part_value() -> float:
	var total: float = 0.0
	var weight: float = 0.0
	for r: Dictionary in Economy.parts.get("rarities", []):
		total += float(r["weight"]) * float(r["parts"])
		weight += float(r["weight"])
	return total / maxf(weight, 1.0)


## Parts a minute the Signal Finder's event adds, from data/events.json as it stands: how often a
## rare signal comes up among the events open to a player with `open_ids`, and what it pays.
static func finder_parts_per_min(open_ids: Array) -> Dictionary:
	var sched: Dictionary = WorldEvents.sched()
	var every: Array = sched.get("every_s", [240, 480])
	var total_w: float = 0.0
	var mine: Dictionary = {}
	var mean_dur: float = 0.0
	for d: Dictionary in WorldEvents.defs():
		if str(d["id"]) in open_ids:
			total_w += float(d.get("weight", 1))
			if str(d["id"]) == "rare_part_signal":
				mine = d
	for d: Dictionary in WorldEvents.defs():
		if str(d["id"]) in open_ids:
			# An unanswered event runs its whole length; the signal is answered in about a minute.
			mean_dur += float(d.get("weight", 1)) / total_w * (60.0 if str(d["id"]) == "rare_part_signal" else float(d.get("duration_s", 120)))
	if mine.is_empty():
		return {"parts_per_min": 0.0, "minutes_between": INF}
	var rw: Dictionary = mine.get("reward", {})
	var flat: Array = rw.get("parts", [0, 0])
	var pr: Array = rw.get("part_rarity", [3, 4])
	var bonus: float = (float(flat[0]) + float(flat[1])) * 0.5 + 0.75 * RobotParts.value(int(pr[0])) + 0.25 * RobotParts.value(int(pr[1]))
	var cycle_s: float = (float(every[0]) + float(every[1])) * 0.5 + mean_dur
	var between_s: float = cycle_s * total_w / float(mine.get("weight", 1))
	return {"parts_per_min": bonus / (between_s / 60.0), "minutes_between": between_s / 60.0, "parts_each": bonus,
		"income_s_each": float(rw.get("income_s", 0.0))}


## Parts for the n-th robot of a type, the Bot Bay's own formula and rounding (Fleet.build_parts).
static func bot_parts(type_id: String, owned: int) -> float:
	var base: float = float(Economy.robots[type_id].get("parts", 30))
	return Currencies.price_units(base * pow(float(Economy.robot_cfg.get("parts_growth", 1.2)), owned))


## Levels that cost more than the one before and hunt no faster on any field given
## (`rates[seed][level]` Parts a minute; `slack` absorbs run-to-run noise).
static func dominated_levels(rates: Array, slack: float = 0.03) -> Array[int]:
	var out: Array[int] = []
	var top: int = (rates[0] as Array).size()
	for level: int in range(1, top):
		var better: bool = false
		for per_seed: Array in rates:
			var best_below: float = 0.0
			for l: int in level:
				best_below = maxf(best_below, float(per_seed[l]))
			if float(per_seed[level]) > best_below * (1.0 + slack):
				better = true
		if not better:
			out.append(level)
	return out
