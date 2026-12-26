extends RefCounted
## Dev: a woken base with its machine stopped in the middle of an act, seen from the table's camera:
##   fun_preview.tscn -- --fun-look=machines_a_look --fun-act=SITE:ACT:SECONDS --fun-gap=60 --fun-shot=..
## ACT -1 is the wake show.  --fun-from=x,y,z / --fun-view=x,y,z  another camera (the base's metres)

const Part := preload("res://planet/planets/anvil/fun/machines_a.gd")
const Props := preload("res://planet/planets/anvil/fun/machines_a_props.gd")


static func looks() -> Dictionary:
	var ask: PackedStringArray = DevHooks.get_s("fun-act", "1:0:3").split(":")
	var i: int = int(ask[0])
	var t: Dictionary = Part.table(i)
	var root := Node3D.new()
	var town := Node3D.new()
	root.add_child(town)
	AnvilSites.build(town, str(HubPlan.entry("anvil", i)["prefab"]), 2, 0.25, {"hub": HubPlan.entry("anvil", i)})
	var ground: Node3D
	for c: Node in town.get_children():
		if c.has_meta("landmark"):
			ground = c as Node3D
	var stand: Node3D = Props.stand(str(t["kind"]), str(t["paint"]))
	stand.position = Vector3(t["stand"][0], 0, t["stand"][1])
	stand.rotation.y = atan2(t["stand"][0] - t["faces"][0], t["stand"][1] - t["faces"][1])
	ground.add_child(stand)
	var part: Node3D = Part.new()
	root.add_child(part)
	var cam := Camera3D.new()
	cam.fov = 58.0
	var from: Vector3 = _point("fun-from", t["from"])
	ground.add_child(cam)
	cam.transform = Transform3D(Basis.looking_at(_point("fun-view", t["view"]) - from), from)
	root.ready.connect(func() -> void:
		part.call("pose", i, ground, int(ask[1]), float(ask[2]))
		await root.get_tree().process_frame
		await root.get_tree().process_frame
		cam.make_current())
	return {"act": root}


static func _point(flag: String, else_: Array) -> Vector3:
	var v: PackedStringArray = DevHooks.get_s(flag, "").split(",", false)
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if v.size() == 3 else Vector3(else_[0], else_[1], else_[2])
