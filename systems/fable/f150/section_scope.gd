extends RefCounted
## [F150] A named area that lies partly inside Juno's signal. Domain code only: no camera, no
## drawing, no input, no save keys. Nothing uses it yet.
##
## The live card line reads the whole area ("WEST BANK 12 / 97") as soon as the tile looked at is
## in signal, while the map beside it draws only the tiles in signal. count() gives both numbers
## from one pass so a caller can choose, and crew() and pick() apply the one rule the live code
## already uses for dots on the map (a robot is shown when the tile it stands in is in signal) to
## the numbers and names that today do not ask.
##
## `covers` is any Callable(cell) -> bool; SphereCommand.in_signal is the one meant.

const WATER := 5


## One area. Tiles that are water or under a base do not count, as in Bellford._measure_bank.
## {n, ok: whole area; n_in, ok_in: the part in signal; n_out}
static func count(area: PackedInt32Array, cells: SphereCells, covers: Callable) -> Dictionary:
	var out := {"n": 0, "ok": 0, "n_in": 0, "ok_in": 0, "n_out": 0}
	for c: int in area:
		if cells.state[c] == WATER or (cells.flags[c] & SphereCells.F_HUB) != 0:
			continue
		out.n += 1
		var done: bool = not cells.is_dirty(c)
		if done:
			out.ok += 1
		if covers.call(c):
			out.n_in += 1
			if done:
				out.ok_in += 1
		else:
			out.n_out += 1
	return out


static func straddles(s: Dictionary) -> bool:
	return int(s.n_in) > 0 and int(s.n_out) > 0


## What a line may say. Whole area when all of it is in signal, the part in signal otherwise,
## nothing when none of it is. "partial" tells the caller to say so (a "+" or "in signal").
static func line(s: Dictionary) -> Dictionary:
	if int(s.n_in) <= 0:
		return {}
	return {"ok": int(s.ok_in), "n": int(s.n_in), "partial": int(s.n_out) > 0}


## The robots of one crew split by the tile they stand in. `where` is Callable(unit) -> cell.
## {shown: [unit...], hidden: int}: the hidden ones are a number only, never a list.
static func crew(units: Array, where: Callable, covers: Callable) -> Dictionary:
	var shown: Array = []
	var hidden := 0
	for u: Variant in units:
		if covers.call(int(where.call(u))):
			shown.append(u)
		else:
			hidden += 1
	return {"shown": shown, "hidden": hidden}


## The name a refusal may give for the robot that holds a tile: its own when it is shown, none
## when it is hidden (the caller then says "Already assigned." without a name).
static func holder_name(units: Array, holder: String, where: Callable, covers: Callable) -> String:
	for u: Variant in units:
		if str((u as Dictionary).get("name", "")) == holder:
			return holder if covers.call(int(where.call(u))) else ""
	return ""


## The nearest shown robot to a destination, or {} when none is shown or the destination itself
## is hidden. `dist` is Callable(unit) -> metres; ties go to the earlier unit, so order is stable.
static func pick(units: Array, dest: int, where: Callable, covers: Callable, dist: Callable, limit_m: float = INF) -> Dictionary:
	if not covers.call(dest):
		return {}
	var best: Dictionary = {}
	var best_d := limit_m
	for u: Variant in units:
		if not covers.call(int(where.call(u))):
			continue
		var d: float = dist.call(u)
		if d < best_d:
			best_d = d
			best = u
	return best
