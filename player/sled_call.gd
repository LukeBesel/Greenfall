class_name SledCall
extends Node
## Calls the hover-sled to Lumi when it was left somewhere (Lucas, 23 Dec: "Juno and call them
## maybe to appear? or if vehicles are left you call them at a vehicle upgrade center / call
## space"). Two ways in, one function:
##   - Juno: SledCall.of(world).call_to_lumi()  (the hub's "Call vehicle" entry)
##   - the Sled Post in the yard: E there calls it to the post (systems/camp/sled_post.gd)
## The sled comes down out of the sky to open ground beside the caller and parks; E rides it as
## always. Free, with a short wait between calls. Numbers: data/patch.json "sled_call".
## A child of OrbitSites (planet/sites/orbit_sites.gd), which owns the sled.

signal arrived

var sites: OrbitSites
var flying: bool = false
var _from: Transform3D
var _to: Transform3D
var _t: float = 0.0
var _wait: float = 0.0

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json("res://data/patch.json").get("sled_call", {})
	return _cfg


static func of(world: Node) -> SledCall:
	var s: OrbitSites = OrbitSites.of(world)
	return s.get_node_or_null("SledCall") as SledCall if s else null


## Whether Juno's "Call vehicle" entry is worth showing: a sled is owned and left behind.
static func usable(world: Node) -> bool:
	var c: SledCall = of(world)
	return c != null and c.reason() == ""


## Calls it to Lumi from anywhere on this planet. False when it can't come (reason() says why).
static func call_here(world: Node) -> bool:
	var c: SledCall = of(world)
	return c != null and c.call_to_lumi()


func _lumi() -> Patch:
	return sites.so.w.get("patch") as Patch if sites and sites.so else null


## "" when the sled can be called to `at` (Lumi when not given), else a line for the player.
func reason(at: Vector3 = Vector3.INF) -> String:
	var sled: HoverSled = sites.sled if sites else null
	var lumi: Patch = _lumi()
	if sled == null or lumi == null or HoverSled.owned_tier() <= 0:
		return tr("No hover-sled yet. Buy one at the workbench.")
	if sled.mounted:
		return tr("You are riding it.")
	if flying or _wait > 0.0:
		return tr("The hover-sled is on its way.")
	if sites.hop != null and sites.hop.flying or sites.so.w.get("launching") == true or lumi.cine_hold:
		return tr("Not now.")
	var want: Vector3 = lumi.global_position if at == Vector3.INF else at
	if sled.global_position.distance_to(want) < float(cfg().get("min_m", 12.0)):
		return tr("The hover-sled is right here.")
	return ""


func call_to_lumi() -> bool:
	var lumi: Patch = _lumi()
	if lumi == null or reason() != "":
		return false
	var side: Vector3 = lumi.global_basis.x * float(cfg().get("side_m", 2.6))
	return _send(lumi.global_position + side, lumi.forward())


## Calls it to a fixed place (the Sled Post): `at` on the ground, `fwd` the way it should face.
func call_to(at: Vector3, fwd: Vector3) -> bool:
	if reason(at) != "":
		return false
	return _send(at, fwd)


func _send(want: Vector3, fwd: Vector3) -> bool:
	var sled: HoverSled = sites.sled
	var lumi: Patch = _lumi()
	var spot: Vector3 = want
	var reach: TargetReach = TargetReach.for_world(sites.so.w, true, lumi)
	if reach != null:
		spot = reach.set_down(want)  # Tidewell's bases: under the boards it was half hidden
	else:
		spot = sites.so.globe.terrain.ground(want.normalized())
	var up: Vector3 = spot.normalized()
	var f: Vector3 = (fwd - up * fwd.dot(up))
	f = f.normalized() if f.length() > 0.01 else SphereGrid.frame(up).z
	_to = Transform3D(SphereMath.basis_from_up_fwd(up, f), spot)
	# It comes in from the side it was parked on, from above: over the roofs, never through them.
	var away: Vector3 = sled.global_position - spot
	away -= up * away.dot(up)
	away = away.normalized() if away.length() > 0.5 else -f
	_from = _way_in(spot, up, away)
	_t = 0.0
	flying = true
	sled.global_transform = _from
	sled.set_calling(true)
	Audio.play("whoosh", 1.2, -10.0)
	return true


## Where it starts from: `away` when nothing solid stands on that line, else the next side round that is
## clear. In a town it came straight through the houses. With no side clear it comes from right above,
## under a roof from just below that.
## Looked at from the sky down: a look that starts at the spot leaves out whatever it touches there, and
## all the houses of a base are one body.
const SIDES: Array[float] = [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 120.0, -120.0, 150.0, -150.0, 180.0]


func _way_in(spot: Vector3, up: Vector3, away: Vector3) -> Transform3D:
	var top: Vector3 = up * float(cfg().get("drop_m", 16.0))
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()  # as wide as the sled
	ball.radius = 0.6
	q.shape = ball
	q.collision_mask = PhysLayers.SOLID
	var low: Vector3 = spot + up * 0.8
	var space := sites.so.w.get_world_3d().direct_space_state
	for deg: float in SIDES:
		var side: Vector3 = away.rotated(up, deg_to_rad(deg))
		var out: Vector3 = side * float(cfg().get("from_m", 26.0)) + top
		q.transform = Transform3D(Basis.IDENTITY, low + out)
		q.motion = -out
		# The last metre and a half may touch what stands beside the spot.
		if space.cast_motion(q)[0] >= 0.95 and space.intersect_shape(q, 1).is_empty():
			return Transform3D(SphereMath.basis_from_up_fwd(up, -side), spot + out)
	var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(low, low + top, PhysLayers.SOLID))
	if not roof.is_empty():
		top = up * maxf(((roof["position"] as Vector3) - spot).dot(up) - 1.2, 0.0)
	return Transform3D(SphereMath.basis_from_up_fwd(up, -away), spot + top)


## Where the sled comes down while it is `flying` (a save keeps this, not the spot in the air).
func landing() -> Transform3D:
	return _to


func _process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	if not flying:
		return
	var sled: HoverSled = sites.sled if sites else null
	if sled == null or sled.mounted:
		flying = false
		return
	_t = minf(1.0, _t + delta / maxf(float(cfg().get("arrive_s", 2.4)), 0.1))
	var k: float = 1.0 - pow(1.0 - _t, 3.0)  # fast in, soft landing
	var at: Vector3 = _from.origin.lerp(_to.origin, k)
	var b: Basis = _from.basis.slerp(_to.basis, smoothstep(0.35, 1.0, _t))
	sled.global_transform = Transform3D(b, at)
	if _t >= 1.0:
		flying = false
		_wait = float(cfg().get("cooldown_s", 6.0))
		sled.global_transform = _to
		sled.set_calling(false)
		Audio.play("click", 0.8, -8.0)
		arrived.emit()
