extends BaseLook
## Crane Court: a half-built quarter downtown. Two building sites take the place of two brick
## blocks: bare concrete frames (columns, slabs, a stair core, rebar left standing on the top
## floor), scaffolding up one face, a white tower crane with its load on the hook, site huts with
## a stair, a skip, pallets of blocks, rebar, concrete pipes and a sand heap behind a timber
## hoarding. Grey concrete and a white crane among the brick: the quarter still being built.
## Broken: weathered and rusty, nothing on the hook. Repaired: scaffolding fresh, a load on the
## hook. Restored: the frames are glazed and topped out, the scaffolding is gone, lamps warm.
## [V06] Woken in play, site B's frame gets its first finished section (crane_court_section.gd): a
## hanging curtain-wall unit is jacked home and a storey of glass lights up bay by bay.

const WORKS_LOT: int = 7  # a block type no town pass dresses (see gantry_works.gd)
const FLOOR_H: float = 3.4
const MAST_SOUTH: float = 36.0  # tower crane mast south of the yard: apex about 44 m
const MAST_NORTH: float = 25.0  # north of the yard (the rocket's side): apex under 35 m
const PAL: Dictionary = {
	"main": "#d7d2c4", "broken_main": "#9a968a",    # the crane, white
	"accent": "#a8452b", "broken_accent": "#6f4434",  # crane cab, counter-jib walkway
	"hut": "#4a6478", "board": "#9a8661", "timber": "#7a5a3a", "skip": "#b4862c",
	"spandrel": "#5f625f", "net": "#3f5a44",
}

var _a: Vector2i = Vector2i(99, 99)
var _mast_h: float = MAST_SOUTH
var _b: Vector2i = Vector2i(99, 99)
var _meshes: Array[MeshInstance3D] = []
var _tufts: MultiMeshInstance3D
var _building: Array[Node3D] = []   # scaffolding, rebar, formwork: gone when restored
var _restored_only: Array[Node3D] = []
var _hook_load: Array[Node3D] = []  # repaired / restored only
var _lights: Array[OmniLight3D] = []
## [V06] The installed section on site B's frame: plays once on a live wake.
var section: CraneCourtSection
var _last_state: String = ""


