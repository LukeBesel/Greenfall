class_name LumiMoves
extends RefCounted
## Lumi's dance steps (player/lumi_dance.gd picks them, PatchModel shows them). Each step is a pure
## function of the beat: a whole number is a beat of the song, so whatever lands on it lands in time.
## pose(step, beat, length) gives all channels below; everything is an offset from standing still
## except the arms, which are whole poses (shoulder pitch, yaw, roll out, elbow; the left is mirrored).
## A new step: a function here, a line in pose(), its name in STEPS and in a style of
## data/lumi_dances.json. Studio: res://tools/hero/dance.tscn (its head says how).

enum { X, Y, Z, PITCH, YAW, ROLL, H_PITCH, H_YAW, H_ROLL, SQUASH, R0, R1, R2, R3, L0, L1, L2, L3, CLAW_R, CLAW_L, HAPPY, SHUT, EFFORT, N }

## step -> what he holds for it (player/lumi_props.gd; "" = nothing).
const STEPS := {
	"nod": "", "sway": "", "lighter": "", "drift": "",
	"shuffle": "", "shoulders": "", "snap": "", "glide": "",
	"shaker": "shakers", "tango": "", "twirl": "",
	"hops": "", "twist": "", "clap": "", "point": "", "sprinkler": "",
	"robot": "", "pistons": "", "scan": "",
	"conduct": "baton", "swell": "baton",
	"waltz": "partner", "dip": "partner",
	"strum": "guitar", "solo": "guitar", "windmill": "guitar", "kick": "guitar", "guitar_spin": "guitar",
	"sing": "mic",
}

# Arm poses, solved for where the claw should be (m, his own frame, right side).
const REST := Vector4(-0.15, 0.0, 0.38, -0.6)
const UP := Vector4(2.2, -0.33, 0.78, -0.35)
const WAVE := Vector4(2.25, -0.2, 0.55, -0.35)
const OUT := Vector4(0.48, -0.24, 1.31, -0.9)
const LOW := Vector4(0.08, -0.22, 0.89, -1.0)
const DISCO_UP := Vector4(2.04, -0.32, 0.75, -0.6)
const DISCO_DOWN := Vector4(0.69, 0.86, 0.03, -1.05)
const FRONT := Vector4(0.99, 0.48, -0.03, -0.98)
const HIP := Vector4(-0.42, 0.19, 0.34, -0.14)
const BOT_UP := Vector4(1.48, -0.27, 0.6, -0.3)
const BOT_DOWN := Vector4(-0.47, 0.12, 0.54, -0.99)
const BOT_FWD := Vector4(0.89, 0.19, 0.43, -0.99)
const STRUM_HI := Vector4(1.06, 0.67, 0.15, -0.97)
const STRUM_LO := Vector4(0.52, 0.65, 0.14, -1.06)
const NECK := Vector4(0.95, 0.21, 0.61, -0.73)
const NECK_IN := Vector4(0.9, 0.42, 0.3, -0.85)
const MIC := Vector4(1.42, 0.55, -0.1, -0.7)
const HOLD := Vector4(1.12, 0.42, 0.05, -1.04)
const WIDE := Vector4(1.5, -0.15, 0.75, -0.8)
const CLAP := Vector4(1.38, 0.64, -0.11, -1.05)
const SHAKE_HI := Vector4(1.63, 0.11, 0.24, -0.7)
const SHAKE_LO := Vector4(0.8, 0.18, 0.36, -0.87)


static func still() -> PackedFloat32Array:
	var p := PackedFloat32Array()
	p.resize(N)
	_arms(p, REST, REST)
	p[CLAW_R] = 0.2
	p[CLAW_L] = 0.2
	return p


static func pose(step: String, b: float, beats: float) -> PackedFloat32Array:
	var p := still()
	match step:
		"nod": _nod(p, b, beats)
		"sway": _sway(p, b)
		"lighter": _lighter(p, b)
		"drift": _drift(p, b, beats)
		"shuffle": _shuffle(p, b)
		"shoulders": _shoulders(p, b)
		"snap": _snap(p, b)
		"glide": _glide(p, b, beats)
		"shaker": _shaker(p, b)
		"tango": _tango(p, b)
		"twirl": _twirl(p, b, beats)
		"hops": _hops(p, b)
		"twist": _twist(p, b)
		"clap": _clap(p, b)
		"point": _point(p, b)
		"sprinkler": _sprinkler(p, b)
		"robot": _robot(p, b)
		"pistons": _pistons(p, b)
		"scan": _scan(p, b, beats)
		"conduct": _conduct(p, b)
		"swell": _swell(p, b, beats)
		"waltz": _waltz(p, b, beats)
		"dip": _dip(p, b, beats)
		"strum": _strum(p, b)
		"solo": _solo(p, b, beats)
		"windmill": _windmill(p, b)
		"kick": _kick(p, b)
		"guitar_spin": _guitar_spin(p, b, beats)
		"sing": _sing(p, b)
	return p


