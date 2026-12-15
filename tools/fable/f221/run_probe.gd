extends SceneTree
## [F221] godot --headless --path . -s tools/fable/f221/run_probe.gd
## Prints every earned look that cannot be opened in this build, with the missing source.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var reach: RefCounted = load("res://systems/fable/f221/reach.gd").new()
	reach.run()
	var by: Dictionary = reach.summary()
	var groups: Array = by.keys()
	groups.sort()
	for g: String in groups:
		print("[f221] %-14s %d of %d can be opened" % [g, by[g].x, by[g].y])
	for n: String in reach.blocked():
		var miss: Array[String] = reach.graph.blockers(n, reach.got)
		var notes := PackedStringArray()
		for m: String in miss:
			notes.append("%s (%s)" % [m, reach.why.get(m, "")])
		print("[f221] BLOCKED %s  %s  <- %s" % [n, reach.graph.label.get(n, ""), "; ".join(notes)])
	for n: String in reach.cycles():
		print("[f221] CYCLE %s needs itself" % n)
	var used: Array = reach.live.keys()
	used.sort()
	for n: String in used:
		if n in reach.graph.needs and not str(reach.why.get(n, "")).begins_with("core"):
			print("[f221] source %-32s %s" % [n, reach.why.get(n, "")])
	var dead := PackedStringArray()
	for n: String in reach.live:
		if not reach.live[n]:
			dead.append(n)
	dead.sort()
	print("[f221] sources with no live writer: %s" % ", ".join(dead))
	print("[f221] crate parts (one random draw at 18 requests): %d" % reach.graph.crate_parts.size())
	quit(0)
