extends BaseLook
## Gantry Works: a hull-plate works. A rail-mounted gantry crane straddles a concrete plate yard;
## a siding runs in under its bridge so the crane can lift plates onto flat wagons, and on across
## the street to a buffer stop; a long fabrication shed with roof lights faces the yard. Painted
## crane yellow, red-oxide and grey primer plates, grey-green shed cladding: from the rocket the
## yard reads as a yellow frame over red and grey rectangles, not another grid of brick roofs.
## Broken: faded, rusty, rail clamps on the carriages, the hoist slack over a hull plate lying askew
## on a stack, lamps dark. Woken in play, the crane lifts that plate onto the wagon under it
## (gantry_lift.gd, issue 97). Restored: clean paint, the plate lashed down on the wagon, yard lamps
## and shed roof lights warm.

## A block type no town pass dresses (no lot fence, no dumped wrecks, no lot ground patch): the
## works lays its own concrete.
const WORKS_LOT: int = 7
const TRACK_GAUGE: float = 1.435
const SPAN: float = 19.6        # gantry rail centres
const GANTRY_H: float = 15.0    # under the bridge girders
const PAL: Dictionary = {
	"main": "#d29a22", "broken_main": "#8f7341",   # crane yellow
	"accent": "#5f6d68", "broken_accent": "#4f5551",  # shed cladding, grey-green
	"oxide": "#8a3d27", "primer": "#77797a", "timber": "#5e4630", "wagon": "#4a3b34",
	"roof": "#3f4644", "door": "#9b8a62", "line": "#c8a03a",
}

var _yard: Vector2i = Vector2i(99, 99)
var _wagon: Vector2i = Vector2i(99, 99)
var _shed: Vector2i = Vector2i(99, 99)
var _shed_dir: int = 1
var _meshes: Array[MeshInstance3D] = []
var _tufts: MultiMeshInstance3D
var _slab: MeshInstance3D  # the works' own concrete: darker, oil-stained (reads from the rocket)
var _broken_only: Array[Node3D] = []
var _restored_only: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
## [restart] The crane's restart (issue 97, gantry_lift.gd): the moving trolley, hook and plate.
var lift: GantryLift
var _stacks: Array = []  # yard plate stacks: [site centre, plates]
var _last_state: String = ""


func plan(c: BaseCharacter) -> void:
	# (yard, wagon siding to its north or south, shed to its east or west); the first that fits.
	var opts: Array = [
		[Vector2i(1, -1), Vector2i(1, -2), Vector2i(2, -1)],
		[Vector2i(-1, -1), Vector2i(-1, -2), Vector2i(-2, -1)],
		[Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 1)],
		[Vector2i(-1, 1), Vector2i(-1, 2), Vector2i(-2, 1)],
		[Vector2i(1, -1), Vector2i(1, -2), Vector2i(0, -1)],
		[Vector2i(-1, 1), Vector2i(-1, 2), Vector2i(0, 1)],
	]
	for o: Array in opts:
		if _ok_block(c, o[0]) and _ok_block(c, o[1]) and _ok_block(c, o[2]):
			_yard = o[0]
			_wagon = o[1]
			_shed = o[2]
			break
	if _yard.x == 99:
		for k: Vector2i in [Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(-2, 0)]:
			if _ok_block(c, k):
				_yard = k
				break
	for k: Vector2i in [_yard, _wagon, _shed]:
		if k.x != 99:
			c.clear_block(k, WORKS_LOT)
	_shed_dir = signi(_shed.x - _yard.x) if _shed.x != 99 else 1


func _ok_block(c: BaseCharacter, k: Vector2i) -> bool:
	if k == Vector2i.ZERO or not c.blocks().has(k):
		return false
	var r: Rect2 = (c.blocks()[k] as Dictionary)["rect"]
	for p: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
		if p.length() > c.town_r - 3.0 or c.wet(p.x, p.y):
			return false
	return true


func _rect(c: BaseCharacter, k: Vector2i) -> Rect2:
	return (c.blocks()[k] as Dictionary)["rect"]


func _kit(c: BaseCharacter, b: KitMesh.Builder, xf: Transform3D) -> MeshInstance3D:
	var mi: MeshInstance3D = c.add_kit(b, xf, "", PAL)
	_meshes.append(mi)
	return mi


func _new(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, PAL, "repaired")


## A square beam from a to e (cross-section w x d).
static func _beam(b: KitMesh.Builder, key: String, a: Vector3, e: Vector3, w: float, d: float) -> void:
	var dir: Vector3 = e - a
	var l: float = dir.length()
	if l < 0.01:
		return
	var y: Vector3 = dir / l
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = y.cross(ref).normalized()
	var z: Vector3 = x.cross(y)
	b.box(key, Vector3(w, l, d), Transform3D(Basis(x, y, z), (a + e) * 0.5))