# --- Helpers --------------------------------------------------------------------------------------

## 1 on the beat, 0 halfway: a knee bend that lands in time.
static func bend(b: float) -> float:
	return 0.5 + 0.5 * cos(TAU * b)


## Height of a hop that leaves and lands on beats `every` apart, 0..1.
static func hop(b: float, every: float = 1.0) -> float:
	var u := fposmod(b / every, 1.0)
	return 4.0 * u * (1.0 - u)


## Just landed: a short squash right after the beat.
static func thud(b: float, every: float = 1.0) -> float:
	var u := fposmod(b / every, 1.0) * every
	return exp(-u * 7.0) * smoothstep(0.0, 0.05, u + 0.03)


## -1..1..-1, resting at both ends and changing sides just before the beat.
static func sides(b: float, every: float = 2.0) -> float:
	return clampf(1.7 * cos(TAU * b / every), -1.0, 1.0)


## 0 up to beat `at`, then quickly 1, arriving on the beat.
static func snap_to(b: float, at: float, lead: float = 0.22) -> float:
	return smoothstep(at - lead, at, b)


## A whole turn between two beats, as an angle that is the same before and after.
static func turn(b: float, from: float, to: float) -> float:
	return fposmod(TAU * smoothstep(from, to, b), TAU)


static func _arms(p: PackedFloat32Array, r: Vector4, l: Vector4) -> void:
	for i: int in 4:
		p[R0 + i] = r[i]
		p[L0 + i] = l[i]


static func _bounce(p: PackedFloat32Array, b: float, depth: float) -> void:
	var d := bend(b)
	p[Y] += -depth * d
	p[SQUASH] += -depth * 1.6 * d
	p[H_PITCH] += -depth * 3.0 * bend(b - 0.08)


# --- Slow and dreamy --------------------------------------------------------------------------------

## He has just noticed the music: his head goes first, then the rest of him a little.
static func _nod(p: PackedFloat32Array, b: float, beats: float) -> void:
	var into := smoothstep(0.0, beats * 0.7, b)
	p[H_PITCH] = -0.13 * bend(b - 0.06)
	p[H_ROLL] = 0.07 * sin(TAU * b / 4.0) * into
	p[Y] = -0.016 * bend(b) * into
	p[ROLL] = 0.03 * sin(TAU * b / 4.0) * into
	_arms(p, REST, REST.lerp(HIP, into * (0.4 + 0.4 * bend(b))))
	p[HAPPY] = into


static func _sway(p: PackedFloat32Array, b: float) -> void:
	var s := sin(TAU * b / 4.0)
	var late := sin(TAU * (b - 0.35) / 4.0)
	p[X] = 0.09 * s
	p[Y] = 0.018 * absf(s) - 0.01
	p[ROLL] = -0.1 * s
	p[YAW] = 0.12 * late
	p[H_ROLL] = -0.13 * late
	p[H_PITCH] = 0.05
	_arms(p, REST.lerp(LOW, 0.5 + 0.5 * late), REST.lerp(LOW, 0.5 - 0.5 * late))
	p[SHUT] = 1.0


## Both arms up, waving slowly from side to side like the back rows of a concert.
static func _lighter(p: PackedFloat32Array, b: float) -> void:
	var s := sin(TAU * b / 4.0)
	var late := sin(TAU * (b - 0.4) / 4.0)
	p[X] = 0.07 * s
	p[Y] = 0.02 + 0.015 * absf(s)
	p[ROLL] = -0.12 * s
	p[H_ROLL] = -0.1 * late
	p[H_PITCH] = 0.12
	_arms(p, WAVE + Vector4(0, 0, 0.26 * late, 0), WAVE + Vector4(0, 0, -0.26 * late, 0))
	p[CLAW_R] = 0.7
	p[CLAW_L] = 0.7
	p[SHUT] = 1.0


