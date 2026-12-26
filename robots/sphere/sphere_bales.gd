class_name SphereBales
extends Node3D
## [orbC] The crew's bales in 3D on the globe. A bale is a record in SphereCrew.bales (cell, dir,
## value) wherever it is; within NEAR_M of Lumi it is also a real JunkCube (the flat game's bale:
## physics, radial gravity, Lumi can carry it, the Depot takes it), parked under this node. Haul
## Bugs fetch it (the cube goes) and carry their load on their back (a strapped bale mesh).
## When Lumi picks a crew bale up (or the Depot claims it), it is his: the record is dropped and
## the cube lives on as a normal loose cube. Records only, far away, so hundreds stay cheap.
## [v4bots] Owner item 52: bales Lumi makes (loose cubes resting on the ground) join the
## crew's bales once a Haul Bug works here, so haulers fetch his bales too (not ones on a feeder
## pad, a scale's pad, an outpost's pad or right by the Depot: he is cashing those himself).

const NEAR_M: float = 110.0
const FAR_M: float = 140.0  # hysteresis: a cube goes back to a record past this
const MAX_CUBES: int = 60
const ADOPT_REST_S: float = 3.0  # [v4bots] a loose bale lies still this long before haulers take it
const ADOPT_DEPOT_M: float = 6.0
const CARGO_SHOWN: int = 8
const UNLOAD_GAP_S := 0.045
## [v14qa] A bale left lying by the Depot but not on its scale: nobody sold it (the scale takes only
## what is on it) and the haulers left it to Lumi for ever, so bales put down by the bin piled up on
## the home pad (17 by the bin at 91 bot minutes, travel helper's soak). After this long still it is
## the haulers'.
const ADOPT_DEPOT_REST_S: float = 20.0

var crew: SphereCrew
var _cubes: Dictionary = {}  # bale id -> JunkCube
var _t: float = 0.0
var _rest: Dictionary = {}  # [v4bots] loose cube instance id -> seconds lying still
var _first_load: Dictionary[int, Array] = {}  # hub cell -> reachable loose cubes
var _loose_count := -1
static var _cargo_mesh: ArrayMesh
static var _strap: ArrayMesh


## Bale colours from the dominant junk type (data/junk.json cube_color), like the flat bales.
static func crew_tint(b: Dictionary) -> String:
	var dom := str(b.get("crew_tint", ""))
	if Economy.junk_types.has(dom):
		return dom
	if b.has("info"):
		dom = str(b["info"].get("dominant", ""))
		if Economy.junk_types.has(dom):
			return dom
	# Older records have no swatch. Pick once from their own street and load.
	return _tint(int(b["cell"]), float(b.get("units", 10.0)))


static func _tint(cell: int, units: float) -> String:
	var ids: Array = Economy.junk_ids
	var pick := ("%d|%.3f" % [cell, units]).hash()
	return str(ids[pick % ids.size()]) if not ids.is_empty() else "metal"


static func bale_info(units: float, cell: int = 0, dom: String = "") -> Dictionary:
	if not Economy.junk_types.has(dom):
		dom = _tint(cell, units)
	var base := Color.html(str(Economy.junk_types.get(dom, {}).get("cube_color", "#8a8378")))
	return {"fill": clampf(units / 12.0, 0.4, 1.0), "dominant": dom,
		"colors": [base, base.darkened(0.25), Color(0.5, 0.47, 0.43)]}


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.3:
		return
	adopt_loose(_t)
	sync()
	_t = 0.0


