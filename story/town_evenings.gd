class_name TownEvenings
extends Node3D
## A finished town has something to celebrate (data/town_evenings.json). When all the land of a
## Verdance base is clean, its crew waits by the landmark with bunting, party food and one gnome,
## for as long as it takes Lumi to come by. E joins in: a small dance, a line from Juno and a group
## photo. The bunting and the photo stay for good. At half clean a washing line goes up by the pad.
## For fun only: no step, goal or stat counts it, and it pays what a curiosity pays.
##
## The robots are stand-ins (RobotVisual at the crew's own kinds and upgrade looks): the real crew
## has ridden on to dirtier bases, or is still at work. They exist only while Lumi is near.
## Hosted per hub by the hub frame (planet/orbit/hub_frame.gd), like the easter eggs.
## GameState.flags.town_evenings {site: {half_due, half, due, told, done, spot, line, n}}.
## Dev: --town-party[=ID] stages the party of town ID (default: this base's own) at this base and puts
## Lumi in front of it; --town-party-use=S presses E there after S seconds; --town-party-half[=ID]
## the washing line. Add --town-party-cam=DIST,PITCH for the view.

const PATH: String = "res://data/town_evenings.json"
const FLAG: String = "town_evenings"
const POLL_S: float = 0.5
## Room the party needs, in its own frame (x across, z deep, +z towards the pad).
const ROOM := Rect2(-3.9, -2.3, 7.8, 5.6)
const ROOM_TIGHT := Rect2(-3.6, -2.1, 7.2, 5.0)
const LINE_ROOM := Rect2(-1.9, -0.7, 3.8, 1.6)
const LEAVE_M: float = 45.0   # after the dance the party packs up once he is this far off
const HALF_SEE_M: float = 32.0
const PETALS: Array[Color] = [Color(0.86, 0.5, 0.24), Color(0.91, 0.72, 0.36), Color(0.78, 0.33, 0.24), Color(0.93, 0.8, 0.68), Color(0.6, 0.62, 0.3)]

static var _cfg: Dictionary = {}

var world: Node
var hub_index: int = 0
var def: Dictionary = {}
var trace: Node3D
var party: Node3D
var wash: Node3D
var robots: Array[Node3D] = []  # holders: {rv} as meta, standing at their places
var dance_t: float = -1.0       # seconds into the dance (-1: not dancing)
var _anchor: Node3D
var _poll: float = 0.0
var _t: float = 0.0
var _looked: Dictionary = {}    # "party" / "line": a spot was looked for this session
var _flashed: bool = false
var _music: AudioStreamPlayer3D
var _blocked: bool = false
var _dev: bool = false


# --- Data and what is saved ----------------------------------------------------------------------

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func town(site: int) -> Dictionary:
	return (cfg().get("towns", {}) as Dictionary).get(str(HubPlan.entry("verdance", site).get("id", "")), {})


static func peek(site: int) -> Dictionary:
	var all: Variant = GameState.flags.get(FLAG)
	var s: Variant = (all as Dictionary).get(str(site)) if all is Dictionary else null
	return s if s is Dictionary else {}


static func state(site: int) -> Dictionary:
	if not GameState.flags.get(FLAG) is Dictionary:
		GameState.flags[FLAG] = {}
	var all: Dictionary = GameState.flags[FLAG]
	if not all.get(str(site)) is Dictionary:
		all[str(site)] = {}
	return all[str(site)]


## A base's clean share, told by HubPurpose every few seconds. What was reached once stays reached,
## whatever blows in later.
static func note(site: int, share: float) -> void:
	if town(site).is_empty():
		return
	if share >= float(cfg().get("half_at", 0.5)) and not peek(site).get("half_due", false):
		state(site)["half_due"] = true
	if share >= 1.0 and not peek(site).get("due", false):
		state(site)["due"] = true


## The town is finished and its party still waits for Lumi.
static func waiting(site: int) -> bool:
	return bool(peek(site).get("due", false)) and not bool(peek(site).get("done", false))


## Records the party as had and pays for it, once.
static func finish(site: int) -> bool:
	if not waiting(site):
		return false
	state(site)["done"] = true
	state(site)["told"] = true
	GameState.award_scaled_cubes(float(cfg().get("cubes", 300)))
	return true


