class_name FxPalette
extends RefCounted
## [fx] The colours of every effect of the job, in one place (track A5; docs/ART_DIRECTION.md of
## track A0 retunes them here). Few, each with one meaning; nothing cyan by default:
##   WORK   the light of Lumi's tool (the tractor beam, the aim ring, the chest's pop): warm white
##   MARK   "work here": the outline of the hex in hand (survey-paint amber)
##   DUST   what the job kicks up (dry ground, the press, a bale landing)
##   PAY    the number a sale or a hex pays (pale, not gold glitter)
##   DANGER too heavy / can't (Vfx.heavy_mark)
const WORK := Color(1.0, 0.9, 0.72)
const MARK := Color(1.0, 0.72, 0.2)
const DUST := Color(0.74, 0.68, 0.58)
const PAY := Color(0.96, 0.93, 0.84)
const DANGER := Color(1.0, 0.42, 0.25)


## The tool light for a model: the Locker's laser colour if the player chose one, else WORK.
## A style that was never touched carries its design's glow as the laser (LumiStyle: "laser" starts
## as "glow", cyan for Aurora): that is not a choice, so it gives WORK.
static func work_of(model: Node) -> Color:
	if model == null or not model.has_meta("lumi_laser"):
		return WORK
	var c: Color = model.get_meta("lumi_laser")
	var own: Color = PatchModel.glow_of(str(model.get("variant")))
	if absf(c.r - own.r) + absf(c.g - own.g) + absf(c.b - own.b) < 0.02:
		return WORK
	return c


static func dust(a: float = 0.5) -> Color:
	return Color(DUST, a)