## Spawns cubes for near bales, retires far ones, and hands over the ones Lumi or a Depot took.
func sync() -> void:
	_loose_count = -1
	_first_load.clear()
	if crew == null:
		return
	var fd: Vector3 = crew.surface.up_at(crew.focus.global_position) if crew.focus != null and is_instance_valid(crew.focus) else Vector3.ZERO
	var live: Dictionary = {}
	var crowded := fd != Vector3.ZERO and crew.bales.size() > MAX_CUBES
	var close: Array[Array] = []
	for b: Dictionary in crew.bales:
		var id := int(b["id"])
		live[id] = b
		# A dispatch claim only reserves a trip. The bale stays on the
		# street and available to Lumi until it is actually on the forks.
		if crowded and not _cubes.has(id):
			var d: Vector3 = b.get("dir", crew.grid.centers[int(b["cell"])])
			var distance := fd.angle_to(d) * crew.surface.radius
			if distance <= GlobeSpec.HEX_M:
				close.append([distance, id, d])
	# Cubes first: taken by Lumi / a Depot, moved, freed, or too far.
	for id: int in _cubes.keys():
		var b: Dictionary = live.get(id, {})
		if not still_owned(id):
			_cubes.erase(id)
			if not b.is_empty():
				crew.bale_taken(b)
			continue
		var c: JunkCube = _cubes[id]
		if b.is_empty():  # a hauler took it
			_cubes.erase(id)
			c.queue_free()
			continue
		var d: Vector3 = crew.surface.up_at(c.global_position)
		if fd != Vector3.ZERO and fd.angle_to(d) * crew.surface.radius > FAR_M:
			_retire(id, b, d)
		elif (b["dir"] as Vector3).angle_to(d) * crew.surface.radius > 1.0:
			b["dir"] = d  # nudged (Lumi bumped it): the record follows
			b["cell"] = crew.grid.cell_at(d)
	if fd == Vector3.ZERO:
		return
	if not close.is_empty():
		_show_at_hand(fd, live, close)
	for b: Dictionary in crew.bales:
		if _cubes.size() >= MAX_CUBES:
			break
		var id: int = int(b["id"])
		if _cubes.has(id):
			continue
		var d: Vector3 = b.get("dir", crew.grid.centers[int(b["cell"])])
		if fd.angle_to(d) * crew.surface.radius > NEAR_M:
			continue
		_cubes[id] = _spawn_cube(b, d)


func _retire(id: int, bale: Dictionary, d: Vector3) -> void:
	bale["dir"] = d
	bale["cell"] = crew.grid.cell_at(d)
	_cubes[id].queue_free()
	_cubes.erase(id)


## On a busy bank the oldest sixty bales can all be on another street.
## Give Lumi's own block first use of the same bodies. Keep the nearest
## five metres intact and only swap a bale at least twice as far away.
func _show_at_hand(fd: Vector3, live: Dictionary, close: Array[Array]) -> void:
	var far: Array[Array] = []
	if _cubes.size() + close.size() > MAX_CUBES:
		for id: int in _cubes:
			var c: JunkCube = _cubes[id]
			if str(live[id].get("claimed", "")) != "" or bool(c.get_meta("reserved", false)):
				continue
			if c.linear_velocity.length() > 0.25:  # still rolling
				continue
			var d := crew.surface.up_at(c.global_position)
			var distance := fd.angle_to(d) * crew.surface.radius
			if distance > 0.5 * GlobeSpec.HEX_M:
				far.append([distance, id, d])
		if far.is_empty() and _cubes.size() >= MAX_CUBES:
			return
		far.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for entry: Array in close:
		if _cubes.size() >= MAX_CUBES:
			if far.is_empty() or float(far.back()[0]) <= 2.0 * float(entry[0]):
				break
			var old: Array = far.pop_back()
			_retire(old[1], live[old[1]], old[2])
		_cubes[entry[1]] = _spawn_cube(live[entry[1]], entry[2])


static func appearance_of(b: Dictionary) -> Dictionary:
	if b.has("info"):
		return b["info"]
	var info := bale_info(float(b.get("units", 10.0)), int(b["cell"]), str(b.get("crew_tint", "")))
	if not b.has("raw"):
		b["info"] = info
	return info


