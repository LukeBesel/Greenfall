extends SceneTree
## Audit probe (no game edits): boots the game, waits for the Verdance crew, then marks yard
## builds as built (as YardBuilds.build does) and reports whether each newly solid model's
## collision ends up in the crew's obstacle circles / blocked route cells.
## Run: godot --headless --path . -s res://tools/audit/probe_yard_walls.gd -- --fresh --orbit --no-intro --hop-skip

const IDS: Array[String] = ["radio", "lamps"]
var _t: float = 0.0
var _stage: int = 0
var _slice: Node
var _wait: float = 0.0
var YB

func _initialize() -> void:
	change_scene_to_file.call_deferred(ProjectSettings.get_setting("application/run/main_scene"))

func _find_slice() -> Node:
	for n: Node in root.find_children("*", "", true, false):
		if n.get("crews") != null and is_instance_valid(n.get("crews")) and n.get("crews").get("crew") != null:
			return n
	return null

func _covered(crew, body: StaticBody3D) -> Array:
	# Is the body's centre inside any obstacle circle, and is its cell blocked?
	var d: Vector3 = crew.surface.up_at(body.global_position)
	var inside := false
	for k: Variant in crew._site_obs:
		for ob: Array in crew._site_obs[k]:
			if (ob[0] as Vector3).angle_to(d) * crew.surface.radius <= float(ob[1]):
				inside = true
	var cell: int = crew.grid.cell_at(d)
	return [inside, crew.blocked.has(cell)]

func _process(delta: float) -> bool:
	_t += delta
	if _t > 420.0:
		print("[probe] TIMEOUT stage=%d" % _stage)
		return true
	if _stage == 0:
		_slice = _find_slice()
		YB = load("res://systems/camp/yard_builds.gd")
		if _slice:
			_stage = 1
			_wait = _t + 20.0
	elif _stage == 1 and _t > _wait:
		var crew = _slice.get("crews").get("crew")
		var n := 0
		for k: Variant in crew._site_obs:
			n += (crew._site_obs[k] as Array).size()
		print("[probe] crew up at %.0fs, obstacle groups=%s circles=%d blocked=%d" % [_t, crew._site_obs.keys(), n, crew.blocked.size()])
		var ys: Node = root.find_child("YardSite", true, false)
		_report(crew, ys, "before")
		root.get_node("GameState").world["telescope"] = {"built": true}
		var bf = load("res://robots/fabricator/bot_fabricator.gd")
		bf.state(bf.planet_of(_slice.get("w")))["built"] = true
		for id: String in IDS:
			YB.mark_built(id)
			YB.events.built.emit(id)
		_stage = 2
		_wait = _t + 15.0
	elif _stage == 2 and _t > _wait:
		var crew2 = _slice.get("crews").get("crew")
		_report(crew2, root.find_child("YardSite", true, false), "after-build")
		return true
	return false

func _report(crew, ys: Node, tag: String) -> void:
	if ys == null:
		print("[probe] no YardSite")
		return
	for key: String in ["_composter", "_radio", "_nursery", "_telescope", "_fabricator"]:
		var m: Node3D = ys.get(key) as Node3D
		if m == null:
			print("[probe] %s %s: none" % [tag, key])
			continue
		var bodies := m.find_children("*", "StaticBody3D", true, false)
		var live := 0
		var cov := 0
		var blk := 0
		for b: StaticBody3D in bodies:
			var on := false
			for c: Node in b.get_children():
				if c is CollisionShape3D and not (c as CollisionShape3D).disabled:
					on = true
			if not on:
				continue
			live += 1
			var r := _covered(crew, b)
			cov += int(r[0])
			blk += int(r[1])
		print("[probe] %s %s visible=%s bodies=%d solid=%d in_obstacles=%d cell_blocked=%d" % [tag, key, m.visible, bodies.size(), live, cov, blk])