func build(c: BaseCharacter) -> void:
	if _yard.x == 99:
		return
	var yr: Rect2 = _rect(c, _yard)
	var yc: Vector2 = yr.get_center()
	# Concrete over the works blocks (walkable, no collider) with painted walkway lines.
	var slab := _new(c.hub_index * 13 + 1)
	for k: Vector2i in [_yard, _wagon, _shed]:
		if k.x == 99:
			continue
		var r: Rect2 = _rect(c, k)
		slab.box("concrete", Vector3(r.size.x, 0.06, r.size.y), Transform3D(Basis(), Vector3(r.get_center().x - yc.x, 0.0, r.get_center().y - yc.y)), 0.02)
	# Painted lines: the crane's travel zone inside each rail, a walkway along the track.
	for sx: float in [-1.0, 1.0]:
		slab.box("paint:line", Vector3(0.16, 0.02, yr.size.y - 0.6), Transform3D(Basis(), Vector3(sx * (SPAN * 0.5 - 1.1), 0.035, 0)), 0.0)
		slab.box("paint:line", Vector3(0.12, 0.02, yr.size.y - 0.6), Transform3D(Basis(), Vector3(sx * 2.6, 0.035, 0)), 0.0)
	_slab = _kit(c, slab, BaseCharacter.at(yc))
	await BuildBudget.check("site:character")
	_track(c, yr)
	await BuildBudget.check("site:character")
	_gantry(c, yr)
	await BuildBudget.check("site:character")
	_plates(c, yr)
	await BuildBudget.check("site:character")
	if _wagon.x != 99:
		_wagons(c, yr)
		_plates(c, _rect(c, _wagon), false)
	await BuildBudget.check("site:character")
	if _shed.x != 99:
		_fab_shed(c, _rect(c, _shed))
	await BuildBudget.check("site:character")
	_lamps(c, yr)
	_make_lift(c, yr)
	var w: Array[Vector2] = []
	var r := RandomNumberGenerator.new()
	r.seed = c.hub_index * 7 + 3
	var span: Vector2 = _track_span(c, yr)
	var z: float = minf(span.x, span.y)
	while z < maxf(span.x, span.y):
		for sd: float in [-1.0, 1.0]:
			if r.randf() < 0.55:
				w.append(Vector2(yr.get_center().x + sd * r.randf_range(1.45, 1.9), z + r.randf_range(-0.4, 0.4)))
			if r.randf() < 0.35 and absf(z - yr.get_center().y) < yr.size.y * 0.5:
				w.append(Vector2(yr.get_center().x + sd * (SPAN * 0.5 + r.randf_range(0.55, 0.9)), z))
		z += 1.1
	_weeds(c, w)
	if DevHooks.has("load-report") or DevHooks.has("base-tour"):
		print("[base-look] gantry_works yard %s wagons %s shed %s: %d meshes, %d solids" % [_yard, _wagon, _shed, _meshes.size(), c.foot.size()])


# --- The siding: one track along z through the yard and on to a buffer stop ----------------------

func _track_span(c: BaseCharacter, yr: Rect2) -> Vector2:
	var z0: float = yr.end.y - 0.5
	var z1: float = yr.position.y + 0.5
	if _wagon.x != 99:
		var wr: Rect2 = _rect(c, _wagon)
		if wr.get_center().y < yr.get_center().y:
			z1 = wr.position.y + 2.0
		else:
			z0 = yr.position.y + 0.5
			z1 = wr.end.y - 2.0
	return Vector2(z0, z1)


func _track(c: BaseCharacter, yr: Rect2) -> void:
	var span: Vector2 = _track_span(c, yr)
	var x: float = yr.get_center().x
	var zmid: float = (span.x + span.y) * 0.5
	var l: float = absf(span.y - span.x)
	var b := _new(c.hub_index * 13 + 2)
	for s: float in [-1.0, 1.0]:
		b.box("steel", Vector3(0.09, 0.12, l), Transform3D(Basis(), Vector3(s * TRACK_GAUGE * 0.5, 0.06, 0)), 0.01)
	var n: int = int(l / 0.9)
	for i: int in n:
		var z: float = -l * 0.5 + (float(i) + 0.5) * l / float(n)
		b.box("paint:timber", Vector3(2.5, 0.08, 0.24), Transform3D(Basis(), Vector3(0, 0.03, z)), 0.0)
	# Buffer stop at the far end: a steel frame with a hazard-striped beam.
	var e: float = l * 0.5 * signf(span.y - span.x)
	var fwd: float = signf(span.y - span.x)
	for s2: float in [-1.0, 1.0]:
		_beam(b, "dark_steel", Vector3(s2 * 0.72, 0, e), Vector3(s2 * 0.72, 1.1, e), 0.22, 0.22)
		_beam(b, "dark_steel", Vector3(s2 * 0.72, 0, e - fwd * 1.6), Vector3(s2 * 0.72, 1.05, e - fwd * 0.05), 0.18, 0.18)
	b.box("hazard", Vector3(2.4, 0.4, 0.3), Transform3D(Basis(), Vector3(0, 1.05, e - fwd * 0.2)))
	_kit(c, b, BaseCharacter.at(Vector2(x, zmid)))
	var stop := Vector2(x, zmid + e)
	c.solid(Vector3(stop.x, 0, stop.y - fwd * 0.6), Vector3(2.4, 1.3, 1.6))
	# The rails are flush: junk keeps off the line, Lumi rolls over it.
	c.keep_off(Rect2(Vector2(x - 1.3, minf(span.x, span.y)), Vector2(2.6, l)))


