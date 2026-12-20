extends SphereCrew
## O046 prototype (tests only, never loaded by the game): the far work account
## (_left) is settled signed whenever it is closed, so a robot is paid exactly
## for the pieces it removed. docs/opus/O046.md has the same change as a diff.


## Signed balance of a cell's far work account in junk units: > 0 the robot
## removed pieces ahead of its pay (owed), < 0 it was paid for junk still lying
## (prepaid). Lumi's later takes do not change it (they are his).
func _account_units(c: int) -> float:
	if not _left.has(c):
		return 0.0
	var a: Array = _left[c]
	return (float(a[0]) - float(a[1])) * units_per(c)


func _pay_account(u: Dictionary, c: int) -> void:
	var owed := _account_units(c)
	_left.erase(c)
	if owed == 0.0:
		return
	var hop: float = float(u["hopper"])
	# A prepaid robot gives back what it has not tipped out yet.
	var d: float = owed if owed > 0.0 else -minf(-owed, hop)
	u["hopper"] = hop + d
	u["log"]["junk"] = maxf(0.0, float(u["log"]["junk"]) + d)
	_show_hopper(u)


func _settle_pieces(u: Dictionary, c: int) -> void:
	if _left.has(c):
		_pay_account(u, c)


func _think(u: Dictionary, dt: float) -> void:
	var job: int = int(u["job"])
	if job >= 0 and u["role"] in ["clean", "skim"] and _left.has(job) and not (cells.is_dirty(job) or water_dirty(job)):
		_pay_account(u, job)
	super(u, dt)