func _spawn_cube(b: Dictionary, d: Vector3) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(float(b.get("raw", b["value"]))), appearance_of(b))
	add_child(c)
	var up: Vector3 = d
	# Records store latitude and longitude. At the Wend the walking surface
	# is the repaired deck, several metres above the riverbed.
	var ground: Vector3 = crew.crossing.ground(d) if crew.crossing != null and crew.crossing.on_deck(d) else crew.surface.ground(d)
	var p: Vector3 = ground + up * (c.size * 0.5 + 0.04)
	c.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, SphereMath.any_perpendicular(up)), p)
	return c


## A record outside the visible area belongs to the crew. A physical bale may have
## gone to Lumi, a belt or the scale between visual updates, even in this frame.
func still_owned(id: int) -> bool:
	if not _cubes.has(id):
		return true
	var c: Variant = _cubes[id]
	return is_instance_valid(c) and not c.is_queued_for_deletion() and not c.carried and not c.claimed and c.get_parent() == self


## Only the first carrier can take the bale. Mark the cube before deferred deletion.
func take(id: int) -> bool:
	if not still_owned(id):
		_cubes.erase(id)
		return false
	var c: JunkCube = _cubes.get(id)
	_cubes.erase(id)
	if c != null:
		c.claimed = true
		c.queue_free()
	return true


func cube_of(id: int) -> JunkCube:
	var c: Variant = _cubes.get(id)
	return c if is_instance_valid(c) else null


## Only the worker that actually secured the bale can start the lift.
## The physical cube is already claimed and queued for deletion.
static func collect(bot: SphereBot, n: int, cube: JunkCube, info: Dictionary) -> void:
	if not bot:
		return
	var rv := bot.visual as RobotVisual
	if rv:
		rv._seat_bale()
	var source: MeshInstance3D = cube._visual if cube else null
	var appearance: Material = source.material_override if source else _cargo_material(info)
	var holder := dress_cargo(bot, n, {}, appearance)
	if rv:
		rv.lift_bale(holder, source)


## Reuse every seated bale and strap. Beyond the visible limit the top
## pair represents the newest pickup. The actual load stays in the crew.
static func dress_cargo(bot: SphereBot, count: int, manual: Dictionary = {}, appearance: Material = null) -> Node3D:
	if bot == null:
		return null
	var holder: Node3D = bot.get_node_or_null("Cargo") as Node3D
	if count <= 0:
		if holder:
			holder.free()
		return null
	if holder == null:
		var last := bot.get_node_or_null("Delivery")
		if last:
			last.free()  # keep even rapid pickups inside the display budget
		holder = Node3D.new()
		holder.name = "Cargo"
		bot.add_child(holder)
		var rv: RobotVisual = bot.visual as RobotVisual
		holder.position = (rv.hopper_point if rv else Vector3(0, 0.6, 0)) + Vector3(0, 0.12, 0)
	var n := mini(count, CARGO_SHOWN)
	var before := holder.get_child_count() >> 1
	if before == n:
		if appearance:
			(holder.get_child(-2) as MeshInstance3D).material_override = appearance
		return holder
	while holder.get_child_count() > n * 2:
		holder.get_child(-1).free()
	if before > 0 and (before == 1 or n == 1):
		for i: int in 2:  # centre a lone bale, make room beside it for the second
			(holder.get_child(i) as Node3D).position.x = 0.0 if n == 1 else -0.2
	if before > n:
		return holder
	if _cargo_mesh == null:
		_cargo_mesh = JunkCube.bale_mesh()
		_strap = JunkCube.strap_mesh()
	for k: int in range(before, n):
		var mi := MeshInstance3D.new()
		mi.mesh = _cargo_mesh
		var slot := count - 1 if k == n - 1 else k
		mi.material_override = appearance if appearance else _cargo_material(cargo_info(manual.get(str(slot), {}), slot))
		mi.scale = Vector3.ONE * 0.38
		# [v10pace] two stacks side by side (a Haul Bug carries up to 6 and more with Longer Forks)
		mi.position = Vector3((float(k % 2) - 0.5) * 0.4 if n > 1 else 0.0, 0.2 + floorf(k / 2.0) * 0.38, 0)
		mi.rotation.y = 0.2 * floorf(k / 2.0)
		holder.add_child(mi)
		var st := MeshInstance3D.new()
		st.mesh = _strap
		st.material_override = JunkCube.strap_material()
		st.scale = mi.scale
		st.position = mi.position
		st.rotation = mi.rotation
		holder.add_child(st)
	return holder


