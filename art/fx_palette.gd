class_name FxPalette
extends RefCounted
## [fx] The colours of every effect of the job, in one place (track A5), as docs/ART_DIRECTION.md
## section 4 sets them: four accents, each with one meaning, and warm grey dust.
##   LUMI    cyan: Lumi and her tool (the scoop beam, the aim ring, the chest's pop). Nothing else.
##   MARK    amber: your next step (the outline of the hex in hand)
##   DANGER  signal red: no / too heavy (Vfx.heavy_mark)
##   CLEAN   living green: only for "clean" numbers and plants (no effect uses it today)
##   DUST    what the job kicks up: warm grey, low
##   PAY     the number a sale or a hex pays: the interface's cream, no gold glitter
const LUMI := Color("#3fd6e6")
const MARK := Color("#ffb342")
const GUIDE := MARK
const DANGER := Color("#e2472f")
const CLEAN := Color("#5c7a3a")
const DUST := Color(0.62, 0.56, 0.5)
const PAY := Color(0.9, 0.9, 0.87)


## The light of Lumi's tool: the Locker's laser colour of the worn design (the designs recolour
## Lumi only), else LUMI.
static func work_of(model: Node) -> Color:
	if model != null and model.has_meta("lumi_laser"):
		return model.get_meta("lumi_laser")
	return LUMI


## A meaning colour as the world shows it now: the interface is remapped on screen for a colour-blind
## mode, a colour set on a 3D material or label has to ask here. Off: the colour itself.
## For the fixed colours of a mark (each answer is kept until the mode changes).
static func shown(c: Color) -> Color:
	var mode: int = ColorblindPalette.mode_now()
	if mode == ColorblindPalette.Mode.OFF:
		return c
	if mode != _shown_mode:
		_shown_mode = mode
		_shown.clear()
	if not _shown.has(c):
		_shown[c] = ColorblindPalette.remap(c, mode)
	return _shown[c]


static var _shown: Dictionary[Color, Color] = {}
static var _shown_mode: int = ColorblindPalette.Mode.OFF


static func dust(a: float = 0.5) -> Color:
	return Color(DUST, a)