## One slow turn on his hover, arms spread, off with the clouds.
static func _drift(p: PackedFloat32Array, b: float, beats: float) -> void:
	var up := smoothstep(0.5, 2.5, b) * (1.0 - smoothstep(beats - 2.0, beats - 0.3, b))
	p[YAW] = turn(b, 1.0, beats - 0.6)
	p[Y] = 0.07 * up + 0.012 * sin(TAU * b / 4.0)
	p[ROLL] = 0.08 * up
	p[H_PITCH] = 0.14 * up
	p[H_ROLL] = 0.08 * up
	var wave := 0.12 * sin(TAU * b / 4.0)
	_arms(p, REST.lerp(OUT + Vector4(0, 0, wave, 0), up), REST.lerp(OUT + Vector4(0, 0, -wave, 0), up))
	p[CLAW_R] = 0.2 + 0.4 * up
	p[CLAW_L] = p[CLAW_R]
	p[SHUT] = 1.0


# --- Relaxed groove ---------------------------------------------------------------------------------

## Side to side, an elbow leading, with a dip on every beat.
static func _shuffle(p: PackedFloat32Array, b: float) -> void:
	var s := sides(b, 4.0)
	_bounce(p, b, 0.03)
	p[X] = 0.12 * s
	p[ROLL] = -0.08 * s
	p[YAW] = -0.16 * s
	p[H_YAW] = 0.14 * s
	p[H_ROLL] = 0.06 * s
	var k := bend(b * 0.5)
	_arms(p, HIP.lerp(FRONT, k * 0.8), HIP.lerp(FRONT, (1.0 - k) * 0.8))
	p[HAPPY] = 1.0


static func _shoulders(p: PackedFloat32Array, b: float) -> void:
	var s := sin(TAU * b)
	_bounce(p, b, 0.02)
	p[ROLL] = 0.075 * s
	p[YAW] = 0.13 * sin(TAU * b / 2.0)
	p[H_ROLL] = -0.09 * s
	p[H_PITCH] += 0.04
	_arms(p, HIP + Vector4(0.1 * s, 0, 0.12 + 0.12 * s, 0), HIP + Vector4(-0.1 * s, 0, 0.12 - 0.12 * s, 0))
	p[SHUT] = 1.0


## Claws snap on two and four.
static func _snap(p: PackedFloat32Array, b: float) -> void:
	var u := fposmod(b, 2.0)
	var hit := snap_to(u, 1.0) * (1.0 - smoothstep(1.35, 1.9, u))
	var s := 1.0 if fposmod(b, 4.0) < 2.0 else -1.0  # changes over while hit is 0
	_bounce(p, b, 0.02)
	p[ROLL] = -0.07 * s * hit
	p[X] = 0.06 * s * hit
	p[H_YAW] = -0.28 * s * hit
	p[H_ROLL] = 0.08 * s * hit
	_arms(p, SHAKE_LO.lerp(SHAKE_HI + Vector4(0, -0.1, 0.35, 0), hit), SHAKE_LO.lerp(SHAKE_HI + Vector4(0, -0.1, 0.35, 0), hit))
	var open := 0.95 * smoothstep(0.1, 0.8, u) * (1.0 - smoothstep(0.93, 1.0, u))
	p[CLAW_R] = open
	p[CLAW_L] = open
	p[HAPPY] = 1.0


## The moonwalk. He hovers, so it costs him nothing and he is far too pleased with it.
static func _glide(p: PackedFloat32Array, b: float, beats: float) -> void:
	var half := beats * 0.5
	var back := b >= half
	var u := fposmod(b, half) / half
	var way := -1.0 if back else 1.0
	var side := smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.84, 1.0, u))
	p[X] = way * lerpf(-0.15, 0.15, smoothstep(0.05, 0.95, u))  # backwards, the way he is not facing
	p[YAW] = way * 1.25 * side
	p[PITCH] = -0.1 * side
	p[H_PITCH] = -0.12 * side - 0.08 * bend(b)
	p[Y] = -0.02 * bend(b)
	var k := sin(PI * b) * side
	_arms(p, HIP + Vector4(0.55 * k, 0, 0, 0), HIP + Vector4(-0.55 * k, 0, 0, 0))
	p[HAPPY] = 1.0


# --- Warm evenings ----------------------------------------------------------------------------------