## Keep Lumi's exact payload. A crew load carries only its colour and still
## uses the usual ten-unit display and conveyor body.
static func cargo_info(saved: Dictionary, slot: int) -> Dictionary:
	if saved.is_empty() or saved.has("crew_tint"):
		return bale_info(10.0, slot, str(saved.get("crew_tint", "")))
	return JunkCube.restored_info(saved)


static func _cargo_material(info: Dictionary) -> ShaderMaterial:
	return JunkCube.pressed_material(info)


## Direct scale sales already own the money. Send the existing display
## meshes into the chute, top first. No physical cubes or delayed payment.
static func release_to_scale(bot: SphereBot, depot: Depot) -> void:
	if not bot or not depot or Settings.reduced_motion or not depot.is_visible_in_tree():
		return
	var rv := bot.visual as RobotVisual
	var holder := bot.get_node_or_null("Cargo") as Node3D
	if not rv or rv._is_far or not holder or not holder.is_visible_in_tree():
		return
	var mouth := holder.to_local(depot.mouth_world())
	if mouth.length_squared() > 12.0 * 12.0:
		return
	var up := (holder.global_basis.inverse() * depot.global_basis.y).normalized()
	var starts: Array[Vector3] = []
	for i: int in range(0, holder.get_child_count(), 2):
		starts.append((holder.get_child(i) as Node3D).position)
	rv.release_bale()
	holder.name = "Delivery"
	holder.top_level = true  # the empty driver can leave immediately
	var seconds := clampf(0.3 + 0.04 * mouth.length(), 0.38, 0.68)
	var total := seconds + (starts.size() - 1) * UNLOAD_GAP_S
	var tw := holder.create_tween()
	tw.tween_method(_into_chute.bind(holder, starts, mouth, up, seconds), 0.0, total, total)
	tw.tween_callback(holder.queue_free)


static func _into_chute(time: float, holder: Node3D, starts: Array[Vector3], mouth: Vector3, up: Vector3, seconds: float) -> void:
	if Settings.reduced_motion:
		holder.queue_free()
		return
	for k: int in starts.size():
		var t := clampf((time - (starts.size() - k - 1) * UNLOAD_GAP_S) / seconds, 0.0, 1.0)
		var p := smoothstep(0.0, 0.82, t)
		var pos := starts[k].lerp(mouth, p) + up * (3.0 * p * (1.0 - p) - 0.55 * smoothstep(0.82, 1.0, t))
		for j: int in 2:
			var part := holder.get_child(2 * k + j) as Node3D
			part.position = pos
			part.visible = t < 1.0


static func _available(c: JunkCube) -> bool:
	return is_instance_valid(c) and not c.carried and not c.claimed and not c.is_queued_for_deletion() \
		and not c.get_meta("reserved", false) and c.linear_velocity.length() <= 0.25


