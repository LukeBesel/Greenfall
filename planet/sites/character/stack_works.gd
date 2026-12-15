extends BaseLook
## Stack Works: the fuel works. A process block with a cracking tower and two brick smokestacks
## over a furnace house; a tank farm of white storage tanks on one side, a row of horizontal gas
## bullets on the other; pipe racks carry the lines over the streets between them, so you can see
## where the fuel goes. White tanks, brick-red stacks, grey steel: unlike Gantry Works' yellow
## crane over red plates, and unlike the brick downtown.
## Broken: soot-black stack tops and furnace roof, rust, lamps dark. Restored: clean paint, warm
## lamps on the tower platforms, red obstruction lights on the stacks, no smoke.
## [V05] A feed conveyor climbs to a chute in the furnace house's side wall, a load of salvage asleep
## on its tail. Woken in play, the belt takes up that first load and tips it into the furnace, whose
## charging door then glows (stack_works_feed.gd).

const WORKS_LOT: int = 7  # a block type no town pass dresses (see gantry_works.gd)
const STACK_H: float = 31.0
const TOWER_H: float = 27.0
const RACK_Y: float = 6.6   # pipe rack deck: clear over a street
const PAL: Dictionary = {
	"main": "#cfc9b9", "broken_main": "#8f8a7c",     # tanks, off-white
	"accent": "#4f6a6b", "broken_accent": "#465452",  # tank bands, doors
	"brick": "#8a4a38", "tower": "#a9a69c", "pipe_a": "#9d998f", "pipe_b": "#a88431",
	"pipe_c": "#5b6c5a", "roof": "#4a4f4f",
}

var _proc: Vector2i = Vector2i(99, 99)
var _tanks: Vector2i = Vector2i(99, 99)
var _bullets: Vector2i = Vector2i(99, 99)
var _meshes: Array[MeshInstance3D] = []
var _tufts: MultiMeshInstance3D
var _slab: MeshInstance3D  # the works' own concrete: darker, oil-stained (reads from the rocket)
var _broken_only: Array[Node3D] = []
var _restored_only: Array[Node3D] = []
var _lights: Array[OmniLight3D] = []
## [V05] The furnace's feed conveyor and its first load (stack_works_feed.gd).
var feed: StackFeed
var _last_state: String = ""


func plan(c: BaseCharacter) -> void:
	# (process block, tank farm beside it in x, gas bullets beside it in z); the first that fits.
	# The process block straight across from the rocket pad first (stacks under 33 m): the play
	# camera looks that way.
	var opts: Array = [
		[Vector2i(0, -1), Vector2i(-1, -1), Vector2i(0, -2)],
		[Vector2i(0, -1), Vector2i(1, -1), Vector2i(0, -2)],
		[Vector2i(-1, 1), Vector2i(-2, 1), Vector2i(-1, 2)],
		[Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)],
		[Vector2i(-1, -1), Vector2i(-2, -1), Vector2i(-1, -2)],
		[Vector2i(1, -1), Vector2i(2, -1), Vector2i(1, -2)],
		[Vector2i(-1, 1), Vector2i(0, 1), Vector2i(-1, 2)],
		[Vector2i(1, -1), Vector2i(0, -1), Vector2i(1, -2)],
	]
	for o: Array in opts:
		if _ok_block(c, o[0]) and _ok_block(c, o[1]) and _ok_block(c, o[2]):
			_proc = o[0]
			_tanks = o[1]
			_bullets = o[2]
			break
	if _proc.x == 99:
		for k: Vector2i in [Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(2, 0), Vector2i(-2, 0)]:
			if _ok_block(c, k):
				_proc = k
				break
	for k2: Vector2i in [_proc, _tanks, _bullets]:
		if k2.x != 99:
			c.clear_block(k2, WORKS_LOT)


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
	if _proc.x == 99:
		return
	var pr: Rect2 = _rect(c, _proc)
	var slab := _new(c.hub_index * 17 + 1)
	for k: Vector2i in [_proc, _tanks, _bullets]:
		if k.x == 99:
			continue
		var r: Rect2 = _rect(c, k)
		slab.box("concrete", Vector3(r.size.x, 0.06, r.size.y), Transform3D(Basis(), Vector3(r.get_center().x - pr.get_center().x, 0.0, r.get_center().y - pr.get_center().y)), 0.02)
	_slab = _kit(c, slab, BaseCharacter.at(pr.get_center()))
	await BuildBudget.check("site:character")
	_process(c, pr)
	await BuildBudget.check("site:character")
	if _tanks.x != 99:
		_tank_farm(c, _rect(c, _tanks))
		await BuildBudget.check("site:character")
		_rack(c, pr, _rect(c, _tanks))
	await BuildBudget.check("site:character")
	if _bullets.x != 99:
		_bullet_row(c, _rect(c, _bullets))
		await BuildBudget.check("site:character")
		_rack(c, pr, _rect(c, _bullets))
	var w: Array[Vector2] = []
	var r := RandomNumberGenerator.new()
	r.seed = c.hub_index * 7 + 5
	if _tanks.x != 99:
		var tc: Vector2 = _rect(c, _tanks).get_center()
		for t: Array in [[Vector2(-5.6, -5.0), 3.8], [Vector2(5.6, -5.0), 3.8], [Vector2(0.0, 5.2), 4.6]]:
			for k: int in 14:
				var a: float = r.randf() * TAU
				w.append(tc + (t[0] as Vector2) + Vector2(cos(a), sin(a)) * (float(t[1]) + r.randf_range(0.45, 0.9)))
		var hs: float = _rect(c, _tanks).size.x * 0.5 - 0.55
		for k2: int in 30:
			var e: float = r.randf_range(-hs, hs)
			w.append(tc + ([Vector2(e, -hs), Vector2(e, hs), Vector2(-hs, e), Vector2(hs, e)][k2 % 4] as Vector2))
	for av: Vector3 in _avoid:
		for k3: int in 8:
			var a2: float = r.randf() * TAU
			w.append(Vector2(av.x, av.y) + Vector2(cos(a2), sin(a2)) * (av.z * 0.75 + r.randf_range(0.3, 0.8)))
	_weeds(c, w)
	if DevHooks.has("load-report") or DevHooks.has("base-tour"):
		print("[base-look] stack_works process %s tanks %s bullets %s: %d meshes, %d solids" % [_proc, _tanks, _bullets, _meshes.size(), c.foot.size()])