# --- The gantry crane ---------------------------------------------------------------------------

## The gantry stands a little towards the town centre of its block, over the wagon it loads.
func _gantry_z(yr: Rect2) -> float:
	var cz: float = yr.get_center().y
	return cz - 2.5 * (signf(cz) if absf(cz) > 1.0 else 1.0)


func _gantry(c: BaseCharacter, yr: Rect2) -> void:
	var cx: float = yr.get_center().x
	var gz: float = _gantry_z(yr)
	var half: float = SPAN * 0.5
	var b := _new(c.hub_index * 13 + 3)
	# Crane rails on concrete ground beams, the full block length.
	for s: float in [-1.0, 1.0]:
		b.box("concrete", Vector3(0.9, 0.12, yr.size.y), Transform3D(Basis(), Vector3(s * half, 0.03, yr.get_center().y - gz)), 0.02)
		b.box("steel", Vector3(0.16, 0.14, yr.size.y), Transform3D(Basis(), Vector3(s * half, 0.15, yr.get_center().y - gz)), 0.01)
	var top: float = GANTRY_H
	for s: float in [-1.0, 1.0]:
		var x: float = s * half
		# End carriage on the rail: a long box on four wheels, hazard ends.
		b.box("paint:main", Vector3(1.0, 1.0, 8.4), Transform3D(Basis(), Vector3(x, 0.95, 0)))
		for zz: float in [-3.4, -2.2, 2.2, 3.4]:
			b.cyl("dark_steel", 0.42, 0.3, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(x + 0.15, 0.42, zz)), 0.04, 12)
		for zz2: float in [-4.25, 4.25]:
			b.box("hazard", Vector3(1.04, 0.9, 0.12), Transform3D(Basis(), Vector3(x, 0.95, zz2)))
		# A-frame leg: two box columns from the carriage ends up to the bridge.
		for zz3: float in [-1.0, 1.0]:
			_beam(b, "paint:main", Vector3(x, 1.4, zz3 * 3.3), Vector3(x, top, zz3 * 1.0), 0.85, 0.85)
		# Bracing: a cross tie at a third of the height and a diagonal.
		_beam(b, "paint:main", Vector3(x, 6.0, -2.4), Vector3(x, 6.0, 2.4), 0.45, 0.45)
		_beam(b, "paint:main", Vector3(x, 6.0, -2.4), Vector3(x, 11.0, 1.6), 0.3, 0.3)
		# Ladder up the leg (rails and rungs) to the bridge walkway.
		for rr: float in [-0.25, 0.25]:
			b.rod("steel", Vector3(x - s * 0.7, 1.4, rr), Vector3(x - s * 0.7, top, rr), 0.035)
		var nr: int = int((top - 1.6) / 0.6)
		for i: int in nr:
			var yy: float = 1.7 + float(i) * 0.6
			b.rod("steel", Vector3(x - s * 0.7, yy, -0.25), Vector3(x - s * 0.7, yy, 0.25), 0.025)
		for i2: int in 3:
			var cy: float = 4.0 + float(i2) * 3.8
			b.rod("steel", Vector3(x - s * 0.7, cy, -0.45), Vector3(x - s * 1.25, cy, 0.0), 0.03)
			b.rod("steel", Vector3(x - s * 1.25, cy, 0.0), Vector3(x - s * 0.7, cy, 0.45), 0.03)
		# A cable reel on the south leg.
	b.cyl("dark_steel", 1.1, 0.5, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(half + 0.75, 3.2, 0)), 0.05, 16)
	b.cyl("paint:main", 0.4, 0.6, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(half + 0.8, 3.2, 0)), 0.04, 12)
	# Bridge: two box girders with a walkway and handrails on top, end ties over the legs.
	var bl: float = SPAN + 5.0
	for gz2: float in [-1.15, 1.15]:
		b.box("paint:main", Vector3(bl, 1.7, 0.75), Transform3D(Basis(), Vector3(0, top + 0.85, gz2)))
	for s2: float in [-1.0, 1.0]:
		b.box("paint:main", Vector3(1.2, 1.0, 3.2), Transform3D(Basis(), Vector3(s2 * half, top + 0.5, 0)))
	b.box("dark_steel", Vector3(bl, 0.08, 0.9), Transform3D(Basis(), Vector3(0, top + 1.74, 1.95)), 0.0)
	for k: int in 13:
		var px: float = -bl * 0.5 + 0.4 + float(k) * (bl - 0.8) / 12.0
		b.rod("steel", Vector3(px, top + 1.75, 2.35), Vector3(px, top + 2.8, 2.35), 0.03)
	b.rod("steel", Vector3(-bl * 0.5 + 0.4, top + 2.8, 2.35), Vector3(bl * 0.5 - 0.4, top + 2.8, 2.35), 0.035)
	b.rod("steel", Vector3(-bl * 0.5 + 0.4, top + 2.3, 2.35), Vector3(bl * 0.5 - 0.4, top + 2.3, 2.35), 0.03)
	# A machinery house at the west end (the trolley, its hoist and the plate move: gantry_lift.gd).
	b.box("paint:accent", Vector3(3.2, 2.4, 3.0), Transform3D(Basis(), Vector3(-bl * 0.5 + 1.8, top + 2.9, 0)))
	b.box("trim:warm", Vector3(0.4, 0.25, 0.1), Transform3D(Basis(), Vector3(-bl * 0.5 + 1.8, top + 3.6, 1.52)), 0.0)
	# Operator cab under the girders near the east leg, glass to the yard.
	var cab := Vector3(half - 3.2, top - 1.3, 0)
	b.box("paint:main", Vector3(2.4, 2.4, 2.4), Transform3D(Basis(), cab))
	b.box("glass", Vector3(2.0, 1.2, 0.06), Transform3D(Basis(), cab + Vector3(0, 0.3, 1.22)), 0.0)
	b.box("glass", Vector3(0.06, 1.2, 1.8), Transform3D(Basis(), cab + Vector3(-1.22, 0.3, 0)), 0.0)
	b.box("hazard", Vector3(SPAN - 2.0, 0.35, 0.05), Transform3D(Basis(), Vector3(0, top + 0.3, 1.54)), 0.0)
	_kit(c, b, BaseCharacter.at(Vector2(cx, gz)))
	# [restart] Out of service: rail clamps chock both carriages to the rails (gone once powered).
	var ch := _new(c.hub_index * 13 + 5)
	for s4: float in [-1.0, 1.0]:
		for zz4: float in [-4.5, 4.5]:
			ch.box("hazard", Vector3(0.55, 0.36, 0.34), Transform3D(Basis(), Vector3(s4 * half, 0.38, zz4)), 0.03)
			ch.box("dark_steel", Vector3(0.7, 0.08, 0.5), Transform3D(Basis(), Vector3(s4 * half, 0.2, zz4)), 0.01)
	var clamps: MeshInstance3D = _kit(c, ch, BaseCharacter.at(Vector2(cx, gz)))
	clamps.name = "RailClamps"
	_broken_only.append(clamps)
	# Colliders: the carriages and legs (the bridge is far overhead).
	for s3: float in [-1.0, 1.0]:
		c.solid(Vector3(cx + s3 * half, 0, gz), Vector3(1.2, GANTRY_H + 1.7, 8.6))


