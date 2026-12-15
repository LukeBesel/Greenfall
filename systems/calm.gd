class_name Calm
extends RefCounted
## [calm] A machine's thump shakes the camera only when the camera is near it. Machines used to ask
## for a shake wherever Lumi was: with robots running the yard the picture twitched about five times
## a minute for work happening out of sight. Full strength within NEAR_M of the camera, none past
## FAR_M, a straight ramp between.

const NEAR_M: float = 12.0
const FAR_M: float = 30.0


## 1 within NEAR_M, 0 from FAR_M on.
static func falloff(dist_m: float) -> float:
	return clampf((FAR_M - dist_m) / (FAR_M - NEAR_M), 0.0, 1.0)


## Asks for a camera shake for something that happened at `from` (the node's own place by default).
## With no camera to measure from (headless tests) the shake goes out at full strength.
static func shake_at(node: Node3D, strength: float, from: Variant = null) -> void:
	if node == null or not node.is_inside_tree():
		return
	var pos: Vector3 = from if from is Vector3 else node.global_position
	var cam: Camera3D = node.get_viewport().get_camera_3d()
	var k: float = falloff(cam.global_position.distance_to(pos)) if cam else 1.0
	if strength * k > 0.004:
		EventBus.shake_requested.emit(strength * k)


# --- [a11y] Reduced motion in one place (ported from game/hud2-motion's ui/calm.gd, 15 Dec) -----
## Settings > Accessibility > Reduced motion: nothing on screen bobs, loops, sweeps, slides, zooms,
## pops, shakes or flashes; fades stay. tests/test_reduced_motion.gd holds every screen flash and UI
## scale/position tween in ui/, story/ and automation/ to a guard (Calm.* or Settings.reduced_motion).
##   if Calm.still(): return              # skip a pop, slide, sweep or burst
##   var mt: float = Calm.t(_t)           # a looping animation's clock: 0 (held) when still
##   offset *= Calm.shake()               # camera shake strength, 0 when still
##   _flash.color.a = Calm.flash(0.85)    # a screen flash's peak: none when still

## The most a screen flash may brighten a frame under Reduced motion.
const FLASH_STILL: float = 0.0


static func still() -> bool:
	return Settings.reduced_motion


## A looping animation's clock: `time`, or 0 (holds its first pose) when still.
static func t(time: float) -> float:
	return 0.0 if still() else time


## Camera shake strength 0..1: the Camera shake setting, 0 with Reduced motion.
static func shake() -> float:
	return 0.0 if still() else clampf(Settings.shake_intensity, 0.0, 1.0)


## The peak alpha of a full-screen flash: `a`, or FLASH_STILL when still.
static func flash(a: float) -> float:
	return minf(a, FLASH_STILL) if still() else a


## `moving` normally, `held` when still.
static func pick(moving: Variant, held: Variant) -> Variant:
	return held if still() else moving


# --- [a11y] Flash limits (ChatGPT's accessibility review, PR 83: "Check bright flashes separately
# against frequency and area thresholds") -------------------------------------------------------
## WCAG 2.2 "Three Flashes or Below Threshold": nothing big and bright flashes more than three
## times in any one second. Every full-screen flash and every big light burst (a film hit, the
## crash, a photo's white frame, a world event's flash) asks flash_gate() first; a fourth inside a
## second is skipped, whatever asked. Under Reduced motion a 3D light burst keeps FLASH_3D_STILL
## of its strength (the hit still reads; the frame does not go white), and screen flashes are off.
const FLASH_MAX: int = 3
const FLASH_WINDOW_S: float = 1.0
const FLASH_3D_STILL: float = 0.3
static var _flash_times: Array[float] = []


## True when a flash may start now (and counts it). `now_s` for tests; default the clock.
static func flash_gate(now_s: float = -1.0) -> bool:
	var now: float = now_s if now_s >= 0.0 else Time.get_ticks_msec() * 0.001
	while not _flash_times.is_empty() and now - _flash_times[0] >= FLASH_WINDOW_S:
		_flash_times.pop_front()
	if _flash_times.size() >= FLASH_MAX:
		return false
	_flash_times.append(now)
	return true


## A 3D light burst's strength factor: 0 when the gate is shut, FLASH_3D_STILL under Reduced
## motion, else 1.
static func burst_k() -> float:
	if not flash_gate():
		return 0.0
	return FLASH_3D_STILL if still() else 1.0


static func reset_flashes() -> void:
	_flash_times.clear()