# --- Process block: cracking tower, furnace house, two stacks -----------------------------------

func _process(c: BaseCharacter, pr: Rect2) -> void:
	var pc: Vector2 = pr.get_center()
	# Stacks on the far side of the block from the town centre, the tower towards it.
	var away: Vector2 = pc.normalized() if pc.length() > 1.0 else Vector2(0, 1)
	var side := Vector2(-away.y, away.x)
	var b := _new(c.hub_index * 17 + 2)
	var soot := _new(c.hub_index * 17 + 3)
	var stack_at: Array[Vector2] = [away * 6.2 + side * 4.6, away * 6.2 - side * 4.6]
	for i: int in 2:
		var sp: Vector2 = stack_at[i]
		var h: float = STACK_H - float(i) * 3.0
		# Tapered brick stack on a square concrete base, a steel cap ring and a ladder.
		b.box("concrete", Vector3(3.6, 1.6, 3.6), Transform3D(Basis(), Vector3(sp.x, 0.8, sp.y)), 0.05)
		var prof := PackedVector3Array([Vector3(1.45, 0, 1), Vector3(0.95, h, 1), Vector3(0.0, h, 1)])
		b.add("paint:brick", KitMesh.lathe(prof, 18), Transform3D(Basis(), Vector3(sp.x, 1.6, sp.y)))
		b.cyl("dark_steel", 1.08, 0.5, Transform3D(Basis(), Vector3(sp.x, 1.6 + h - 0.6, sp.y)), 0.05, 18)
		b.cyl("dark_steel", 1.4, 0.18, Transform3D(Basis(), Vector3(sp.x, 1.6 + h * 0.62, sp.y)), 0.03, 18)
		for rr: float in [-0.22, 0.22]:
			var o: Vector3 = Vector3(side.x, 0, side.y) * rr
			var out: Vector3 = Vector3(-away.x, 0, -away.y)
			b.rod("steel", Vector3(sp.x, 1.6, sp.y) + out * 1.55 + o, Vector3(sp.x, 1.6 + h - 1.0, sp.y) + out * 1.05 + o, 0.03)
		var top := Vector3(sp.x, 1.6 + h, sp.y)
		b.box("trim:red", Vector3(0.22, 0.22, 0.22), Transform3D(Basis(), top + Vector3(0, 0.15, 0)), 0.0)
		# Soot: a black collar and streaks down the top of each stack (broken only).
		var sprof := PackedVector3Array([Vector3(1.04, h - 6.0, 1), Vector3(0.99, h + 0.05, 1), Vector3(0.6, h + 0.05, 1)])
		soot.add("rubber", KitMesh.lathe(sprof, 18), Transform3D(Basis(), Vector3(sp.x, 1.6, sp.y)))
		c.solid(Vector3(sp.x + pc.x, 0, sp.y + pc.y), Vector3(2.6, h + 1.6, 2.6))
		_avoid.append(Vector3(sp.x + pc.x, sp.y + pc.y, 2.6))
	# Furnace house between the stacks: brick walls, a steel roof, a flue to each stack.
	var fh := away * 0.4
	var fbas := Basis(Vector3.UP, atan2(side.x, side.y))
	b.box("paint:brick", Vector3(6.0, 5.2, 4.6), Transform3D(fbas, Vector3(fh.x, 2.6, fh.y)), 0.05)
	b.box("paint:roof", Vector3(6.4, 0.3, 5.0), Transform3D(fbas, Vector3(fh.x, 5.35, fh.y)), 0.03)
	b.box("paint:accent", Vector3(1.8, 3.0, 0.14), Transform3D(fbas, Vector3(fh.x, 1.5, fh.y) + fbas * Vector3(0, 0, -2.33)), 0.02)
	for i2: int in 2:
		var sp2: Vector2 = stack_at[i2]
		var a := Vector3(fh.x, 4.6, fh.y) + Vector3(sp2.x - fh.x, 0, sp2.y - fh.y).normalized() * 2.6
		b.tube("dark_steel", PackedVector3Array([a, Vector3(sp2.x, 4.6, sp2.y) - Vector3(sp2.x - fh.x, 0, sp2.y - fh.y).normalized() * 1.3]), 0.55, 12)
	soot.box("rubber", Vector3(6.5, 0.06, 5.1), Transform3D(fbas, Vector3(fh.x, 5.53, fh.y)), 0.0)
	c.solid(Vector3(fh.x + pc.x, 0, fh.y + pc.y), Vector3(6.4, 5.5, 6.4), atan2(side.x, side.y))
	_feed(c, pc, away, side)
	# Cracking tower: a tall column on a plinth with platforms, a caged ladder and nozzles.
	var tp: Vector2 = -away * 5.4 + side * 2.4
	var t0 := Vector3(tp.x, 0, tp.y)
	b.box("concrete", Vector3(4.2, 1.0, 4.2), Transform3D(Basis(), t0 + Vector3(0, 0.5, 0)), 0.05)
	b.cyl("paint:tower", 1.45, 6.0, Transform3D(Basis(), t0 + Vector3(0, 1.0, 0)), 0.05, 18)
	b.cyl("paint:tower", 1.1, TOWER_H - 7.0, Transform3D(Basis(), t0 + Vector3(0, 7.0, 0)), 0.05, 18)
	var cap := PackedVector3Array([Vector3(1.1, 0, 1), Vector3(0.7, 0.9, 1), Vector3(0.0, 1.0, 1)])
	b.add("paint:tower", KitMesh.lathe(cap, 18), Transform3D(Basis(), t0 + Vector3(0, TOWER_H, 0)))
	b.cyl("paint:tower", 1.2, 0.2, Transform3D(Basis(), t0 + Vector3(0, 7.0, 0)), 0.03, 18)
	var lit := _new(c.hub_index * 17 + 4)
	for py: float in [9.0, 15.5, 22.0, TOWER_H]:
		b.cyl("dark_steel", 2.2, 0.14, Transform3D(Basis(), t0 + Vector3(0, py - 0.14, 0)), 0.02, 18)
		_ring_rail_at(b, t0, 2.1, py, 12)
		lit.box("trim:warm", Vector3(0.18, 0.12, 0.18), Transform3D(Basis(), t0 + Vector3(2.0, py + 1.2, 0)), 0.0)
	for rr2: float in [-0.25, 0.25]:
		b.rod("steel", t0 + Vector3(-1.45, 1.0, rr2), t0 + Vector3(-1.45, TOWER_H + 1.0, rr2), 0.03)
	for k: int in 14:
		var hy: float = 3.0 + float(k) * 1.8
		b.rod("steel", t0 + Vector3(-1.45, hy, -0.4), t0 + Vector3(-1.95, hy, 0.0), 0.025)
		b.rod("steel", t0 + Vector3(-1.95, hy, 0.0), t0 + Vector3(-1.45, hy, 0.4), 0.025)
	# Overhead line from the tower top down to the rack side, and a nozzle at each platform.
	b.tube("paint:pipe_b", PackedVector3Array([t0 + Vector3(0.6, TOWER_H + 0.6, 0.6), t0 + Vector3(1.6, TOWER_H + 0.2, 1.6), t0 + Vector3(1.6, RACK_Y + 0.6, 1.6), t0 + Vector3(3.2, RACK_Y + 0.6, 1.6)]), 0.22, 8, 0.6)
	for ny: float in [5.0, 12.0, 19.0]:
		b.cyl("paint:tower", 0.25, 0.8, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), t0 + Vector3(1.4 + 0.4, ny, 0)), 0.02, 10)
	c.solid(Vector3(tp.x + pc.x, 0, tp.y + pc.y), Vector3(3.2, TOWER_H + 1.0, 3.2))
	_avoid.append(Vector3(tp.x + pc.x, tp.y + pc.y, 2.4))
	# A catwalk from the tower's second platform over to the nearer stack's ladder.
	var cw0: Vector3 = t0 + Vector3(0, 15.5, 0)
	var cw1 := Vector3(stack_at[0].x, 15.5, stack_at[0].y)
	var dirc: Vector3 = (cw1 - cw0)
	dirc.y = 0.0
	var lc: float = dirc.length()
	var dn: Vector3 = dirc / lc
	var nrm := Vector3(-dn.z, 0, dn.x)
	var a0: Vector3 = cw0 + dn * 2.2
	var a1: Vector3 = cw1 - dn * 1.3
	_beam(b, "dark_steel", a0 + Vector3(0, -0.1, 0), a1 + Vector3(0, -0.1, 0), 0.9, 0.12)
	for s: float in [-0.45, 0.45]:
		b.rod("steel", a0 + nrm * s + Vector3(0, 1.0, 0), a1 + nrm * s + Vector3(0, 1.0, 0), 0.035)
		var n: int = int((a1 - a0).length() / 2.0)
		for k2: int in n + 1:
			var q: Vector3 = a0.lerp(a1, float(k2) / float(maxi(n, 1)))
			b.rod("steel", q + nrm * s, q + nrm * s + Vector3(0, 1.0, 0), 0.025)
	_kit(c, b, BaseCharacter.at(pc))
	var sm := _kit(c, soot, BaseCharacter.at(pc))
	_broken_only.append(sm)
	var lm := _kit(c, lit, BaseCharacter.at(pc))
	_restored_only.append(lm)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.76, 0.48)
	l.omni_range = 18.0
	l.light_energy = 1.0
	l.position = Vector3(tp.x + pc.x, 9.5, tp.y + pc.y) + Vector3(2.0, 0, 0)
	c.add_child(l)
	_lights.append(l)



