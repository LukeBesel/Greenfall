extends RefCounted
## [F051] Four gates that each leak in one way a screen could plausibly be written. The leak
## check must flag every one of them; if it passes one, the check is too weak to trust.

const SignalQuery := preload("res://systems/fable/f051/signal_query.gd")


## "12 workers (4 out of range)": the total counts hidden things.
class Totals extends "res://systems/fable/f051/signal_query.gd":
	func count(items: Array) -> int:
		return items.size()


## Clumps are made from everything, then the clumps whose middle is hidden are dropped.
class ClusterFirst extends "res://systems/fable/f051/signal_query.gd":
	func clusters(items: Array, merge_m: float) -> Array[Dictionary]:
		var open := SignalMask.new(mask.grid)
		open.add_source(Vector3.UP, open.whole_planet_m())
		var out: Array[Dictionary] = []
		for c: Dictionary in SignalQuery.new(open).clusters(items, merge_m):
			if mask.sees_dir(c["dir"]):
				out.append(c)
		return out


## The nearest of everything is found first and only then checked: a nearer hidden thing turns
## the answer into "nothing".
class NearestFirst extends "res://systems/fable/f051/signal_query.gd":
	func nearest(items: Array, from: Vector3, max_m: float = INF) -> Dictionary:
		var open := SignalMask.new(mask.grid)
		open.add_source(Vector3.UP, open.whole_planet_m())
		var got: Dictionary = SignalQuery.new(open).nearest(items, from, max_m)
		if got.is_empty() or not mask.sees_dir(got["item"]["dir"]):
			return {}
		return got


## Zoom as visibility (what the Command view's survey outline does today with command_height):
## whatever the view covers is shown, in signal or not.
class ZoomShows extends "res://systems/fable/f051/signal_query.gd":
	func in_view(items: Array, focus: Vector3, view_m: float) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for it: Variant in items:
			if mask.grid.great_circle_m(focus.normalized(), (it["dir"] as Vector3).normalized()) <= view_m:
				out.append(it)
		return out
