extends RefCounted
## Dev: the test run of the lamp roads' surprises (--ochre-fun=roads[:kind0,kind1,..], see
## tools/ochre_fun_preview.gd; "look," first only takes a picture of each, by day). Checks where all of them stand, then goes to each and uses it.

const Plan := preload("res://planet/planets/ochre/fun/ochre_fun_roads_plan.gd")
const Thing := preload("res://planet/planets/ochre/fun/ochre_fun_roads_thing.gd")
const EYE_M: float = 1.7

var part: OchreFunPart
var p: Node
var only_look: bool = false


func run(p_part: OchreFunPart, p_p: Node, what: String) -> void:
	part = p_part
	p = p_p
	var spots: Array = part.get("spots")
	var want: int = 0
	for road: Array in Plan.ROADS:
		want += (road[3] as Array).size() + (road[4] as Dictionary).size()
	p.call("check", "%d of %d stand somewhere" % [spots.size(), want], spots.size() == want)
	for s: Dictionary in spots:
		_where(s)
	var names: PackedStringArray = what.split(",", false)
	only_look = names.has("look")
	if only_look:
		p.call("noon")
	for s2: Dictionary in spots:
		var key: String = "%s%d" % [s2["kind"], s2["i"]]
		if names.is_empty() or names.has(key) or names.has(str(s2["kind"])):
			await _visit(s2, key)
	print("[roads] %s" % JSON.stringify(part.state()))


## The log line of one: where, and whether it is seen from the lamp before.
func _where(s: Dictionary) -> void:
	var road: Array = Plan.ROADS.filter(func(r: Array) -> bool: return int(part.call("_road", r[0])) == int(s["road"]))[0]
	var line: PackedVector3Array = part.call("_walk", s["road"], road)
	var at: int = int(part.call("lamp_point", s["road"], road, int(s["lamp"])))
	var land: OchreHinter = part.all.land
	var foot: Vector3 = (s["xf"] as Transform3D).origin
	var eye: Vector3 = land.mesh_ground(line[maxi(at - OchreLampLine.EVERY, 0)])
	eye += eye.normalized() * EYE_M
	var top: Vector3 = foot + foot.normalized() * 1.5
	var least: float = INF
	for k: int in range(1, 20):
		var q: Vector3 = eye.lerp(top, k / 20.0)
		least = minf(least, q.length() - land.mesh_ground(q.normalized()).length())
	print("[roads] %-10s road %s lamp %2d/%d, %4.1f m past it, seen from the lamp before: %s (%.1f m over the ground)" % ["%s%d" % [s["kind"], s["i"]],
		road[0], s["lamp"], range(OchreLampLine.FIRST, line.size() - 2, OchreLampLine.EVERY).size(), land.mesh_ground(line[at]).distance_to(foot), "yes" if least > 0.0 else "NO", least])


func _visit(s: Dictionary, key: String) -> void:
	var xf: Transform3D = s["xf"]
	var lumi: Patch = p.get("lumi")
	await p.call("go", xf * Vector3(0, 0, 7.0), 0.2)
	for k: int in 12:
		if s["node"] != null:
			break
		await p.call("wait", 0.4)
	var t: Thing = s["node"]
	p.call("check", "%s is there" % key, t != null)
	if t == null:
		return
	if only_look:
		await p.call("wait", 1.2)
		await _look(t, key)
		return
	await p.call("wait", 2.2)
	await p.call("picture")  # as the player sees it, coming from the lamp
	await _look(t, key)
	match str(s["kind"]):
		"strip":
			var bars: Array = s["bars"]
			for b: Array in bars:
				var g: Vector3 = part.all.land.mesh_ground(b[0])
				lumi.place_on_sphere(g + g.normalized() * 0.6 + (b[1] as Vector3) * 0.5, b[1])
				await p.call("wait", 0.15)
			await p.call("wait", 2.5)
			p.call("check", "%s was played" % key, _found(key))
		"scales":
			for k: int in 2:
				await _stand(t, Vector3.ZERO, 3.2)
				if k == 0:
					await _look(t, key)
				await _stand(t, Vector3(0, 0, 5.0), 1.2)
			p.call("check", "it weighed twice", t.got() == 2)
		"skittles":
			for x: float in [0.0, -0.5, 0.5, -0.9, 0.9, 0.0]:
				for z: float in [-0.9, -1.6, -2.3]:
					await _stand(t, Vector3(x, 0, z), 0.35)
			await p.call("wait", 0.8)
			p.call("check", "one pin at most is left", (t.get("_down") as PackedByteArray).count(1) >= 9)
			await _stand(t, Vector3(1.6, 0, 4.5), 0.8)
			await _look(t, key)
		"count":
			await _stand(t, Vector3(0, 0, 15.0), 0.8)
			await _stand(t, Vector3(0, 0, 4.0), 3.4)
			p.call("check", "%s ticked" % key, _found(key) and (not t.last or t.got() == 1))
			if t.last:
				await _look(t, key)
		_:
			await _press_all(t, key)


func _found(key: String) -> bool:
	return (part.state().get("found", []) as Array).has(key)


## Uses it with E as often as it lets him, at most four times.
func _press_all(t: Thing, key: String) -> void:
	if not t.has_use():
		p.call("check", "%s was found" % key, _found(key) or str(t.spot["kind"]) in ["sign", "glove", "hat", "rain"])
		return
	for k: int in 4:
		if not t.has_use():
			break
		var before: int = t.got()
		var at: Vector3 = (t._uses[0] as Node3D).position
		await _stand(t, t.to_local(t._uses[0].global_position) + Vector3(0, 0, 0.4), 0.8)
		var said: String = p.call("prompt")
		await p.call("press")
		await p.call("wait", 3.2)
		if k == 0:
			await _look(t, key)
		await p.call("wait", 3.0)
		p.call("check", "%s: '%s' did something (%d > %d)" % [key, said, before, t.got()], said != "" and (t.got() != before or str(t.spot["kind"]) in ["game", "horn", "rain"]))
		if at == Vector3.INF or str(t.spot["kind"]) == "rain" or DisplayServer.get_name() != "headless":
			break


func _stand(t: Thing, local: Vector3, secs: float) -> void:
	var up: Vector3 = t.global_basis.y
	var at: Vector3 = part.all.land.mesh_ground((t.global_transform * local).normalized())
	(p.get("lumi") as Patch).place_on_sphere(at + up * 0.55, -t.global_basis.z)
	await p.call("wait", secs)


## A picture from where the player comes, and what he sees himself.
func _look(t: Thing, _key: String) -> void:
	await p.call("picture", t.global_transform * Vector3(2.4, 2.2, 5.6), t.global_transform * Vector3(0, 1.0, 0))
