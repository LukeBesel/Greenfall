extends Node3D
## STUB
var run: Node3D
var site: int
var id: String
var at: Array[Transform3D]
var spots: Array[Node3D] = []
func setup(p_run: Node3D, p_site: int, p_id: String, _spec: Dictionary, p_at: Array[Transform3D]) -> void:
	run = p_run; site = p_site; id = p_id; at = p_at
	for k: int in int(_spec["n"]):
		var n := Node3D.new()
		add_child(n)
		n.global_transform = at[mini(k, at.size() - 1)]
		n.global_position += n.global_basis.x * (0.0 if at.size() > 1 else 2.0 * k)
		spots.append(n)
		run.use_spot(n, 2.8, "%s   do it" % "E", func() -> void: run.finish_unit(site, "%s:%d" % [id, k]), func() -> bool: return run.work.is_now(id) and not run.unit_done(site, "%s:%d" % [id, k]))
func focus() -> Dictionary:
	for k: int in spots.size():
		if not run.unit_done(site, "%s:%d" % [id, k]):
			return {"pos": spots[k].global_position}
	return {}