## Preview the first driver's reachable work without starting the adoption
## timer or taking any bales. Recheck paths at the usual 0.3 s sync or when
## the pile changes size. A pickup or sale cancels eligibility immediately.
func loose_at_yard(hub: int, enough: int = 0) -> int:
	if not is_instance_valid(crew.world) or not is_instance_valid(crew.focus) or not crew.grid or not crew.surface:
		return 0
	var root := crew.world.get("_cubes_root") as Node
	if not root or root.get_child_count() == 0:
		return 0
	if _loose_count != root.get_child_count():
		_loose_count = root.get_child_count()
		_first_load.clear()
	if not _first_load.has(hub):
		var pile: Array[JunkCube] = []
		var depot := crew._yard_scale(hub)
		for child: Node in root.get_children():
			var c := child as JunkCube
			if not _available(c):
				continue
			var cell := crew.grid.cell_at(crew.surface.up_at(c.global_position))
			if crew.can_pick_up_bale(hub, cell) and keep_for_haulers(c, depot):
				pile.append(c)
		_first_load[hub] = pile
	var waiting := 0
	for c: JunkCube in _first_load[hub]:
		if is_instance_valid(c) and c.get_parent() == root and _available(c):
			waiting += 1
			if waiting == enough:
				break
	return waiting


## [v4bots] Lumi's resting loose bales become crew bales (records + cubes under this node) while
## a Haul Bug is on the crew. dt: seconds since the last call (time lying still).
func adopt_loose(dt: float) -> int:
	var haulers: Array[int] = _hauler_hubs() if crew != null and is_instance_valid(crew.focus) else []
	if haulers.is_empty():
		_rest.clear()
		return 0
	var root: Node = crew.world.get("_cubes_root") as Node if crew.world != null else null
	if root == null:
		return 0
	var fd: Vector3 = crew.surface.up_at(crew.focus.global_position)
	var depot: Node3D = crew.world.get("depot") as Node3D
	var seen: Dictionary = {}
	var opening := {}
	var n: int = 0
	for ch: Node in root.get_children():
		var c: JunkCube = ch as JunkCube
		if not _available(c):
			continue
		var key: int = c.get_instance_id()
		seen[key] = true
		var before := float(_rest.get(key, 0.0))
		var rest := before + dt
		_rest[key] = rest
		if rest < ADOPT_REST_S:  # [v14qa] not capped by MAX_CUBES: the cube is already there
			continue
		var d: Vector3 = crew.surface.up_at(c.global_position)
		# The first block at Garden Row can be farther from the Bay than
		# the visible bales. Its crew still works there. Recheck distant
		# leftovers once per rest interval, including after a later hire. After the first look
		# each has its own moment: 240 bales looked at together were a small stop every 3 s.
		var distant := fd.angle_to(d) * crew.surface.radius > NEAR_M
		var turn := float(key % 10) * 0.1 * ADOPT_REST_S
		if distant and before >= ADOPT_REST_S and floori((before + turn) / ADOPT_REST_S) == floori((rest + turn) / ADOPT_REST_S):
			continue
		var hub := crew.nearest_hub(d)
		if distant:
			if not opening.has(hub):
				opening[hub] = hub == crew.nearest_hub(fd) and _first_load_nearby(hub)
			if opening[hub]:
				continue
		var scale: Node3D = depot if hub == crew.hub_cell else crew._yard_scale(hub)
		if not keep_for_haulers(c, scale, rest):
			continue
		if not _a_hauler_can_fetch(d, haulers):
			continue  # [g11] no Haul Bug of this base will ever come for it: it stays Lumi's
		adopt(c)
		seen.erase(key)
		n += 1
	for k: int in _rest.keys():
		if not seen.has(k):
			_rest.erase(k)
	return n


## Let a new pair finish its first nearby handoff before a long trip.
## A second bale, the first sale, or leaving the yard ends this priority.
func _first_load_nearby(hub: int) -> bool:
	var working := false
	for u: Dictionary in crew.units:
		if u["hub"] != hub:
			continue
		if u["log"]["hauled"] > 0 or u["log"]["bales"] > 1:
			return false
		if u["role"] == "clean" and u["mode"] in ["hello", "go", "work"] and crew._focus_dist(crew.unit_dir(u)) <= NEAR_M:
			working = true
	return working


