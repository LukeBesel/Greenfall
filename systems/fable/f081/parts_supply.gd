extends RefCounted
## [F081] How many Parts a player can have got by the time each early crew purchase comes up,
## read from a real SphereField: the salvage every first-cleaned hex pays (HexSalvage) and the
## buried robot parts only a search finds (SphereField._roll_parts, RobotParts.value). Hexes are
## taken nearest the yard first. Also the candidate scarcity remedies, as pure functions over
## that per-hex series, so they can be compared before anything in the game changes.
## Nothing here is wired into the game.

## The Bot Bay kit's Parts (what the player holds before the first hire).
const KIT_PARTS: float = 40.0

## Remedies. Each returns the extra Parts paid on hex i (0-based order of first cleans).
const NONE := "none"
## The first FRONT_HEXES first-cleaned hexes pay FRONT_EXTRA more each. Bounded by their product.
const FRONT := "front"
const FRONT_HEXES: int = 60
const FRONT_EXTRA: float = 1.0
## After DRY_AFTER first-cleaned hexes in a row without a buried find, each further dry hex pays
## DRY_EXTRA more, DRY_CAP Parts at most per dry spell. A find, or DRY_RESET more hexes, ends it.
const DRY := "dry"
const DRY_AFTER: int = 6
const DRY_EXTRA: float = 1.0
const DRY_CAP: float = 12.0
const DRY_RESET: int = 40
## Reference only (not bounded): every hex pays half as much again.
const FLAT := "flat"
const FLAT_EXTRA: float = 0.5


## Land cells of the start region, nearest the yard first.
static func order(field: SphereField, home: int, count: int) -> PackedInt32Array:
	var grid := field.grid
	var out := PackedInt32Array()
	var rings := 4
	while out.size() < count and rings < 80:
		out = PackedInt32Array()
		for c: int in grid.cells_around(home, rings):
			if c != home and field.cells.state[c] != 5:
				out.append(c)
		rings += 4
	var keyed: Array = []
	for c: int in out:
		keyed.append([grid.distance_m(home, c), c])
	keyed.sort()
	out = PackedInt32Array()
	for k: Array in keyed.slice(0, count):
		out.append(int(k[1]))
	return out


## Parts buried in one hex (the game's own roll), as the Parts each pays when dug up.
static func buried(field: SphereField, cell: int) -> Array[float]:
	if not field._cell_parts.has(cell):
		field._roll_parts(cell)
	var out: Array[float] = []
	for i: int in field.parts_in(cell):
		out.append(RobotParts.value(field.part_rarity[i]))
	return out


## Per hex in cleaning order: [salvage paid, Parts buried there].
static func series(field: SphereField, home: int, count: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var per := HexSalvage.per_hex()
	for c: int in order(field, home, count):
		var b := 0.0
		for v: float in buried(field, c):
			b += v
		out.append(Vector2(per, b))
	return out


## Extra Parts a remedy pays on each hex. `searching`: the player digs up what is buried
## (a find ends a dry spell); a passive crew never does.
static func extras(remedy: String, hexes: Array[Vector2], searching: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(hexes.size())
	var dry := 0
	var paid := 0.0
	for i: int in hexes.size():
		match remedy:
			FRONT:
				out[i] = FRONT_EXTRA if i < FRONT_HEXES else 0.0
			FLAT:
				out[i] = FLAT_EXTRA
			DRY:
				if (searching and hexes[i].y > 0.0) or dry >= DRY_AFTER + DRY_RESET:
					dry = 0
					paid = 0.0
				else:
					dry += 1
					if dry > DRY_AFTER and paid < DRY_CAP:
						out[i] = minf(DRY_EXTRA, DRY_CAP - paid)
						paid += out[i]
	return out


## Parts held after each hex, starting from the kit. Passive: salvage only. Searching: salvage
## plus a share of what is buried (1 = every buried part dug up).
static func curve(hexes: Array[Vector2], remedy: String, searching: bool, found_share: float = 1.0) -> PackedFloat32Array:
	var extra := extras(remedy, hexes, searching)
	var out := PackedFloat32Array()
	var have := KIT_PARTS
	for i: int in hexes.size():
		have += hexes[i].x + extra[i] + (hexes[i].y * found_share if searching else 0.0)
		out.append(have)
	return out


## The early crew bill in order, at the game's own prices and rounding: three hires fill the
## first yard (two Scoopies and a Haul Bug), the Workshop opens two more places, then a third
## Scoopie and a second Haul Bug. Returns [{what, parts, total}].
static func bill() -> Array[Dictionary]:
	var growth := float(Economy.robot_cfg.get("parts_growth", 1.2))
	var made := {}
	var out: Array[Dictionary] = []
	var total := 0.0
	for what: String in ["scoopie", "scoopie", "haulbug", "workshop", "scoopie", "haulbug"]:
		var p := 0.0
		if what == "workshop":
			for lv: Dictionary in Hub._hub_cfg().get("levels", []):
				if int(lv.get("level", 0)) == 2:
					p = Currencies.price_units(float(lv["cost"].get("parts", 0.0)))
		else:
			var n := int(made.get(what, 0))
			p = Currencies.price_units(float(Economy.robots[what].get("parts", 30)) * pow(growth, n))
			made[what] = n + 1
		total += p
		out.append({"what": "%s %d" % [what, int(made.get(what, 1))] if what != "workshop" else "Workshop (base level 2)", "parts": p, "total": total})
	return out


## First-cleaned hexes needed before the running bill is covered (-1: not within the series).
static func hexes_until(held: PackedFloat32Array, total: float) -> int:
	if KIT_PARTS >= total:
		return 0
	for i: int in held.size():
		if held[i] >= total:
			return i + 1
	return -1