# --- [V05] The feed conveyor: salvage up an inclined belt into the furnace (stack_works_feed.gd) ----

## The conveyor stands off the furnace house's -side wall (the door's wall), beside the door on the
## pad's side, and climbs to a chute into that wall: from the pad the play camera sees it side on.
## Its frame: origin on the ground under the tail drum, +z towards the wall.
func _feed(c: BaseCharacter, pc: Vector2, away: Vector2, side: Vector2) -> void:
	var run: float = 7.2
	var head_y: float = 4.6
	var tail_y: float = 0.9
	var wall_gap: float = 0.7  # head drum's axis to the wall
	var o2: Vector2 = pc - away * 1.5 - side * (2.3 + wall_gap + run)
	var dir2: Vector2 = -side
	var yaw: float = atan2(dir2.x, dir2.y)
	# Its footprint must be open ground (the town's buildings and props, the lake, the yard).
	for fz: float in [0.0, 1.8, 3.6, 5.2]:  # (the furnace's own collider reaches 0.9 m past its wall)
		var q2: Vector2 = o2 + dir2 * fz
		if not c.is_free(Rect2(q2 - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), 0.1):
			print("[base-look] stack_works: no room for the feed conveyor (at %.1f m)" % fz)
			return
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(o2.x, 0, o2.y))
	feed = StackFeed.new()
	feed.name = "FeedConveyor"
	feed.run = run
	feed.head_y = head_y
	feed.tail_y = tail_y
	feed.transform = xf
	c.add_child(feed)
	feed.setup(func(sd: int) -> KitMesh.Builder: return _new(sd), func(bb: KitMesh.Builder, x2: Transform3D) -> MeshInstance3D: return _kit(c, bb, x2), c.hub_index * 17 + 40)
	var deck: Transform3D = feed.deck
	var bl: float = feed.belt_len
	var r: float = StackFeed.R_DRUM
	var b := _new(c.hub_index * 17 + 45)
	# Stringers (channels) the drums and idlers sit in, the belt's top and return runs.
	for sx: float in [-0.53, 0.53]:
		b.box("paint:pipe_c", Vector3(0.08, 0.3, bl + 0.5), deck * Transform3D(Basis(), Vector3(sx, 0, bl * 0.5)), 0.01)
		for zz: float in [0.0, bl]:  # bearing blocks on the drum axles
			b.box("dark_steel", Vector3(0.12, 0.16, 0.22), deck * Transform3D(Basis(), Vector3(sx * 1.08, 0, zz)), 0.01)
	b.box("rubber", Vector3(0.9, 0.025, bl), deck * Transform3D(Basis(), Vector3(0, r + 0.0125, bl * 0.5)), 0.0)
	b.box("rubber", Vector3(0.9, 0.025, bl), deck * Transform3D(Basis(), Vector3(0, -r - 0.0125, bl * 0.5)), 0.0)
	# Idlers under the top run, from stringer to stringer, every metre.
	var zi: float = 0.8
	while zi < bl - 0.5:
		b.cyl("steel", 0.06, 0.98, deck * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.49, r - 0.06, zi)), 0.005, 8)
		zi += 1.0
	# Skirt boards over the tail (where the load is put on) and a flared feed hopper.
	for sx2: float in [-0.44, 0.44]:
		b.box("paint:accent", Vector3(0.05, 0.34, 1.9), deck * Transform3D(Basis(), Vector3(sx2, r + 0.19, 0.85)), 0.01)
		b.box("paint:accent", Vector3(0.05, 0.4, 0.7), deck * Transform3D(Basis(Vector3.FORWARD, signf(sx2) * 0.5), Vector3(sx2 + signf(sx2) * 0.1, r + 0.5, 0.45)), 0.01)
	b.box("paint:accent", Vector3(0.95, 0.36, 0.05), deck * Transform3D(Basis(), Vector3(0, r + 0.2, -0.22)), 0.01)  # back board
	# Legs: braced trestles down to footings, straight under the stringers.
	var tan_a: float = (head_y - tail_y) / run
	for lz: float in [0.35, 3.1, 5.8]:
		var top: float = tail_y + lz * tan_a - 0.17
		for sx3: float in [-0.53, 0.53]:
			b.box("dark_steel", Vector3(0.1, top, 0.1), Transform3D(Basis(), Vector3(sx3, top * 0.5, lz)), 0.01)
			b.box("concrete", Vector3(0.36, 0.14, 0.36), Transform3D(Basis(), Vector3(sx3, 0.07, lz)), 0.02)
		b.box("dark_steel", Vector3(1.16, 0.08, 0.08), Transform3D(Basis(), Vector3(0, top * 0.55, lz)), 0.01)
		if top > 1.6:
			b.rod("steel", Vector3(-0.53, 0.25, lz), Vector3(0.53, top * 0.5, lz), 0.025, 5)
	# Drive: a geared motor on a bracket at the head drum's end, a guard over the coupling.
	var hd: Transform3D = deck * Transform3D(Basis(), Vector3(0, 0, bl))
	b.box("dark_steel", Vector3(0.5, 0.06, 0.5), hd * Transform3D(Basis(), Vector3(0.85, -0.28, 0)), 0.01)
	b.cyl("paint:pipe_c", 0.17, 0.42, hd * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(1.12, -0.05, 0)), 0.02, 12)
	b.box("paint:pipe_c", Vector3(0.26, 0.3, 0.3), hd * Transform3D(Basis(), Vector3(0.78, -0.08, 0)), 0.02)
	b.box("hazard", Vector3(0.18, 0.2, 0.26), hd * Transform3D(Basis(), Vector3(0.62, 0, 0)), 0.01)
	# Head hood over the drum and the chute down into the furnace wall; the charging door below it.
	var wz: float = run + wall_gap
	b.box("paint:pipe_c", Vector3(1.12, 0.06, 0.8), Transform3D(Basis(), Vector3(0, head_y + 0.42, run + 0.25)), 0.01)
	for sx4: float in [-0.56, 0.56]:
		b.box("paint:pipe_c", Vector3(0.05, 0.7, 0.8), Transform3D(Basis(), Vector3(sx4, head_y + 0.08, run + 0.25)), 0.01)
	_beam(b, "dark_steel", Vector3(0, head_y - 0.05, run + 0.45), Vector3(0, head_y - 0.75, wz - 0.02), 1.0, 0.5)
	b.box("dark_steel", Vector3(1.3, 0.75, 0.08), Transform3D(Basis(), Vector3(0, head_y - 1.75, wz - 0.04)), 0.02)
	b.box("dark_steel", Vector3(1.45, 0.08, 0.22), Transform3D(Basis(), Vector3(0, head_y - 2.16, wz - 0.11)), 0.01)  # sill
	_kit(c, b, xf)
	var gb := _new(c.hub_index * 17 + 46)
	gb.box("trim:warm", Vector3(1.0, 0.45, 0.02), Transform3D(Basis(), Vector3(0, head_y - 1.75, wz - 0.09)), 0.0)
	var glow: MeshInstance3D = c.add_kit(gb, xf, "", PAL)  # not in _meshes: the wake lights it
	glow.name = "FurnaceDoorGlow"
	feed.set_glow(glow)
	# Colliders: the low tail half and the high head half (Lumi walks round it, not under it).
	var mid_lo: Vector3 = xf * Vector3(0, 0, 1.45)
	var mid_hi: Vector3 = xf * Vector3(0, 0, 5.4)
	c.solid(Vector3(mid_lo.x, 0, mid_lo.z), Vector3(1.6, tail_y + 2.9 * tan_a + 0.6, 4.3), yaw)
	c.solid(Vector3(mid_hi.x, 0, mid_hi.z), Vector3(1.6, head_y + 0.5, 3.6), yaw)
	feed.show_broken()
	WakeShots.maybe_start(feed, c)  # dev: --wake-shots (tools/claude/wake_shots.gd)