func plan(c: BaseCharacter) -> void:
	# Site A (the tall crane, an eight-floor frame) south of the yard, clear of the rocket pad on the
	# north side; site B (a lower crane, a four-floor frame, the huts) north, in the play view.
	for k: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, 2), Vector2i(-1, 2), Vector2i(2, 1), Vector2i(-2, 1)]:
		if _ok_block(c, k):
			_a = k
			break
	# B straight across the street from the rocket pad when it can: the first thing the play camera sees.
	for k2: Vector2i in [Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(2, -1), Vector2i(-2, -1), Vector2i(2, 0)]:
		if _ok_block(c, k2) and k2 != _a:
			_b = k2
			break
	if _a.x == 99:
		_a = _b
		_b = Vector2i(99, 99)
	for k3: Vector2i in [_a, _b]:
		if k3.x != 99:
			c.clear_block(k3, WORKS_LOT)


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
	if _a.x == 99:
		return
	var ar: Rect2 = _rect(c, _a)
	var ac: Vector2 = ar.get_center()
	# Which way the town centre is from site A (the frames' open, scaffolded face looks that way).
	var to_c: Vector2 = -ac.normalized()
	var face_z: float = signf(to_c.y) if absf(to_c.y) > 0.1 else 1.0
	var ground := _new(c.hub_index * 19 + 1)
	for k: Vector2i in [_a, _b]:
		if k.x == 99:
			continue
		var r: Rect2 = _rect(c, k)
		ground.box("dirt", Vector3(r.size.x, 0.05, r.size.y), Transform3D(Basis(), Vector3(r.get_center().x - ac.x, 0.0, r.get_center().y - ac.y)), 0.01)
	_kit(c, ground, BaseCharacter.at(ac))
	await BuildBudget.check("site:character")
	# Site A: the frame on the far side of the block, the crane on the near corner.
	var fa := ac + Vector2(0, -face_z * 2.6)
	var south: bool = ac.y > 0.0
	_mast_h = MAST_SOUTH if south else MAST_NORTH
	_frame(c, fa, Vector2(15.6, 11.2), 8 if south else 6, face_z, 1)
	await BuildBudget.check("site:character")
	var cx: float = -signf(ac.x) * 7.2 if absf(ac.x) > 1.0 else 7.2
	_crane(c, ac + Vector2(cx, face_z * 7.6), atan2(fa.x - (ac.x + cx), fa.y - (ac.y + face_z * 7.6)), 40)
	await BuildBudget.check("site:character")
	_hoarding(c, ar, face_z)
	_materials(c, ar, face_z)
	if _b.x != 99:
		var br: Rect2 = _rect(c, _b)
		var bc: Vector2 = br.get_center()
		var to_b: Vector2 = -bc.normalized()
		var fb_z: float = signf(to_b.y) if absf(to_b.y) > 0.1 else 1.0
		var fb := bc + Vector2(0, -fb_z * 3.6)
		_frame(c, fb, Vector2(11.4, 9.2), 4, fb_z, 2)
		_make_section(c, fb, Vector2(11.4, 9.2), fb_z)
		await BuildBudget.check("site:character")
		# B's crane: the lower mast (B may be on the rocket's side), beside the frame's back half.
		_mast_h = MAST_NORTH if bc.y < 0.0 else MAST_SOUTH
		var bx: float = signf(bc.x) * 8.2 if absf(bc.x) > 1.0 else -8.2
		var cp := bc + Vector2(bx, -fb_z * 4.4)
		_crane(c, cp, atan2(fb.x - cp.x, fb.y - cp.y) + 0.5 * signf(bx), 45)
		await BuildBudget.check("site:character")
		_yard_b(c, br, fb_z)
		_hoarding(c, br, fb_z)
	var w: Array[Vector2] = []
	var r := RandomNumberGenerator.new()
	r.seed = c.hub_index * 7 + 9
	for k: Vector2i in [_a, _b]:
		if k.x == 99:
			continue
		var kr: Rect2 = _rect(c, k)
		var hs: float = kr.size.x * 0.5 - 0.7
		for k2: int in 36:
			var e: float = r.randf_range(-hs, hs)
			w.append(kr.get_center() + ([Vector2(e, -hs), Vector2(e, hs), Vector2(-hs, e), Vector2(hs, e)][k2 % 4] as Vector2))
	_weeds(c, w)
	if DevHooks.has("load-report") or DevHooks.has("base-tour"):
		print("[base-look] crane_court sites %s %s: %d meshes, %d solids" % [_a, _b, _meshes.size(), c.foot.size()])


# --- A concrete frame: columns, slabs, a stair core; rebar and scaffolding while being built, glass
# when restored. ---------------------------------------------------------------------------------

