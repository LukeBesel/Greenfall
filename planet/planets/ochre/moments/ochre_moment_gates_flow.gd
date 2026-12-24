extends RefCounted
## The dry gardens' rules, without the scenery (ochre_moment_gates.gd shows them).
##
##   the spring -> gates 0, 1, 2 -> the upper gardens A, C, B        (steel flumes)
##   A -> gate 3 -> D, gate 4 -> F      C -> gate 5 -> F      B -> gate 6 -> F, gate 7 -> E   (stone ditches)
##
## The spring's water is shared evenly by the open gates at a fork. A steel flume brings its water to
## the end with half of the spring in it. A ditch drinks more: it takes all of it. A garden that is not
## full keeps what it gets; a full one hands everything on through its open gates.
## Gate states and full gardens are bit masks: bit i is gate i, or garden A..F.

const GATES: int = 8
const GARDENS: int = 6
const ALL_FULL: int = 63
const SPRING: int = -1
const FROM: Array[int] = [SPRING, SPRING, SPRING, 0, 0, 2, 1, 1]
const TO: Array[int] = [0, 2, 1, 3, 5, 5, 5, 4]
const NEED: Array[float] = [0.5, 0.5, 0.5, 1.0, 1.0, 1.0, 1.0, 1.0]
const START: int = 0b00000111  # the miners left the three upper gates open: too many
const FAR: int = 255

static var _steps := PackedByteArray()  # [full * 256 + gates]: presses left on a shortest way


## The share of the spring (0..1) that enters each gate's channel.
static func flow(gates: int, full: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(GATES)
	_share(out, gates, SPRING, 1.0)
	for garden: int in 3:
		if full & (1 << garden):
			var gets: float = 0.0
			for g: int in 3:
				if TO[g] == garden and arrives(g, out[g], full):
					gets += out[g]
			_share(out, gates, garden, gets)
	return out


static func _share(out: PackedFloat32Array, gates: int, from: int, water: float) -> void:
	var open: int = 0
	for g: int in GATES:
		if FROM[g] == from and gates & (1 << g):
			open += 1
	for g: int in GATES:
		if FROM[g] == from and gates & (1 << g):
			out[g] = water / open


## How far along its channel the water comes (1: into the garden). Once all six are green the
## ditches are wet through and the least water runs to the end.
static func reach(gate: int, water: float, full: int) -> float:
	if water <= 0.0:
		return 0.0
	return 1.0 if full == ALL_FULL else minf(water / NEED[gate], 1.0)


static func arrives(gate: int, water: float, full: int) -> bool:
	return reach(gate, water, full) > 0.999


## The gardens that fill now.
static func filling(gates: int, full: int) -> int:
	var water: PackedFloat32Array = flow(gates, full)
	var out: int = 0
	for g: int in GATES:
		if arrives(g, water[g], full):
			out |= 1 << TO[g]
	return out & ~full


## The gardens that are full when this has run for as long as it likes.
static func settle(gates: int, full: int) -> int:
	while true:
		var more: int = filling(gates, full)
		if more == 0:
			break
		full |= more
	return full


## Presses left until all six are full, waiting for the water after each. Slow the first time
## (about a second): make_steps() is run on a worker thread when the gardens are built.
static func steps_left(gates: int, full: int) -> int:
	if _steps.is_empty():
		make_steps()
	return _steps[settle(gates, full) * 256 + gates]


## The gate a shortest way moves next, -1 when no press is needed.
static func next_gate(gates: int, full: int) -> int:
	full = settle(gates, full)
	var left: int = steps_left(gates, full)
	if left > 0:
		for g: int in GATES:
			if steps_left(gates ^ (1 << g), full) == left - 1:
				return g
	return -1


static func is_ready() -> bool:
	return not _steps.is_empty()


## From more full gardens to fewer: a press either fills one (that row is known) or stays in its row.
static func make_steps() -> void:
	var rows := PackedByteArray()
	rows.resize((ALL_FULL + 1) * 256)
	rows.fill(FAR)
	for gates: int in 256:
		rows[ALL_FULL * 256 + gates] = 0
	for full: int in range(ALL_FULL - 1, -1, -1):
		var row: int = full * 256
		var rests := PackedInt32Array()
		for gates: int in 256:
			var then: int = settle(gates, full)
			if then == full:
				rests.append(gates)
			else:
				rows[row + gates] = rows[then * 256 + gates]
		var changed := true
		while changed:
			changed = false
			for gates: int in rests:
				var best: int = rows[row + gates]
				for g: int in GATES:
					best = mini(best, rows[row + (gates ^ (1 << g))] + 1)
				if best < rows[row + gates]:
					rows[row + gates] = best
					changed = true
	_steps = rows