## A rusty can in each claw, shaken in eighths, and hips.
static func _shaker(p: PackedFloat32Array, b: float) -> void:
	var s := sin(PI * b)
	_bounce(p, b, 0.02)
	p[ROLL] = 0.1 * s
	p[YAW] = -0.22 * s
	p[H_ROLL] = -0.12 * s
	p[H_YAW] = 0.18 * s
	p[X] = 0.05 * s
	var k := 0.5 + 0.5 * cos(TAU * b * 2.0)
	var j := 0.5 - 0.5 * cos(TAU * b * 2.0)
	var v := fposmod(b, 8.0)
	var lift := 0.35 * smoothstep(5.5, 6.0, v) * (1.0 - smoothstep(7.5, 8.0, v))  # the last two beats up high
	_arms(p, SHAKE_LO.lerp(SHAKE_HI, k) + Vector4(lift * 1.6, 0, 0, 0), SHAKE_LO.lerp(SHAKE_HI, j) + Vector4(lift * 1.6, 0, 0, 0))
	p[CLAW_R] = 0.32
	p[CLAW_L] = 0.32
	p[HAPPY] = 1.0


## Long, very serious steps with a sharp look, then the drama of leaning back.
static func _tango(p: PackedFloat32Array, b: float) -> void:
	var u := fposmod(b, 8.0)
	var over := snap_to(u, 4.0, 0.35)
	var lean := snap_to(u, 6.0, 0.5) * (1.0 - smoothstep(7.4, 8.0, u))
	var way := lerpf(1.0, -1.0, over) * (1.0 - lean)
	p[X] = lerpf(-0.14, 0.14, smoothstep(0.0, 3.2, u)) * (1.0 - over) + lerpf(0.14, -0.14, smoothstep(4.0, 6.0, u)) * over
	p[YAW] = -0.75 * way
	p[H_YAW] = 0.55 * way
	p[Y] = -0.03 - 0.02 * bend(b) - 0.02 * lean
	p[PITCH] = 0.34 * lean
	p[H_PITCH] = 0.2 * lean
	p[ROLL] = 0.12 * lean
	_arms(p, CLAP.lerp(UP, lean), OUT.lerp(HIP, lean))
	p[SHUT] = 1.0


static func _twirl(p: PackedFloat32Array, b: float, beats: float) -> void:
	var u := b - (beats - 4.0)
	var s := sin(PI * b)
	_bounce(p, b, 0.02)
	p[ROLL] = 0.09 * s
	p[YAW] = -0.18 * s
	p[H_ROLL] = -0.1 * s
	var spin := smoothstep(-0.4, 0.3, u)
	if u > -0.4:
		p[YAW] = lerpf(p[YAW], 0.0, spin) + turn(u, 0.0, 2.0)
		p[ROLL] *= 1.0 - spin
	var ta_da := snap_to(u, 2.0, 0.3)
	p[Y] += 0.05 * spin * (1.0 - ta_da) - 0.03 * ta_da
	var low := HIP.lerp(FRONT, 0.5 + 0.5 * s)
	_arms(p, low.lerp(UP, spin), HIP.lerp(FRONT, 0.5 - 0.5 * s).lerp(FRONT, spin).lerp(OUT, ta_da))
	p[H_ROLL] = lerpf(p[H_ROLL], 0.14, ta_da)
	p[CLAW_R] = 0.2 + 0.6 * ta_da
	p[HAPPY] = 1.0


# --- Bouncy -----------------------------------------------------------------------------------------

static func _hops(p: PackedFloat32Array, b: float) -> void:
	var h := hop(b)
	var s := 1.0 if fposmod(b, 2.0) < 1.0 else -1.0
	p[Y] = 0.12 * h
	p[SQUASH] = 0.08 * h - 0.14 * thud(b)
	p[ROLL] = -0.1 * s * h
	p[H_ROLL] = 0.09 * s * h
	p[H_PITCH] = 0.08 * h - 0.12 * thud(b)
	_arms(p, FRONT.lerp(UP, h if s > 0.0 else 0.0), FRONT.lerp(UP, h if s < 0.0 else 0.0))
	p[CLAW_R] = 0.2 + 0.6 * h
	p[CLAW_L] = p[CLAW_R]
	p[HAPPY] = 1.0


