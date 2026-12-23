extends BaseLook
## Stack Works: the fuel works. A process block with a cracking tower and two brick smokestacks
## over a furnace house; a tank farm of white storage tanks on one side, a row of horizontal gas
## bullets on the other; pipe racks carry the lines over the streets between them, so you can see
## where the fuel goes. White tanks, brick-red stacks, grey steel: unlike Gantry Works' yellow
## crane over red plates, and unlike the brick downtown.
## Broken: soot-black stack tops and furnace roof, rust, lamps dark. Restored: clean paint, warm
## lamps on the tower platforms, red obstruction lights on the stacks, no smoke.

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


## A process line: the pipe, a bolted flange pair on both sides of every bend, and the straps of its
## lagging along the straights.
static func _pipe(b: KitMesh.Builder, key: String, pts: PackedVector3Array, r: float, bend: float) -> void:
	b.tube(key, pts, r, 14, bend)
	for i: int in pts.size() - 1:
		var d: Vector3 = pts[i + 1] - pts[i]
		var l: float = d.length()
		var dir: Vector3 = d / l
		var from: float = 0.12 if i == 0 else bend + 0.12
		var to: float = l - (0.12 if i == pts.size() - 2 else bend + 0.12)
		if to - from < 0.3:
			continue
		if i > 0:
			_flanges(b, pts[i] + dir * from, dir, r)
		if i < pts.size() - 2:
			_flanges(b, pts[i] + dir * to, dir, r)
		var n: int = int((to - from) / 1.5)
		for k: int in range(1, n):
			var at: Vector3 = pts[i] + dir * lerpf(from, to, float(k) / n)
			b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(r, -0.03, 0), Vector3(r + 0.012, -0.03, 0), Vector3(r + 0.012, 0.03, 0), Vector3(r, 0.03, 0)]), 14), KitMesh.look_y(at, dir))


## Two flanges bolted face to face round a pipe of radius r at `at`, along `dir`.
static func _flanges(b: KitMesh.Builder, at: Vector3, dir: Vector3, r: float) -> void:
	var t: Transform3D = KitMesh.look_y(at, dir)
	var o: float = r * 1.32 + 0.05
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(r, -0.07, 0), Vector3(o, -0.07, 0), Vector3(o, -0.01, 0), Vector3(o - 0.03, -0.008, 0),
		Vector3(o - 0.03, 0.008, 0), Vector3(o, 0.01, 0), Vector3(o, 0.07, 0), Vector3(r, 0.07, 0)]), 16), t)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.018, -0.1, 0), Vector3(0.018, 0.1, 0), Vector3(0, 0.1, 0)]), 5), t * KitMesh.xf(Vector3(cos(a) * (o - 0.035), 0, sin(a) * (o - 0.035))))


## A gate valve on a rising line at `at`: body, bonnet, stem and a handwheel facing `out`.
static func _valve(b: KitMesh.Builder, at: Vector3, out: Vector3, r: float, wheel: String) -> void:
	_flanges(b, at + Vector3(0, r + 0.14, 0), Vector3.UP, r)
	_flanges(b, at - Vector3(0, r + 0.14, 0), Vector3.UP, r)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(r, -r - 0.1, 0), Vector3(r + 0.07, -r * 0.6, 0), Vector3(r + 0.07, r * 0.6, 0), Vector3(r, r + 0.1, 0)]), 14), KitMesh.xf(at))
	var t: Transform3D = KitMesh.look_y(at, out)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(r * 0.62, 0, 0), Vector3(r * 0.62, r + 0.12, 0), Vector3(r * 0.85, r + 0.12, 0), Vector3(r * 0.85, r + 0.18, 0),
		Vector3(0.05, r + 0.3, 0), Vector3(0.028, r + 0.32, 0), Vector3(0.028, r + 0.62, 0), Vector3(0, r + 0.62, 0)]), 12), t)
	var w: float = 0.2 + r * 0.35
	b.add(wheel, KitMesh.lathe(PackedVector3Array([Vector3(w - 0.022, 0, 0), Vector3(w, -0.022, 0), Vector3(w + 0.022, 0, 0), Vector3(w, 0.022, 0), Vector3(w - 0.022, 0, 0)]), 18), t * KitMesh.xf(Vector3(0, r + 0.55, 0)))
	for k: int in 2:
		b.box(wheel, Vector3(w * 2.0, 0.02, 0.03), t * KitMesh.xf(Vector3(0, r + 0.55, 0), Vector3(0, 90.0 * k + 45.0, 0)), 0.0)