func _frame(c: BaseCharacter, p: Vector2, size: Vector2, floors: int, face_z: float, sd: int) -> void:
	var b := _new(c.hub_index * 19 + 10 * sd)
	var bw := _new(c.hub_index * 19 + 10 * sd + 1)   # building: rebar, formwork, scaffold
	var bg := _new(c.hub_index * 19 + 10 * sd + 2)   # restored: glass skin, roof
	var nx: int = 4
	var nz: int = 3
	var hx: float = size.x * 0.5
	var hz: float = size.y * 0.5
	var top: float = float(floors) * FLOOR_H
	for f: int in floors:
		var y0: float = float(f) * FLOOR_H
		# The top floor's slab is only half poured.
		var part: bool = f == floors - 1
		var sx: float = size.x + 0.4
		var sl_x: float = 0.0
		if part:
			sx = size.x * 0.55
			sl_x = -hx + sx * 0.5 - 0.2
		if f > 0:
			b.box("concrete", Vector3(sx, 0.3, size.y + 0.4), Transform3D(Basis(), Vector3(sl_x, y0 + 0.15, 0)), 0.03)
			if part:
				bg.box("concrete", Vector3(size.x - sx + 0.4, 0.3, size.y + 0.4), Transform3D(Basis(), Vector3(sl_x + sx * 0.5 + (size.x - sx + 0.4) * 0.5, y0 + 0.15, 0)), 0.03)
		else:
			b.box("concrete", Vector3(size.x + 0.8, 0.35, size.y + 0.8), Transform3D(Basis(), Vector3(0, 0.17, 0)), 0.04)
		for i: int in nx:
			for j: int in nz:
				var x: float = -hx + float(i) * size.x / float(nx - 1)
				var z: float = -hz + float(j) * size.y / float(nz - 1)
				b.box("concrete", Vector3(0.45, FLOOR_H - 0.3, 0.45), Transform3D(Basis(), Vector3(x, y0 + 0.3 + (FLOOR_H - 0.3) * 0.5, z)), 0.02)
	# Roof slab and rebar: rebar starters stand on the top columns while it is being built.
	for i2: int in nx:
		for j2: int in nz:
			var x2: float = -hx + float(i2) * size.x / float(nx - 1)
			var z2: float = -hz + float(j2) * size.y / float(nz - 1)
			for r: Vector2 in [Vector2(-0.14, -0.14), Vector2(0.14, 0.14), Vector2(0.14, -0.14), Vector2(-0.14, 0.14)]:
				bw.rod("rusty", Vector3(x2 + r.x, top - 0.1, z2 + r.y), Vector3(x2 + r.x * 1.3, top + 1.2, z2 + r.y * 1.3), 0.02)
	bg.box("concrete", Vector3(size.x + 0.4, 0.35, size.y + 0.4), Transform3D(Basis(), Vector3(0, top + 0.17, 0)), 0.03)
	bg.box("concrete", Vector3(size.x + 0.4, 0.9, 0.2), Transform3D(Basis(), Vector3(0, top + 0.6, hz + 0.1)), 0.02)
	bg.box("concrete", Vector3(size.x + 0.4, 0.9, 0.2), Transform3D(Basis(), Vector3(0, top + 0.6, -hz - 0.1)), 0.02)
	# Stair and lift core, a storey above the frame (the lift motor room).
	b.box("concrete", Vector3(3.2, top + 2.6, 3.4), Transform3D(Basis(), Vector3(hx - 2.6, (top + 2.6) * 0.5, -hz + 2.4)), 0.04)
	# Formwork panels at the top floor's open half, timber props under them.
	bw.box("paint:timber", Vector3(size.x * 0.4, 0.12, size.y + 0.2), Transform3D(Basis(), Vector3(hx - size.x * 0.22, top - FLOOR_H + 0.2 + FLOOR_H - 0.2, 0)), 0.01)
	for k: int in 6:
		var px: float = hx - size.x * 0.4 + float(k % 3) * size.x * 0.17
		var pz: float = -hz * 0.6 + float(k / 3) * hz * 1.2
		bw.rod("steel", Vector3(px, top - FLOOR_H + 0.3, pz), Vector3(px, top - 0.05, pz), 0.04)
	# Scaffolding on the face towards the town: standards, ledgers, boards, braces, a net.
	var fz: float = face_z * (hz + 0.5)
	var out: float = face_z * 1.25
	var ns: int = int(size.x / 2.1) + 1
	var sh: float = top + 1.0
	for k2: int in ns:
		var sx2: float = -hx + float(k2) * size.x / float(ns - 1)
		bw.rod("steel", Vector3(sx2, 0, fz), Vector3(sx2, sh, fz), 0.035)
		bw.rod("steel", Vector3(sx2, 0, fz + out), Vector3(sx2, sh, fz + out), 0.035)
	var lifts: int = int(sh / 2.0)
	for k3: int in lifts:
		var ly: float = 2.0 * float(k3 + 1)
		for zz: float in [fz, fz + out]:
			bw.rod("steel", Vector3(-hx - 0.2, ly, zz), Vector3(hx + 0.2, ly, zz), 0.03)
		bw.rod("steel", Vector3(-hx - 0.2, ly + 1.0, fz + out), Vector3(hx + 0.2, ly + 1.0, fz + out), 0.025)
		if k3 % 2 == 0:
			bw.box("paint:timber", Vector3(size.x + 0.2, 0.06, 1.1), Transform3D(Basis(), Vector3(0, ly + 0.05, fz + out * 0.5)), 0.0)
	for k4: int in 3:
		var bx0: float = -hx + float(k4) * size.x / 3.0
		bw.rod("steel", Vector3(bx0, 0.1, fz + out + face_z * 0.05), Vector3(bx0 + size.x / 3.0, minf(sh, 9.0 + float(k4) * 3.0), fz + out + face_z * 0.05), 0.03)
	# A debris net over the top lifts of the scaffold, one bay.
	bw.box("paint:net", Vector3(size.x * 0.45, 4.0, 0.03), Transform3D(Basis(), Vector3(-hx * 0.4, sh - 2.4, fz + out + face_z * 0.08)), 0.0)
	# The glass skin (restored): a curtain wall on every face, mullions, spandrel bands.
	for e: Array in [[Vector3(0, 0, hz + 0.25), Vector2(size.x + 0.4, 0.0)], [Vector3(0, 0, -hz - 0.25), Vector2(size.x + 0.4, 0.0)],
			[Vector3(hx + 0.25, 0, 0), Vector2(0.0, size.y + 0.4)], [Vector3(-hx - 0.25, 0, 0), Vector2(0.0, size.y + 0.4)]]:
		var o: Vector3 = e[0]
		var w: Vector2 = e[1]
		var gsz := Vector3(maxf(w.x, 0.06), top - 0.6, maxf(w.y, 0.06))
		bg.box("glass", gsz, Transform3D(Basis(), o + Vector3(0, 0.6 + gsz.y * 0.5, 0)), 0.0)
		for f2: int in floors + 1:
			var yb: float = float(f2) * FLOOR_H
			bg.box("paint:spandrel", Vector3(maxf(w.x, 0.14), 0.45, maxf(w.y, 0.14)), Transform3D(Basis(), o + Vector3(0, yb + 0.25, 0)), 0.01)
		var nm: int = int(maxf(w.x, w.y) / 1.6)
		for m: int in nm + 1:
			var t: float = -0.5 + float(m) / float(nm)
			var mp: Vector3 = o + Vector3(w.x * t, 0, w.y * t)
			bg.box("dark_steel", Vector3(0.08 if w.x > 0.0 else 0.12, top, 0.12 if w.x > 0.0 else 0.08), Transform3D(Basis(), mp + Vector3(0, top * 0.5, 0)), 0.0)
	var xf: Transform3D = BaseCharacter.at(p)
	_kit(c, b, xf)
	var mw := _kit(c, bw, xf)
	_building.append(mw)
	var mg := _kit(c, bg, xf)
	_restored_only.append(mg)
	c.solid(Vector3(p.x, 0, p.y), Vector3(size.x + 0.8, top + 1.0, size.y + 0.8))
	c.solid(Vector3(p.x, 0, p.y + face_z * (hz + 1.0)), Vector3(size.x + 0.6, top + 1.0, 1.6))


