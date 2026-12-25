extends RefCounted
## The ball run at Furnace Row in numbers (ball_run.gd): where its posts stand, where a chute sends the
## ball and which way it rolls home. No nodes here: the tests play the whole run with these alone.
##
## The run's own frame: x to the right, y up, +Z towards the base. Eight posts stand on a grid of 4 m,
## back row first, each 0.75 m lower than the one before. On top of a post lie a plate that rings and a
## chute that turns in quarter turns: 0 right (+x), 1 front (+z), 2 left, 3 back. The chute's end reaches
## over to the plate of a lower post, or to nothing: then the ball drops there and rolls home.

const GRID_M: float = 4.0
const POSTS: int = 8
const BOWL: int = 8                              # comes after the last post, in the front corner
const CELLS: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(1, 0), Vector2i(0, 0), Vector2i(-1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const START: Array[int] = [1, 1, 2, 0, 3, 2, 2, 1]  # as the run is found: ten quarter turns from right
const TOP_M: float = 7.55                        # the first plate over the ground
const STEP_M: float = 0.75
const ARM_M: float = 2.5                         # a chute, from its post's middle to its lip
const FALL_M: float = 3.0                        # where the ball comes down when nothing is there
const PAD := Vector2(-6.2, -6.2)                 # the ball waits here, under the magnet
const MAST := Vector2(-7.3, -7.3)
const HALF := Vector2(8.2, 8.2)                  # of the ground the run takes


## Where a post stands: x and z.
static func foot(post: int) -> Vector2:
	return Vector2(CELLS[post]) * GRID_M


## The plate's height over the run's ground.
static func height(post: int) -> float:
	return TOP_M - STEP_M * post


## The chute's floor under the plate's height, x metres out: down, then a lip that throws the ball on.
static func arm_y(x: float) -> float:
	var lip: float = maxf(0.0, (x - 1.9) / 0.6)
	return -0.5 * smoothstep(0.3, 1.9, x) + 0.15 * lip * lip


## The post (or the bowl) a chute sends the ball to, -1 when it drops beside the run. A higher post is
## no help: the ball only knocks on its pole.
static func next_of(post: int, way: int) -> int:
	var to: int = CELLS.find(CELLS[post] + WAYS[way])
	return to if to > post else -1


## The plates a ball rings with the chutes like this, in order. BOWL at the end: it came down by the bowl.
static func route(turns: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var post: int = 0
	while post >= 0 and post != BOWL:
		out.append(post)
		post = next_of(post, int(turns[post]))
	if post == BOWL:
		out.append(BOWL)
	return out


## The one setting with which the ball rings all eight plates.
static func solution() -> Array[int]:
	var out: Array[int] = []
	for post: int in POSTS:
		out.append(WAYS.find(CELLS[post + 1] - CELLS[post]))
	return out


## The way home over the ground, between the posts, from where the ball came down to the pad.
static func way_home(post: int, way: int) -> PackedVector2Array:
	var side := Vector2(WAYS[way])
	var down: Vector2 = foot(post) + side * FALL_M
	var out := PackedVector2Array([down])
	if CELLS.has(CELLS[post] + WAYS[way]):  # it knocked on a pole: back to the middle, then out down the aisle
		var mid: Vector2 = foot(post) + side * GRID_M * 0.5
		out.append(mid)
		out.append(Vector2(mid.x, PAD.y) if side.x != 0.0 else Vector2(PAD.x, mid.y))
	elif way == 0:
		out.append(Vector2(6.6, -6.4))
	elif way == 1:
		out.append(Vector2(-6.4, 6.4))
	out.append(PAD)
	return out


## The same from the bowl's spout, round the front where Lumi sees it.
static func way_from_bowl() -> PackedVector2Array:
	var at: Vector2 = foot(BOWL)
	return PackedVector2Array([at, at + Vector2(0.0, 1.8), Vector2(2.8, 6.5), Vector2(-6.4, 6.4), PAD])