## False for a bale Lumi is cashing or feeding himself (a pad, or right by the Depot).
func keep_for_haulers(c: JunkCube, depot: Node3D = null, rest_s: float = 0.0) -> bool:
	if Stations.on_feeder(c) or Outposts.on_pad(crew.world, c.global_position):
		return false
	if depot != null and is_instance_valid(depot):
		if depot.has_method("pad_contains") and bool(depot.call("pad_contains", c.global_position)):
			return false
		if depot.global_position.distance_to(c.global_position) < ADOPT_DEPOT_M and rest_s < ADOPT_DEPOT_REST_S:
			return false
	return crew.hauler_can_reach(crew.surface.up_at(c.global_position))  # not one shut in by buildings: it stays Lumi's


## One loose cube into the crew's bales: a record, and the cube parked here like a crew bale.
## The record pays what the Depot would (crew cash is raw value), so a hauled bale of Lumi's is
## worth the same as one he carries in; the cube keeps its own value if he picks it up again.
func adopt(c: JunkCube) -> int:
	# A crew bale Lumi picked up and put down again inside one sync still has
	# its old record. Parking the cube here again would make that record count
	# as owned: one bale, two records, and two bales after Continue.
	var stale: Variant = _cubes.find_key(c)
	if stale != null:
		_cubes.erase(stale)
		var old := crew._bale_index(int(stale))
		if old >= 0:
			crew.bale_taken(crew.bales[old])
	crew._bale_seq += 1
	var id: int = crew._bale_seq
	var d: Vector3 = crew.surface.up_at(c.global_position)
	var depot: Node = crew.world.get("depot") as Node if crew.world != null else null
	var mult: float = float(depot.call("sell_factor")) if depot != null and depot.has_method("sell_factor") else 1.0
	if depot != null and depot.has_method("sell_factor"):
		mult /= maxf(Hub.trade_mult(), 0.0001)  # [v6pace] SphereCrew.cash() applies the far-hub multiplier; sell_factor has it too (it was paid twice: x150 became x22,500)
	crew.bales.append({"id": id, "cell": crew.grid.cell_at(d), "dir": d, "value": c.value.to_float() * mult,
		"units": float(c.info.get("volume", float(c.info.get("fill", 1.0)) * 12.0)), "claimed": "", "info": c.info, "raw": c.value.to_float()})
	c.reparent(self, true)
	_cubes[id] = c
	_rest.erase(c.get_instance_id())
	return id


## A cleaning Multibot offers to carry Lumi's bales only between sweeps.
## Until it runs out of cleaning jobs, loose cubes still belong to Lumi.
## "islands": what is left lies across water, so it has as little to do as on clean ground.
static func available_to_haul(u: Dictionary) -> bool:
	return u["role"] == "haul" or (u["type"] == "multibot" and u["role"] == "clean"
		and u["mode"] == "idle" and u["idle"] in ["zone clean", "islands"])


## [g11] True when some hauler would fetch a bale lying at `d`: one of a base in whose reach it
## lies (SphereCrew._find_haul's rule), on land joined to that base's scale. A Haul Bug anywhere
## used to be enough: with two at home, every bale Lumi put down at a far base became the crew's
## and lay there for good (108 at two far bases by bot minute 38 of a soak, 240 by minute 100),
## and so did a bale pressed on a far shore of a lake.
func _a_hauler_can_fetch(d: Vector3, haulers: Array[int] = _hauler_hubs()) -> bool:
	var cell: int = crew.grid.cell_at(d)
	return haulers.any(func(hub: int) -> bool: return crew.can_haul(hub, cell))


## The bases that have a hauler: asked once for all the bales of a look, not for each of them.
func _hauler_hubs() -> Array[int]:
	var out: Array[int] = []
	for u: Dictionary in crew.units:
		if available_to_haul(u) and not int(u["hub"]) in out:
			out.append(int(u["hub"]))
	return out