# --- In the world --------------------------------------------------------------------------------

func setup() -> void:
	def = town(hub_index)
	for f: String in ["town-party", "town-party-half"]:
		if DevHooks.has(f):
			var id: String = DevHooks.get_s(f, "1")
			def = (cfg()["towns"] as Dictionary).get(id, def)
			_dev_stage.call_deferred(f == "town-party-half")
			_dev = true
	set_process(not def.is_empty() and world != null and world.field is SphereField)


func _exit_tree() -> void:
	_end_music(false)
	_block(false)


func _process(delta: float) -> void:
	_t += delta
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_S
		_tick()
	# A dance that has begun goes on when Lumi walks off: its end gives the music back and hangs up the photo.
	if party and (dance_t >= 0.0 or (party.visible and _lumi_m(party.global_position) < 34.0)):
		_animate(delta)


func _lumi() -> Patch:
	return world.get("patch") as Patch if world else null


func _lumi_m(p: Vector3) -> float:
	var lumi := _lumi()
	return OrbitUp.ground_dist(lumi.global_position, p) if lumi else INF


func _sites() -> OrbitSites:
	return OrbitSites.of(world)


func _tick() -> void:
	var lumi := _lumi()
	if lumi == null or world.get("building") or Loader.active:
		return
	visible = not (lumi.cine_hold or StoryScene.busy(world))  # no film has a party in the background
	var st: Dictionary = peek(hub_index)
	var see: float = float(cfg().get("see_m", 70.0))
	if st.get("half_due", false):
		_tick_line(st, see)
	if not (st.get("due", false) or st.get("done", false)):
		return
	if not (HubPlan.is_home("verdance", hub_index) or HubPlan.woken(hub_index) or _dev):
		return  # its landmark still sleeps: that comes first
	var spot: Variant = _spot("spot")
	if spot == null:
		return
	var at: Vector3 = to_global((spot as Transform3D).origin)
	var m: float = _lumi_m(at)
	if trace == null and m < see and not _in_posts(spot):
		trace = TownEveningProps.trace(tr(str(def["caption"])), cfg()["flags"], maxi(4, int(st.get("n", 6))))
		_stand(trace, spot)
		_photo().visible = bool(st.get("done", false))
		print("[evenings] hub %d: bunting up, party %s" % [hub_index, "had" if st.get("done", false) else "waits"])
		_block(true)
	if waiting(hub_index):
		if party == null and trace and m < see and not ROOM.has_point(_lumi_in(spot)):
			_put_party(spot)
		if not st.get("told", false) and _may_speak():
			state(hub_index)["told"] = true
			print("[evenings] hub %d: told" % hub_index)
			var town_name: String = HubPlan.hub_name("verdance", hub_index)
			EventBus.toast.emit(tr("%s is finished. The crew is waiting by the %s.") % [town_name, HubPlan.landmark_name("verdance", hub_index)] if st.get("near", "") == "landmark"
				else tr("%s is finished. The crew is waiting near the pad.") % town_name, "story")
	elif party and dance_t < 0.0 and m > LEAVE_M:
		_pack_up()


## The line by the pad at half clean. A town that is already finished has it up without a word.
func _tick_line(st: Dictionary, see: float) -> void:
	var spot: Variant = _spot("line")
	if spot == null:
		return
	var m: float = _lumi_m(to_global((spot as Transform3D).origin))
	if wash == null and (st.get("half", false) or st.get("due", false)):
		if m < see and m > 2.5:
			state(hub_index)["half"] = true
			_put_line(spot, false)
	elif wash == null and m < HALF_SEE_M and (m > 2.5 or _dev) and _may_speak():
		state(hub_index)["half"] = true
		_put_line(spot, true)
		Audio.play_at("pop", wash.global_position, 0.8, -8.0)
		_juno_says(str(def["half"]))


## Lumi in a spot's own frame: nothing solid is put down on him, also not when a save loads him here.
func _lumi_in(spot: Transform3D) -> Vector2:
	var l: Vector3 = (global_transform * spot).affine_inverse() * _lumi().global_position
	return Vector2(l.x, l.z)