static func _twist(p: PackedFloat32Array, b: float) -> void:
	var s := sin(PI * b)
	var low := 0.5 - 0.5 * cos(TAU * b / 8.0)
	p[YAW] = 0.62 * s
	p[H_YAW] = -0.45 * s
	p[Y] = -0.05 * low - 0.012 * bend(b)
	p[SQUASH] = -0.12 * low
	p[PITCH] = 0.08 * low
	p[H_PITCH] = -0.06 * bend(b)
	_arms(p, SHAKE_LO + Vector4(0.45 * s, 0, 0.15, 0), SHAKE_LO + Vector4(-0.45 * s, 0, 0.15, 0))
	p[HAPPY] = 1.0


static func _clap(p: PackedFloat32Array, b: float) -> void:
	var s := sides(b, 4.0)
	var shut := pow(bend(b), 2.0)
	_bounce(p, b, 0.03)
	p[X] = 0.08 * s
	p[ROLL] = -0.09 * s
	p[H_ROLL] = 0.08 * s
	p[H_PITCH] += 0.06
	var open := WIDE + Vector4(0.2, 0, -0.1, 0)
	_arms(p, open.lerp(CLAP, shut), open.lerp(CLAP, shut))
	p[CLAW_R] = 0.75
	p[CLAW_L] = 0.75
	p[HAPPY] = 1.0


## One claw at the sky, then down across. The other on his hip.
static func _point(p: PackedFloat32Array, b: float) -> void:
	var u := fposmod(b, 2.0)
	var up := snap_to(u, 1.0, 0.3) * (1.0 - snap_to(u, 2.0, 0.3))
	up = 1.0 - up  # up on one, down on two
	var v := fposmod(b, 8.0)
	var left := smoothstep(3.6, 4.0, v) * (1.0 - smoothstep(7.6, 8.0, v))
	var s := 1.0 - 2.0 * left
	_bounce(p, b, 0.02)
	p[ROLL] = s * lerpf(-0.06, 0.13, up)
	p[X] = s * lerpf(-0.05, 0.05, up)
	p[YAW] = s * lerpf(0.25, -0.12, up)
	p[H_YAW] = s * lerpf(0.1, -0.35, up)
	p[H_PITCH] = lerpf(-0.12, 0.12, up)
	var a := DISCO_DOWN.lerp(DISCO_UP, up)
	_arms(p, a.lerp(HIP, left), HIP.lerp(a, left))
	p[CLAW_R] = lerpf(0.02, 0.2, left)
	p[CLAW_L] = lerpf(0.2, 0.02, left)
	p[HAPPY] = 1.0


## One claw behind his head, the other sweeping round in little ticks and swinging back.
static func _sprinkler(p: PackedFloat32Array, b: float) -> void:
	var u := fposmod(b, 4.0)
	var tick := floorf(u * 2.0) + smoothstep(0.0, 0.35, fposmod(u * 2.0, 1.0))
	var sweep := lerpf(tick / 6.0, 0.0, smoothstep(3.0, 3.9, u)) if u >= 3.0 else tick / 6.0
	p[YAW] = lerpf(0.6, -0.6, sweep)
	p[Y] = -0.02 * bend(b * 2.0)
	p[H_YAW] = lerpf(0.15, -0.2, sweep)
	p[ROLL] = 0.06
	_arms(p, OUT + Vector4(0.25, 0.1, 0.1, 0.3), Vector4(2.3, 0.5, 0.55, 1.2))
	p[CLAW_R] = 0.9
	p[HAPPY] = 1.0


# --- The Robot, by a robot ----------------------------------------------------------------------------

const ROBOT := [
	# right arm, left arm, body yaw, body roll, head yaw
	[BOT_FWD, BOT_FWD, 0.0, 0.0, 0.0],
	[BOT_UP, BOT_DOWN, 0.3, 0.0, 0.0],
	[BOT_UP, BOT_DOWN, 0.3, 0.12, -0.6],
	[BOT_DOWN, BOT_UP, -0.3, 0.0, -0.6],
	[BOT_DOWN, BOT_UP, -0.3, -0.12, 0.6],
	[OUT, OUT, 0.0, 0.0, 0.6],
	[OUT, BOT_UP, 0.0, 0.14, 0.0],
	[BOT_UP, BOT_UP, 0.0, 0.0, 0.0],
]