func _ring_rail_at(b: KitMesh.Builder, at: Vector3, r: float, y: float, n: int) -> void:
	for i: int in n:
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		var p0: Vector3 = at + Vector3(cos(a0) * r, y, sin(a0) * r)
		var p1: Vector3 = at + Vector3(cos(a1) * r, y, sin(a1) * r)
		b.rod("steel", p0, p0 + Vector3(0, 1.0, 0), 0.025)
		b.rod("steel", p0 + Vector3(0, 1.0, 0), p1 + Vector3(0, 1.0, 0), 0.03)


# --- Tank farm: three white storage tanks with roof rails, stairs and a catwalk -------------------

func _tank(b: KitMesh.Builder, p: Vector3, r: float, h: float) -> void:
	b.cyl("concrete", r + 0.35, 0.3, Transform3D(Basis(), p), 0.04, 24)
	b.cyl("paint:main", r, h, Transform3D(Basis(), p + Vector3(0, 0.3, 0)), 0.06, 24)
	b.cyl("paint:accent", r + 0.03, 0.7, Transform3D(Basis(), p + Vector3(0, 0.3 + h * 0.62, 0)), 0.02, 24)
	var roof := PackedVector3Array([Vector3(r, 0, 1), Vector3(r * 0.15, 0.9, 1), Vector3(0, 0.95, 1)])
	b.add("paint:main", KitMesh.lathe(roof, 24), Transform3D(Basis(), p + Vector3(0, 0.3 + h, 0)))
	_ring_rail_at(b, p, r - 0.15, 0.3 + h, 14)
	# A stair up the side: stringers and treads along a tangent.
	var a: float = 0.6
	var foot := p + Vector3(cos(a) * (r + 0.6), 0.0, sin(a) * (r + 0.6))
	var tng := Vector3(-sin(a), 0, cos(a))
	var top: Vector3 = foot + tng * (h * 0.95) + Vector3(0, h + 0.3, 0)
	_beam(b, "dark_steel", foot, top, 0.9, 0.12)
	var n: int = int(h / 0.5)
	for k: int in n:
		var q: Vector3 = foot.lerp(top, (float(k) + 0.5) / float(n))
		b.box("dark_steel", Vector3(0.9, 0.05, 0.28), Transform3D(Basis(Vector3.UP, -a), q + Vector3(0, 0.08, 0)), 0.0)
	var out := Vector3(cos(a), 0, sin(a))
	b.rod("steel", foot + out * 0.45 + Vector3(0, 1.0, 0), top + out * 0.45 + Vector3(0, 1.0, 0), 0.035)