## A rolled H column or beam from a to e, `w` across the flanges and `d` deep along `face`.
static func _h_beam(b: KitMesh.Builder, a: Vector3, e: Vector3, face: Vector3, w: float, d: float) -> void:
	var y: Vector3 = (e - a).normalized()
	var z: Vector3 = (face - y * face.dot(y)).normalized()
	var bas := Basis(y.cross(z), y, z)
	var l: float = a.distance_to(e)
	var mid: Vector3 = (a + e) * 0.5
	for sg: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(w, l, 0.035), Transform3D(bas, mid + z * sg * (d * 0.5 - 0.0175)), 0.0)
	b.box("dark_steel", Vector3(0.03, l, d - 0.07), Transform3D(bas, mid), 0.0)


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
		for k: int in 9:  # the steel hoops that hold the brick
			var hf: float = (k + 0.7) / 10.0
			b.add("dark_steel", _ring(lerpf(1.45, 0.95, hf), 0.025, 0.09), Transform3D(Basis(), Vector3(sp.x, 1.6 + h * hf, sp.y)))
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
		b.tube("dark_steel", PackedVector3Array([a, Vector3(sp2.x, 4.6, sp2.y) - Vector3(sp2.x - fh.x, 0, sp2.y - fh.y).normalized() * 1.3]), 0.55, 16)
		var fd: Vector3 = Vector3(sp2.x - fh.x, 0, sp2.y - fh.y).normalized()
		for q: float in [0.15, 0.85]:
			_flanges(b, a.lerp(Vector3(sp2.x, 4.6, sp2.y) - fd * 1.3, q), fd, 0.55)
	soot.box("rubber", Vector3(6.5, 0.06, 5.1), Transform3D(fbas, Vector3(fh.x, 5.53, fh.y)), 0.0)
	c.solid(Vector3(fh.x + pc.x, 0, fh.y + pc.y), Vector3(6.4, 5.5, 6.4), atan2(side.x, side.y))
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
	_pipe(b, "paint:pipe_b", PackedVector3Array([t0 + Vector3(0.3, TOWER_H + 0.7, 0.3), t0 + Vector3(0.3, TOWER_H + 1.5, 0.3), t0 + Vector3(1.6, TOWER_H + 1.5, 1.6), t0 + Vector3(1.6, RACK_Y + 0.6, 1.6), t0 + Vector3(3.2, RACK_Y + 0.6, 1.6)]), 0.22, 0.4)
	_flanges(b, t0 + Vector3(3.1, RACK_Y + 0.6, 1.6), Vector3.RIGHT, 0.22)
	for by: float in [8.2, 11.6, 14.2, 18.0, 21.0, 24.5]:  # its brackets to the shell
		b.box("dark_steel", Vector3(1.3, 0.1, 0.12), Transform3D(Basis(Vector3.UP, -PI * 0.25), t0 + Vector3(1.05, by, 1.05)), 0.0)
	# The shell's plate seams and stiffening rings, and a manway at the foot.
	for ry: float in [2.4, 4.2, 5.9]:
		b.add("paint:tower", _ring(1.45, 0.02, 0.05), Transform3D(Basis(), t0 + Vector3(0, ry, 0)))
	for ry: float in [10.6, 12.8, 17.2, 19.8, 23.6, 25.4]:
		b.add("paint:tower", _ring(1.1, 0.03, 0.07), Transform3D(Basis(), t0 + Vector3(0, ry, 0)))
	_nozzle(b, "paint:tower", t0 + Vector3(0, 2.0, -1.4), Vector3(0, 0, -1), 0.42, 0.35)
	for ny: float in [5.0, 12.0, 19.0]:
		_nozzle(b, "paint:tower", t0 + Vector3(1.4 if ny < 7.0 else 1.05, ny, 0), Vector3.RIGHT, 0.2, 0.5)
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


## A band of width w, `out` proud of a cylinder of radius r.
static func _ring(r: float, out: float, w: float) -> Array:
	return KitMesh.lathe(PackedVector3Array([Vector3(r - 0.02, -w * 0.5, 0), Vector3(r + out, -w * 0.5, 0), Vector3(r + out, w * 0.5, 0), Vector3(r - 0.02, w * 0.5, 0)]), 24)


