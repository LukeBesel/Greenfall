extends RefCounted
## [F221] Which earned looks a player of this build can open, and why not for the rest.

const Graph := preload("res://systems/fable/f221/unlock_graph.gd")
const Scan := preload("res://systems/fable/f221/source_scan.gd")

## Counters that only using an earned look writes (RobotDesign._wear, set_part, RobotBuilder.note_build).
const USE_WRITES := {
	"stat:robot_designs_changed": ["theme:", "glow:", "livery:", "part:"],
	"stat:builder_parts_fitted": ["part:"],
	"stat:builder_full_custom": ["part:"],
	"stat:builder_maker_set": ["part:maker_shell", "part:maker_optic", "part:maker_glider"],
	"stat:builder_toppers": ["part:"],
	"stat:builder_parts_got": ["part:"],
}

var graph := Graph.new()
var scan := Scan.new()
var live: Dictionary = {}   # source -> bool
var why: Dictionary = {}    # source -> evidence line
var got: Dictionary = {}


func run() -> void:
	graph.build()
	scan.scan()
	live.clear()
	why.clear()
	var open_achievements := 0
	for a: Dictionary in Achievements.defs():
		var c: Dictionary = a.get("cond", {})
		if str(c.get("type", "")) != "achievements" and _source_live(graph._cond(c)):
			open_achievements += 1
	for n: String in graph.needs:
		if graph.kind[n] != "source" or (graph.needs[n] as Array) != [[]]:
			continue
		if n.begins_with("achievements:"):
			live[n] = open_achievements >= int(n.get_slice(":", 1))
			why[n] = "%d achievements have a live source" % open_achievements
		else:
			live[n] = _source_live(n)
	got = graph.closure(live)


func _source_live(n: String) -> bool:
	if live.has(n):
		return live[n]
	var head := n.get_slice(":", 0)
	var key := n.substr(head.length() + 1)
	var ok := true
	match head:
		"stat", "flag", "list":
			var f: Dictionary = scan.find(key)
			ok = f.state in ["written", "pattern"]
			why[n] = "%s %s" % [f.state, ", ".join(PackedStringArray(f.where))]
		"research_id":
			ok = not Research.def(key).is_empty()
			why[n] = "research project %s" % ("exists" if ok else "is not in data/research.json")
		"builder_node":
			var at: String = scan.line_with("RobotBuilder.new(")
			ok = at != ""
			why[n] = ("made at " + at) if ok else "no live script makes a RobotBuilder node"
		"unknown":
			ok = false
			why[n] = "a condition type Achievements.value_of does not know"
		_:
			why[n] = "core play"
	live[n] = ok
	return ok


func blocked() -> Array[String]:
	var out: Array[String] = []
	for n: String in graph.items():
		if not got.has(n):
			out.append(n)
	return out


func cycles() -> Array[String]:
	var uses: Dictionary = {}
	for src: String in USE_WRITES:
		var list: Array = []
		for n: String in graph.items():
			for prefix: String in USE_WRITES[src]:
				if n.begins_with(prefix):
					list.append(n)
		uses[src] = list
	# A use-only counter is not live by itself: it needs one of its items first.
	var base_live := live.duplicate()
	for src: String in USE_WRITES:
		base_live[src] = false
	return graph.self_cycles(base_live, uses)


func summary() -> Dictionary:
	var by: Dictionary = {}
	for n: String in graph.items():
		var group := n.get_slice(":", 0)
		var row: Vector2i = by.get(group, Vector2i.ZERO)
		row.y += 1
		if got.has(n):
			row.x += 1
		by[group] = row
	return by