func _tank_farm(c: BaseCharacter, tr: Rect2) -> void:
	var tc: Vector2 = tr.get_center()
	var b := _new(c.hub_index * 17 + 5)
	var spots: Array = [[Vector2(-5.6, -5.0), 3.8, 7.0], [Vector2(5.6, -5.0), 3.8, 7.0], [Vector2(0.0, 5.2), 4.6, 8.2]]
	for s: Array in spots:
		var p: Vector2 = s[0]
		_tank(b, Vector3(p.x, 0.03, p.y), s[1], s[2])
		var d: float = float(s[1]) * 2.0
		c.solid(Vector3(tc.x + p.x, 0, tc.y + p.y), Vector3(d * 0.86, float(s[2]) + 1.3, d * 0.86))
		c.solid(Vector3(tc.x + p.x, 0, tc.y + p.y), Vector3(d * 0.86, float(s[2]) + 1.3, d * 0.86), PI * 0.25)
	# Catwalk between the two small tanks' roofs.
	var y: float = 7.3
	b.box("dark_steel", Vector3(4.0, 0.12, 0.9), Transform3D(Basis(), Vector3(0, y, -5.0)), 0.0)
	for z: float in [-5.45, -4.55]:
		b.rod("steel", Vector3(-2.0, y + 1.0, z), Vector3(2.0, y + 1.0, z), 0.035)
		for x: float in [-2.0, 0.0, 2.0]:
			b.rod("steel", Vector3(x, y, z), Vector3(x, y + 1.0, z), 0.025)
	# A low kerb round the farm (a bund you can step over) and the farm's pipe header.
	for e: Array in [[Vector3(0, 0.12, -tr.size.y * 0.5 + 0.2), Vector3(tr.size.x - 0.4, 0.25, 0.25)], [Vector3(0, 0.12, tr.size.y * 0.5 - 0.2), Vector3(tr.size.x - 0.4, 0.25, 0.25)],
			[Vector3(-tr.size.x * 0.5 + 0.2, 0.12, 0), Vector3(0.25, 0.25, tr.size.y - 0.4)], [Vector3(tr.size.x * 0.5 - 0.2, 0.12, 0), Vector3(0.25, 0.25, tr.size.y - 0.4)]]:
		b.box("concrete", e[1], Transform3D(Basis(), e[0]), 0.03)
	_kit(c, b, BaseCharacter.at(tc))


