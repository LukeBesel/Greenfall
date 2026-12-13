extends GutTest
## CHECK-verdance-crane_court-restored (issue #98, Claude QA). The probe
## (tools/claude/check_vd_steps.gd, docs/qa/claude/CHECK-verdance-crane_court-restored.md) found
## that at Crane Court the built Bot Bay's E point is "solid" to TargetReach at level 5 but open at
## level 2. The solid is a cylinder (r 0.46, h 0.55) in the dressing's "Thrive" layer at
## site-local (5.2, 7.8): one of StreetDressing._build_planters' five fixed planter spots. The
## layer shows at hub levels 4-5 (StreetDressing._layer_range). FarYard.SPOTS puts the Bot Bay at
## (8.0, 7.6) facing -x, so its E point is at (5.8, 7.6), 0.63 m from the planter's centre. The
## far yard and the planters both use fixed site-local spots on every kit far yard.
##
## The record: build a kit-yard dressing at level 5 (as VerdanceSite does for a restored far
## base), take every prop collider in the layers that show at that level, and ask that none of
## them is inside TargetReach's Lumi-sized probe at any FarYard machine E point (Workbench, Locker
## and Bot Bay). Expected to FAIL at c11b84d9: a regression record, not a fix.

const HUBS: Dictionary = {1: "tower_crane", 3: "water_tower", 4: "smokestack", 6: "lighthouse"}
const SEEDS: int = 2
const LEVEL: int = 5


## FarYard's machine E points, site-local (FarYard._mark: E at (0, 0, size.y / 2 + 0.9) in the
## spot's frame).
func _e_points() -> Dictionary:
	var out: Dictionary = {}
	for id: String in FarYard.ORDER:
		var sp: Array = FarYard.SPOTS[id]
		var xf := Transform3D(Basis(Vector3.UP, float(sp[1])), sp[0] as Vector3)
		out[id] = xf * Vector3(0, 0, (sp[2] as Vector2).y * 0.5 + 0.9)
	return out


## How far (on the ground plane) a collision shape's solid is from p, if it stands in the probe's
## height band (TargetReach: PROBE.y tall, centred PROBE_Y over the ground); INF if not.
func _gap(cs: CollisionShape3D, d: Node3D, p: Vector3) -> float:
	var xf: Transform3D = d.global_transform.affine_inverse() * cs.global_transform
	var lo: float = TargetReach.PROBE_Y - TargetReach.PROBE.y * 0.5
	var hi: float = TargetReach.PROBE_Y + TargetReach.PROBE.y * 0.5
	if cs.shape is CylinderShape3D:
		var c: CylinderShape3D = cs.shape
		if xf.origin.y - c.height * 0.5 > hi or xf.origin.y + c.height * 0.5 < lo:
			return INF
		return Vector2(xf.origin.x - p.x, xf.origin.z - p.z).length() - c.radius
	if cs.shape is BoxShape3D:
		var b: BoxShape3D = cs.shape
		if xf.origin.y - b.size.y * 0.5 > hi or xf.origin.y + b.size.y * 0.5 < lo:
			return INF
		var l: Vector3 = xf.affine_inverse() * Vector3(p.x, xf.origin.y, p.z)
		var q := Vector2(maxf(absf(l.x) - b.size.x * 0.5, 0.0), maxf(absf(l.z) - b.size.z * 0.5, 0.0))
		return q.length()
	return INF


func test_no_dressing_solid_on_a_far_yard_e_point_at_level_5() -> void:
	var e_pts: Dictionary = _e_points()
	var half: float = TargetReach.PROBE.x * 0.5  # the probe box's half width (0.45 m)
	var bad: Array[String] = []
	var n: int = 0
	for hub: int in HUBS:
		for k: int in SEEDS:
			var s: int = 3000 + k * 53 + hub * 7919
			var layout := CityLayout.new(s, VerdanceSite.START_EXTENT)
			var d := StreetDressing.new()
			d.kit_yard = true
			d.lm_kind_override = HUBS[hub]
			add_child_autofree(d)
			await d.build(layout, null, hub, "Test", "", LEVEL)
			n += 1
			for layer: Node in d.get_children():
				if not (layer is Node3D) or not (layer as Node3D).visible:
					continue
				for body: Node in layer.find_children("*", "StaticBody3D", true, false):
					if (body as StaticBody3D).collision_layer == 0:
						continue
					for cs: Node in body.get_children():
						if not (cs is CollisionShape3D):
							continue
						for id: String in e_pts:
							var g: float = _gap(cs, d, e_pts[id])
							if g < half:
								bad.append("hub %d seed %d: %s E point %s: a %s solid in layer '%s' is %.2f m from it (probe half width %.2f)" % [
									hub, s, id, str(e_pts[id]), (cs as CollisionShape3D).shape.get_class(), layer.name, maxf(g, 0.0), half])
			remove_child(d)
			d.free()
	for b: String in bad.slice(0, 12):
		gut.p(b)
	gut.p("%d dressing solids on a far-yard machine E point, in %d level-%d towns" % [bad.size(), n, LEVEL])
	assert_gt(n, 0, "the fixture builds kit-yard dressings")
	assert_eq(bad.size(), 0, "no dressing solid on a Workbench / Locker / Bot Bay E point at level %d (%d found)" % [LEVEL, bad.size()])
