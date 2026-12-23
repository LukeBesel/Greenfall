extends RefCounted
## How many robots may draw their full body at once: the ones nearest the camera. Every other robot
## shows its one far mesh (RobotVisual._far) at any distance and rests its springs, so a crew of 26
## in one street costs little more than a crew of six.

## By quality preset: this many robots have their full body wherever they stand.
const MOST: Array[int] = [2, 4, 6, 6]
## This near the light body shows, so every robot here has its full body, up to a crowd nobody
## could draw (30 at one bay). On Low the cap holds at any distance.
const CLOSE_M: float = 14.0
const CLOSE_MOST: Array[int] = [2, 12, 16, 16]
const EVERY_MS: int = 250
## A robot that already has its full body counts as this much closer, so two at the same distance
## do not trade places again and again.
const KEEP: float = 0.8

static var _all: Array[RobotVisual] = []
static var _next: int = 0


static func add(v: RobotVisual) -> void:
	_all.append(v)


static func remove(v: RobotVisual) -> void:
	_all.erase(v)


## Called by every robot each frame; the work is done a few times a second for all of them.
static func tick() -> void:
	var now: int = Time.get_ticks_msec()
	if now < _next:
		return
	_next = now + EVERY_MS
	rank()


## Each view (the world, a preview in a menu) has its own nearest few.
static func rank() -> void:
	var views: Dictionary = {}  # camera -> [[distance squared, robot]]
	for v: RobotVisual in _all:
		var cam: Camera3D = v.get_viewport().get_camera_3d()
		if v._far == null or cam == null or not v.is_visible_in_tree():
			continue
		var d: float = cam.global_position.distance_to(v.global_position)
		if d > RobotVisual.FAR_M + 5.0:
			continue  # the far mesh shows there anyway
		if not views.has(cam):
			views[cam] = []
		(views[cam] as Array).append([d * (KEEP if v.full_body else 1.0), v])
	var q: int = clampi(Settings.quality, 0, 3)
	for cam: Camera3D in views:
		var row: Array = views[cam]
		if row.size() > MOST[q]:
			row.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for i: int in row.size():
			var close: bool = float(row[i][0]) < CLOSE_M and i < CLOSE_MOST[q]
			(row[i][1] as RobotVisual).show_full_body(i < MOST[q] or close)