func _in_posts(spot: Transform3D) -> bool:
	var l := _lumi_in(spot)
	return absf(l.y - TownEveningProps.BACK_Z) < 1.4 and absf(absf(l.x) - TownEveningProps.HALF_W) < 1.6


func _stand(n: Node3D, at: Transform3D) -> void:
	add_child(n)
	n.transform = at
	for g: Node in n.find_children("*", "GeometryInstance3D", true, false):
		if (g as GeometryInstance3D).visibility_range_end <= 0.0:
			(g as GeometryInstance3D).visibility_range_end = 95.0


func _put_line(at: Transform3D, grow: bool) -> void:
	wash = TownEveningProps.washing_line(str(def["line"]), cfg()["flags"])
	_stand(wash, at)
	print("[evenings] hub %d: washing line up%s" % [hub_index, ", with a remark" if grow else ""])
	if grow:
		var w: Node3D = wash.get_node("Wash")
		w.scale.y = 0.02
		w.create_tween().tween_property(w, "scale:y", 1.0, 0.3 if Settings.reduced_motion else 1.2).set_trans(Tween.TRANS_SINE)
	_block(true)


func _photo() -> Node3D:
	return trace.get_node("Photo")


## Robots drive round the posts and, while it is there, the party (Decor does the same for statues).
func _block(on: bool) -> void:
	var so := world.get("orbit") as SliceOrbit if is_instance_valid(world) else null
	var crew: SphereCrew = so.crews.crew if so and so.crews else null
	if crew == null or not is_inside_tree() or (not on and not _blocked):
		return
	var circles: Array = []
	if on:
		for n: Node3D in [trace, party, wash]:
			if n == null:
				continue
			for cs: Node in n.find_children("*", "CollisionShape3D", true, false):
				var box := (cs as CollisionShape3D).shape as BoxShape3D
				if box:
					circles.append_array(SphereObstacles._circles_of((cs as CollisionShape3D).global_transform, AABB(-box.size * 0.5, box.size), crew.surface, 1.2))
	_blocked = on
	crew.set_obstacles("evening%d" % hub_index, circles, false)


# --- Where ---------------------------------------------------------------------------------------

## The saved spot, or a new one, looked for once a session. null: this base has no room for it.
func _spot(key: String) -> Variant:
	var a: Variant = peek(hub_index).get(key)
	if a is Array and (a as Array).size() >= 4:
		var p := Vector3(float(a[0]), float(a[1]), float(a[2]))
		return Transform3D(_up_basis(p) * Basis(Vector3.UP, float(a[3])), p)
	if _looked.has(key):
		return null
	var sites := _sites()
	if sites == null or sites.sm == null or sites.purpose == null:
		return null
	var pre: SitePrefab = sites.sm.prefab(hub_index)
	if pre == null or not pre.is_built:
		return null
	_looked[key] = true
	var found: Array = []
	if key == "spot":
		var lm: Dictionary = sites.purpose.landmark(hub_index)
		if not lm.is_empty():
			var foot: Vector3 = to_local(lm["pos"])
			found = _look(foot, 5.0, 24.0, ROOM)
			if found.is_empty():
				found = _look(foot, 5.0, 24.0, ROOM_TIGHT)
			state(hub_index)["near"] = "landmark"
		if found.is_empty():
			found = _look(Vector3.ZERO, 14.0, 46.0, ROOM_TIGHT)
			state(hub_index)["near"] = "pad"
	else:
		found = _look(Vector3.ZERO, 9.0, 30.0, LINE_ROOM)
	if found.is_empty():
		print("[evenings] hub %d: no room for the %s" % [hub_index, key])
		return null
	state(hub_index)[key] = found
	print("[evenings] hub %d: %s at %s" % [hub_index, key, found])
	return _spot(key)