## Holds, clicks over just before the beat, and shivers a little as it stops, like a stiff servo.
static func _robot(p: PackedFloat32Array, b: float) -> void:
	var i := int(floorf(b + 0.14))
	var u := b + 0.14 - i
	var k := minf(u / 0.14, 1.0)
	var ring := exp(-maxf(u - 0.14, 0.0) * 9.0) * sin(maxf(u - 0.14, 0.0) * 42.0)
	var from: Array = ROBOT[posmod(i - 1, ROBOT.size())]
	var to: Array = ROBOT[posmod(i, ROBOT.size())]
	_arms(p, (from[0] as Vector4).lerp(to[0], k) + Vector4(0.07 * ring, 0, 0, 0.1 * ring), (from[1] as Vector4).lerp(to[1], k) + Vector4(0.07 * ring, 0, 0, 0.1 * ring))
	p[YAW] = lerpf(from[2], to[2], k) + 0.03 * ring
	p[ROLL] = lerpf(from[3], to[3], k) + 0.02 * ring
	p[H_YAW] = lerpf(from[4], to[4], k) + 0.05 * ring
	p[Y] = -0.012 * exp(-u * 8.0)
	p[CLAW_R] = 0.55
	p[CLAW_L] = 0.55


static func _pistons(p: PackedFloat32Array, b: float) -> void:
	var s := sides(b, 2.0)
	var hit := thud(b)
	p[Y] = -0.045 * hit
	p[SQUASH] = -0.12 * hit
	p[ROLL] = 0.07 * s
	p[H_PITCH] = -0.1 * hit
	p[H_ROLL] = -0.07 * s
	_arms(p, BOT_DOWN.lerp(BOT_UP, 0.5 + 0.5 * s), BOT_DOWN.lerp(BOT_UP, 0.5 - 0.5 * s))
	p[CLAW_R] = 0.02
	p[CLAW_L] = 0.02
	p[EFFORT] = 1.0 if fposmod(b, 8.0) > 5.9 else 0.0


## A quarter turn every other beat, looking about like a radar.
static func _scan(p: PackedFloat32Array, b: float, beats: float) -> void:
	var step := beats / 4.0
	var i := floorf(b / step)
	var u := b - i * step
	p[YAW] = fposmod((i + smoothstep(step - 0.45, step, u)) * TAU / 4.0, TAU)
	p[H_YAW] = 0.5 * sides(b + 1.0, step)
	p[Y] = -0.015 * thud(b)
	_arms(p, BOT_FWD, BOT_FWD)
	p[CLAW_R] = 0.9 if fposmod(b, 1.0) < 0.3 else 0.1
	p[CLAW_L] = p[CLAW_R]


# --- The orchestra's own conductor --------------------------------------------------------------------

## Four in a bar: down, in, out, up. The other arm draws the long line.
static func _conduct(p: PackedFloat32Array, b: float) -> void:
	const BEAT_AT: Array[Vector4] = [Vector4(0.55, 0.2, 0.3, -0.7), Vector4(1.0, 0.75, 0.0, -0.8), Vector4(0.95, -0.25, 0.8, -0.7), Vector4(1.75, 0.0, 0.3, -0.7)]
	var u := fposmod(b, 4.0)
	var i := int(u)
	var f := u - i
	# Each stroke dips into its beat and rebounds before the next.
	var a: Vector4 = BEAT_AT[i].lerp(BEAT_AT[(i + 1) % 4], smoothstep(0.15, 1.0, f)) + Vector4(0.3 * sin(PI * f), 0, 0, 0)
	var s := sin(TAU * b / 8.0)
	_arms(p, a, SHAKE_LO.lerp(WIDE, 0.5 + 0.5 * s))
	p[Y] = 0.02 * sin(PI * f)
	p[ROLL] = -0.05 * sin(TAU * b / 4.0)
	p[YAW] = 0.14 * s
	p[H_YAW] = 0.2 * s
	p[H_PITCH] = 0.08 - 0.1 * bend(b)
	p[CLAW_R] = 0.05
	p[CLAW_L] = 0.4 + 0.3 * s
	p[SHUT] = 1.0


## The big chord: everything rises for it and comes down with the last beat.
static func _swell(p: PackedFloat32Array, b: float, beats: float) -> void:
	var up := smoothstep(0.0, beats - 2.0, b) * (1.0 - snap_to(b, beats - 1.0, 0.4))
	var end := snap_to(b, beats - 1.0, 0.4)
	var shake := sin(TAU * b * 4.0) * 0.07 * up
	p[Y] = 0.1 * up - 0.04 * end
	p[PITCH] = 0.08 * up - 0.1 * end
	p[H_PITCH] = 0.2 * up - 0.22 * end
	p[SQUASH] = 0.06 * up - 0.08 * end
	var low := Vector4(0.45, 0.2, 0.3, -0.7)
	_arms(p, low.lerp(UP + Vector4(shake, 0, 0.05, 0), up), low.lerp(UP + Vector4(shake, 0, 0.05, 0), up))
	p[CLAW_R] = 0.05
	p[CLAW_L] = 0.2 + 0.6 * up
	p[SHUT] = 1.0


