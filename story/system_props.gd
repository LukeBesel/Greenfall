class_name SystemProps
extends RefCounted
## [home] Props for the Homeward cinematics on a SpaceStage (story/space_stage.gd): the other four
## planets of the Verdance system hanging far off in the starfield (data/homeward.json colours,
## lit or still dusty), and a rocket model for the space shots.


## Adds the system's other planets around `center` (stage space set). `restored`: planet id -> 0..1.
static func add_planets(stage: SpaceStage, center: Vector3, restored: Dictionary = {}) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var root: Node3D = stage.root_of("space")
	var ps: Array = Homeward.planets()
	for k: int in range(1, ps.size()):
		var d: Dictionary = ps[k]
		var col: Array = d.get("color", [0.5, 0.5, 0.5])
		var c := Color(float(col[0]), float(col[1]), float(col[2]))
		var g: float = float(restored.get(str(d["id"]), 0.0))
		var m := StandardMaterial3D.new()
		m.albedo_color = c.lerp(Color(0.42, 0.4, 0.36), 0.45 * (1.0 - g)).lerp(Color(0.3, 0.55, 0.3), 0.25 * g)
		m.roughness = 0.85
		m.emission_enabled = true
		m.emission = m.albedo_color
		m.emission_energy_multiplier = 0.06 + 0.12 * g
		var mi := MeshInstance3D.new()
		mi.mesh = ProcMesh.sphere(1.0, 32, 16)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a: float = -0.9 + k * 0.55
		var dist: float = 260.0 + k * 90.0
		mi.position = center + Vector3(sin(a) * dist, 40.0 + k * 14.0, -cos(a) * dist)
		mi.scale = Vector3.ONE * (9.0 + float(d.get("orbit", 1.0)) * 2.0)
		mi.name = "Planet_%s" % str(d["id"])
		root.add_child(mi)
		out.append(mi)
	return out


## The ship for the space shots: [ship] the Mk VII Homeward (seed vault, light banners), engines lit.
## Turn it with ShipModel.face_along (its nose is +Z).
static func add_rocket(stage: SpaceStage, pos: Vector3) -> RocketModel:
	var r := RocketModel.new()
	stage.root_of("space").add_child(r)
	r.build(7)
	r.set_legs(0.0)
	r.position = pos
	if r.plume:
		r.plume.power = 1.0
	return r


const WAKE_SIZE := 0.26
## Further aft the outboard drives cover the flank.
const WAKE_AFT_Z := 6.5
const WAKE_HALO := 1.25


## Green running lights along the ark's hull: the Cradle waking up (k 0..1). They come on one after
## the other from the far ends of the hull towards the docking bay, each growing to full size. With
## the film time `t` a slow swell keeps running the same way once they are on: follow the lights.
static func wake_ark(ark: CradleShip, k: float, t: float = 0.0) -> void:
	var holder: Node3D = ark.get_node_or_null("HomeWake") as Node3D
	if holder == null:
		holder = _wake_lights(ark)
	var spots: Array[Vector3] = holder.get_meta("spots")
	var bulbs: MultiMesh = (holder.get_child(0) as MultiMeshInstance3D).multimesh
	var halos: MultiMesh = (holder.get_child(1) as MultiMeshInstance3D).multimesh
	for i: int in spots.size():
		var on: float = wake_level(k, float(i) / spots.size())
		var swell: float = 0.5 + 0.5 * sin((absf(spots[i].z - CradleShip.DOCK_Z) + t * 9.0) * 0.3)
		bulbs.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * WAKE_SIZE * on), spots[i]))
		halos.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * WAKE_HALO * on * lerpf(0.6, 1.0, swell)), spots[i]))


## How far the light at `order` (0 first, 1 last) has come on when the ark is `k` awake.
static func wake_level(k: float, order: float) -> float:
	return smoothstep(0.0, 1.0, clampf((k * 1.12 - order) / 0.12, 0.0, 1.0))


static func _wake_lights(ark: CradleShip) -> Node3D:
	var holder := Node3D.new()
	holder.name = "HomeWake"
	ark.add_child(holder)
	var spots: Array[Vector3] = []
	for p: Vector3 in ark.wake_points():
		if p.z < WAKE_AFT_Z:
			spots.append(p)
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return absf(a.z - CradleShip.DOCK_Z) > absf(b.z - CradleShip.DOCK_Z))
	holder.set_meta("spots", spots)
	for halo: bool in [false, true]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ProcMesh.sphere(1.0, 20, 12) if halo else ProcMesh.sphere(1.0, 10, 6)
		mm.instance_count = spots.size()
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = SpaceStage.glow_mat(Color(0.3, 1.0, 0.45), 3.2, 0.4) if halo else Mats.lamp(Color(0.4, 1.0, 0.52), 1.8)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
	return holder