## [V06] The installed section: the frame's two right-hand bays (seen from the street), floor 1
## (above the container, in the play camera's view), on the scaffolded face's curtain-wall line
## (where the restored skin stands, so the skin takes over seamlessly at level 4).
func _make_section(c: BaseCharacter, p: Vector2, size: Vector2, face_z: float) -> void:
	var hz: float = size.y * 0.5
	var col: float = size.x / 3.0  # four columns, three bays
	var yaw: float = 0.0 if face_z > 0.0 else PI
	section = CraneCourtSection.new()
	section.name = "InstalledSection"
	section.bay_w = col
	section.y0 = FLOOR_H
	# local +x along the face to the viewer's right; the bay between the last two columns
	section.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 0, p.y)) * Transform3D(Basis(), Vector3(size.x * 0.5 - col, 0, hz + 0.25))
	c.add_child(section)
	section.setup(PAL, c.hub_index * 19 + 70)
	section.show_broken()


# --- Tower crane ---------------------------------------------------------------------------------

func _crane(c: BaseCharacter, p: Vector2, yaw: float, sd: int) -> void:
	var b := _new(c.hub_index * 19 + sd)
	var m: float = 0.8   # half mast width
	b.box("concrete", Vector3(4.6, 0.9, 4.6), Transform3D(Basis(), Vector3(0, 0.45, 0)), 0.05)
	for cx: float in [-m, m]:
		for cz: float in [-m, m]:
			b.box("paint:main", Vector3(0.16, _mast_h, 0.16), Transform3D(Basis(), Vector3(cx, 0.9 + _mast_h * 0.5, cz)), 0.0)
	var secs: int = int(_mast_h / 1.6)
	for k: int in secs:
		var y0: float = 0.9 + float(k) * _mast_h / float(secs)
		var y1: float = 0.9 + float(k + 1) * _mast_h / float(secs)
		var flip: bool = k % 2 == 0
		b.rod("paint:main", Vector3(-m, y0 if flip else y1, -m), Vector3(m, y1 if flip else y0, -m), 0.045)
		b.rod("paint:main", Vector3(-m, y0 if flip else y1, m), Vector3(m, y1 if flip else y0, m), 0.045)
		b.rod("paint:main", Vector3(-m, y0 if not flip else y1, -m), Vector3(-m, y1 if not flip else y0, m), 0.045)
		b.rod("paint:main", Vector3(m, y0 if not flip else y1, -m), Vector3(m, y1 if not flip else y0, m), 0.045)
	var top: float = 0.9 + _mast_h
	# Slewing ring, cab, tower head.
	b.cyl("dark_steel", 1.2, 0.6, Transform3D(Basis(), Vector3(0, top, 0)), 0.05, 16)
	b.box("paint:main", Vector3(2.0, 1.2, 2.0), Transform3D(Basis(), Vector3(0, top + 1.2, 0)), 0.04)
	b.box("paint:accent", Vector3(1.6, 2.0, 1.8), Transform3D(Basis(), Vector3(1.6, top + 1.0, 1.2)), 0.04)
	b.box("glass", Vector3(1.3, 1.0, 0.06), Transform3D(Basis(), Vector3(1.6, top + 1.3, 2.12)), 0.0)
	b.box("glass", Vector3(0.06, 1.0, 1.4), Transform3D(Basis(), Vector3(2.42, top + 1.3, 1.2)), 0.0)
	var apex := Vector3(0, top + 7.0, 0)
	for cx2: float in [-m, m]:
		for cz2: float in [-m, m]:
			b.rod("paint:main", Vector3(cx2, top + 1.8, cz2), apex, 0.07)
	# Jib along +z: a triangular lattice (two bottom chords, one top chord), 24 m.
	var jl: float = 24.0
	var jy: float = top + 1.8
	for s: float in [-0.6, 0.6]:
		b.box("paint:main", Vector3(0.14, 0.14, jl), Transform3D(Basis(), Vector3(s, jy, jl * 0.5 + 1.0)), 0.0)
	b.box("paint:main", Vector3(0.14, 0.14, jl - 1.0), Transform3D(Basis(), Vector3(0, jy + 1.2, jl * 0.5 + 0.5)), 0.0)
	var js: int = int(jl / 1.6)
	for k2: int in js:
		var z0: float = 1.0 + float(k2) * jl / float(js)
		var z1: float = 1.0 + float(k2 + 1) * jl / float(js)
		for s2: float in [-0.6, 0.6]:
			b.rod("paint:main", Vector3(s2, jy, z0), Vector3(0, jy + 1.2, z1 if k2 < js - 1 else z1 - 0.6), 0.035)
		b.rod("paint:main", Vector3(-0.6, jy, z1), Vector3(0.6, jy, z0), 0.03)
	b.box("paint:main", Vector3(1.4, 0.6, 0.4), Transform3D(Basis(), Vector3(0, jy + 0.1, jl + 1.0)), 0.02)
	b.box("trim:red", Vector3(0.18, 0.18, 0.18), Transform3D(Basis(), Vector3(0, jy + 0.6, jl + 1.0)), 0.0)
	b.box("trim:red", Vector3(0.18, 0.18, 0.18), Transform3D(Basis(), apex + Vector3(0, 0.15, 0)), 0.0)
	# Counter-jib along -z with a walkway, the hoist winch and concrete counterweights.
	var cl: float = 9.0
	for s3: float in [-0.7, 0.7]:
		b.box("paint:main", Vector3(0.2, 0.4, cl), Transform3D(Basis(), Vector3(s3, jy, -cl * 0.5 - 0.6)), 0.02)
	b.box("paint:accent", Vector3(1.6, 0.06, cl), Transform3D(Basis(), Vector3(0, jy + 0.22, -cl * 0.5 - 0.6)), 0.0)
	b.box("dark_steel", Vector3(1.3, 1.0, 1.4), Transform3D(Basis(), Vector3(0, jy + 0.75, -3.0)), 0.03)
	b.cyl("dark_steel", 0.4, 1.2, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.6, jy + 0.9, -4.4)), 0.03, 12)
	for k3: int in 3:
		b.box("concrete", Vector3(2.0, 1.8, 0.8), Transform3D(Basis(), Vector3(0, jy - 0.4, -cl + 0.2 + float(k3) * 0.85)), 0.04)
	# Pendant ties from the apex to the jib and counter-jib.
	b.rod("steel", apex, Vector3(0, jy + 1.2, jl * 0.62), 0.04)
	b.rod("steel", apex, Vector3(0, jy + 0.3, -cl + 0.4), 0.04)
	# Trolley under the jib at 15 m and the hook block.
	var tz: float = 15.0
	b.box("dark_steel", Vector3(1.4, 0.5, 1.2), Transform3D(Basis(), Vector3(0, jy - 0.3, tz)), 0.02)
	var hook_y: float = 12.0
	for hx: float in [-0.25, 0.25]:
		b.rod("steel", Vector3(hx, jy - 0.5, tz), Vector3(hx, hook_y + 0.7, tz), 0.02)
	b.box("hazard", Vector3(0.8, 0.9, 0.5), Transform3D(Basis(), Vector3(0, hook_y + 0.3, tz)), 0.03)
	_kit(c, b, BaseCharacter.at(p, yaw))
	# The load on the hook: a bundle of rebar on two slings.
	var lb := _new(c.hub_index * 19 + sd + 1)
	lb.rod("steel", Vector3(0, hook_y - 0.1, tz), Vector3(-1.6, hook_y - 2.0, tz), 0.02)
	lb.rod("steel", Vector3(0, hook_y - 0.1, tz), Vector3(1.6, hook_y - 2.0, tz), 0.02)
	for k4: int in 7:
		var oy: float = float(k4 % 3) * 0.07
		var oz: float = float(k4 / 3) * 0.07 - 0.07
		lb.rod("rusty", Vector3(-3.0, hook_y - 2.1 + oy, tz + oz), Vector3(3.0, hook_y - 2.1 + oy, tz + oz), 0.03)
	var ml := _kit(c, lb, BaseCharacter.at(p, yaw))
	_hook_load.append(ml)
	c.solid(Vector3(p.x, 0, p.y), Vector3(2.4, top + 7.0, 2.4))
	c.keep_off(Rect2(p - Vector2(2.4, 2.4), Vector2(4.8, 4.8)))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.5)
	l.omni_range = 20.0
	l.light_energy = 1.1
	l.position = Vector3(p.x, top - 1.0, p.y)
	c.add_child(l)
	_lights.append(l)


