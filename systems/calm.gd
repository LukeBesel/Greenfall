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
