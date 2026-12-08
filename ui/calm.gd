class_name Calm
extends RefCounted
## [a11y] Reduced motion in one place (Settings > Accessibility > Motion > Reduced motion). With it
## on nothing on screen bobs, loops, sweeps, slides, zooms, pops, shakes or flashes: a looping
## animation holds still (its clock reads 0), a one-off pop / slide / sweep / particle burst is
## skipped, a full-screen flash becomes a short soft fade or nothing, and camera shake is off.
## Fades (opacity alone) stay: they carry no motion. tests/test_reduced_motion.gd holds every
## screen-flash and UI scale/position tween in ui/ and story/ to a guard through here.
##   if Calm.still(): return              # skip a pop, slide, sweep or burst
##   var mt: float = Calm.t(_t)           # a looping animation's clock: 0 (held) when still
##   offset *= Calm.shake()               # camera shake strength (Settings.shake_intensity), 0 when still
##   _flash.color.a = Calm.flash(0.85)    # a screen flash's peak: none when still

## The most a screen flash may brighten a frame under Reduced motion (a soft dip, never a flash).
const FLASH_STILL: float = 0.0


## True when Reduced motion is on.
static func still() -> bool:
	return Settings.reduced_motion


## A looping animation's clock: `t` as it is, or 0 (the animation holds its first pose) when still.
static func t(time: float) -> float:
	return 0.0 if still() else time


## Camera shake strength 0..1: the Camera shake setting, 0 with Reduced motion.
static func shake() -> float:
	return 0.0 if still() else clampf(Settings.shake_intensity, 0.0, 1.0)


## The peak alpha of a full-screen flash: `a`, or FLASH_STILL when still.
static func flash(a: float) -> float:
	return minf(a, FLASH_STILL) if still() else a


## `moving` normally, `held` when still (a pop's start scale, a slide's start offset).
static func pick(moving: Variant, held: Variant) -> Variant:
	return held if still() else moving