# --- Site B's yard: huts, a container, the skip, materials -----------------------------------------

func _yard_b(c: BaseCharacter, br: Rect2, face_z: float) -> void:
	var bc: Vector2 = br.get_center()
	var b := _new(c.hub_index * 19 + 50)
	var zrow: float = face_z * 6.8   # the strip between the frame and the street
	# Two site huts, one stacked on the other, with an outside stair.
	var hp := Vector3(-5.4, 0, zrow)
	for lvl: int in 2:
		var y: float = float(lvl) * 2.7
		var hx: float = hp.x + float(lvl) * 0.0
		b.box("paint:hut", Vector3(6.0, 2.6, 2.5), Transform3D(Basis(), Vector3(hx, y + 1.35, hp.z)), 0.04)
		b.box("dark_steel", Vector3(6.1, 0.15, 2.6), Transform3D(Basis(), Vector3(hx, y + 0.07, hp.z)), 0.0)
		for wx: float in [-1.8, 0.6]:
			b.box("glass", Vector3(1.3, 0.9, 0.05), Transform3D(Basis(), Vector3(hx + wx, y + 1.6, hp.z + face_z * 1.26)), 0.0)
		b.box("paint:board", Vector3(0.9, 2.0, 0.05), Transform3D(Basis(), Vector3(hx + 2.2, y + 1.1, hp.z + face_z * 1.26)), 0.0)
		b.box("trim:warm", Vector3(0.25, 0.12, 0.12), Transform3D(Basis(), Vector3(hx + 2.2, y + 2.3, hp.z + face_z * 1.32)), 0.0)
	# Stair from the ground up to the top hut's door.
	var s0 := Vector3(hp.x - 2.0, 0, hp.z + face_z * 2.2)
	var s1 := Vector3(hp.x + 1.6, 2.7, hp.z + face_z * 2.2)
	_beam(b, "dark_steel", s0, s1, 0.12, 0.9)
	b.box("dark_steel", Vector3(1.6, 0.1, 1.0), Transform3D(Basis(), Vector3(hp.x + 2.4, 2.7, hp.z + face_z * 2.0)), 0.0)
	b.rod("steel", s0 + Vector3(0, 1.0, face_z * 0.45), s1 + Vector3(0, 1.0, face_z * 0.45), 0.03)
	c.solid(Vector3(bc.x + hp.x, 0, bc.y + hp.z), Vector3(6.2, 5.4, 2.7))
	c.solid(Vector3(bc.x + hp.x, 0, bc.y + hp.z + face_z * 2.0), Vector3(6.0, 1.4, 1.2))
	# A shipping container (the tool store), ribbed.
	var cp := Vector3(2.4, 0, zrow + face_z * 0.4)
	b.box("paint:accent", Vector3(6.0, 2.5, 2.4), Transform3D(Basis(), cp + Vector3(0, 1.25, 0)), 0.04)
	for k: int in 11:
		b.box("paint:accent", Vector3(0.12, 2.3, 2.5), Transform3D(Basis(), cp + Vector3(-2.7 + float(k) * 0.54, 1.25, 0)), 0.0)
	c.solid(Vector3(bc.x + cp.x, 0, bc.y + cp.z), Vector3(6.1, 2.6, 2.5))
	# Skip with rubble, beside the frame.
	var kp := Vector3(7.4, 0, zrow - face_z * 0.4)
	b.box("paint:skip", Vector3(1.8, 1.2, 3.4), Transform3D(Basis(), kp + Vector3(0, 0.7, 0)), 0.04)
	for r: int in 5:
		b.box("concrete", Vector3(0.6 + 0.1 * float(r), 0.35, 0.5), Transform3D(Basis(Vector3.UP, float(r) * 0.7), kp + Vector3(-0.4 + 0.2 * float(r), 1.35, -1.0 + 0.5 * float(r))), 0.04)
	c.solid(Vector3(bc.x + kp.x, 0, bc.y + kp.z), Vector3(1.9, 1.4, 3.5))
	_kit(c, b, BaseCharacter.at(bc))