# --- Gas bullets: horizontal tanks on concrete saddles --------------------------------------------

func _bullet_row(c: BaseCharacter, br: Rect2) -> void:
	var bc: Vector2 = br.get_center()
	var b := _new(c.hub_index * 17 + 6)
	# The bullets lie along the rack's line (towards the plant), side by side across it.
	var dd: Vector2 = (bc - _rect(c, _proc).get_center()).normalized()
	var axis := Vector3(dd.x, 0, dd.y)
	var across := Vector3(-dd.y, 0, dd.x)
	var L: float = 12.0
	var R: float = 1.5
	for i: int in 3:
		var mid: Vector3 = across * ((float(i) - 1.0) * 6.4) + Vector3(0, 2.4, 0)  # 3 m walks between
		b.rod("paint:main", mid - axis * (L * 0.5), mid + axis * (L * 0.5), R, 20)
		for e: float in [-1.0, 1.0]:
			var dome := PackedVector3Array([Vector3(R, 0, 1), Vector3(R * 0.7, 0.55, 1), Vector3(0.0, 0.75, 1)])
			b.add("paint:main", KitMesh.lathe(dome, 20), Transform3D(_dome_basis(axis * e), mid + axis * e * (L * 0.5 - 0.1)))
			var sp: Vector3 = mid + axis * e * (L * 0.3)
			_beam(b, "concrete", Vector3(sp.x, 0.0, sp.z), Vector3(sp.x, 1.3, sp.z), 0.7, 3.0)
		b.rod("paint:accent", mid - axis * 0.3, mid + axis * 0.3, R + 0.03, 20)
		b.cyl("dark_steel", 0.25, 0.5, Transform3D(Basis(), mid + Vector3(0, R - 0.05, 0)), 0.03, 10)
		var w: Vector3 = axis * (L + 1.4) + across * (2.0 * R + 0.2)
		c.solid(Vector3(bc.x + mid.x, 0, bc.y + mid.z), Vector3(absf(w.x), 4.0, absf(w.z)))
	_kit(c, b, BaseCharacter.at(bc))


