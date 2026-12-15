extends "res://systems/fable/f060/signal_session.gd"
## [F060] Three wrong versions of the session, each the kind of shortcut the checks exist to
## catch. Used only by tests/test_fable_060.gd to show the checks fail when they should.

var fault: String = ""


func apply(event: Dictionary, work: Callable, stage: Callable) -> Dictionary:
	var out: Dictionary = super.apply(event, work, stage)
	var m: SignalMask = live_mask()
	match fault:
		"forget":   # what is out of signal is dropped: a shrink destroys earned ground and orders
			for c: Variant in remembered.keys():
				if not m.sees_cell(int(c)):
					remembered.erase(c)
			for id: Variant in orders.keys():
				if not m.sees_cell(int(orders[id]["cell"])):
					orders.erase(id)
		"peek":     # remembered hexes are refreshed from the world even when out of signal
			for c: Variant in remembered.keys():
				remembered[c] = bool(work.call(int(c)))
		"level":    # the test radius is stored as a lower level
			if str(event.get("type", "")) == "test_radius" and float(event.get("m", -1.0)) >= 0.0:
				earned_level = 0
				_stale = true
	return out