# --- [restart] The crane's restart: the hull plate recovered (gantry_lift.gd, issue 97) ------------

## The trolley, hook, ropes and plate as moving parts. The plate lies askew on top of the yard stack
## under the bridge (or, where no stack stands under it, hangs askew off one magnet high up); the
## repaired crane has set it down on the flat wagon under the bridge.
func _make_lift(c: BaseCharacter, yr: Rect2) -> void:
	var cx: float = yr.get_center().x
	var gz: float = _gantry_z(yr)
	lift = GantryLift.new()
	lift.name = "PlateLift"
	lift.top = GANTRY_H
	lift.position = Vector3(cx, 0, gz)
	c.add_child(lift)
	lift.setup(func(sd: int) -> KitMesh.Builder: return _new(sd), func(bb: KitMesh.Builder, xf: Transform3D) -> MeshInstance3D: return _kit(c, bb, xf), c.hub_index * 13 + 20)
	# Where the plate lies: the top of a yard stack the bridge passes over (its z span covers most of
	# a plate under the hook), nearest the wagon.
	var best: Array = []
	for st: Array in _stacks:
		var p: Vector2 = st[0]
		if absf(p.y - gz) < 2.9 and absf(p.x - cx) < SPAN * 0.5 - 2.0 and (best.is_empty() or absf(p.x - cx) < absf((best[0] as Vector2).x - cx)):
			best = st
	if not best.is_empty():
		var top_y: float = 0.03 + 0.27 + float(int(best[1]) - 1) * 0.105 + 0.05
		var bx: float = (best[0] as Vector2).x - cx
		lift.pick = Vector3(bx, top_y + GantryLift.PLATE_HALF_H + 0.03 + GantryLift.PLATE_DROP, 0)
		lift.pick_tilt = Vector3(0.035, 0.16 * -signf(bx), 0.0)  # slewed round on the stack, one edge proud
		lift.pick_note = "off the stack at x %+.1f m" % bx
	else:
		lift.pick = Vector3(-4.0, 7.2, 0)
		lift.pick_tilt = Vector3(0.17, 0.0, 0.06)  # hanging off one magnet
		lift.slack_amount = 0.25
		lift.pick_note = "hanging askew"
	# Where it goes: on the loaded wagon under the bridge (its three plates' top at 1.53 m).
	if _wagon.x != 99:
		lift.drop = Vector3(0, 1.27 + 2.0 * 0.105 + 0.05 + GantryLift.PLATE_HALF_H + GantryLift.PLATE_DROP, 0)
	else:
		lift.drop = Vector3(0, 7.2, 0)  # no siding: it hangs level, as the old repaired look did
	lift.travel_y = maxf(lift.drop.y, lift.pick.y) + 3.4 if _wagon.x != 99 else maxf(lift.drop.y, lift.pick.y)
	# Lashing chains over the delivered plate once the works is fully restored.
	if _wagon.x != 99:
		var lb := _new(c.hub_index * 13 + 25)
		var py: float = lift.drop.y - GantryLift.PLATE_DROP + GantryLift.PLATE_HALF_H
		for lz: float in [-1.6, 1.6]:
			lb.box("dark_steel", Vector3(2.5, 0.03, 0.09), Transform3D(Basis(), Vector3(0, py + 0.02, lz)), 0.0)
			for sx: float in [-1.0, 1.0]:
				lb.box("dark_steel", Vector3(0.03, 0.4, 0.09), Transform3D(Basis(), Vector3(sx * 1.24, py - 0.18, lz)), 0.0)
		var lashing: MeshInstance3D = _kit(c, lb, BaseCharacter.at(Vector2(cx, gz)))
		lashing.name = "Lashing"
		_restored_only.append(lashing)
	lift.settled.connect(func() -> void:
		for n: Node3D in _restored_only:
			if is_instance_valid(n):
				n.visible = _last_state == "restored")
	lift.show_broken()
	BaseRestartShots.maybe_start(lift, c)  # dev: --base-restart-shots (tools/base_restart_shots.gd)


