class_name BoostCharge
extends RefCounted
## Lumi's boost charge (Lucas, 23 Dec: "limited boost and you can upgrade to make it last longer").
## Boosting drains the charge and it refills by itself once he lets go. It costs nothing
## and an empty charge only takes the boost away: he never walks slower than normal. Run dry, the
## boost stays off until `restart` of the charge is back, so a held key does not stutter.
## Seconds of boost in a full charge: stat "boost_seconds" (data/patch.json stats, raised by the
## Boost Cell upgrade in data/upgrades.json). The rest: data/patch.json "boost".
## The hover-sled boosts on the same charge; it lasts `sled_mult` times as long there (Patch).
## Not saved: a loaded game starts with a full charge.

var charge: float = 1.0  ## 0..1
var dry: bool = false    ## ran empty, waiting for `restart`
var _rest: float = 99.0  ## seconds since the last drain
var _shown: float = 0.0  ## seconds the gauge stays up after a full refill

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json("res://data/patch.json").get("boost", {})
	return _cfg


## Once per physics frame. `pushing`: boost held with a direction. `seconds`: what a full
## charge lasts. Returns whether the boost may run this frame.
func tick(dt: float, pushing: bool, seconds: float) -> bool:
	var c: Dictionary = cfg()
	if dry and charge >= float(c.get("restart", 0.3)):
		dry = false
	if pushing and not dry and charge > 0.0:
		charge = maxf(0.0, charge - dt / maxf(seconds, 0.1))
		_rest = 0.0
		_shown = float(c.get("gauge_linger_s", 1.0))
		if charge <= 0.0:
			dry = true
		return true
	_rest += dt
	if charge < 1.0:
		if _rest >= float(c.get("refill_delay_s", 0.6)):
			# A bigger cell refills in the same share of its size, plus a little: never a long wait.
			var full_s: float = float(c.get("refill_s", 5.0)) + seconds * float(c.get("refill_per_second", 0.2))
			charge = minf(1.0, charge + dt / maxf(full_s, 0.1))
	else:
		_shown = maxf(0.0, _shown - dt)
	return false


## The dock shows the charge only while it is in use or refilling.
func needs_gauge() -> bool:
	return charge < 1.0 or _shown > 0.0


func refill() -> void:
	charge = 1.0
	dry = false
	_shown = 0.0
