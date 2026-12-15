extends SphereCrew
## F176: what a cleaning group does when its painted patch is finished and another painted
## order is still open somewhere else. A real SphereCrew with one decision replaced, so the
## rules can be compared on identical traces. Not wired into the game.
##
##   base     today's rule: half the group (rounded down) leaves for the open order at once,
##            a lone cleaner takes one local tile first; the rest sweep two rings round the patch
##   stay     the earlier rule (F021): the whole group sweeps the two rings first
##   preempt  the whole group leaves for the open order at once; the two rings wait
##   bounded  the whole group stays, and each cleaner takes at most `local_budget` unpainted
##            tiles beside the patch before it goes to the open order
##   sized    one cleaner leaves at once for each open painted tile elsewhere (never fewer
##            than today's half); the others sweep the two rings
##
## In every rule painted tiles beside the patch still come first, and a group with no other
## open order sweeps its two rings as today.

var policy := "base"
var local_budget := 1
var _closing := false


func _completed_patch(seed: int, z: Dictionary, seen: Dictionary) -> int:
	if policy == "base":
		return super(seed, z, seen)
	_closing = true
	var n: int = super(seed, z, seen)
	_closing = false
	var fresh: Array = []
	for u: Dictionary in units:
		if not u.has("sweep_near") or u.has("f176"):
			continue
		u["f176"] = local_budget
		u.erase("last_local")
		u.erase("return_to_orders")
		fresh.append(u)
	if policy == "sized" and not fresh.is_empty():
		# One cleaner for each open painted tile elsewhere, at least half the group as today.
		var open := 0
		for c: int in zone_for("clean", int(fresh[0].hub)):
			if cells.is_dirty(c) and not _claimed.has(c):
				open += 1
		var go := mini(fresh.size(), maxi(open, fresh.size() >> 1)) if open > 0 else 0
		for i: int in go:
			_leave_patch(fresh[i])
	return n


func _leave_patch(u: Dictionary) -> void:
	if _closing:
		return  # the split of today's rule: this policy decides instead
	u.erase("f176")
	super(u)


func _claim_beside(u: Dictionary, here: int) -> int:
	if policy == "base" or not u.has("sweep_near") or u.has("stay_at"):
		return super(u, here)
	u.erase("last_local")
	u.erase("return_to_orders")
	var zone := zone_for("clean", int(u.hub))
	var waiting := _open_paint(zone)
	if policy == "preempt" and waiting:
		# Painted tiles beside the patch are part of `zone`, so they are still taken first
		# by the ordinary search once the cleaner is free.
		_leave_patch(u)
		return -1
	if policy == "bounded" and waiting and int(u.get("f176", 0)) <= 0:
		_leave_patch(u)
		return -1
	var c: int = super(u, here)
	if c >= 0 and not zone.has(c):
		u["f176"] = int(u.get("f176", 0)) - 1
	return c
