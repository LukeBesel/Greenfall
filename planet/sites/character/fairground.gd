extends "res://planet/sites/character/town_look.gd"
## Fairground: an old fair on the harbour. One block beside the yard is opened for the fair: a
## carousel under a striped canopy, stalls with striped awnings round it, a ticket booth facing
## the yard, lantern posts with bunting to the carousel's crown. On the harbour side a timber pier
## with lamp posts runs out over the water (c.wet). The Big Wheel (the landmark) stands in the yard.
## Faded and torn while broken; whole, bright and lit when restored. [V04] Woken in play, the ticket
## booth opens and lights, then the carousel's lamps come on and it turns half a round and stops
## (fairground_wake.gd).

var _fair: Vector2i = Vector2i(99, 99)
## [V04] The fair's wake (fairground_wake.gd): the parts it moves and lights.
var wake: FairWake
var _rotor: Node3D
var _shutter: Node3D
var _booth_lamp: MeshInstance3D
var _carousel_parts: Array = []  # [horse crank groups, crown lamp quarters]
var _last_state: String = ""


func plan(c: BaseCharacter) -> void:
	var bl: Dictionary = c.blocks()
	for key: Vector2i in [Vector2i(0, -1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(1, 1)]:  # north first: in the play camera's view
		if not bl.has(key):
			continue
		var r: Rect2 = (bl[key] as Dictionary)["rect"]
		var dry: bool = true
		for p: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
			if c.wet(p.x, p.y):
				dry = false
		if dry:
			_fair = key
			c.clear_block(key)
			(c.blocks()[key] as Dictionary)["character"] = true  # StreetFurniture dumps no wrecks here
			return


func build(c: BaseCharacter) -> void:
	var bl: Dictionary = c.blocks()
	if bl.has(_fair):
		var r: Rect2 = (bl[_fair] as Dictionary)["rect"]
		var bt := Batch.new(c.rng.seed + 3)
		_fairground(c, bt, r)
		flush(c, bt, "fair")
		_make_wake(c)
		await BuildBudget.check("site:character")
	var bt2 := Batch.new(c.rng.seed + 5)
	var pier: bool = _pier(c, bt2)
	flush(c, bt2, "pier")
	print("[base-look] fairground: fair on block %s, pier %s, %d solids" % [str(_fair), "yes" if pier else "no water in reach", c.foot.size()])


func _fairground(c: BaseCharacter, bt: Batch, r: Rect2) -> void:
	var ctr: Vector2 = r.get_center()
	var to_yard: Vector2 = (-ctr).normalized()
	var crown := Vector3.INF
	var cp: Vector2 = first_free(c, [ctr, ctr - to_yard * 2.0, ctr + to_yard * 2.0, ctr + Vector2(-to_yard.y, to_yard.x) * 2.0, ctr - Vector2(-to_yard.y, to_yard.x) * 2.0], Vector2(11.2, 11.2), 0.2)
	if cp != Vector2.INF:
		crown = carousel(c, bt, cp, atan2(to_yard.x, to_yard.y))
	# stalls along the two sides across from the yard, facing the carousel
	var side := Vector2(-to_yard.y, to_yard.x)
	var stripes: Array = [["paint:awn_red", "paint:awn_cream"], ["paint:awn_teal", "paint:awn_cream"], ["paint:awn_ochre", "paint:awn_red"], ["paint:awn_green", "paint:awn_cream"]]
	var k: int = 0
	for s: float in [-1.0, 1.0]:
		for f: float in [-0.55, 0.0, 0.55]:
			var p: Vector2 = ctr + side * s * (r.size.x * 0.5 - 1.4) + to_yard * f * r.size.y * 0.7
			var q: Vector2 = first_free(c, [p, p - side * s * 0.8], Vector2(3.4, 3.4), 0.2)
			if q != Vector2.INF:
				var fwd: Vector2 = -side * s
				stall(c, bt, q, atan2(fwd.x, fwd.y), stripes[k % stripes.size()])
			k += 1
	# ticket booth at the corner nearest the yard
	var tb: Vector2 = first_free(c, [ctr + to_yard * (r.size.y * 0.5 - 1.6) + side * 4.5, ctr + to_yard * (r.size.y * 0.5 - 1.6) - side * 4.5], Vector2(2.2, 2.2), 0.4)
	if tb != Vector2.INF:
		ticket_booth(c, bt, tb, atan2(to_yard.x, to_yard.y))
	# lanterns on the corners towards the yard, bunting to the carousel crown
	var hooks: Array[Vector3] = []
	for s: float in [-1.0, 1.0]:
		for f: float in [-1.0, 1.0]:
			var p: Vector2 = ctr + side * s * (r.size.x * 0.5 - 0.8) + to_yard * f * (r.size.y * 0.5 - 0.8)
			var q: Vector2 = first_free(c, [p, p - side * s * 1.2, p - to_yard * f * 1.2], Vector2(0.5, 0.5), 0.4)
			if q != Vector2.INF:
				hooks.append(lantern(c, bt, q, 7.2, atan2(-side.x * s, -side.y * s) - PI * 0.5))
	if crown != Vector3.INF:
		for hk: Vector3 in hooks:
			bunting(c, bt, crown, hk, 0.45)
	for z: int in hooks.size():
		if z + 1 < hooks.size() and absf(hooks[z].distance_to(hooks[z + 1])) < 26.0:
			bunting(c, bt, hooks[z], hooks[z + 1], 0.6)


## A carousel: platform, centre drum, a striped cone canopy on a crown ring, horses on poles.
## Returns the crown point (site space) for the bunting. [V04] The turning part (deck, drum, poles,
## crown, canopy), the horses (three crank groups) and the crown's lamps (four quarters) are their
## own meshes under a rotor node, so the fair's wake (fairground_wake.gd) can turn the carousel once;
## only the stone plinth and the collider stand in the site.
func carousel(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float) -> Vector3:
	var ts := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var rr: float = 5.0
	bt.g("all").cyl("stone", rr + 0.3, 0.25, ts, 0.05, 28)
	_rotor = Node3D.new()
	_rotor.name = "CarouselRotor"
	_rotor.transform = ts
	c.add_child(_rotor)
	var rb := Batch.new(c.rng.seed + 11)
	var t := Transform3D.IDENTITY  # the rotor's own frame
	var b: KitMesh.Builder = rb.g("all")
	b.cyl("paint:wood", rr, 0.5, t * _x(Vector3(0, 0.25, 0)), 0.05, 28)
	b.cyl("paint:awn_cream", 1.3, 3.6, t * _x(Vector3(0, 0.75, 0)), 0.06, 16)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		b.box("paint:awn_red", Vector3(0.5, 1.4, 0.05), t * Transform3D(_yaw(a), Vector3(0, 1.6, 0)) * _x(Vector3(0, 0, 1.31)), 0.01)
	# crown ring and its valance
	b.cyl("paint:awn_ochre", rr + 0.15, 0.45, t * _x(Vector3(0, 4.0, 0)), 0.05, 28)
	var cone_h: float = 2.4
	for grp: String in ["alive", "broken"]:
		var g: KitMesh.Builder = rb.g(grp)
		for k: int in 16:
			if grp == "broken" and k % 4 == 1:
				continue
			var key: String = "paint:awn_red" if k % 2 == 0 else "paint:awn_cream"
			var prof := PackedVector3Array([Vector3(rr + 0.35, 4.45, 1), Vector3(rr * 0.5, 4.45 + cone_h * 0.62, 0), Vector3(0.05, 4.45 + cone_h, 0)])
			g.add(key, KitMesh.lathe(prof, 2, 22.5), t * Transform3D(_yaw(TAU * k / 16.0), Vector3.ZERO))
			if grp == "alive":
				g.box(key, Vector3(1.9, 0.4, 0.03), t * Transform3D(_yaw(TAU * (k + 0.5) / 16.0), Vector3(0, 4.05, 0)) * _x(Vector3(0, 0, rr + 0.36)), 0.005)
	b.rod("paint:iron", t * Vector3(0, 4.4 + cone_h, 0), t * Vector3(0, 5.6 + cone_h, 0), 0.05, 6)
	b.add("paint:awn_ochre", KitMesh.pebble(1), t * Transform3D(Basis().scaled(Vector3.ONE * 0.22), Vector3(0, 5.6 + cone_h, 0)))
	# lamps round the crown, a quarter of the ring per mesh (lit by the wake, not the paint pass)
	var lamps: Array[MeshInstance3D] = []
	for q: int in 4:
		var lb := KitMesh.Builder.new(c.rng.seed + 40 + q, PALETTE)
		for k: int in range(q * 4, q * 4 + 4):
			var a: float = TAU * (k + 0.5) / 16.0
			lb.box("trim:warm", Vector3(0.1, 0.1, 0.1), t * Transform3D(_yaw(a), Vector3(0, 4.22, 0)) * _x(Vector3(0, 0, rr + 0.17)), 0.02)
		var lmi: MeshInstance3D = c.add_kit(lb, Transform3D.IDENTITY)
		lmi.name = "CrownLamps%d" % q
		_move_under(lmi, _rotor)
		lamps.append(lmi)
	# horses on brass poles, in two rings; each horse rides its crank group's slider (k % 3)
	var hb: Array[Batch] = [Batch.new(c.rng.seed + 21), Batch.new(c.rng.seed + 22), Batch.new(c.rng.seed + 23)]
	for k: int in 12:
		var a: float = TAU * k / 12.0
		var rad: float = 3.6 if k % 2 == 0 else 2.5
		var ht: Transform3D = t * Transform3D(_yaw(a), Vector3(0, 0.75, 0)) * _x(Vector3(rad, 0, 0))
		b.rod("paint:awn_ochre", ht * Vector3(0, 0, 0), ht * Vector3(0, 3.25, 0), 0.03, 6)
		var h: KitMesh.Builder = hb[k % 3].g("all")
		var hy: float = 1.0 + (k % 3) * 0.2
		var hk: String = "paint:awn_cream" if k % 3 else "paint:clock"
		h.box(hk, Vector3(0.32, 0.38, 1.05), ht * _x(Vector3(0, hy, 0)), 0.08, 2)
		h.box(hk, Vector3(0.24, 0.5, 0.26), ht * _x(Vector3(0, hy + 0.3, 0.52), Vector3(-30, 0, 0)), 0.06)
		h.box("paint:awn_red", Vector3(0.36, 0.08, 0.4), ht * _x(Vector3(0, hy + 0.22, -0.05)), 0.02)
		h.cyl("paint:awn_ochre", 0.045, 0.5, ht * _x(Vector3(0, hy - 0.05, 0)), 0.01, 8)  # the pole's sleeve through the saddle
		for lx: float in [-0.11, 0.11]:
			for lz: float in [-0.4, 0.4]:
				h.box(hk, Vector3(0.07, 0.48, 0.07), ht * _x(Vector3(lx, hy - 0.4, lz), Vector3(lz * 40.0, 0, 0)), 0.01)
	_flush_under(c, rb, "carousel", _rotor)
	var groups: Array[Node3D] = []
	for gi: int in 3:
		var gn := Node3D.new()
		gn.name = "Horses%d" % gi
		_rotor.add_child(gn)
		_flush_under(c, hb[gi], "horses%d" % gi, gn)
		groups.append(gn)
	_carousel_parts = [groups, lamps]
	c.solid(Vector3(p.x, 0, p.y), Vector3(rr * 1.6, 3.5, rr * 1.6), yaw)
	return ts * Vector3(0, 4.3 + cone_h * 0.62, 0)


## A ticket booth: a small timber kiosk with a window and a striped pointed roof, facing +Z.
## [V04] A roller shutter in side guides closes the window while the fair sleeps (it rolls up into
## the box under the sign on the wake); the lamp over the window is lit by the wake.
func ticket_booth(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	b.box("paint:awn_teal", Vector3(1.8, 2.3, 1.6), t * _x(Vector3(0, 1.15, 0)), 0.05, 2)
	b.box("paint:awn_cream", Vector3(1.86, 0.25, 1.66), t * _x(Vector3(0, 0.12, 0)), 0.03)
	b.box("glass", Vector3(1.1, 0.8, 0.04), t * _x(Vector3(0, 1.5, 0.8)), 0.01)
	b.box("paint:wood", Vector3(1.3, 0.06, 0.35), t * _x(Vector3(0, 1.08, 0.92)), 0.01)
	b.box("paint:awn_cream", Vector3(1.3, 0.3, 0.04), t * _x(Vector3(0, 2.05, 0.82)), 0.01)
	for k: int in 8:
		var key: String = "paint:awn_red" if k % 2 == 0 else "paint:awn_cream"
		var prof := PackedVector3Array([Vector3(1.35, 2.3, 1), Vector3(0.04, 3.5, 0)])
		b.add(key, KitMesh.lathe(prof, 1, 45.0), t * Transform3D(_yaw(TAU * k / 8.0 + PI * 0.25), Vector3.ZERO))
	b.add("paint:awn_ochre", KitMesh.pebble(2), t * Transform3D(Basis().scaled(Vector3.ONE * 0.12), Vector3(0, 3.5, 0)))
	# the shutter's guides and its roll box under the sign
	for sx: float in [-0.61, 0.61]:
		b.box("dark_steel", Vector3(0.06, 0.86, 0.07), t * _x(Vector3(sx, 1.5, 0.85)), 0.01)
	b.box("dark_steel", Vector3(1.3, 0.13, 0.12), t * _x(Vector3(0, 1.955, 0.87)), 0.02)
	# the shutter: slats hanging from the roll box's lip, scaled up into it as it rolls
	_shutter = Node3D.new()
	_shutter.name = "BoothShutter"
	_shutter.transform = t * _x(Vector3(0, 1.89, 0.86))
	c.add_child(_shutter)
	var sb := Batch.new(c.rng.seed + 31)
	var s: KitMesh.Builder = sb.g("all")
	for k: int in 10:
		s.box("steel", Vector3(1.16, 0.075, 0.025), _x(Vector3(0, -0.04 - k * 0.079, 0)), 0.005)
	s.box("dark_steel", Vector3(1.18, 0.05, 0.04), _x(Vector3(0, -0.79, 0)), 0.01)  # bottom bar
	s.box("dark_steel", Vector3(0.12, 0.03, 0.05), _x(Vector3(0, -0.77, 0.03)), 0.005)  # handle
	_flush_under(c, sb, "shutter", _shutter)
	var lb := KitMesh.Builder.new(c.rng.seed + 32, PALETTE)
	lb.box("trim:warm", Vector3(0.5, 0.06, 0.06), t * _x(Vector3(0, 2.25, 0.84)), 0.01)
	_booth_lamp = c.add_kit(lb, Transform3D.IDENTITY)
	_booth_lamp.name = "BoothLamp"
	c.solid(Vector3(p.x, 0, p.y), Vector3(1.9, 2.4, 1.7), yaw)


# --- [V04] The fair's wake (fairground_wake.gd) ---------------------------------------------------

## Commits a batch and puts its meshes under `parent` (they were built in its frame). They stay in
## the paint pass (set_state).
func _flush_under(c: BaseCharacter, bt: Batch, label: String, parent: Node3D) -> void:
	var n0: int = _parts.size()
	flush(c, bt, label)
	for k: int in range(n0, _parts.size()):
		_move_under(_parts[k][0], parent)


static func _move_under(mi: MeshInstance3D, parent: Node3D) -> void:
	if mi.get_parent():
		mi.get_parent().remove_child(mi)
	mi.transform = Transform3D.IDENTITY
	parent.add_child(mi)


func _make_wake(c: BaseCharacter) -> void:
	if _rotor == null and _shutter == null:
		return
	wake = FairWake.new()
	wake.name = "FairWake"
	c.add_child(wake)
	var groups: Array[Node3D] = []
	var lamps: Array[MeshInstance3D] = []
	if not _carousel_parts.is_empty():
		groups = _carousel_parts[0]
		lamps = _carousel_parts[1]
	wake.setup(_rotor, groups, lamps, _shutter, _booth_lamp)
	wake.show_broken()
	WakeShots.maybe_start(wake, c)  # dev: --wake-shots (tools/claude/wake_shots.gd)


## The paint pass, then the wake: played once on a live broken -> powered change (the base woken in
## play); a load, a base streamed back in or a repeated update shows the settled pose at once.
func set_state(c: BaseCharacter, state: String, level: int) -> void:
	super.set_state(c, state, level)
	if wake == null or not is_instance_valid(wake):
		return
	var powered: bool = level >= 2 and state != "broken"
	if not powered:
		wake.show_broken()
	elif _last_state == "broken" and wake.is_inside_tree():
		wake.play()
	elif not wake.playing:
		wake.show_settled()
	_last_state = state


## The pier: from the nearest shore out over the water, a timber deck on pilings with a rail and
## lamp posts. Nothing when the town has no water in reach.
func _pier(c: BaseCharacter, bt: Batch) -> bool:
	var length: float = 24.0
	var cands: Array = []  # [shore r, angle]
	for k: int in 48:
		var a: float = TAU * k / 48.0
		var dir := Vector2(cos(a), sin(a))
		var r: float = 20.0
		while r < c.town_r + 30.0:
			var q: Vector2 = dir * r
			if c.wet(q.x, q.y):
				cands.append([r, a])
				break
			r += 1.5
	cands.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var start := Vector2.INF
	var dir := Vector2.ZERO
	for cd: Array in cands:
		var d := Vector2(cos(float(cd[1])), sin(float(cd[1])))
		var s0: Vector2 = d * (float(cd[0]) - 2.0)
		# dry, free footing on the quay, and open water all along the deck
		if not c.is_free(Rect2(d * (float(cd[0]) - 4.0) - Vector2(1.6, 1.6), Vector2(3.2, 3.2)), 0.2):
			continue
		var open: bool = true
		for f: float in [0.3, 0.5, 0.75, 1.0]:
			var q: Vector2 = s0 + d * length * f
			for sd: float in [-2.0, 2.0]:
				var qq: Vector2 = q + Vector2(-d.y, d.x) * sd
				if not c.wet(qq.x, qq.y):
					open = false
		if open:
			start = s0
			dir = d
			break
	if start == Vector2.INF:
		return false
	var yaw: float = atan2(dir.x, dir.y)
	var t := Transform3D(_yaw(yaw), Vector3(start.x, 0, start.y))
	var b: KitMesh.Builder = bt.g("all")
	var w: float = 3.2
	b.box("paint:wood", Vector3(w, 0.22, length), t * _x(Vector3(0, 0.12, length * 0.5)), 0.02, 2)
	for k: int in int(length / 0.9):
		b.box("paint:bark", Vector3(w + 0.02, 0.03, 0.08), t * _x(Vector3(0, 0.24, 0.45 + k * 0.9)), 0.005)
	for k: int in int(length / 3.0) + 1:
		var z: float = minf(k * 3.0, length - 0.2)
		for s: float in [-1.0, 1.0]:
			b.cyl("paint:bark", 0.16, 3.4, t * _x(Vector3(s * (w * 0.5 - 0.1), -3.2, z)), 0.03, 8)
			b.box("paint:iron", Vector3(0.07, 1.0, 0.07), t * _x(Vector3(s * (w * 0.5 - 0.05), 0.73, z)), 0.01)
	for s: float in [-1.0, 1.0]:
		b.box("paint:iron", Vector3(0.06, 0.06, length), t * _x(Vector3(s * (w * 0.5 - 0.05), 1.22, length * 0.5)), 0.01)
		b.box("paint:iron", Vector3(0.04, 0.04, length), t * _x(Vector3(s * (w * 0.5 - 0.05), 0.75, length * 0.5)), 0.01)
	# lamp posts on alternate sides
	for k: int in 4:
		var z: float = 3.0 + k * 6.5
		var s: float = -1.0 if k % 2 == 0 else 1.0
		var lp: Vector3 = t * Vector3(s * (w * 0.5 + 0.2), 0, z)
		lantern(c, bt, Vector2(lp.x, lp.z), 4.6, yaw + (PI * 0.5 if s < 0.0 else -PI * 0.5))
	# the deck: a walkway Lumi can stand on, junk keeps off
	var mid: Vector3 = t * Vector3(0, 0, length * 0.5)
	c.solid(Vector3(mid.x, -0.4, mid.z), Vector3(w, 0.64, length), yaw)
	return true