## Materials in site A's open corner: pallets of blocks, rebar, concrete pipes, a sand heap.
func _materials(c: BaseCharacter, ar: Rect2, face_z: float) -> void:
	var mb := _new(c.hub_index * 19 + 51)
	var ac: Vector2 = ar.get_center()
	var mx: float = signf(ac.x) * 5.6 if absf(ac.x) > 1.0 else -5.6
	var mz: float = face_z * 7.4
	for i: int in 4:
		var pp := Vector3(mx - 1.4 + float(i % 2) * 1.5, 0, mz - 1.4 + float(i / 2) * 1.5 - face_z * 1.2)
		mb.box("paint:timber", Vector3(1.2, 0.14, 1.2), Transform3D(Basis(), pp + Vector3(0, 0.07, 0)), 0.01)
		mb.box("concrete", Vector3(1.1, 0.9, 1.1), Transform3D(Basis(), pp + Vector3(0, 0.6, 0)), 0.02)
	c.solid(Vector3(ac.x + mx - 0.65, 0, ac.y + mz - 0.65 - face_z * 1.2), Vector3(2.9, 1.1, 2.9))
	for k2: int in 3:
		mb.cyl("concrete", 0.55, 2.0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(mx + 2.4 + float(k2) * 1.15, 0.55, mz - 1.0 - face_z * 0.4)), 0.04, 14)
	c.solid(Vector3(ac.x + mx + 3.55, 0, ac.y + mz - face_z * 0.4), Vector3(3.6, 1.1, 2.1))
	var heap := PackedVector3Array([Vector3(2.0, 0, 1), Vector3(1.2, 0.7, 1), Vector3(0.0, 1.1, 1)])
	mb.add("dirt", KitMesh.lathe(heap, 14), Transform3D(Basis(), Vector3(mx - 1.0, 0.0, mz + face_z * 1.3)))
	c.keep_off(Rect2(Vector2(ac.x + mx - 3.0, ac.y + mz + face_z * 1.3 - 2.0), Vector2(4.0, 4.0)))
	_kit(c, mb, BaseCharacter.at(ac))




