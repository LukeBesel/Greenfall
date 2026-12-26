extends RefCounted
## What the acts that bolt something onto a landmark share: its own frame, its kind, its paint and
## the light the sky gives (act_horn.gd, act_spray.gd).


## The base's art-kit landmark, null where the planet built its own.
static func node_of(a: WakeAct) -> HubLandmarkNode:
	if a.purpose == null:
		return a.opts.get("_node") as HubLandmarkNode
	var p: SitePrefab = a.purpose.sm.prefab(a.site)
	var todo: Array[Node] = []
	if p:
		todo.append(p)
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is HubLandmarkNode:
			return n
		todo.append_array(n.get_children())
	return null


static func kind_of(a: WakeAct, n: HubLandmarkNode) -> String:
	if a.opts.has("kind"):
		return str(a.opts["kind"])
	if n:
		return n.kind
	return WakeMoment.kind_of(HubPlan.entry(a.purpose.planet, a.site)) if a.purpose else "any"


## The landmark's own frame: origin on the ground under it, y up, +z its front, where the wake
## console is. An act stands at the console, so what it adds to the landmark goes in here.
static func frame(a: WakeAct, n: HubLandmarkNode) -> Transform3D:
	if n:
		return n.global_transform.orthonormalized()
	var axis: Vector3 = a.foot + (a.top - a.foot).slide(a.up)
	var front: Vector3 = a.foot - axis
	if front.length() < 0.5:
		front = a.global_basis.z * -1.0
	return Transform3D(SphereMath.basis_from_up_fwd(a.up, -front.normalized()), axis)


static func palette(a: WakeAct, kind: String) -> Dictionary:
	var pal: Dictionary = HubLandmarks.language()
	var c: Dictionary = HubLandmarks.kind_cfg(kind, a.purpose.planet if a.purpose else "")
	for role: String in ["main", "accent"]:
		pal[role] = str(a.opt(role, c.get(role, pal.get(role, "cream"))))
	return pal


static func part(b: KitMesh.Builder, name_: String, to: Node3D) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b)
	mi.name = name_
	to.add_child(mi)
	return mi


## The solid surface under a place, or its own height when nothing near is there to stand on.
static func floor_at(a: WakeAct, p: Vector3, reach: float = 0.7) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + a.up * reach, p - a.up * reach, PhysLayers.WORLD)
	var hit: Dictionary = a.get_world_3d().direct_space_state.intersect_ray(q)
	return p if hit.is_empty() else p + a.up * ((hit["position"] as Vector3) - p).dot(a.up)


## What water and wet ground mirror just now: SphereWater's own reading of the sky.
static func sky(a: WakeAct) -> Dictionary:
	var w: World3D = a.get_world_3d()
	var env: Environment = w.environment if w else null
	var sm: ShaderMaterial = env.sky.sky_material as ShaderMaterial if env and env.sky else null
	return SphereWater.sky_params(sm, a.get_viewport().get_camera_3d())


## By night it still catches the moon: water that mirrored only the black sky was not there at all.
static func light(m: ShaderMaterial, p: Dictionary) -> void:
	if p.has("sky_hor"):
		p["sky_hor"] = (p["sky_hor"] as Vector3).max(Vector3(0.27, 0.33, 0.4))
		p["sky_zen"] = (p["sky_zen"] as Vector3).max(Vector3(0.12, 0.17, 0.24))
	for k: String in ["sky_zen", "sky_hor", "sun_dir", "sun_col", "sun_vis"]:
		if p.has(k):
			m.set_shader_parameter(k, p[k])


## The first of these sounds the game has.
static func say(a: WakeAct, names: Array[String], at: Vector3, pitch: float = 1.0, db: float = 0.0) -> void:
	for n: String in names:
		if a.sound(n, at, pitch, db):
			return