# --- Hull plates on timber bearers, a curved hull section on a cradle -----------------------------

func _plate_stack(b: KitMesh.Builder, at: Vector3, n: int, l: float, w: float, key: String) -> void:
	for bz: float in [-l * 0.38, 0.0, l * 0.38]:
		b.box("paint:timber", Vector3(w + 0.4, 0.22, 0.24), Transform3D(Basis(), at + Vector3(0, 0.11, bz)), 0.02)
	for i: int in n:
		var j := Vector3(b.rng.randf_range(-0.12, 0.12), 0, b.rng.randf_range(-0.2, 0.2))
		var k2: String = key if b.rng.randf() < 0.8 else ("paint:primer" if key == "paint:oxide" else "paint:oxide")
		b.box(k2, Vector3(w, 0.1, l), Transform3D(Basis(Vector3.UP, b.rng.randf_range(-0.03, 0.03)), at + j + Vector3(0, 0.27 + float(i) * 0.105, 0)), 0.015)


func _plates(c: BaseCharacter, yr: Rect2, hull: bool = true) -> void:
	var yc: Vector2 = yr.get_center()
	var b := _new(c.hub_index * 13 + 6 + int(absf(yr.position.y)))
	var spots: Array = [
		[Vector2(-5.6, -5.2), 9, "paint:oxide"], [Vector2(5.6, -5.2), 7, "paint:primer"],
		[Vector2(-5.6, 4.6), 12, "paint:primer"], [Vector2(5.6, 4.6), 5, "paint:oxide"],
	]
	for s: Array in spots:
		var p: Vector2 = s[0]
		var r := Rect2(yc + p - Vector2(1.4, 3.2), Vector2(2.8, 6.4))
		if not c.is_free(r, 0.3):
			continue
		var n: int = s[1]
		_plate_stack(b, Vector3(p.x, 0.03, p.y), n, 6.0, 2.2, s[2])
		if hull:
			_stacks.append([yc + p, n])  # [restart] where the lift may find its fallen plate
		c.solid(Vector3(yc.x + p.x, 0, yc.y + p.y), Vector3(2.6, 0.3 + n * 0.105, 6.2))
	_kit(c, b, BaseCharacter.at(yc))
	if not hull:
		return
	# A curved hull section on a timber cradle, in the shed's corner of the yard.
	var hp := yc + Vector2(-_shed_dir * 7.0, 8.4 * (1.0 if yc.y < 0.0 else -1.0))
	var hr := Rect2(hp - Vector2(2.4, 3.6), Vector2(4.8, 7.2))
	if c.is_free(hr, 0.3):
		var h := _new(c.hub_index * 13 + 7)
		var R: float = 4.2
		var prof := PackedVector3Array([Vector3(R, -3.0, 1), Vector3(R, 3.0, 1), Vector3(R - 0.1, 3.0, 1), Vector3(R - 0.1, -3.0, 1), Vector3(R, -3.0, 1)])
		# Revolve 70 degrees about a horizontal axis (along z): a shallow curved plate, belly down.
		h.add("paint:primer", KitMesh.lathe(prof, 12, 70.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, deg_to_rad(-55.0)), Vector3(0, R + 0.55, 0)))
		for z: float in [-2.2, 0.0, 2.2]:
			h.box("paint:timber", Vector3(3.6, 0.5, 0.35), Transform3D(Basis(), Vector3(0, 0.25, z)), 0.03)
			h.box("paint:timber", Vector3(0.35, 0.5, 0.35), Transform3D(Basis(), Vector3(-1.5, 0.5, z)), 0.03)
			h.box("paint:timber", Vector3(0.35, 0.5, 0.35), Transform3D(Basis(), Vector3(1.5, 0.5, z)), 0.03)
		_kit(c, h, BaseCharacter.at(hp))
		c.solid(Vector3(hp.x, 0, hp.y), Vector3(4.4, 2.4, 6.4))


