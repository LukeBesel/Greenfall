extends GutTest
## CHECK-verdance-crane_court-sleeping (issue #98, Claude QA). Q04 saw "an unidentified dark
## column" hide Lumi and the wake console at Crane Court. Traced in play
## (tools/claude/check_vd_steps.gd, docs/qa/claude/CHECK-verdance-crane_court-sleeping.md): it is
## the left leg of StreetDressing's billboard (_build_billboard: a 0.45 x 6 m steel post, a 0.8 x
## 6 m PROP collider, the 15 m frame 6-12.5 m up), standing 1.11 m from the Tower Crane's E point,
## between the play camera and Lumi. Both are placed in the Base layer by StreetDressing and
## neither looks at the other: the billboard is placed first (block (0,-1)'s far sidewalk, junk
## hexes only), then the kit landmark (_build_landmark -> _far_spot / _spot_blocked: junk hexes
## and BUILDING surface only), so the landmark and its console can land under the billboard.
##
## These tests build the dressing alone, as VerdanceSite does (CityLayout.new(seed, START_EXTENT),
## no field, kit yard, the hub's landmark kind), over a sweep of town seeds, and ask that no
## billboard leg stands within reach of the wake console's E point or inside the landmark's
## footprint. Expected to FAIL at c11b84d9 (a regression record, not a fix).

const LEG := Vector3(0.8, 6.0, 0.8)  # the billboard leg's solid (street_dressing.gd _build_billboard)
const E_CLEAR_M: float = 2.5  # a post this near the E point stands in the play camera's view of Lumi
const SEEDS: int = 40
## Verdance far hubs with a kit landmark (data/planets.json hubs[]): site index -> landmark kind.
const HUBS: Dictionary = {1: "tower_crane", 3: "water_tower", 4: "smokestack", 6: "lighthouse"}


func _dress(seed_value: int, hub: int, kind: String) -> StreetDressing:
	var layout := CityLayout.new(seed_value, VerdanceSite.START_EXTENT)
	var d := StreetDressing.new()
	d.kit_yard = true
	d.lm_kind_override = kind
	add_child_autofree(d)
	d.build(layout, null, hub, "Test", "", 1)
	return d


## [leg positions (dressing-local, y = 0)], the landmark centre, its E point, its foot radius.
func _measure(d: StreetDressing) -> Dictionary:
	var legs: Array[Vector3] = []
	var props: Node = d.get_node_or_null("Base/Props")
	if props:
		for cs: Node in props.get_children():
			if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D \
					and ((cs as CollisionShape3D).shape as BoxShape3D).size.is_equal_approx(LEG):
				var p: Vector3 = (cs as Node3D).position
				legs.append(Vector3(p.x, 0, p.z))
	var lm: Node3D = d.get("_lm_node") as Node3D
	var c: Vector3 = lm.position if lm else Vector3.INF
	var e: Vector3 = d.get("_lm_pos")
	return {"legs": legs, "centre": Vector3(c.x, 0, c.z), "e": Vector3(e.x, 0, e.z),
		"foot": HubLandmarks.foot(str(d.get("_lm_kind")), "verdance")}


func test_measure_one() -> void:
	# The fixture builds at all: a kit landmark and two billboard legs.
	var d := _dress(4471 + 1 * 7919, 1, "tower_crane")
	var m: Dictionary = _measure(d)
	assert_not_null(d.get("_lm_node"), "a kit landmark")
	assert_eq((m["legs"] as Array).size(), 2, "two billboard legs")


func test_billboard_leg_never_at_the_wake_console() -> void:
	var bad: Array[String] = []
	var n: int = 0
	for hub: int in HUBS:
		for k: int in SEEDS:
			var s: int = 1000 + k * 37 + hub * 7919
			var d := _dress(s, hub, HUBS[hub])
			var m: Dictionary = _measure(d)
			n += 1
			for leg: Vector3 in m["legs"]:
				var de: float = leg.distance_to(m["e"])
				var dc: float = leg.distance_to(m["centre"])
				if de < E_CLEAR_M or dc < float(m["foot"]):
					bad.append("hub %d %s seed %d: billboard leg at (%.2f, %.2f) is %.2f m from the E point, %.2f m from the centre (foot %.2f)" % [
						hub, HUBS[hub], s, leg.x, leg.z, de, dc, float(m["foot"])])
			remove_child(d)
			d.free()
	for b: String in bad.slice(0, 12):
		gut.p(b)
	gut.p("%d of %d towns put a billboard leg at the wake console or in the landmark's footprint" % [bad.size(), n])
	assert_eq(bad.size(), 0, "no billboard leg at a wake console (%d of %d towns)" % [bad.size(), n])

