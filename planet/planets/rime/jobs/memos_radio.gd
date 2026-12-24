extends RefCounted
## Relay Ridge's radio (memos.gd), only the rules: how strong a dish hears its buoy, how clear a memo is
## on the dial, and what its words look like before they are clear. No nodes, so tests can ask it.
## Signals (planet.json "signals") come in one after another; the two halves of the last memo come
## together, on two channels.

const NOISE := ".,:'-~ "
const COLUMNS: int = 28
const ROWS: int = 6


## Degrees between where a dish points and where it should: both [turn, tilt], turn 0 to 360, tilt from the
## horizon up.
static func off(aim: Array, want: Array) -> float:
	return rad_to_deg(_way(aim).angle_to(_way(want)))


static func _way(aim: Array) -> Vector3:
	var turn: float = deg_to_rad(float(aim[0]))
	var tilt: float = deg_to_rad(float(aim[1]))
	return Vector3(sin(turn) * cos(tilt), sin(tilt), cos(turn) * cos(tilt))


## The needle, 0 to 1: `wide` degrees off it begins to move, within `good` it stands at the top.
static func strength(degrees: float, good: float, wide: float) -> float:
	return clampf(1.0 - (degrees - good) / (wide - good), 0.0, 1.0)


## How clear a signal is, 0 to 1, with the dial `away` channels from it.
static func clarity(away: float, good: float, wide: float) -> float:
	return strength(absf(away), good, wide)


## The signals on the air now, given those heard: the next one, or both halves of a split memo.
static func on_air(signals: Array, heard: Array) -> Array[int]:
	var out: Array[int] = []
	for i: int in signals.size():
		if i in heard:
			continue
		if out.is_empty() or (_memo(signals, i) >= 0 and _memo(signals, i) == _memo(signals, out[0])):
			out.append(i)
	return out


static func _memo(signals: Array, i: int) -> int:
	return int((signals[i] as Dictionary).get("memo", -1))


## What has been heard, from a save: whole numbers are floats there. A memo the save counts as done was
## heard, and so was everything before it.
static func heard_in(saved: Array, signals: Array, done: Callable) -> Array[int]:
	var out: Array[int] = []
	var upto: int = -1
	for i: int in signals.size():
		if _memo(signals, i) >= 0 and bool(done.call(_memo(signals, i))):
			upto = i
	for i: int in signals.size():
		if i <= upto or saved.any(func(v: Variant) -> bool: return int(v) == i):
			out.append(i)
	return out


## The paragraph the little screen shows: the longest one.
static func excerpt(body: String) -> String:
	var best: String = ""
	for part: String in body.split("\n\n", false):
		if part.length() > best.length():
			best = part
	return best.replace("\n", " ")


## Broken into lines as it will stand when it is clear, so that no word jumps while the noise goes.
static func lines(text: String, rows: int = ROWS) -> PackedStringArray:
	var out: PackedStringArray = []
	var line: String = ""
	for word: String in text.split(" ", false):
		while word.length() > COLUMNS:  # languages without spaces
			if line != "":
				out.append(line)
				line = ""
			out.append(word.left(COLUMNS))
			word = word.substr(COLUMNS)
		if line != "" and line.length() + 1 + word.length() > COLUMNS:
			out.append(line)
			line = word
		else:
			line = word if line == "" else line + " " + word
	if line != "":
		out.append(line)
	return out.slice(0, rows)


## The line with only `clear` (0 to 1) of its letters; which ones come first never changes. The others are
## small marks that change with `tick`.
static func garble(line: String, clear: float, tick: int, seed_: int = 0) -> String:
	if clear >= 1.0:
		return line
	var out: String = ""
	for i: int in line.length():
		if clear > 0.0 and float(hash(Vector2i(i, seed_)) % 1000) / 1000.0 < clear * clear:
			out += line[i]
		else:
			out += NOISE[absi(hash(Vector3i(i, seed_, tick))) % NOISE.length()]
	return out
