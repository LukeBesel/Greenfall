extends RefCounted
## O060 exact ledger: a double-double (hi + lo) running sum built on error-free TwoSum. About 106
## bits, so sums of millions of float64 game amounts stay exact to ~1e-30 relative. Test rig only;
## not loaded by the game.

var hi: float = 0.0
var lo: float = 0.0


func _init(start: float = 0.0) -> void:
	hi = start


func add(x: float) -> void:
	var s := hi + x
	var bb := s - hi
	var err := (hi - (s - bb)) + (x - bb)
	err += lo
	var t := s + err
	lo = err - (t - s)
	hi = t


func value() -> float:
	return hi + lo


## exact - w, computed without first rounding the ledger to one float.
func minus(w: float) -> float:
	return (hi - w) + lo


func floor_value() -> float:
	var f := floorf(hi)
	if hi == f and lo < 0.0:
		return f - 1.0
	return f


## True when the exact sum lies within tol of a whole number (the game's snap_amount deliberately
## rounds those, so they are excluded from whole-unit comparisons).
func near_integer(tol: float) -> bool:
	var r := roundf(hi)
	return absf((hi - r) + lo) <= maxf(tol, 1e-14 * absf(hi))