## A timber hoarding along the block's street sides, with a gate gap facing the town centre.
func _hoarding(c: BaseCharacter, r: Rect2, face_z: float) -> void:
	var b := _new(c.hub_index * 19 + 60 + int(r.position.x))
	var rc: Vector2 = r.get_center()
	var hx: float = r.size.x * 0.5 - 0.3
	var hz: float = r.size.y * 0.5 - 0.3
	# The far long side and both ends' far halves; the side towards the town stays open.
	var runs: Array = [
		[Vector2(-hx, -face_z * hz), Vector2(hx, -face_z * hz)],
		[Vector2(-hx, -face_z * hz), Vector2(-hx, face_z * 1.0)],
		[Vector2(hx, -face_z * hz), Vector2(hx, face_z * 1.0)],
	]
	for run: Array in runs:
		var a: Vector2 = run[0]
		var e: Vector2 = run[1]
		var l: float = a.distance_to(e)
		var n: int = int(l / 2.4)
		var d: Vector2 = (e - a) / l
		var yaw: float = atan2(d.x, d.y)
		for k: int in n:
			var p: Vector2 = a + d * (float(k) + 0.5) * l / float(n)
			b.box("paint:board", Vector3(0.05, 2.2, l / float(n) - 0.04), Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, 1.15, p.y)), 0.0)
			b.box("paint:timber", Vector3(0.1, 2.3, 0.1), Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x - d.y * 0.08, 1.15, p.y + d.x * 0.08) + Vector3(d.x, 0, d.y) * (l / float(n) * 0.5)), 0.0)
		var mid: Vector2 = (a + e) * 0.5
		c.solid(Vector3(rc.x + mid.x, 0, rc.y + mid.y), Vector3(0.2, 2.3, l), yaw)
	_kit(c, b, BaseCharacter.at(rc))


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
	for n: Node3D in _building:
		if is_instance_valid(n):
			n.visible = state != "restored"
	for n2: Node3D in _restored_only:
		if is_instance_valid(n2):
			n2.visible = state == "restored"
	for n3: Node3D in _hook_load:
		if is_instance_valid(n3):
			n3.visible = state != "broken"
	for l: OmniLight3D in _lights:
		if is_instance_valid(l):
			l.visible = state == "restored"
	# [V06] The section: played once on a live broken -> powered change; a load, a base streamed back
	# in or a repeated update shows it settled at once. Restored: the full skin replaces it.
	if is_instance_valid(section):
		var on: bool = state != "broken"
		var live: bool = _last_state == "broken" and on and section.is_inside_tree()
		section.set_look(state, PAL)
		if not on:
			section.show_broken()
		elif live:
			section.play()
		elif not section.playing:
			section.show_settled()
		section.visible = state != "restored"
	_last_state = state