# --- Waltz (three in a bar) ---------------------------------------------------------------------------

## Round with his partner, a wet floor sign: low on one, up on two and three.
static func _waltz(p: PackedFloat32Array, b: float, beats: float) -> void:
	var u := fposmod(b, 3.0) / 3.0
	var bar := TAU * b / 6.0
	p[YAW] = fposmod(TAU * b / beats, TAU)
	p[Y] = 0.05 * sin(PI * u) - 0.02
	p[X] = 0.12 * sin(bar)
	p[Z] = 0.08 * cos(bar) - 0.08
	p[ROLL] = -0.1 * sin(bar)
	p[H_ROLL] = 0.1 * sin(bar)
	p[H_PITCH] = 0.06
	_arms(p, HOLD, HOLD + Vector4(0.25 * sin(PI * u), 0, 0, 0))
	p[CLAW_R] = 0.35
	p[CLAW_L] = 0.35
	p[SHUT] = 1.0


## Side, side, and a dip that the sign takes very well.
static func _dip(p: PackedFloat32Array, b: float, beats: float) -> void:
	var from := beats - 4.5
	var low := smoothstep(from, from + 1.5, b) * (1.0 - smoothstep(beats - 1.2, beats, b))
	var s := sin(TAU * b / 6.0) * (1.0 - low)
	var u := fposmod(b, 3.0) / 3.0
	p[X] = 0.12 * s
	p[Y] = (0.045 * sin(PI * u) - 0.015) * (1.0 - low) - 0.03 * low
	p[ROLL] = -0.1 * s + 0.1 * low
	p[YAW] = 0.3 * s + 0.4 * low
	p[PITCH] = -0.32 * low
	p[H_PITCH] = -0.12 * low + 0.05
	p[H_ROLL] = 0.12 * s - 0.1 * low
	_arms(p, HOLD + Vector4(-0.2 * low, 0, 0, 0), HOLD + Vector4(-0.05 * low, 0, 0, 0))
	p[CLAW_R] = 0.35
	p[CLAW_L] = 0.35
	p[SHUT] = 1.0 - snap_to(b, from + 1.5) * (1.0 - snap_to(b, beats - 0.5))
	p[HAPPY] = 1.0 - p[SHUT]


# --- Air guitar -------------------------------------------------------------------------------------

## The strumming claw: down on the beat, up on the half.
static func _strumming(b: float, per_beat: float = 1.0) -> Vector4:
	return STRUM_LO.lerp(STRUM_HI, 0.5 - 0.5 * cos(TAU * (b * per_beat - 0.08)))


static func _strum(p: PackedFloat32Array, b: float) -> void:
	var s := sides(b, 8.0)
	_bounce(p, b, 0.035)
	p[H_PITCH] = -0.3 * bend(b - 0.05) + 0.1
	p[X] = 0.1 * s
	p[ROLL] = 0.09 - 0.05 * s
	p[YAW] = 0.12 * s
	var fret := 0.5 + 0.5 * sides(b, 4.0)
	_arms(p, _strumming(b), NECK.lerp(NECK_IN, 0.6 * fret))
	p[CLAW_R] = 0.1
	p[CLAW_L] = 0.35
	p[HAPPY] = 1.0


## Up the neck he goes, leaning back further than a hover allows, eyes screwed shut.
static func _solo(p: PackedFloat32Array, b: float, beats: float) -> void:
	var lean := smoothstep(0.0, 2.0, b) * (1.0 - smoothstep(beats - 1.0, beats, b))
	p[PITCH] = 0.32 * lean
	p[Y] = -0.03 * lean
	p[ROLL] = 0.12 * lean + 0.03 * sin(TAU * b)
	p[YAW] = 0.3 * sin(TAU * b / 8.0)
	p[H_PITCH] = 0.16 * lean - 0.06 * bend(b)
	p[H_ROLL] = 0.16 * sin(TAU * b / 4.0)
	var run := 0.5 - 0.5 * cos(TAU * b / 4.0)
	var trill := 0.08 * sin(TAU * b * 4.0)
	_arms(p, _strumming(b, 2.0).lerp(STRUM_HI, 0.35), NECK.lerp(NECK_IN, run) + Vector4(trill, 0, 0, 0))
	p[CLAW_R] = 0.05
	p[CLAW_L] = 0.3 + 0.25 * sin(TAU * b * 4.0)
	p[EFFORT] = 1.0 if lean > 0.4 else 0.0
	p[HAPPY] = 1.0


