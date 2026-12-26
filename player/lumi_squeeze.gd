class_name LumiSqueeze
extends RefCounted
## Lumi's small act while he presses a bale: he shuts one eye, hunkers down and wiggles, gives
## two little pushes, the bale pops out behind him, and he sags with a long breath and a dreamy face.
## Only the pose and the face: the press keeps its own timing (Patch.CUBE_TIME), and he can walk and
## scoop through the relief. Patch calls hold() every tick until the bale is out, then release().
##
## He presses hundreds of bales, so the whole act only plays now and then; the ones between keep both
## faces and much less of the body. Reduced motion keeps the faces and drops the movement.

const QUIET := 0.4            ## how much of the body's act an ordinary press shows
const FULL_EVERY := 5         ## presses from one whole act to the next ...
const FULL_GAP_S := 40.0      ## ... and at least this long between them
const RELIEF_S := 1.25        ## from the bale leaving to his usual face
const EASE := 20.0            ## how fast the pose follows (1/s)
const SETTLE_S := 0.5         ## the ease runs out before the pose is dropped
const EJECT_AT := 0.68        ## share of the press when the bale leaves (Patch._handle_cubing)
const PUSHES: Array[Vector2] = [Vector2(0.3, 0.42), Vector2(0.52, 0.68)]  ## each push: start and peak

## His sounds (tools/sounds/lumi_squeeze.py): name, share of the press, seconds after the bale left.
const CUES: Array = [["lumi_push", 0.3, 0.0], ["lumi_heave", 0.5, 0.0], ["lumi_pop", 1.0, 0.0], ["lumi_phew", 1.0, 0.18]]

var strain: float = 0.0       ## 0..1, the face and the hunch
var relief: float = 0.0       ## 0..1, the dreamy face
var sigh: float = 0.0         ## 0..1, the small round mouth of the breath out
var full: bool = false
var now: Dictionary = {}      ## the pose to add this frame: pose(), eased, so nothing can jump

var _asked: float = 9.0       # s since the press last asked for the pose
var _t: float = 0.0           # share of the press
var _out: float = 9.0         # s since the bale left
var _amount: float = QUIET
var _count: int = 0
var _since_full: float = INF
var _wiggle: float = 0.0
var _cue: int = 0
var _busy: float = 0.0


## A new press. The first one is a whole act.
func begin() -> void:
	full = _since_full >= FULL_GAP_S and (_count == 0 or _count >= FULL_EVERY)
	if full:
		_count = 0
		_since_full = 0.0
	_count += 1
	_amount = 1.0 if full else QUIET
	_wiggle = 0.0
	_out = 9.0
	_cue = 0


## The next of his small sounds, once each, for Patch to play. Only the whole act has a voice.
func cue() -> String:
	if not full or _cue >= CUES.size():
		return ""
	var next: Array = CUES[_cue]
	if (_out > 8.0 and _t < float(next[1])) or _out < float(next[2]):
		return ""
	_cue += 1
	return next[0]


func hold(t: float) -> void:
	_t = t
	_asked = 0.0


func release() -> void:
	_asked = 9.0
	_out = 0.0


## 0..1..0 for each push, the second one harder.
static func push_at(t: float) -> float:
	var a := smoothstep(PUSHES[0].x, PUSHES[0].y, t) * (1.0 - smoothstep(PUSHES[0].y, PUSHES[1].x, t))
	return maxf(0.6 * a, smoothstep(PUSHES[1].x, PUSHES[1].y, t))


## `busy` 0..1: walking, scooping, hopping or carrying hides most of the body's part.
func tick(delta: float, busy: float) -> void:
	_asked += delta
	_out += delta
	_since_full += delta
	_wiggle += delta
	_busy = lerpf(_busy, clampf(busy, 0.0, 1.0), 1.0 - exp(-delta * 10.0))
	var pressing := _asked < 0.15
	strain = move_toward(strain, smoothstep(0.02, 0.2, _t) if pressing else 0.0, delta * 9.0)
	var content := smoothstep(0.06, 0.16, _out) * (1.0 - smoothstep(RELIEF_S - 0.22, RELIEF_S, _out))
	relief = move_toward(relief, 0.0 if pressing else content, delta * 9.0)
	sigh = relief * (1.0 - smoothstep(0.42, 0.62, _out))
	# A new press, a break or a change from the whole act to the small one may move the goal at once.
	var want := pose()
	var k := 1.0 - exp(-minf(delta, 0.05) * EASE)
	for part: String in want:
		now[part] = lerpf(float(now.get(part, 0.0)), want[part], k)


func active() -> bool:
	return strain > 0.0 or relief > 0.0 or _out < RELIEF_S + SETTLE_S or _asked < SETTLE_S


## What to add to the pose this frame: hunch (down, m), pitch (nose down is negative), sway (roll),
## twist (yaw of the hips), shove (forward, m), head pitch, arms (shoulder roll, out is positive).
func pose() -> Dictionary:
	var k := _amount * (1.0 - 0.8 * _busy)
	var s := strain * k
	var push := push_at(_t) * s
	# The wiggle is a slow shuffle from side to side that gets smaller as he bears down.
	var shuffle := sin(_wiggle * TAU * 2.6) * s * (1.0 - 0.75 * push)
	var tremble := sin(_wiggle * TAU * 11.0) * push
	# The bale is out: a small hop of surprise, then the air goes out of him and he comes back up.
	var pop := smoothstep(0.0, 0.12, _out) * (1.0 - smoothstep(0.12, 0.38, _out)) * k
	var sag := smoothstep(0.2, 0.5, _out) * (1.0 - smoothstep(0.8, RELIEF_S, _out)) * k
	return {
		"y": -0.02 * s - 0.03 * push + 0.04 * pop - 0.045 * sag,
		"pitch": -0.05 * s - 0.1 * push + 0.07 * pop,
		"roll": 0.075 * shuffle + 0.012 * tremble,
		"yaw": 0.1 * shuffle + 0.85 * sag,  # he turns to look back at it, which shows his face from behind
		"z": 0.02 * push - 0.05 * pop,
		"head_pitch": -0.05 * s + 0.09 * pop + 0.16 * sag,
		"head_roll": -0.05 * shuffle + 0.13 * sag,
		"head_yaw": 0.95 * sag,
		"arms": 0.1 * push + 0.14 * pop - 0.12 * sag,
		"squash": -0.05 * s - 0.08 * push + 0.06 * pop - 0.05 * sag,
	}
