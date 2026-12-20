extends Node
## O187 driver (see probe.gd). Production objects only: SliceOrbit, its NightFerry (FieldRelics),
## SiteManager, TargetReach/YardKeepOut, Interactables. Lumi is moved by setting his position.

const TAG := "[o187]"
var _w: Node
var _so: SliceOrbit


func _ready() -> void:
	_run.call_deferred()


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _world() -> bool:
	for k: int in 900:
		var s := get_tree().current_scene
		if s != null and is_instance_valid(s) and s.get("orbit") is SliceOrbit and s.get("objectives") != null and not bool(s.get("building")):
			_w = s
			_so = s.get("orbit")
			WalkHome._bind(_so)
			await WalkHome._wait_world()
			return true
		await _secs(0.5)
	return false


func _ko() -> YardKeepOut:
	var t := TargetReach.for_world(_w)
	return t.keep_out if t else null


func _report(ferry: Node, label: String) -> void:
	var t := TargetReach.for_world(_w, true)
	var sm: SiteManager = _so.globe.site_manager
	var ko := _ko()
	print("%s --- %s  keep-out version %d" % [TAG, label, ko.version if ko else -1])
	for e: Dictionary in ferry.trail:
		var p: Vector3 = e.pos
		var near_i := -1
		var near_d := INF
		for i: int in sm.sites.size():
			var c: Vector3 = (sm.sites[i]["transform"] as Transform3D).origin
			var d := p.normalized().angle_to(c.normalized()) * _so.globe.terrain.R
			if d < near_d:
				near_d = d
				near_i = i
		var line := "%s relic %s planned spot why='%s' nearest hub %d at %.0f m" % [TAG, e.info.id, t.why(p.normalized()), near_i, near_d]
		if e.has("node") and is_instance_valid(e.node):
			var np: Vector3 = (e.node as Node3D).global_position
			line += " | placed node why='%s' reach='%s' %.1f m from plan" % [t.why(np.normalized()), t.reach(np), np.distance_to(p)]
		print(line)


func _run() -> void:
	if not await _world():
		print("%s FAIL no world" % TAG)
		get_tree().quit(2)
		return
	WalkHome._base_state()
	await _secs(3.0)
	var ferry := _so.get_node_or_null("NightFerry")
	if ferry == null:
		print("%s FAIL no NightFerry" % TAG)
		get_tree().quit(2)
		return
	_report(ferry, "planned")
	var patch := _w.get("patch") as Node3D
	# Walk the lane relic by relic (teleport near each, let the town stream), farthest last.
	for e: Dictionary in ferry.trail.duplicate():
		var p: Vector3 = e.pos
		var ver0 := _ko().version
		patch.global_position = p + p.normalized() * 1.5 + SphereGrid.frame(p.normalized()).x * 30.0
		await _secs(1.0)
		var placed := e.has("node")
		var ver_at_place := _ko().version
		await _secs(25.0)
		print("%s %s placed=%s ko version before=%d at place=%d after 25 s=%d" % [TAG, e.info.id, placed, ver0, ver_at_place, _ko().version])
		_report(ferry, "after walking to " + str(e.info.id))
	get_tree().quit(0)