## The whole arm goes round and hits the strings on one and three.
static func _windmill(p: PackedFloat32Array, b: float) -> void:
	var u := fposmod(b, 2.0) / 2.0
	var hit := thud(b, 2.0)
	# Backwards over the top: from the strings out to the side, up and down again in front.
	var out := smoothstep(0.08, 0.35, u) * (1.0 - smoothstep(0.72, 0.98, u))
	var up := smoothstep(0.2, 0.6, u) * (1.0 - smoothstep(0.7, 0.98, u))
	var a := STRUM_LO.lerp(LOW, out).lerp(UP + Vector4(0.2, 0, 0.1, 0.1), up)
	if u > 0.72:
		a = (UP + Vector4(0.2, 0, 0.1, 0.1)).lerp(STRUM_LO, smoothstep(0.72, 0.98, u))
	_arms(p, a, NECK)
	p[Y] = 0.05 * sin(PI * u) - 0.05 * hit
	p[SQUASH] = -0.13 * hit
	p[ROLL] = 0.1 + 0.1 * up
	p[H_PITCH] = 0.12 * up - 0.38 * hit
	p[YAW] = -0.15 * up
	p[CLAW_L] = 0.35
	p[CLAW_R] = 0.1
	p[HAPPY] = 1.0


static func _kick(p: PackedFloat32Array, b: float) -> void:
	var h := hop(b, 2.0)
	var s := 1.0 if fposmod(b, 4.0) < 2.0 else -1.0
	var land := thud(b, 2.0)
	p[Y] = 0.24 * h - 0.04 * land
	p[SQUASH] = 0.1 * h - 0.18 * land
	p[YAW] = 0.45 * s * h
	p[ROLL] = 0.08 + 0.14 * s * h
	p[PITCH] = 0.18 * h
	p[H_PITCH] = 0.12 * h - 0.3 * land
	_arms(p, _strumming(b), NECK.lerp(NECK_IN, land))
	p[CLAW_L] = 0.35
	p[CLAW_R] = 0.1
	p[HAPPY] = 1.0


static func _guitar_spin(p: PackedFloat32Array, b: float, beats: float) -> void:
	_strum(p, b)
	var u := b - (beats - 4.0)
	if u > -0.5:
		var on := smoothstep(-0.5, 0.2, u)
		p[YAW] = p[YAW] * (1.0 - on) + turn(u, 0.0, 2.0)
		var hit := snap_to(u, 2.0, 0.25)
		p[Y] = lerpf(p[Y], 0.08 * sin(PI * clampf(u / 2.0, 0.0, 1.0)), on)
		p[PITCH] = 0.16 * hit
		p[H_PITCH] = lerpf(p[H_PITCH], 0.1, hit)
		_arms(p, _strumming(b).lerp(UP, hit), NECK)
		p[CLAW_R] = lerpf(0.1, 0.8, hit)


## An old spray can makes a fine microphone.
static func _sing(p: PackedFloat32Array, b: float) -> void:
	var u := fposmod(b, 8.0)
	var note := smoothstep(3.6, 4.4, u) * (1.0 - smoothstep(7.2, 7.9, u))
	var s := sin(TAU * b / 4.0)
	_bounce(p, b, 0.025)
	p[ROLL] = 0.08 * s
	p[PITCH] = 0.17 * note
	p[H_PITCH] += 0.1 * note
	p[H_ROLL] = 0.12 * s
	p[YAW] = 0.15 * s
	_arms(p, MIC + Vector4(0.05 * s, 0, 0, 0), HIP.lerp(OUT + Vector4(0.5, 0, 0.2, 0.2), note))
	p[CLAW_R] = 0.2
	p[CLAW_L] = 0.2 + 0.7 * note
	p[EFFORT] = 1.0 if note > 0.5 else 0.0
	p[HAPPY] = 1.0