## The nearest open ground round `mid` with `room` to spare, facing the pad: [x, y, z, yaw] or [].
## Pavement and lots first, the road only when nothing else is free.
func _look(mid: Vector3, r0: float, r1: float, room: Rect2) -> Array:
	var reach := TargetReach.for_field(world.field, get_world_3d().direct_space_state)
	var layout: CityLayout = null
	var pre: SitePrefab = _sites().sm.prefab(hub_index)
	for c: Node in pre.content.get_children() if pre.content else []:
		if c is VerdanceSite:
			layout = (c as VerdanceSite).layout
	var used: Array[Vector3] = []  # whatever Lumi can already use keeps its own room and its E
	var ia := world.get("interactables") as Interactables
	for e: Dictionary in ia._items if ia else []:
		var n: Variant = e["node"]
		if is_instance_valid(n) and (n as Node3D).is_inside_tree():
			used.append(to_local((n as Node3D).global_position))
	var hall: Rect2 = Museum.ground("verdance") if hub_index == 0 else Rect2()
	for road: bool in [false, true]:
		var r: float = r0
		while r <= r1:
			var steps: int = maxi(8, int(TAU * r / 2.0))
			for k: int in steps:
				var q := mid + Vector3.RIGHT.rotated(Vector3.UP, TAU * k / steps) * r
				if layout and (layout.surface_at(q.x, q.z) == CityLayout.Surface.ROAD) != road:
					continue
				var yaw: float = atan2(-q.x, -q.z)
				if _free(q, yaw, room, reach, used, hall):
					q.y = _ground(q)
					return [q.x, q.y, q.z, yaw]
			r += 1.5
	return []


func _free(q: Vector3, yaw: float, room: Rect2, reach: TargetReach, used: Array[Vector3], hall: Rect2) -> bool:
	var turn := Basis(Vector3.UP, yaw)
	for u: Vector3 in used:
		var l: Vector3 = turn.inverse() * (u - q)
		if room.grow(1.6).has_point(Vector2(l.x, l.z)):
			return false
	var decor := (get_parent() as HubFrame).node("Decor") as Decor if get_parent() is HubFrame else null
	var lo: float = INF
	var hi: float = -INF
	var nx: int = ceili(room.size.x / 0.9)
	var nz: int = ceili(room.size.y / 0.9)
	for ix: int in nx + 1:
		for iz: int in nz + 1:
			var p: Vector3 = q + turn * Vector3(room.position.x + room.size.x * ix / nx, 0, room.position.y + room.size.y * iz / nz)
			if hall.grow(0.5).has_point(Vector2(p.x, p.z)) and hall.has_area():
				return false
			if not reach.is_free(to_global(p).normalized()) or (decor and decor._near_anchor(p)):
				return false
			var y: float = _ground(p)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	return hi - lo < 0.3 and reach.escapes(to_global(q + turn * Vector3(0, 0, room.end.y)).normalized())


func _ground(p: Vector3) -> float:
	return to_local((world.field as SphereField).terrain.ground(to_global(Vector3(p.x, 0, p.z)).normalized())).y


func _up_basis(p: Vector3) -> Basis:
	var up: Vector3 = (global_basis.inverse() * OrbitUp.up(to_global(p))).normalized()
	return Basis(Quaternion(Vector3.UP, up))


# --- The party -----------------------------------------------------------------------------------

func _put_party(at: Transform3D) -> void:
	party = TownEveningProps.party(def)
	_stand(party, at)
	_block(true)
	_anchor = Node3D.new()
	_anchor.position = Vector3(0, 0.6, TownEveningProps.TABLE_Z)
	party.add_child(_anchor)
	var ia := world.get("interactables") as Interactables
	if ia:
		var e: Dictionary = ia.register(_anchor, float(cfg().get("use_m", 4.2)), func() -> String: return tr(str(def["prompt"])), use,
			func() -> bool: return waiting(hub_index) and dance_t < 0.0 and visible and not _planet_moment())
		e["low"] = true  # never takes E from a thing of the job
	for u: Array in _guests():
		await get_tree().process_frame  # one robot a frame
		if not is_instance_valid(party):
			return
		_put_robot(u)


