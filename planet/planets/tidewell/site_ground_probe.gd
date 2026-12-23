class_name TideGroundProbe
extends Node
## [planet-tidewell] Dev: `--tide-ground[=S]` (with `--planet-start=tidewell --orbit-planet=tidewell`,
## and `--orbit-hop=1,2,... --hop-skip` for the far bases). Every S seconds (default 3) prints
## where Lumi stands at the Tidewell base he is nearest to:
##   [tide-ground] hub_stilts#0 local (x, y, z)  base y B  over collider A m (ride R)  gap G m
##     deck D (what the ray under him hit, its top in site metres)  planet ground P m under him
## gap = how far his hover base is over the surface that holds him (0 = he stands on it);
## base y - deck = the same seen from the site (a deck is at TideSite.BERTH_Y, the sea at SEA_Y).
## Once per base it also lists the SitePrefab's anchors (after the shared yard code moved them) and,
## with `--tide-ground-cells`, a 5 m map of the planet's own cells under the base (~ water, . land).

var _t: float = 0.0
var _every: float = 3.0
var _last := Vector3.ZERO


static func attach_once(tree_node: Node) -> void:
	var root: Node = tree_node.get_tree().root
	if root.has_node("TideGroundProbe"):
		return
	var p := TideGroundProbe.new()
	p.name = "TideGroundProbe"
	p._every = maxf(DevHooks.get_f("tide-ground", 3.0), 0.5)
	root.add_child.call_deferred(p)


func _physics_process(delta: float) -> void:
	var lumi: Patch = get_tree().get_first_node_in_group("patch") as Patch
	if lumi == null or lumi.sphere_motor == null:
		return
	var moved: bool = lumi.global_position.distance_to(_last) > 30.0
	_last = lumi.global_position
	_t += delta
	if moved:
		_t = _every - 1.0  # a landing: report once he has settled
		return
	if _t < _every:
		return
	_t = 0.0
	print(line(lumi))
	_anchors(lumi)


var _dumped: Dictionary = {}


## Once per base: where its SitePrefab's anchors stand (site metres), after the shared yard code
## has moved them clear.
func _anchors(lumi: Patch) -> void:
	for n: Node in get_tree().get_nodes_in_group("tide_sites"):
		var sp: SitePrefab = n.get_parent().get_parent() as SitePrefab if n.get_parent() else null
		if sp == null or _dumped.has(sp.get_instance_id()) or (n as Node3D).global_position.distance_to(lumi.global_position) > 80.0:
			continue
		_dumped[sp.get_instance_id()] = true
		var out := PackedStringArray()
		for nm: String in sp.anchor_names():
			var o: Vector3 = sp.anchor_local(nm).origin
			out.append("%s(%.1f, %.1f y %.2f)" % [nm, o.x, o.z, o.y])
		print("[tide-ground] %s#%d anchors: %s" % [(n as TideSite).site_id, int((n as TideSite).hub.get("site", -1)), ", ".join(out)])
		# The planet's own cells under the base, 5 m a character (north up): ~ water, . land.
		var so: Node = get_tree().root.find_children("*", "SliceOrbit", true, false).front()
		var globe: Node = so.get("globe") if so else null
		if not DevHooks.has("tide-ground-cells") or globe == null or globe.get("field") == null or globe.get("grid") == null:
			continue
		for iz: int in range(-9, 10):
			var row: String = ""
			for ix: int in range(-9, 10):
				var wp: Vector3 = (n as Node3D).global_transform * Vector3(ix * 5.0, 0, iz * 5.0)
				row += "~" if globe.get("field").is_water(globe.get("grid").cell_at(wp)) else "."
			print("[tide-ground] cells %s" % row)


static func line(lumi: Patch) -> String:
	var m: SphereMotor = lumi.sphere_motor
	var site: TideSite = null
	for n: Node in lumi.get_tree().get_nodes_in_group("tide_sites"):
		var s: TideSite = n as TideSite
		if s and (site == null or s.global_position.distance_to(lumi.global_position) < site.global_position.distance_to(lumi.global_position)):
			site = s
	if site == null:
		return "[tide-ground] no Tidewell base built"
	var u: Vector3 = lumi.global_position.normalized()
	var lp: Vector3 = site.global_transform.affine_inverse() * lumi.global_position
	var base_y: float = lp.y - m.ride_height
	var space: PhysicsDirectSpaceState3D = lumi.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(lumi.global_position + u * 1.2, lumi.global_position - u * 6.0, PhysLayers.SOLID | 1, [lumi.get_rid()])
	var hit: Dictionary = space.intersect_ray(q)
	var deck: String = "nothing solid under him"
	var gap: float = m.surface.altitude(lumi.global_position) - m.ride_height
	if not hit.is_empty():
		var hl: Vector3 = site.global_transform.affine_inverse() * (hit["position"] as Vector3)
		gap = (lumi.global_position - (hit["position"] as Vector3)).dot(u) - m.ride_height
		deck = "%s top y %.2f" % [str((hit["collider"] as Node).get_path()).get_slice("/", -1) if (hit["collider"] as Node).get_parent() == null else "%s/%s" % [(hit["collider"] as Node).get_parent().name, (hit["collider"] as Node).name], hl.y]
	return "[tide-ground] %s#%d variant=%s local (%.1f, %.2f, %.1f)  base y %.2f  motor altitude %.2f (ride %.2f, %s)  gap %.2f m  under him: %s  planet ground %.2f m under him" % [
		site.site_id, int(site.hub.get("site", -1)), str(site.hub.get("variant", "-")), lp.x, lp.y, lp.z, base_y, m.altitude, m.ride_height,
		"grounded" if m.grounded else "in the air", gap, deck, m.surface.altitude(lumi.global_position)]