## A stub on a shell, closed by a bolted blind flange.
static func _nozzle(b: KitMesh.Builder, key: String, at: Vector3, dir: Vector3, r: float, l: float) -> void:
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 0), Vector3(r, l, 0)]), 14), KitMesh.look_y(at, dir))
	_flanges(b, at + dir * l, dir, r)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(r + 0.02, 0.07, 0), Vector3(0, 0.085, 0)]), 14), KitMesh.look_y(at + dir * l, dir))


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
	for k: int in range(1, 4):
		b.add("paint:main", _ring(r, 0.02, 0.05), Transform3D(Basis(), p + Vector3(0, 0.3 + h * k / 4.0, 0)))
	b.add("paint:main", _ring(r, 0.07, 0.1), Transform3D(Basis(), p + Vector3(0, 0.3 + h - 0.06, 0)))
	_nozzle(b, "paint:main", p + Vector3(cos(2.4) * (r - 0.05), 1.15, sin(2.4) * (r - 0.05)), Vector3(cos(2.4), 0, sin(2.4)), 0.36, 0.28)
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
		for q: float in [-0.42, -0.21, 0.21, 0.42]:
			b.add("paint:main", _ring(R, 0.018, 0.05), KitMesh.look_y(mid + axis * L * q, axis))
		_nozzle(b, "paint:main", mid + Vector3(0, R - 0.05, 0), Vector3.UP, 0.25, 0.32)
		# The relief valve on top, and the outlet at the end nearest the plant with its valve.
		b.tube("paint:pipe_b", PackedVector3Array([mid - axis * 1.6 + Vector3(0, R - 0.05, 0), mid - axis * 1.6 + Vector3(0, R + 0.9, 0), mid - axis * 2.0 + Vector3(0, R + 0.9, 0)]), 0.06, 8, 0.1)
		var end: Vector3 = mid - axis * (L * 0.5 + 1.0)
		_pipe(b, "paint:pipe_a", PackedVector3Array([mid - axis * (L * 0.5) - Vector3(0, 0.6, 0), end - Vector3(0, 0.6, 0), end - Vector3(0, 2.3, 0)]), 0.11, 0.2)
		_valve(b, end - Vector3(0, 1.5, 0), -axis, 0.11, "paint:brick")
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
			_h_beam(b, bas * Vector3(s, 0.34, bt), bas * Vector3(s, RACK_Y, bt), bas.z, 0.3, 0.3)
			b.box("dark_steel", Vector3(0.52, 0.04, 0.52), Transform3D(bas, bas * Vector3(s, 0.32, bt)), 0.0)
			for q: int in 4:
				b.add("steel", KitMesh.bolt(0.03, 0.06), Transform3D(bas, bas * Vector3(s + (0.2 if q % 2 == 0 else -0.2), 0.34, bt + (0.2 if q < 2 else -0.2))))
			# Knee braces from the column to the span above it, and to the cross beam.
			var inward: float = 1.0 if bt == 0.0 else -1.0
			b.rod("dark_steel", bas * Vector3(s, RACK_Y - 1.5, bt), bas * Vector3(s, RACK_Y - 0.2, bt + inward * 1.3), 0.055, 6)
		_h_beam(b, bas * Vector3(-1.3, RACK_Y - 0.15, bt), bas * Vector3(1.3, RACK_Y - 0.15, bt), Vector3.UP, 0.26, 0.3)
		_h_beam(b, bas * Vector3(-1.1, RACK_Y - 2.4, bt), bas * Vector3(1.1, RACK_Y - 2.4, bt), Vector3.UP, 0.2, 0.22)
		b.rod("dark_steel", bas * Vector3(-1.05, 0.7, bt), bas * Vector3(1.05, RACK_Y - 2.5, bt), 0.05, 6)
		b.rod("dark_steel", bas * Vector3(1.05, 0.7, bt), bas * Vector3(-1.05, RACK_Y - 2.5, bt), 0.05, 6)
		b.box("concrete", Vector3(3.0, 0.3, 0.7), Transform3D(bas, bas * Vector3(0, 0.15, bt)), 0.03)
		c.solid(Vector3(p0.x, 0, p0.y) + Vector3(d.x, 0, d.y) * bt, Vector3(2.6, RACK_Y, 0.5), yaw)
	# The street span: two lattice girders (chords and diagonals).
	for s2: float in [-1.15, 1.15]:
		for yy: float in [RACK_Y - 0.15, RACK_Y + 1.3]:
			_h_beam(b, bas * Vector3(s2, yy, 0), bas * Vector3(s2, yy, l), Vector3.UP, 0.2, 0.2)
		var nd: int = int(l / 1.6)
		for k: int in nd:
			var z0: float = float(k) * l / float(nd)
			var z1: float = float(k + 1) * l / float(nd)
			var lo: float = RACK_Y - 0.15
			var hi: float = RACK_Y + 1.3
			b.rod("dark_steel", bas * Vector3(s2, lo if k % 2 == 0 else hi, z0), bas * Vector3(s2, hi if k % 2 == 0 else lo, z1), 0.05, 6)
			b.box("dark_steel", Vector3(0.03, 0.34, 0.4), Transform3D(bas, bas * Vector3(s2, (hi if k % 2 == 0 else lo) + (-0.18 if k % 2 == 0 else 0.18), z1)), 0.0)
	# Sleepers across the span carry the lines; a cable tray hangs along one girder.
	var ns: int = maxi(2, int(l / 3.2))
	for k: int in range(1, ns):
		var zc: float = l * float(k) / ns
		_h_beam(b, bas * Vector3(-1.15, RACK_Y - 0.1, zc), bas * Vector3(1.15, RACK_Y - 0.1, zc), Vector3.UP, 0.14, 0.18)
		_h_beam(b, bas * Vector3(-1.15, RACK_Y + 1.3, zc), bas * Vector3(1.15, RACK_Y + 1.3, zc), Vector3.UP, 0.1, 0.12)
	for tray: Array in [[Vector3(1.38, RACK_Y + 0.55, l * 0.5), Vector3(0.3, 0.02, l)], [Vector3(1.24, RACK_Y + 0.6, l * 0.5), Vector3(0.02, 0.1, l)], [Vector3(1.52, RACK_Y + 0.6, l * 0.5), Vector3(0.02, 0.1, l)]]:
		b.box("steel", tray[1], Transform3D(bas, bas * (tray[0] as Vector3)), 0.0)
	for k: int in 3:
		b.rod("rubber", bas * Vector3(1.3 + k * 0.08, RACK_Y + 0.585, 0.05), bas * Vector3(1.3 + k * 0.08, RACK_Y + 0.585, l - 0.05), 0.025, 5)
	# The lines: four pipes along the rack, dropping to valves at grade at both ends.
	var cols: Array[String] = ["paint:pipe_a", "paint:pipe_b", "paint:pipe_c", "paint:pipe_a"]
	var radii: Array[float] = [0.3, 0.22, 0.26, 0.16]
	for i: int in 4:
		var x: float = -0.8 + float(i) * 0.53
		var r: float = radii[i]
		var y: float = RACK_Y + r
		if i < 2:
			# Down to grade at both ends: a valve at hand height, then an elbow foot on its plinth.
			_pipe(b, cols[i], PackedVector3Array([bas * Vector3(x, 0.5, -1.4), bas * Vector3(x, y, -1.4), bas * Vector3(x, y, l + 1.4), bas * Vector3(x, 0.5, l + 1.4)]), r, r * 1.6)
			for zz: float in [-1.4, l + 1.4]:
				var out: Vector3 = bas.z * (-1.0 if zz < 0.0 else 1.0)
				_valve(b, bas * Vector3(x, 1.45 + 0.5 * i, zz), out, r, "paint:brick")
				_flanges(b, bas * Vector3(x, 0.58, zz), Vector3.UP, r)
				b.cyl("concrete", r + 0.2, 0.5, Transform3D(Basis(), bas * Vector3(x, 0.0, zz)), 0.03, 12)
		else:
			# The other two turn down behind the bents into the block's own lines.
			_pipe(b, cols[i], PackedVector3Array([bas * Vector3(x, 3.0, -0.75), bas * Vector3(x, y, -0.75), bas * Vector3(x, y, l + 0.75), bas * Vector3(x, 3.0, l + 0.75)]), r, r * 1.6)
			for zz: float in [-0.75, l + 0.75]:
				_flanges(b, bas * Vector3(x, 3.0, zz), Vector3.UP, r)
				b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(r * 1.35, -0.08, 0), Vector3(r * 1.1, -0.14, 0), Vector3(0, -0.16, 0)]), 14), Transform3D(Basis(Vector3.RIGHT, 0), bas * Vector3(x, 3.0, zz)))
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