## Who comes: this base's own crew first, the ones that are away before the ones in sight.
## [[type, tier], ..]
func _guests() -> Array:
	var most: Array = cfg().get("robots", [4, 5, 6, 6])
	var n: int = int(most[clampi(Settings.quality, 0, most.size() - 1)])
	if str(def.get("layout", "")) == "queue":
		n = mini(n, 5)  # as long as the bunting
	var so := world.get("orbit") as SliceOrbit
	var crew: SphereCrew = so.crews.crew if so and so.crews else null
	var units: Array[Dictionary] = []
	if crew:
		units.assign(crew.robots())
		var cell: int = int(_sites().sm.sites[hub_index]["cell"])
		var rank := func(u: Dictionary) -> int: return (0 if int(u.get("hub", -1)) == cell else 2) + (1 if u.get("bot") != null else 0)
		units.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank.call(a) < rank.call(b))
	var out: Array = []
	for u: Dictionary in units:
		if out.size() < n:
			out.append([str(u["type"]), int(u.get("tier", 0))])
	var tier: int = int(out[0][1]) if not out.is_empty() else 0
	while out.size() < 4:
		out.append(["haulbug" if out.size() % 3 == 2 else "scoopie", tier])
	return out


func _put_robot(u: Array) -> void:
	var tiers: Array = Economy.robot_tiers
	var h := Node3D.new()
	party.add_child(h)
	var rv := RobotVisual.new()
	h.add_child(rv)
	rv.build(str(u[0]), str(tiers[clampi(int(u[1]), 0, tiers.size() - 1)].get("look", "salvage")) if not tiers.is_empty() else "salvage")
	h.set_meta("rv", rv)
	robots.append(h)
	var kind: String = str(def.get("hats", ""))
	var hat := TownEveningProps.hat(kind, robots.size(), cfg()["flags"], 0.44)
	if hat:
		hat.position = rv.back_point * Vector3(0, 0.95, 0) if kind == "lifebuoy" else TownEveningProps.crown(rv) - Vector3(0, 0.03, 0)
		if kind == "flower":
			hat.scale = Vector3.ONE * 1.6
		h.add_child(hat)
	for k: int in robots.size():
		_place(k)


## Where robot k stands: along the bunting behind the table, in a queue, or round the radio.
func _place(k: int) -> void:
	var n: int = robots.size()
	var h: Node3D = robots[k]
	var look := Vector3.BACK
	match str(def.get("layout", "arc")):
		"queue":
			h.position = Vector3(2.1 - 1.3 * k, 0, -0.35)
			look = Vector3.RIGHT
		"ring":
			var a: float = lerpf(-0.62, 0.62, float(k) / maxi(1, n - 1)) * PI
			h.position = Vector3(sin(a) * 1.9, 0, 0.25 - cos(a) * 1.45)
			look = Vector3(0, 0, 0.25) - h.position
		_:
			var x: float = (k - (n - 1) * 0.5) * minf(1.2, 5.6 / maxi(1, n - 1))
			h.position = Vector3(x, 0, -0.75 + 0.07 * x * x)
			look = Vector3(-x * 0.25, 0, 2.5)
	h.rotation.y = atan2(-look.x, -look.z)  # a robot drives along its -Z
	h.set_meta("yaw", h.rotation.y)


func use() -> void:
	if party == null or dance_t >= 0.0 or not finish(hub_index):
		return
	state(hub_index)["n"] = robots.size()
	dance_t = 0.0
	_flashed = false
	print("[evenings] hub %d: the party is on (%d robots)" % [hub_index, robots.size()])
	Audio.play("pop", 1.0, -6.0)
	_start_music()
	_petals()
	var up: Vector3 = OrbitUp.up(party.global_position)
	Vfx.float_text(_anchor.global_position + up * 1.1, L10nFmt.reward(Currencies.CUBES, int(cfg().get("cubes", 300))), Color(1.0, 0.88, 0.62), 1.0, 0.8)
	_juno_says(str(def["juno"]))