# --- Flat wagons on the siding -------------------------------------------------------------------

const WAGON_L: float = 9.0


func _wagon_mesh(b: KitMesh.Builder, z: float, loaded: int) -> void:
	var l: float = WAGON_L
	b.box("paint:wagon", Vector3(2.6, 0.32, l), Transform3D(Basis(), Vector3(0, 1.05, z)), 0.03)
	b.box("dark_steel", Vector3(0.3, 0.4, l - 1.0), Transform3D(Basis(), Vector3(-0.9, 0.75, z)), 0.02)
	b.box("dark_steel", Vector3(0.3, 0.4, l - 1.0), Transform3D(Basis(), Vector3(0.9, 0.75, z)), 0.02)
	for bz: float in [-l * 0.33, l * 0.33]:
		b.box("dark_steel", Vector3(2.0, 0.35, 2.2), Transform3D(Basis(), Vector3(0, 0.62, z + bz)), 0.03)
		for wz: float in [-0.75, 0.75]:
			for wx: float in [-0.72, 0.72]:
				b.cyl("dark_steel", 0.43, 0.14, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(wx + 0.07, 0.43, z + bz + wz)), 0.02, 12)
	for ez: float in [-1.0, 1.0]:
		for bx: float in [-0.85, 0.85]:
			b.cyl("steel", 0.16, 0.45, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(bx, 1.0, z + ez * (l * 0.5 + 0.22))), 0.02, 10)
		# Stanchions along the sides hold the load.
	for sz: float in [-3.4, -1.2, 1.2, 3.4]:
		for sx: float in [-1.22, 1.22]:
			b.box("dark_steel", Vector3(0.12, 0.8, 0.12), Transform3D(Basis(), Vector3(sx, 1.6, z + sz)), 0.01)
	if loaded > 0:
		for i: int in loaded:
			b.box("paint:oxide" if i % 3 != 2 else "paint:primer", Vector3(2.2, 0.1, 4.1), Transform3D(Basis(), Vector3(0, 1.27 + float(i) * 0.105, z - 2.2)), 0.015)
			b.box("paint:primer" if i % 2 == 0 else "paint:oxide", Vector3(2.2, 0.1, 4.1), Transform3D(Basis(), Vector3(0, 1.27 + float(i) * 0.105, z + 2.2)), 0.015)


func _wagons(c: BaseCharacter, yr: Rect2) -> void:
	var wr: Rect2 = _rect(c, _wagon)
	var x: float = yr.get_center().x
	var dirz: float = signf(wr.get_center().y - yr.get_center().y)
	var b := _new(c.hub_index * 13 + 8)
	# Two wagons up against the buffer stop in the next block (one loaded), clear of the street;
	# one under the gantry, being loaded.
	var stop_z: float = _track_span(c, yr).y
	var pair: float = (WAGON_L + 0.45) * 2.0
	var z0: float = stop_z - dirz * (1.9 + pair * 0.5)
	_wagon_mesh(b, -(WAGON_L * 0.5 + 0.45), 6)
	_wagon_mesh(b, WAGON_L * 0.5 + 0.45, 0)
	_kit(c, b, BaseCharacter.at(Vector2(x, z0)))
	c.solid(Vector3(x, 0, z0), Vector3(2.7, 1.8, pair))
	var b2 := _new(c.hub_index * 13 + 9)
	_wagon_mesh(b2, 0.0, 3)
	var z1: float = _gantry_z(yr)
	_kit(c, b2, BaseCharacter.at(Vector2(x, z1)))
	c.solid(Vector3(x, 0, z1), Vector3(2.7, 1.6, WAGON_L + 0.9))


# --- The fabrication shed ------------------------------------------------------------------------