## Basis turning +Y onto `dir` (a dome's axis).
static func _dome_basis(dir: Vector3) -> Basis:
	var y: Vector3 = dir.normalized()
	var ref: Vector3 = Vector3.UP if absf(y.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = y.cross(ref).normalized()
	return Basis(x, y, x.cross(y))


# --- Pipe rack from the process block over the street to a neighbour block --------------------------

var _avoid: Array[Vector3] = []  # (x, z, radius) of the plant's stacks and tower, site m


func _rack(c: BaseCharacter, pr: Rect2, nr: Rect2) -> void:
	var a: Vector2 = pr.get_center()
	var e: Vector2 = nr.get_center()
	var d: Vector2 = (e - a).normalized()
	var n := Vector2(-d.y, d.x)
	var half: float = pr.size.x * 0.5
	# Along one edge of the blocks (the side clear of the stacks), 2 m into each block: the bents
	# stand in the blocks, the span crosses the street at RACK_Y.
	var lane: float = half - 1.7
	var best: float = -1.0
	for sgn: float in [1.0, -1.0]:
		var q0: Vector2 = a + d * (half - 2.2) + n * lane * sgn
		var m: float = 999.0
		for av: Vector3 in _avoid:
			m = minf(m, q0.distance_to(Vector2(av.x, av.y)) - av.z)
		if m > best:
			best = m
			lane = absf(lane) * sgn
	var p0: Vector2 = a + d * (half - 2.2) + n * lane
	var p1: Vector2 = e - d * (half - 2.2) + n * lane
	var l: float = p0.distance_to(p1)
	var b := _new(c.hub_index * 17 + 7 + int(d.x * 3.0 + d.y))
	var yaw: float = atan2(d.x, d.y)
	var bas := Basis(Vector3.UP, yaw)
	for bt: float in [0.0, l]:
		for s: float in [-1.1, 1.1]:
			b.box("dark_steel", Vector3(0.3, RACK_Y, 0.3), Transform3D(bas, bas * Vector3(s, RACK_Y * 0.5, bt)), 0.02)
		b.box("dark_steel", Vector3(2.6, 0.3, 0.3), Transform3D(bas, bas * Vector3(0, RACK_Y - 0.15, bt)), 0.02)
		b.box("dark_steel", Vector3(2.6, 0.22, 0.22), Transform3D(bas, bas * Vector3(0, RACK_Y - 2.4, bt)), 0.02)
		b.box("concrete", Vector3(3.0, 0.3, 0.7), Transform3D(bas, bas * Vector3(0, 0.15, bt)), 0.03)
		c.solid(Vector3(p0.x, 0, p0.y) + Vector3(d.x, 0, d.y) * bt, Vector3(2.6, RACK_Y, 0.5), yaw)
	# The street span: two lattice girders (chords and diagonals).
	for s2: float in [-1.15, 1.15]:
		for yy: float in [RACK_Y - 0.15, RACK_Y + 1.3]:
			b.box("dark_steel", Vector3(0.22, 0.22, l), Transform3D(bas, bas * Vector3(s2, yy, l * 0.5)), 0.01)
		var nd: int = int(l / 1.6)
		for k: int in nd:
			var z0: float = float(k) * l / float(nd)
			var z1: float = float(k + 1) * l / float(nd)
			var lo: float = RACK_Y - 0.15
			var hi: float = RACK_Y + 1.3
			b.rod("steel", bas * Vector3(s2, lo if k % 2 == 0 else hi, z0), bas * Vector3(s2, hi if k % 2 == 0 else lo, z1), 0.06)
	# The lines: four pipes along the rack, dropping to valves at grade at both ends.
	var cols: Array[String] = ["paint:pipe_a", "paint:pipe_b", "paint:pipe_c", "paint:pipe_a"]
	var radii: Array[float] = [0.3, 0.22, 0.26, 0.16]
	for i: int in 4:
		var x: float = -0.8 + float(i) * 0.53
		var r: float = radii[i]
		var y: float = RACK_Y + r
		if i < 2:
			b.tube(cols[i], PackedVector3Array([bas * Vector3(x, 0.5, -1.4), bas * Vector3(x, y, -1.4), bas * Vector3(x, y, l + 1.4), bas * Vector3(x, 0.5, l + 1.4)]), r, 10, 0.45)
			for zz: float in [-1.4, l + 1.4]:
				b.cyl("dark_steel", r + 0.12, 0.25, Transform3D(Basis(), bas * Vector3(x, 1.1, zz)), 0.02, 10)
				b.cyl("concrete", r + 0.25, 0.5, Transform3D(Basis(), bas * Vector3(x, 0.0, zz)), 0.03, 10)
		else:
			b.tube(cols[i], PackedVector3Array([bas * Vector3(x, y, -0.6), bas * Vector3(x, y, l + 0.6)]), r, 10)
	_kit(c, b, BaseCharacter.at(p0))
	for zz2: float in [-1.4, l + 1.4]:
		var vp: Vector2 = p0 + d * zz2
		c.solid(Vector3(vp.x, 0, vp.y), Vector3(1.6, 1.2, 0.8), yaw)


## Keep the same roots along the tanks and kerbs as crews cut the grass.
func _grass_mesh(state: String) -> ArrayMesh:
	return KitMesh.grass_tuft(11, 0.16 if state == "restored" else 0.42)


func _weeds(c: BaseCharacter, pts: Array[Vector2]) -> void:
	if pts.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _grass_mesh(c.state)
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
		_tufts.multimesh.mesh = _grass_mesh(state)
		_tufts.material_override = KitMat.foliage(state)
	for mi: MeshInstance3D in _meshes:
		if is_instance_valid(mi):
			KitMat.apply(mi, state, powered, PAL)
	if is_instance_valid(_slab):
		var tint := Color(0.53, 0.52, 0.48) if state == "restored" else Color(0.33, 0.335, 0.33)
		_slab.set_surface_override_material(0, KitMat.concrete(state, tint))
	for n: Node3D in _broken_only:
		if is_instance_valid(n):
			n.visible = state == "broken"
	for n2: Node3D in _restored_only:
		if is_instance_valid(n2):
			n2.visible = state == "restored"
	for l: OmniLight3D in _lights:
		if is_instance_valid(l):
			l.visible = state == "restored"
	# [V05] The feed belt: played once on a live broken -> powered change; a load, a base streamed
	# back in or a repeated update shows the settled pose at once.
	if is_instance_valid(feed):
		if not powered:
			feed.show_broken()
		elif _last_state == "broken" and feed.is_inside_tree():
			feed.play()
		elif not feed.playing:
			feed.show_settled()
	_last_state = state