func _animate(delta: float) -> void:
	var calm: bool = Settings.reduced_motion
	var total: float = float(cfg().get("dance_s", 10.0))
	var shot: float = total - 2.2
	var dance: float = 0.0
	if dance_t >= 0.0:
		dance_t += delta
		dance = clampf(dance_t / 0.6, 0.0, 1.0) * clampf((shot - 0.7 - dance_t) / 0.5, 0.0, 1.0)
		if dance_t >= shot and not _flashed:
			_flashed = true
			_flash()
		if dance_t >= total:
			dance_t = -1.0
			_end_music(true)
	for k: int in robots.size():
		var h: Node3D = robots[k]
		if h == null or not is_instance_valid(h):
			continue
		var rv: RobotVisual = h.get_meta("rv")
		rv.animate(0.0, false, delta)
		# Everybody has their own idea of the beat.
		var beat: float = _t * (3.4 + 0.25 * (k % 3)) + k * 1.3
		var hop: float = 0.0 if calm else maxf(0.0, sin(beat)) * 0.11
		var cheer: float = 0.0
		if _flashed and dance_t >= 0.0 and not calm:
			cheer = maxf(0.0, sin(clampf((dance_t - shot - 0.25) / 0.45, 0.0, 1.0) * PI)) * 0.2
		h.position.y = hop * dance + cheer
		h.rotation.z = sin(beat) * (0.05 if calm else 0.11) * dance
		h.rotation.y = float(h.get_meta("yaw")) + sin(beat * 0.5) * (0.12 if calm else 0.42) * dance
	var g := party.get_node_or_null("Gnome") as Node3D
	if g:  # the gnome does not dance. Once, he turns round.
		g.rotation.y = -0.25 + (TAU * smoothstep(0.0, 1.0, (dance_t - 4.0) / 1.2) if dance_t > 4.0 and not calm else 0.0)


## The camera goes off: one soft light, no picture taken over, and the print is up on the post.
func _flash() -> void:
	var at := party.get_node("Flash") as Node3D
	var l := EggProps.glow(Color(1.0, 0.93, 0.8), 0.0, 9.0, Vector3.ZERO)
	at.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 1.0 if Settings.reduced_motion else 2.6, 0.12)
	tw.tween_property(l, "light_energy", 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(l.queue_free)
	Audio.play_at("click", at.global_position, 0.8, -2.0)
	var pic := _photo()
	pic.visible = true
	if not Settings.reduced_motion:
		pic.scale = Vector3.ONE * 0.05
		pic.create_tween().tween_property(pic, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.5)


## Leaves and petals drifting down over everybody, in the colours of late summer.
func _petals() -> void:
	var p := CPUParticles3D.new()
	p.name = "Petals"
	p.mesh = ProcMesh.merge([ProcMesh.part(TownEveningProps.cloth(PackedVector2Array([Vector2(0, 0.085), Vector2(0.05, 0), Vector2(0, -0.085), Vector2(-0.05, 0)])))])
	p.material_override = EggProps.vc(0.8)
	p.amount = maxi(12, int(54 * Settings.particle_scale()))
	p.lifetime = 4.5
	p.one_shot = true
	p.explosiveness = 0.15
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.2, 0.3, 1.5)
	p.direction = Vector3.DOWN
	p.spread = 40.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.4
	var down: Vector3 = party.global_basis * Vector3.DOWN
	p.gravity = down * 0.22
	p.angle_max = 360.0
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.set_color(0, PETALS[0].srgb_to_linear())
	g.set_color(1, PETALS[4].srgb_to_linear())
	g.set_offset(1, 0.8)
	for k: int in [1, 2, 3]:
		g.add_point(0.2 * k, PETALS[k].srgb_to_linear())
	p.color_initial_ramp = g
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(0, 3.1, 0)
	party.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)


func _start_music() -> void:
	StorySfx.ensure()
	_music = AudioStreamPlayer3D.new()
	_music.bus = "Jukebox"  # follows the Music slider, but not the hush it asks for (as in story/eggs.gd)
	_music.stream = StorySfx.music_box()
	_music.unit_size = 5.0
	_music.max_distance = 40.0
	_music.volume_db = float(cfg().get("music_db", -7.0))
	_music.position = Vector3(0, 1.0, 0)
	party.add_child(_music)
	_music.play()
	Audio.hush_music("evening")


func _end_music(fade: bool) -> void:
	if _music == null:
		return
	Audio.unhush_music("evening")
	if fade and is_instance_valid(_music):
		var m := _music
		var tw := m.create_tween()
		tw.tween_property(m, "volume_db", -40.0, 1.6)
		tw.tween_callback(m.queue_free)
	_music = null