func _fab_shed(c: BaseCharacter, sr: Rect2) -> void:
	var sc: Vector2 = sr.get_center()
	# Long axis along z (the block is square: 20 m long, 12 m wide), its big door faces the yard.
	var L: float = 19.6
	var W: float = 12.0
	var H: float = 7.6
	var xoff: float = -_shed_dir * (sr.size.x * 0.5 - W * 0.5 - 0.8)  # hard against the yard side
	var b := _new(c.hub_index * 13 + 10)
	# Steel portal frames every 3.9 m, cladding between them, a strip of glazing under the eaves.
	var bays: int = 5
	for i: int in bays + 1:
		var z: float = -L * 0.5 + float(i) * L / float(bays)
		for s: float in [-1.0, 1.0]:
			b.box("dark_steel", Vector3(0.4, H, 0.4), Transform3D(Basis(), Vector3(s * (W * 0.5 + 0.05), H * 0.5, z)), 0.03)
	for s2: float in [-1.0, 1.0]:
		b.box("paint:accent", Vector3(0.2, H - 1.4, L), Transform3D(Basis(), Vector3(s2 * W * 0.5, (H - 1.4) * 0.5, 0)), 0.03)
		b.box("glass", Vector3(0.1, 0.9, L - 0.4), Transform3D(Basis(), Vector3(s2 * (W * 0.5 + 0.02), H - 0.95, 0)), 0.0)
		b.box("paint:accent", Vector3(0.22, 0.5, L), Transform3D(Basis(), Vector3(s2 * W * 0.5, H - 0.25, 0)), 0.02)
		b.box("concrete", Vector3(0.35, 0.6, L + 0.3), Transform3D(Basis(), Vector3(s2 * (W * 0.5 + 0.05), 0.3, 0)), 0.03)
	# Gable ends: cladding with a big roller door on the yard end.
	var roof_rise: float = 2.0
	for e: float in [-1.0, 1.0]:
		var ez: float = e * L * 0.5
		b.box("paint:accent", Vector3(W, H, 0.2), Transform3D(Basis(), Vector3(0, H * 0.5, ez)), 0.03)
		# The gable triangle as a short stack of narrowing strips.
		for k: int in 4:
			var ww: float = W * (1.0 - (float(k) + 0.5) / 4.0)
			b.box("paint:accent", Vector3(ww, roof_rise / 4.0, 0.2), Transform3D(Basis(), Vector3(0, H + (float(k) + 0.5) * roof_rise / 4.0, ez)), 0.0)
	# Roller door on the end towards the yard (or the street), hazard-striped jambs.
	var dz: float = L * 0.5 + 0.12
	var ydir: float = signf(sr.get_center().y) if sr.get_center().y != 0.0 else 1.0
	dz *= -ydir if absf(sr.get_center().y) > 1.0 else 1.0
	b.box("paint:door", Vector3(6.0, 5.4, 0.12), Transform3D(Basis(), Vector3(0, 2.7, dz)), 0.02)
	for k2: int in 9:
		b.box("dark_steel", Vector3(6.0, 0.05, 0.05), Transform3D(Basis(), Vector3(0, 0.6 + float(k2) * 0.6, dz + signf(dz) * 0.08)), 0.0)
	for jx: float in [-3.2, 3.2]:
		b.box("hazard", Vector3(0.45, 5.6, 0.3), Transform3D(Basis(), Vector3(jx, 2.8, dz)), 0.02)
	b.box("dark_steel", Vector3(7.0, 0.6, 0.5), Transform3D(Basis(), Vector3(0, 5.8, dz)), 0.02)
	b.box("trim:warm", Vector3(0.5, 0.18, 0.2), Transform3D(Basis(), Vector3(0, 6.3, dz + signf(dz) * 0.2)), 0.0)
	# Pitched roof, a raised glazed monitor along the ridge (the roof lights).
	var half_w: float = W * 0.5 + 0.4
	var slope: float = atan2(roof_rise, half_w)
	var rl: float = sqrt(half_w * half_w + roof_rise * roof_rise)
	for s3: float in [-1.0, 1.0]:
		var bas := Basis(Vector3.FORWARD, -s3 * slope)
		b.box("paint:roof", Vector3(rl, 0.18, L + 0.6), Transform3D(bas, Vector3(s3 * half_w * 0.5, H + roof_rise * 0.5, 0)), 0.03)
		# Roof light panels on each slope.
		for k3: int in bays:
			var z3: float = -L * 0.5 + (float(k3) + 0.5) * L / float(bays)
			b.box("glass", Vector3(rl * 0.45, 0.06, 2.2), Transform3D(bas, Vector3(s3 * half_w * 0.5, H + roof_rise * 0.5 + 0.12, z3)), 0.0)
	b.box("paint:roof", Vector3(3.0, 0.16, L - 2.0), Transform3D(Basis(), Vector3(0, H + roof_rise + 1.1, 0)), 0.02)
	for s4: float in [-1.0, 1.0]:
		b.box("glass", Vector3(0.08, 1.0, L - 2.4), Transform3D(Basis(), Vector3(s4 * 1.4, H + roof_rise + 0.5, 0)), 0.0)
	# Two vent stacks on the roof.
	for vz: float in [-L * 0.3, L * 0.25]:
		b.cyl("dark_steel", 0.35, 2.4, Transform3D(Basis(), Vector3(W * 0.25, H + 1.0, vz)), 0.03, 12)
		b.cyl("dark_steel", 0.5, 0.3, Transform3D(Basis(), Vector3(W * 0.25, H + 3.4, vz)), 0.03, 12)
	var p := Vector2(sc.x + xoff, sc.y)
	_kit(c, b, BaseCharacter.at(p))
	c.solid(Vector3(p.x, 0, p.y), Vector3(W + 0.6, H + roof_rise, L + 0.4))
	# A forklift parked by the door and a rack of offcuts against the long wall.
	var fb := _new(c.hub_index * 13 + 11)
	fb.box("paint:main", Vector3(1.3, 1.1, 2.2), Transform3D(Basis(), Vector3(0, 0.85, 0)))
	fb.box("dark_steel", Vector3(1.2, 0.1, 1.6), Transform3D(Basis(), Vector3(0, 2.2, -0.2)), 0.0)
	for px: float in [-0.55, 0.55]:
		fb.box("dark_steel", Vector3(0.08, 2.2, 0.08), Transform3D(Basis(), Vector3(px, 1.2, 0.6)), 0.0)
		fb.box("dark_steel", Vector3(0.08, 2.2, 0.08), Transform3D(Basis(), Vector3(px, 1.2, -0.95)), 0.0)
		fb.box("dark_steel", Vector3(0.12, 3.0, 0.14), Transform3D(Basis(), Vector3(px * 0.7, 1.5, 1.2)), 0.0)
		fb.box("steel", Vector3(0.14, 0.05, 1.2), Transform3D(Basis(), Vector3(px * 0.6, 0.12, 1.9)), 0.0)
	for wz2: float in [-0.7, 0.7]:
		for wx2: float in [-0.65, 0.65]:
			fb.cyl("rubber", 0.3, 0.25, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(wx2 + 0.12 * signf(wx2), 0.3, wz2)), 0.02, 12)
	var fp := Vector2(p.x - _shed_dir * 0.5 + W * 0.25, p.y + signf(dz) * (L * 0.5 + 3.2))
	if c.is_free(Rect2(fp - Vector2(1.0, 1.8), Vector2(2.0, 3.6)), 0.3):
		_kit(c, fb, BaseCharacter.at(fp, PI if dz > 0.0 else 0.0))
		c.solid(Vector3(fp.x, 0, fp.y), Vector3(1.4, 2.4, 3.0))


