extends RefCounted
## What Tidewell's island animals do beyond their kind's own life (fauna.gd calls update() and model()):
## a cormorant hangs its wings out to dry, flamingos feed with the head upside down and sleep on one
## leg, the big birds beat their wings slowly, and a shore crab shows Lumi its claws. The animals out
## on the sea are in planet/planets/tidewell/sea_life.gd.

const OWN: Array[String] = ["cormorant", "flamingo", "pelican", "shore_crab"]
const FLAP: Dictionary = {"flamingo": 15.0, "pelican": 8.0}  # radians a second; a small bird's 24 looks frantic on these
const FLAP_BIRD: float = 24.0  # what fauna.gd gives them (22 when they leave)
const DRY_S := Vector2(18.0, 40.0)
const WET_S := Vector2(6.0, 16.0)
const FEED_S := Vector2(6.0, 14.0)
const CLAWS_M: float = 3.4
const ON_GROUND: Array[int] = [Fauna.St.IDLE, Fauna.St.PECK]



## Once a frame it is updated in. True: posed here, its kind's own update is left out.
static func update(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if a.sp == "shore_crab":
		var near: bool = a.state != Fauna.St.FLEE and fa._lumi_dist(a) < CLAWS_M
		a.head_pitch = lerpf(a.head_pitch, 0.75 if near else 0.0, minf(dt * 5.0, 1.0))
		return false
	if a.state in [Fauna.St.FLY, Fauna.St.LEAVE]:
		a.phase -= dt * (FLAP_BIRD - float(FLAP.get(a.sp, FLAP_BIRD)))
		a.base = 0.0
		return false
	if a.act != "" or a.has_meta("arrive"):
		return false
	match a.sp:
		"cormorant":
			a.base -= dt
			if a.base < -20.0:
				a.base = fa._rng.randf_range(DRY_S.x, DRY_S.y)  # wings out
			elif a.base <= 0.0 and a.base > -1.0:
				a.base = -20.0 + fa._rng.randf_range(WET_S.x, WET_S.y)  # folded for a while
			if a.base > 0.0 and a.state in ON_GROUND and not fa._scared(a, 3.6):
				a.state = Fauna.St.IDLE
				a.t = maxf(a.t, 1.0)
		"flamingo":
			if a.state != Fauna.St.PECK or fa._scared(a, 3.6):
				a.base = 0.0
				return false
			if a.base == 0.0:
				a.base = 1.0
				a.t = fa._rng.randf_range(FEED_S.x, FEED_S.y)
			if a.t <= 0.0:
				return false  # its kind picks the next thing
			a.gait = 0.0
			a.head_pitch = 0.0
			a.head_yaw = sin(fa.age * 1.1 + a.phase) * 0.22  # the bill sweeps from side to side
			return true
		"pelican":
			if a.state == Fauna.St.PECK and not fa._scared(a, 3.6) and a.t > 0.0:
				a.gait = 0.0
				a.head_yaw = lerpf(a.head_yaw, sin(fa.age * 0.4 + a.phase) * 0.8, minf(dt * 2.0, 1.0))
				a.head_pitch = lerpf(a.head_pitch, 0.12 + sin(fa.age * 0.7 + a.phase) * 0.1, minf(dt * 2.0, 1.0))
				return true
	return false


## The pose model it wears now, or "" for its kind's choice.
static func model(a: Fauna.Animal) -> String:
	match a.sp:
		"cormorant":
			if a.base > 0.0 and a.act == "" and a.state in [Fauna.St.PERCH, Fauna.St.IDLE]:
				return "cormorant_dry"
		"flamingo":
			if a.act == "sleep":
				a.head_yaw = 0.0  # the pose has its bill in its feathers already
				a.head_pitch = 0.0
				return "flamingo_rest"
			if a.state == Fauna.St.PECK and a.base > 0.0:
				return "flamingo_feed"
	return ""