func _pack_up() -> void:
	var ia := world.get("interactables") as Interactables
	if ia:
		ia.unregister(_anchor)
	robots.clear()
	party.queue_free()
	party = null
	_block(true)


# --- Saying things --------------------------------------------------------------------------------

## The planet's own finish (100% of everything, its title and WREN's letter) goes first.
func _planet_moment() -> bool:
	if Homeward.hud_fraction() >= 1.0 and not Homeward.restored(0):
		return true
	var home := HomewardDirector.of(world)
	if home and (home._busy or "restored:0" in home._queue):
		return true
	var sites := _sites()
	return sites != null and sites.purpose != null and sites.purpose.title_node() != null


## Nobody is talking, no screen, film, flight, event, lesson or last story step has the player.
func _may_speak() -> bool:
	var lumi := _lumi()
	if lumi == null or lumi.cine_hold or StoryScene.busy(world) or _planet_moment() or lumi.thermal.needs_gauge() or Surprises.holds(world):
		return false
	if (world.has_method("any_screen_open") and world.any_screen_open()) or world.get("launching") == true:
		return false
	var sites := _sites()
	if sites and sites.hop and sites.hop.flying:
		return false
	var events := world.get("events") as WorldEvents
	if events and (not events.active.is_empty() or events._quiet_step()):
		return false
	var tutorial := world.get("tutorial") as Tutorial
	if tutorial and not tutorial.done():
		return false
	var ob := world.get("objectives") as Objectives
	if ob and ob.current().has("_ending"):
		return false
	var wren := world.get("wren") as Wren
	if wren and wren.queued() > 0:
		return false
	var bar := Subtitles.current
	return not Settings.subtitles_enabled or (is_instance_valid(bar) and not Subtitles.chat_up and bar.story_toast_ready())


func _juno_says(line: String) -> void:
	var d := GlimDirector.of(world)
	if d and is_instance_valid(d.bot) and not d.bot.broken:
		Subtitles.say(tr(line), "glim")
		if not Settings.reduced_motion:
			d.bot.celebrate(1.5)
	else:
		EventBus.toast.emit(tr(line), "info")


# --- Dev ------------------------------------------------------------------------------------------

func _dev_stage(half: bool) -> void:
	while world.get("building") or Loader.active or _sites() == null or _sites().purpose == null:
		await get_tree().process_frame
	await DevHooks.wait_wall_for(3.0)
	if world.get("tutorial") is Tutorial and not (world.get("tutorial") as Tutorial).done():
		(world.get("tutorial") as Tutorial).skip()
	_sites().purpose.wake(hub_index, true)
	note(hub_index, 0.5 if half else 1.0)
	var key: String = "line" if half else "spot"
	var spot: Variant = _spot(key)
	if spot == null:
		return
	var xf: Transform3D = global_transform * (spot as Transform3D)
	var lumi := _lumi()
	lumi.place_on_sphere((world.field as SphereField).terrain.ground((xf * Vector3(0.4, 0, 3.4 if half else 4.4)).normalized()), -xf.basis.z)
	var cam: SphereCam = (world.get("orbit") as SliceOrbit).cam
	var a: PackedStringArray = DevHooks.get_s("town-party-cam", "5.0,-0.3").split(",")
	var back: Vector3 = xf.basis.z.rotated(xf.basis.y.normalized(), 0.15)
	cam.frame = Basis(xf.basis.y.cross(back).normalized(), xf.basis.y.normalized(), back)
	cam.distance = float(a[0])
	if a.size() > 1:
		cam.pitch = float(a[1])
	cam.snap()
	print("[evenings] dev: %s staged at hub %d, %s" % [key, hub_index, str(spot)])
	if DevHooks.has("town-party-use"):
		await DevHooks.wait_wall_for(DevHooks.get_f("town-party-use", 3.0))
		print("[evenings] dev: prompt '%s'" % (world.get("interactables") as Interactables).prompt(lumi.global_position))
		(world.get("interactables") as Interactables).try_use(lumi.global_position)