# --- Yard lamps: two tall flood masts, dark until the base is restored ---------------------------

func _lamps(c: BaseCharacter, yr: Rect2) -> void:
	var yc: Vector2 = yr.get_center()
	for s: float in [-1.0, 1.0]:
		var p := yc + Vector2(s * 8.0, -s * 9.6)
		var b := _new(c.hub_index * 13 + 12 + int(s))
		b.box("concrete", Vector3(0.9, 0.5, 0.9), Transform3D(Basis(), Vector3(0, 0.25, 0)), 0.04)
		b.cyl("steel", 0.14, 11.0, Transform3D(Basis(), Vector3(0, 0.5, 0)), 0.02, 10)
		b.box("dark_steel", Vector3(1.8, 0.15, 0.3), Transform3D(Basis(), Vector3(0, 11.3, 0)), 0.0)
		for lx: float in [-0.6, 0.6]:
			b.box("dark_steel", Vector3(0.55, 0.4, 0.4), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(lx, 11.0, 0.15)), 0.02)
			b.box("trim:warm", Vector3(0.45, 0.05, 0.3), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(lx, 10.8, 0.28)), 0.0)
		var yaw: float = atan2(-(p.x - yc.x), -(p.y - yc.y))
		_kit(c, b, BaseCharacter.at(p, yaw + PI))
		c.solid(Vector3(p.x, 0, p.y), Vector3(0.5, 11.0, 0.5))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.5)
		l.omni_range = 22.0
		l.light_energy = 1.2
		l.shadow_enabled = false
		l.position = Vector3(p.x, 10.4, p.y) + Vector3(yc.x - p.x, 0, yc.y - p.y).normalized() * 0.6
		c.add_child(l)
		_lights.append(l)


## Weeds through the concrete (kerbs, rails, bases): dry while broken, green once restored.
func _weeds(c: BaseCharacter, pts: Array[Vector2]) -> void:
	if pts.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = KitMesh.grass_tuft(11, 0.42)
	mm.instance_count = pts.size()
	var r := RandomNumberGenerator.new()
	r.seed = c.hub_index * 31 + pts.size()
	for i: int in pts.size():
		var s: float = r.randf_range(1.1, 2.6)
		var bas := Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * r.randf_range(0.8, 1.3), s))
		mm.set_instance_transform(i, Transform3D(bas, Vector3(pts[i].x, 0.04, pts[i].y)))
	_tufts = MultiMeshInstance3D.new()
	_tufts.name = "Weeds"
	_tufts.multimesh = mm
	_tufts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(_tufts)


func set_state(_c: BaseCharacter, state: String, level: int) -> void:
	var powered: bool = level >= 2 and state != "broken"
	if is_instance_valid(_tufts):
		_tufts.material_override = KitMat.foliage(state)
	for mi: MeshInstance3D in _meshes:
		if is_instance_valid(mi):
			KitMat.apply(mi, state, powered, PAL)
	if is_instance_valid(_slab):
		_slab.set_surface_override_material(0, KitMat.concrete(state, Color(0.36, 0.355, 0.34)))
	# [restart] The plate lift: played once on a live broken -> powered change (the base woken in
	# play); a load, a base streamed back in or a repeated update shows the settled pose at once.
	if is_instance_valid(lift):
		var live: bool = _last_state == "broken" and powered and lift.is_inside_tree()
		if not powered:
			lift.show_broken()
		elif live:
			lift.play()
		elif not lift.playing:
			lift.show_settled()
		lift.refresh_materials()
	_last_state = state
	for n: Node3D in _broken_only:
		if is_instance_valid(n):
			n.visible = state == "broken"
	for n2: Node3D in _restored_only:
		if is_instance_valid(n2):
			n2.visible = state == "restored" and not (is_instance_valid(lift) and lift.playing)
	for l: OmniLight3D in _lights:
		if is_instance_valid(l):
			l.visible = state == "restored"
