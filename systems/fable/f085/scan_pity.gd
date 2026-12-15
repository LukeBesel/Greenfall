extends RefCounted
## [F085] A pity rule for unlucky runs of buried-part finds, derived from what the save
## already holds. Not wired into the game.
##
## What is saved today: the set of found parts by key (cell * 4 + slot, SphereField.to_dict)
## and the world seed. A part's rarity is a pure function of (seed, cell, slot)
## (SphereField._roll_parts), so the save already fixes two numbers:
##     n = how many parts were dug up        base = the Parts those parts paid
##
## The rule: the floor line is FLOOR x n x mean, where mean is the table's average Parts
## per part. The shortfall is how far the finds so far are under that line:
##     short(n, base) = max(0, floor(FLOOR x n x mean) - base)      (whole Parts)
## A dig of a part worth v pays v plus what the shortfall grew by:
##     bonus = max(0, short(n + 1, base + v) - short(n, base))
##
## Why this shape:
##   - No new saved value: n and base are read from the found set.
##   - Reloading cannot reroll it: nothing random is drawn, and the part itself is seeded.
##   - The player never ends under the floor line: total paid >= max(base, FLOOR x n x mean).
##   - An early windfall uses itself up first: while base is above the line, bonus is 0.
##   - A second visit pays nothing: a found key is not dug again and n does not move.
##   - A part never pays less than its own value (no bonus is taken back), so the order of
##     digs can matter. The hard ceiling, reached only by digging every below-floor part
##     before any better one: each part worth less than FLOOR x mean is topped up to it.
##     With the shipped table that is at most +5 Parts on a Rusty part and nothing on any other.
##   - It fades by itself: over many digs base / n tends to the mean, above the floor.

const PartLedger := preload("res://systems/fable/f082/part_ledger.gd")

## Share of the average find the player never falls under. Compared in tests/test_fable_085.gd.
const FLOOR: float = 0.5


static func mean_value(parts_def: Dictionary = Economy.parts) -> float:
	var wsum := 0.0
	var vsum := 0.0
	for r: Dictionary in parts_def.get("rarities", []):
		wsum += float(r["weight"])
		vsum += float(r["weight"]) * float(r.get("parts", 0.0))
	return vsum / maxf(wsum, 0.0001)


static func short(count: int, base: float, share: float = FLOOR) -> float:
	return maxf(0.0, floorf(share * count * mean_value()) - base)  # whole Parts only


## Extra Parts for digging up a part worth `value` after `count` finds that paid `base`.
static func bonus(count: int, base: float, value: float, share: float = FLOOR) -> float:
	return maxf(0.0, short(count + 1, base + value, share) - short(count, base, share))


## The most the bonus can ever add over a set of finds, whatever the order.
static func ceiling(values: Array, share: float = FLOOR) -> float:
	var line := ceilf(share * mean_value())  # one step of the whole-Part line
	var top := 0.0
	for v: float in values:
		top += maxf(0.0, line - v)
	return top


## The rarities of a cell's buried parts, drawn exactly as SphereField._roll_parts draws them,
## without making the cell (a saved found key can belong to a cell this session never made).
static func rarities_in(seed_value: int, cell: int, parts_def: Dictionary = Economy.parts) -> PackedInt32Array:
	var out := PackedInt32Array()
	var rar: Array = parts_def.get("rarities", [])
	var types: Array = parts_def.get("types", [])
	if rar.is_empty() or types.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, cell, 21])
	var chance: float = float(parts_def.get("chance_per_hex", 0.14))
	var n: int = int(floor(chance)) + (1 if rng.randf() < chance - floor(chance) else 0)
	var wsum: float = 0.0
	for r: Dictionary in rar:
		wsum += float(r["weight"])
	for k: int in mini(n, 4):
		rng.randf_range(-1, 1)
		rng.randf_range(-1, 1)
		var roll: float = rng.randf() * wsum
		var ri: int = 0
		for i: int in rar.size():
			roll -= float(rar[i]["weight"])
			if roll <= 0.0:
				ri = i
				break
		rng.randi()
		out.append(ri)
	return out


static func value_of_key(seed_value: int, key: int) -> float:
	var r := rarities_in(seed_value, key >> 2)
	var slot := key & 3
	return RobotParts.value(r[slot]) if slot < r.size() else 0.0


## [finds, Parts they paid] from the saved found set alone (the same Dictionary to_dict writes).
static func progress(saved: Dictionary) -> Array:
	var seed_value := int(saved.get("seed", 0))
	var count := 0
	var base := 0.0
	for key: int in Marshalls.base64_to_raw(str(saved.get("parts_found", ""))).to_int32_array():
		count += 1
		base += value_of_key(seed_value, key)
	return [count, base]


## The same from a live field (its saved keys plus this session's digs).
static func progress_of(field: SphereField) -> Array:
	return progress(field.to_dict())


## Digs up one part on a real field: the part's own Parts through the F082 claim (once),
## plus the bonus. Returns [value, bonus]; [0, 0] when it was found already.
static func claim(field: SphereField, key: int, share: float = FLOOR) -> Array:
	var before := progress_of(field)
	var value := PartLedger.claim(field, key)
	if value <= 0.0:
		return [0.0, 0.0]
	var extra := bonus(int(before[0]), float(before[1]), value, share)
	if extra > 0.0:
		GameState.add_currency("parts", BigNum.from_float(extra))
	return [value, extra]
