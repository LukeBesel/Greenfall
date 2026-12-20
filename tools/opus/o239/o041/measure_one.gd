extends RefCounted
## Verbatim from O041 (opus/O041-6762a034 @ 40635e0, tools/opus/o041/measure.gd):
## the mixes and the one-run builder, with paths moved to this copy.

const Fuzz := preload("res://tools/opus/o239/o041/order_fuzz.gd")

const MIXES := {
	"paint": {"disjoint": 3.0, "touching": 3.0, "overlap": 3.0},
	"edit": {"disjoint": 3.0, "touching": 3.0, "overlap": 3.0, "erase": 1.5, "erase_stroke": 1.0, "lumi": 1.5},
	"reload": {"disjoint": 3.0, "touching": 3.0, "overlap": 3.0, "erase": 1.0, "lumi": 1.5, "reload": 1.5},
}


static func one(g: SphereGrid, s: int, mix_name: String, n_ops: int, span: float, limit: float, parent: Node, fixed: bool = false) -> Fuzz:
	var r := RandomNumberGenerator.new()
	r.seed = s * 104729 + mix_name.hash()
	var team := Fuzz.random_team(r)
	var f := Fuzz.new()
	var crew := f.build(g, s * 31 + mix_name.length(), team["team"], int(team["haulers"]), int(team["limit"]), fixed)
	parent.add_child(crew)
	f.plan(n_ops, span, MIXES[mix_name])
	f.run(limit)
	f.set_meta("team", team)
	return f
