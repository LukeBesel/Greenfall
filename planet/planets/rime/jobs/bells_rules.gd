extends RefCounted
## North Shaft's signal code (bells.gd), without the world: which strokes a round wants, how they fall
## into signs, and what can be read on the boards. A stroke is "L", "M" or "S": the large, middle or
## small bell. All of it comes from the job's step in planet.json:
##   signs [{id, name, code}], worn [ids rubbed off the board], tally [{loads, signs}],
##   rounds [{want: [ids], from_below, ..texts}]

const BELLS := "LMS"


static func code(step: Dictionary, id: String) -> String:
	for s: Dictionary in step["signs"]:
		if s["id"] == id:
			return s["code"]
	return ""


static func want(step: Dictionary, k: int) -> Array:
	return (step["rounds"] as Array)[k]["want"]


## The strokes of the signs one after another.
static func strokes(step: Dictionary, signs: Array) -> String:
	var out: String = ""
	for id: String in signs:
		out += code(step, id)
	return out


static func worn(step: Dictionary, id: String) -> bool:
	return id in (step["worn"] as Array)


## A round the men below ring first: nothing to read, only to repeat.
static func from_below(step: Dictionary, k: int) -> bool:
	return bool((step["rounds"] as Array)[k].get("from_below", false))


## The rows of the wall that tell a worn sign: every other sign in them can be read or was told by a row.
static func told_by(step: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var more: bool = true
	while more:
		more = false
		for r: int in (step["tally"] as Array).size():
			var open: Array = ((step["tally"] as Array)[r]["signs"] as Array).filter(func(id: String) -> bool: return worn(step, id) and not out.has(id))
			if open.size() == 1:
				out[open[0]] = r
				more = true
	return out


## Where stroke n of a signal stands on the slate: x in metres from the slate's middle, one gap wider
## between two signs. Also the middle of each sign: {"slots": [x..], "signs": [x..]}.
static func layout(step: Dictionary, signs: Array, pitch: float, gap: float) -> Dictionary:
	var slots: Array = []
	var mids: Array = []
	var x: float = 0.0
	for id: String in signs:
		var n: int = code(step, id).length()
		mids.append(x + (n - 1) * pitch * 0.5)
		for k: int in n:
			slots.append(x)
			x += pitch
		x += gap
	var half: float = (x - pitch - gap) * 0.5
	return {"slots": slots.map(func(v: float) -> float: return v - half), "signs": mids.map(func(v: float) -> float: return v - half)}
