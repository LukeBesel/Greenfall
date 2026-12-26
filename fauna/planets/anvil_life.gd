class_name AnvilFauna
extends RefCounted
## What Anvil's animals do that the shared kinds do not (fauna/fauna.gd calls begin, step and draw):
##   works_bat     a colony (kind "swarm": one entry, n bats). At dusk they stream one by one out of the
##                 nearest chimney and spread into loose circles; at dawn they go back down it.
##   lantern_moth  a few moths round one lit lamp (kind "swarm"); none come where no lamp is lit.
##   kestrel       hangs in the wind on beating wings over the warm stacks, drops a little, glides on to
##                 the next spot, rests on a post.
##   jackdaw       lives like any small bird; now and then the whole flock goes up and tumbles about.
##   anvil_goat    grazes like the deer; where there is a terraced slag tip it lives up on that, walks its
##                 benches and jumps from one to the next.
## Where things are comes from the site itself: AnvilKit.lip() marks each chimney's mouth (group
## "anvil_chimneys", meta "lips"), its lamps are in "anvil_lamps", the slag tips in "anvil_terraces".

const OWN: Array[String] = ["works_bat", "lantern_moth", "kestrel", "jackdaw", "anvil_goat"]
const CHIMNEY_M: float = 75.0  # how far off a chimney may be for bats and kestrels to use it
const LAMP_M: float = 70.0  # ... a lamp: the towns stand 30 to 50 m from the open ground
const LAMPS: int = 5  # lamps with moths at one time (the plan offers more hexes than have a lamp near)
const AGAIN_S: Dictionary = {"lantern_moth": 4.0}  # no lamp near Lumi yet: soon again, he may be walking up to one (others: 20 s)
const TERRACE_M: float = 100.0  # ... a herd's clean ground from the middle of a slag tip
const TIP_SEEN_M: float = 60.0  # and Lumi from the bench (Fauna drops what is further off than 70)


## A new animal finds its place. False: nothing here for it (it is not spawned).
static func begin(fa: Fauna, a: Fauna.Animal) -> bool:
	if DevHooks.has("anvil-fauna-shots") and not fa.has_meta("shots"):
		fa.set_meta("shots", true)
		DevHooks.tool("anvil_fauna_shots").call("run", fa)
	if DevHooks.has("fauna-debug") and a.key.get_slice("|", 2) in ["", "0"]:
		var near: Array = ["anvil_chimneys", "anvil_lamps", "anvil_terraces"].map(func(g: String) -> String:
			var d: Array = fa.get_tree().get_nodes_in_group(g).map(func(n: Node3D) -> int: return int(fa._l(n.global_position).distance_to(a.pos)))
			d.sort()
			return "%s %s" % [g, d.slice(0, 5)])
		print("[fauna] %s at %.0f s: %s" % [a.key, fa.age, near])
	match a.sp:
		"works_bat": return _bats_begin(fa, a)
		"lantern_moth": return _moths_begin(fa, a)
		"kestrel": return _kestrel_begin(fa, a)
		"jackdaw": a.base = fa._rng.randf_range(15.0, 90.0)
		"anvil_goat": return _goat_begin(fa, a) or not a.has_meta("tip_only")
	return true


## True when it has moved the animal itself.
static func step(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	match a.sp:
		"works_bat", "lantern_moth":
			if a.state == Fauna.St.LEAVE:
				return _swarm_leave(fa, a)
			return true  # draw() places each one from the time alone
		"kestrel": return _kestrel(fa, a, dt)
		"jackdaw": return _tumble(fa, a, dt)
		"anvil_goat": return a.has_meta("tip") and _tip_goat(fa, a, dt)
	return false


## Draws a colony or the moths of a lamp; false: not one of these.
static func draw(fa: Fauna, a: Fauna.Animal, s: float) -> bool:
	match a.sp:
		"works_bat": _draw_bats(fa, a, s)
		"lantern_moth": _draw_moths(fa, a, s)
		_: return false
	a.drawn = int(fa._counts.get(a.sp, 0)) - a.slot
	return true


# --- Places ---------------------------------------------------------------------------------------

## Chimney mouths within r of p, nearest first, in the animals' own metres.
static func chimneys(fa: Fauna, p: Vector3, r: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for n: Node in fa.get_tree().get_nodes_in_group("anvil_chimneys"):
		for q: Vector3 in n.get_meta("lips", PackedVector3Array()):
			var l: Vector3 = fa._l((n as Node3D).global_transform * q)
			if Vector2(l.x - p.x, l.z - p.z).length() < r:
				out.append(l)
	out.sort_custom(func(x: Vector3, y: Vector3) -> bool: return x.distance_squared_to(p) < y.distance_squared_to(p))
	return out


## Molten slag (group "anvil_hot") lies too flat for the prop scan: no animal stands or lands on it, or
## walks over it. HOT_M: how wide a rim it keeps free as well.
const HOT_M: float = 0.5
static var _hot_at: Dictionary = {}  # "mesh id|scale" -> PackedVector3Array, points all over it (its own space)


static func add_hot(fa: Fauna, space: FaunaSpace) -> void:
	if not fa.is_inside_tree():
		return
	var back: Transform3D = fa.global_transform.affine_inverse() if fa._globe else Transform3D.IDENTITY
	for n: Node in fa.get_tree().get_nodes_in_group("anvil_hot"):
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null and mi.is_inside_tree():
			stamp_flat(space, mi.mesh, back * mi.global_transform, mi)


## Every bit of a flat thing: a bent channel's box covers the ground beside it too. mi: the node, for what
## its builder left on it.
static func stamp_flat(space: FaunaSpace, m: Mesh, xf: Transform3D, mi: Node = null) -> void:
	if space.reach < INF:
		var box: AABB = xf * m.get_aabb()
		var mid: Vector3 = box.get_center()
		if Vector2(mid.x, mid.z).distance_to(space.center) > space.reach + box.size.length() * 0.5:
			return
	for p: Vector3 in _flat_points(m, xf.basis.get_scale(), mi):
		var q: Vector3 = xf * p
		space.add_disc(Vector2(q.x, q.z), HOT_M)


## One point for each half metre of it. A run of slag has its line on the node (meta "line" and "width",
## AnvilSites.lava_channel), a pool or a ring mould the meta "round". Only what has neither is read back from
## the graphics card, once: that stops a frame for up to 30 ms.
static func _flat_points(m: Mesh, scl: Vector3, mi: Node = null) -> PackedVector3Array:
	var big: float = maxf(maxf(absf(scl.x), maxf(absf(scl.y), absf(scl.z))), 0.01)
	var id: String = "%d|%.2f" % [m.get_rid().get_id(), big]
	if _hot_at.has(id):
		return _hot_at[id]
	if _hot_at.size() > 40:  # (a base is built anew at each of its steps)
		_hot_at.clear()
	var gap: float = FaunaSpace.CELL / big
	if mi != null and mi.has_meta("line"):
		_hot_at[id] = run_points(mi.get_meta("line"), float(mi.get_meta("width")) * 0.65, gap)  # (its edge wavers by three tenths)
		return _hot_at[id]
	if mi != null and mi.has_meta("round"):
		_hot_at[id] = round_points(m.get_aabb(), gap)
		return _hot_at[id]
	var one: Dictionary = {}
	var f: PackedVector3Array = m.get_faces()
	for i: int in range(0, f.size() - 2, 3):
		var ab: Vector3 = f[i + 1] - f[i]
		var ac: Vector3 = f[i + 2] - f[i]
		var n: int = maxi(1, ceili(maxf(ab.length(), maxf(ac.length(), ab.distance_to(ac))) * big / FaunaSpace.CELL))
		for j: int in n + 1:
			for k: int in n + 1 - j:
				var p: Vector3 = f[i] + ab * (float(j) / n) + ac * (float(k) / n)
				var c := Vector3i((p * big / FaunaSpace.CELL).round())
				if not one.has(c):
					one[c] = p
	var out := PackedVector3Array(one.values())
	if not out.is_empty():
		_hot_at[id] = out
	return out


## All over a band along a line, half: its half width.
static func run_points(line: PackedVector3Array, half: float, gap: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var rows: int = maxi(1, ceili(half / gap))
	for k: int in range(1, line.size()):
		var way := Vector3(line[k].x - line[k - 1].x, 0.0, line[k].z - line[k - 1].z)
		var side: Vector3 = Vector3(-way.z, 0.0, way.x).normalized() * half / rows
		var n: int = maxi(1, ceili(way.length() / gap))
		for i: int in n + (1 if k == line.size() - 1 else 0):
			for j: int in range(-rows, rows + 1):
				out.append(line[k - 1] + way * (float(i) / n) + side * j)
	return out


## All over the round thing that fills this box.
static func round_points(box: AABB, gap: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var c: Vector3 = box.get_center()
	var r := Vector2(box.size.x, box.size.z) * 0.5 + Vector2.ONE * gap * 0.5
	for i: int in range(-ceili(r.x / gap), ceili(r.x / gap) + 1):
		for j: int in range(-ceili(r.y / gap), ceili(r.y / gap) + 1):
			if (Vector2(i, j) * gap / r).length_squared() <= 1.0:
				out.append(c + Vector3(i * gap, 0.0, j * gap))
	return out


## Nothing solid within r of p.
static func open_air(fa: Fauna, p: Vector3, r: float) -> bool:
	var w3: World3D = fa.get_world_3d() if fa.is_inside_tree() else null
	if w3 == null or w3.direct_space_state == null:
		return true
	var ball := SphereShape3D.new()
	ball.radius = r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform = Transform3D(Basis.IDENTITY, fa._w(p))
	q.collision_mask = 1 | PhysLayers.PROP
	return w3.direct_space_state.intersect_shape(q, 1).is_empty()


# --- Bats -----------------------------------------------------------------------------------------

const BAT_SPEED: float = 7.5
const BAT_GAP_S: float = 0.45  # between two bats leaving the chimney


static func _bats_begin(fa: Fauna, a: Fauna.Animal) -> bool:
	# The air they hunt in: over the clean ground they came to, clear of roofs and cranes.
	var c: Vector3 = Vector3.INF
	for k: int in 10:
		var p: Vector3 = a.home + Vector3(fa._rng.randf_range(-6, 6), 0, fa._rng.randf_range(-6, 6)) * (0.0 if k == 0 else 1.0)
		p.y = fa._ground_y(p) + 6.5 + 0.35 * k
		if open_air(fa, p, 5.0):
			c = p
			break
	if c == Vector3.INF:
		return false
	a.home = c
	a.pos = c
	a.alt = 6.5
	var near: Array[Vector3] = chimneys(fa, c, CHIMNEY_M)
	# (No chimney about: they come in from somewhere over the works.)
	var far: float = fa._rng.randf() * TAU
	a.target = near[0] if not near.is_empty() else c + Vector3(cos(far) * 50.0, 7.0, sin(far) * 50.0)
	# Dusk: they are only just coming out. Later in the night they are long since about.
	a.base = fa.age + 1.0 if fa._night < 0.97 and fa.age > 3.0 else -1000.0
	return true


## How long ago it was told to leave (from Fauna's own clock: a.t runs up in some states, down in others).
static func _gone_s(fa: Fauna, a: Fauna.Animal) -> float:
	if not a.has_meta("went"):
		a.set_meta("went", fa.age)
	return fa.age - float(a.get_meta("went"))


## Fades out where it is, whatever Fauna adds to a.fade meanwhile.
static func _fade_away(fa: Fauna, a: Fauna.Animal, seconds: float) -> void:
	a.fade = minf(a.fade, 1.0 - _gone_s(fa, a) / seconds)
	if a.fade <= 0.0:
		fa._remove(a)


static func _swarm_leave(fa: Fauna, a: Fauna.Animal) -> bool:
	if a.sp == "lantern_moth":
		_fade_away(fa, a, 2.0)
	elif _gone_s(fa, a) > _way_s(a) + BAT_GAP_S * a.members.size():  # the last one is home
		fa._remove(a)
	return true


## Seconds from the chimney to the air they hunt in.
static func _way_s(a: Fauna.Animal) -> float:
	return maxf(a.home.distance_to(a.target) / BAT_SPEED, 2.5)


## Where bat i is at time t (the colony's clock, from its first bat out). INF: still, or again, inside.
static func bat_at(a: Fauna.Animal, i: int, t: float) -> Vector3:
	var ph: float = float(a.members[i][1])
	var w: float = (0.62 + 0.22 * fmod(ph * 1.7, 1.0)) * (1.0 if i % 3 != 0 else -1.0)
	var r: float = 3.4 + 2.2 * fmod(ph * 2.3, 1.0) + 1.5 * sin(t * 0.31 + ph)
	var ang: float = ph + t * w
	var p: Vector3 = a.home + Vector3(cos(ang) * r + 1.6 * sin(t * 0.47 + ph * 2.0), 1.4 * sin(t * 0.6 + ph * 3.0) + 0.35 * sin(t * 2.9 + ph), sin(ang) * r + 1.6 * cos(t * 0.39 + ph))
	var out_s: float = _way_s(a)
	var k: float = clampf((t - i * BAT_GAP_S) / out_s, 0.0, 1.0)
	if a.has_meta("went"):
		k = minf(k, 1.0 - clampf((t - (float(a.get_meta("went")) - a.base) - i * BAT_GAP_S) / out_s, 0.0, 1.0))
	if k <= 0.0:
		return Vector3.INF
	if k < 1.0:  # up out of the mouth first, then down in a long curve, a loose string of them
		var e: float = k * k * (3.0 - 2.0 * k)
		p = a.target.lerp(p, e) + Vector3(0.5 * sin(t * 3.1 + ph), 0.0, 0.5 * cos(t * 2.7 + ph)) * (1.0 - k)
		p.y += 5.0 * sin(minf(k * 1.6, 1.0) * PI) * (1.0 - e)
	return p


static func _draw_bats(fa: Fauna, a: Fauna.Animal, s: float) -> void:
	fa._slot(a, a.sp)
	var t: float = fa.age - a.base
	var cam: Vector3 = fa._cam.global_position if fa._cam else Vector3.INF
	for i: int in a.members.size():
		var p: Vector3 = bat_at(a, i, t)
		var q: Vector3 = bat_at(a, i, t + 0.06)
		if p == Vector3.INF or q == Vector3.INF:
			continue
		var near: float = clampf((fa._w(p).distance_to(cam) - 1.6) / 1.5, 0.0, 1.0)  # never a black blot on the lens
		if near <= 0.01:
			continue
		var ph: float = float(a.members[i][1])
		# Quick beats, and a short glide now and then on a turn.
		var glide: float = smoothstep(0.75, 0.95, sin(t * 1.1 + ph * 5.0))
		fa._put(a.sp, _flown(p, q, s * near * (0.9 + 0.2 * fmod(ph, 1.0)), 0.5 * sin(t * 0.9 + ph)), Fauna.pack_custom(t * 27.0 + ph * 9.0, lerpf(0.95, 0.12, glide), 0.0, 0.0, 0, 0.4))


## A body at p on its way to q, nose first, banked.
static func _flown(p: Vector3, q: Vector3, s: float, bank: float) -> Transform3D:
	var d: Vector3 = q - p
	if d.length() < 0.0005:
		d = Vector3.FORWARD * 0.01
	var b := Basis(Vector3.UP, atan2(-d.x, -d.z)) * Basis(Vector3.RIGHT, clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.8, 0.8)) * Basis(Vector3.BACK, bank)
	return Transform3D(b.scaled_local(Vector3.ONE * s), p)


# --- Moths ----------------------------------------------------------------------------------------

const MOTH_DIP_M: float = 1.8  # how far under the lamp they swing


static func _moths_begin(fa: Fauna, a: Fauna.Animal) -> bool:
	if fa.animals.filter(func(o: Fauna.Animal) -> bool: return o.sp == a.sp).size() >= LAMPS:
		return false
	var best: Vector3 = Vector3.INF
	var bd: float = LAMP_M
	var see: float = 45.0  # from Lumi
	for n: Node in fa.get_tree().get_nodes_in_group("anvil_lamps"):
		var o := n as OmniLight3D
		if o == null or not o.is_visible_in_tree() or o.light_energy < 0.2:
			continue
		var p: Vector3 = fa._l(o.global_position)
		var d: float = Vector2(p.x - a.pos.x, p.z - a.pos.z).length()
		var up: float = p.y - fa._ground_y(p)
		if d >= bd or up < 1.8 or up > 6.5 or p.distance_to(fa._lumi_pos) > see:
			continue
		if fa.animals.any(func(other: Fauna.Animal) -> bool: return other.sp == a.sp and other.home.distance_to(p) < 1.0):
			continue
		bd = d
		best = p
	if best == Vector3.INF:
		return false
	a.home = best
	a.pos = best
	a.alt = best.y - fa._ground_y(best)
	a.fade = 0.0
	return true


## Moth i round its lamp: loops of its own that never quite repeat, now close in, now a wide swing out and
## down through the light, where Lumi can see how big they are.
static func moth_at(a: Fauna.Animal, i: int, t: float) -> Vector3:
	var ph: float = float(a.members[i][1])
	var wide: float = smoothstep(0.1, 1.0, sin(t * 0.23 + ph * 2.0))
	var r: float = 0.75 + 0.25 * sin(t * 0.7 + ph) + 0.6 * wide
	var ang: float = t * (1.5 + 0.5 * fmod(ph, 1.0)) * (1.0 if i % 2 == 0 else -1.0) + ph + 0.6 * sin(t * 1.9 + ph)
	var down: float = minf(MOTH_DIP_M, a.alt * 0.4) * wide
	return a.home + Vector3(cos(ang) * r, 0.05 + 0.3 * sin(t * 1.3 + ph * 2.0) + 0.1 * sin(t * 4.1 + ph) - down, sin(ang) * r)


static func _draw_moths(fa: Fauna, a: Fauna.Animal, s: float) -> void:
	fa._slot(a, a.sp)
	for i: int in a.members.size():
		var ph: float = float(a.members[i][1])
		var p: Vector3 = moth_at(a, i, fa.age)
		fa._put(a.sp, _flown(p, moth_at(a, i, fa.age + 0.05), s * (0.85 + 0.3 * fmod(ph, 1.0)), 0.3 * sin(fa.age * 2.0 + ph)), Fauna.pack_custom(fa.age * 31.0 + ph * 7.0, 0.95, 0.0, 0.0, 0, 0.6))


# --- Kestrels -------------------------------------------------------------------------------------

static func _kestrel_begin(fa: Fauna, a: Fauna.Animal) -> bool:
	a.home = fa._hex_c(a.hex) if a.hex >= 0 else a.pos
	var near: Array[Vector3] = chimneys(fa, a.home, 45.0)
	if not near.is_empty():  # the warm air by a stack, on the side of the clean ground
		var off: Vector3 = a.home - near[0]
		off.y = 0.0
		a.home = near[0] + off.limit_length(12.0)
	a.home.y = 0.0
	a.perch = false
	a.state = Fauna.St.SOAR
	a.base = float(posmod(hash([fa.district_seed, "wind"]), 628)) * 0.01  # the way the wind blows: both face it
	var p: Vector3 = _hover_spot(fa, a)
	if p == Vector3.INF:
		return false
	a.act = "glide"
	a.target = p
	a.pos = p + Vector3(fa._rng.randf_range(-9, 9), 5.0, fa._rng.randf_range(-9, 9))
	a.vel = (p - a.pos).normalized() * 5.0
	a.fade = 0.0
	return true


static func _hover_spot(fa: Fauna, a: Fauna.Animal) -> Vector3:
	for k: int in 8:
		var r: float = fa._rng.randf_range(3.0, 15.0)
		var ang: float = fa._rng.randf() * TAU
		var p: Vector3 = a.home + Vector3(cos(ang) * r, 0, sin(ang) * r)
		p.y = fa._ground_y(p) + fa._rng.randf_range(6.5, 10.0)
		if open_air(fa, p, 2.2):
			return p
	return Vector3.INF


static func _kestrel(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if a.state == Fauna.St.LEAVE:
		a.pitch = lerpf(a.pitch, 0.0, minf(dt * 3.0, 1.0))
		return false
	a.act_t -= dt
	var k: float = minf(dt * 3.0, 1.0)
	if a.act == "" or a.state == Fauna.St.FLY:  # its post is gone (Fauna._leave_lost_perches): into the air, not down on the ground
		a.perch = false
		a.state = Fauna.St.SOAR
		_kestrel_on(fa, a, false)
	match a.act:
		"hover":
			# Head to the wind, body slanted up, tail spread, wings beating fast and shallow; the head
			# stays where it is while the body rocks.
			a.vel = Vector3.ZERO
			var sway := Vector3(sin(fa.age * 0.9 + a.phase * 0.01), sin(fa.age * 1.7) * 0.6, cos(fa.age * 0.7)) * 0.12
			a.pos = a.pos.lerp(a.target + sway, minf(dt * 2.0, 1.0))
			a.yaw = lerp_angle(a.yaw, a.base + 0.12 * sin(fa.age * 0.5), k)
			a.roll = lerpf(a.roll, 0.06 * sin(fa.age * 2.1), k)
			a.pitch = lerpf(a.pitch, -0.42, k)
			var rest: float = smoothstep(0.88, 1.0, sin(fa.age * 0.8 + a.base))  # it hangs still in a gust
			a.gait = lerpf(a.gait, lerpf(0.5, 0.06, rest), k)
			a.phase += dt * 30.0
			a.head_pitch = lerpf(a.head_pitch, 0.85, k)
			a.head_yaw = lerpf(a.head_yaw, 0.35 * sin(fa.age * 0.6 + a.base), k)
			a.tail = 0.3
			if a.act_t <= 0.0:
				var up: float = a.target.y - fa._ground_y(a.target)
				if up > 5.0 and fa._rng.randf() < 0.45:  # it drops a little to look closer
					a.target.y -= fa._rng.randf_range(1.2, 2.2)
					a.act_t = fa._rng.randf_range(4.0, 8.0)
				else:
					_kestrel_on(fa, a)
		"perch":
			a.pitch = 0.0
			a.roll = 0.0
			a.gait = 0.0
			a.tail = 0.1
			a.head_yaw = lerpf(a.head_yaw, 1.1 * sin(floorf(fa.age * 0.45 + a.base) * 2.4), minf(dt * 7.0, 1.0))  # quick turns, then still
			a.head_pitch = lerpf(a.head_pitch, 0.25, k)
			if a.act_t <= 0.0 or (a.pos.y - fa._ground_y(a.pos) < 4.0 and fa._scared(a, 5.0)):
				a.perch = false
				a.state = Fauna.St.SOAR
				_kestrel_on(fa, a, false)
		_:
			var to: Vector3 = a.target - a.pos
			var d: float = to.length()
			var want: Vector3 = to / maxf(d, 0.01) * FaunaArrival.landing_speed(d * 0.8, 6.5)
			if d > 6.0:
				want.y += 1.0
			a.vel = a.vel.lerp(want, minf(dt * FaunaArrival.landing_turn(d), 1.0))
			a.pos += a.vel * dt
			var turn: float = wrapf(atan2(-a.vel.x, -a.vel.z) - a.yaw, -PI, PI) if Vector2(a.vel.x, a.vel.z).length() > 0.3 else 0.0
			a.yaw += turn * minf(dt * 3.5, 1.0)
			a.roll = lerpf(a.roll, clampf(turn * 1.2, -0.7, 0.7), k)
			a.pitch = lerpf(a.pitch, clampf(-a.vel.y * 0.12, -0.35, 0.4), k)
			var beat: bool = fmod(fa.age + a.base * 5.0, 3.6) < 1.5 or d < 3.0
			a.gait = lerpf(a.gait, 0.75 if beat else 0.05, minf(dt * 5.0, 1.0))
			a.phase += dt * (22.0 if beat else 4.0)
			a.head_pitch = lerpf(a.head_pitch, 0.1, k)
			a.head_yaw = lerpf(a.head_yaw, 0.0, k)
			a.tail = 0.3
			if d < 0.25:
				if a.perch:
					a.pos = a.target
					a.state = Fauna.St.PERCH
					a.act = "perch"
					a.act_t = fa._rng.randf_range(14.0, 30.0)
				else:
					a.act = "hover"
					a.act_t = fa._rng.randf_range(7.0, 14.0)
	return true


## On to the next place: a hover, or one time in four a post to sit on.
static func _kestrel_on(fa: Fauna, a: Fauna.Animal, may_sit: bool = true) -> void:
	a.act = "glide"
	if may_sit and fa._rng.randf() < 0.28:
		var post: Vector3 = fa._pick_perch(a.home, 30.0)
		if post != Vector3.INF:
			a.perch = true
			a.target = post
			return
	var p: Vector3 = _hover_spot(fa, a)
	a.target = p if p != Vector3.INF else a.target + Vector3(0, 1.0, 0)


# --- Jackdaws -------------------------------------------------------------------------------------

const TUMBLE_S: float = 11.0


## The flock on the wing for the fun of it: up over the works, round in a loose ball, a roll or a drop now
## and then, down again together. The first of the flock says when.
static func _tumble(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	if a.state == Fauna.St.LEAVE or a.has_meta("arrive"):
		a.pitch = 0.0
		return false
	if a.act != "tumble":
		a.base -= dt
		if a.base > 0.0 or a.state == Fauna.St.FLY or a.key.get_slice("|", 2) != "0" or fa._night > 0.35 or a.act != "" or a.fed_t > 0.0:
			return false
		a.base = fa._rng.randf_range(50.0, 120.0)
		var c: Vector3 = Vector3(a.pos.x, fa._ground_y(a.pos) + 9.0, a.pos.z)
		if not open_air(fa, c, 5.5):
			return false
		for o: Fauna.Animal in fa.animals:
			if o.sp == a.sp and o.hex == a.hex and o.act == "" and o.state != Fauna.St.LEAVE and o.state != Fauna.St.FLY:
				o.act = "tumble"
				o.act_t = TUMBLE_S + fa._rng.randf_range(-1.5, 2.5)
				o.wet = c
				o.state = Fauna.St.SOAR
				o.perch = false
				o.vel = Vector3(fa._rng.randf_range(-2, 2), 3.5, fa._rng.randf_range(-2, 2))
				o.check_t = fa._rng.randf_range(0.0, 0.9)  # not all in the same moment (its look for junk rests meanwhile)
		return true
	if a.check_t > 0.0:
		a.check_t -= dt
		return true
	a.act_t -= dt
	var ph: float = float(posmod(hash(a.key), 628)) * 0.01
	var ang: float = fa.age * (1.0 + 0.25 * sin(ph)) + ph
	var r: float = 3.6 + 1.4 * sin(fa.age * 0.8 + ph * 3.0)
	var goal: Vector3 = a.wet + Vector3(cos(ang) * r, 1.8 * sin(fa.age * 1.1 + ph * 2.0), sin(ang) * r)
	var drop: float = smoothstep(0.90, 0.98, sin(fa.age * 0.9 + ph * 4.0))  # wings shut for a moment, half over
	a.vel = a.vel.lerp((goal - a.pos).limit_length(3.2) * 2.2 + Vector3(0, -4.5 * drop, 0), minf(dt * 2.6, 1.0))
	a.pos += a.vel * dt
	var turn: float = wrapf(atan2(-a.vel.x, -a.vel.z) - a.yaw, -PI, PI)
	a.yaw += turn * minf(dt * 5.0, 1.0)
	a.roll = lerpf(a.roll, clampf(turn * 1.6, -0.9, 0.9) + drop * 1.9 * signf(sin(ph * 7.0)), minf(dt * 6.0, 1.0))
	a.pitch = lerpf(a.pitch, clampf(-a.vel.y * 0.13, -0.5, 0.7), minf(dt * 5.0, 1.0))
	a.gait = lerpf(a.gait, 0.05 if drop > 0.4 else (0.85 if a.vel.y > -1.2 else 0.3), minf(dt * 7.0, 1.0))
	a.phase += dt * 21.0
	a.tail = 0.3
	a.head_pitch = 0.0
	a.head_yaw = 0.0
	if a.act_t <= 0.0:
		a.act = ""
		a.act_t = 5.0
		a.pitch = 0.0
		a.wet = Vector3.ZERO
		a.state = Fauna.St.SOAR
		fa._take_off(a, false)  # it picks a girder, a post or the grass to come down on
		a.vel = a.vel.limit_length(3.0)
		if a.state != Fauna.St.FLY:  # no room anywhere near: away, and back in a while
			fa._cooldown[a.key] = 20.0
			fa._leave(a)
	return true


# --- Goats on the slag tips -----------------------------------------------------------------------

const TURN: float = 0.026  # radians between two places on a bench (30 to 60 cm)
const HOP_S: float = 0.62
static var _tips: Dictionary = {}  # terrace node id -> {at: {Vector2i(bench, k): Vector3 (its own space)}, benches: int}


## The slag tips stand in the middle of a base's yard, 50 m and more from the nearest open ground, and the plan
## puts goats on open ground only: the terraces stayed empty for as long as Lumi was near enough to see them.
## So a tip near Lumi calls a herd of its own once the land round the base is good enough for goats.
static func with_tip_herd(fa: Fauna, plan: Array, ctxs: Array) -> Array:
	var d: Dictionary = FaunaRules.def("anvil_goat")
	if not FaunaRules.in_region(d, fa.regs) or FaunaRules.planet_clean < float(d["min_planet"]):
		return plan
	var tip: Node3D = null
	for n: Node in fa.get_tree().get_nodes_in_group("anvil_terraces"):
		var far: float = fa._l((n as Node3D).global_position).distance_to(fa._lumi_pos)
		if far < TIP_SEEN_M and (tip == null or far < fa._l(tip.global_position).distance_to(fa._lumi_pos)):
			tip = n as Node3D
	if tip == null:
		return plan
	var level: int = int((d["levels"] as Array)[0])
	if not ctxs.any(func(c: Dictionary) -> bool: return not c["water"] and maxi(int(c["level"]), int(c.get("near_level", -1))) >= level and float(c["area"]) >= float(d["min_area"])):
		return plan
	var out: Array = plan.filter(func(e: Dictionary) -> bool: return str(e["sp"]) != "anvil_goat")  # (those would climb up too: one herd)
	out.append({"sp": "anvil_goat", "hex": fa._hex_at(fa._l(tip.global_position)), "n": int((d["per_hex"] as Array)[1]), "tip": true})
	return out


## True when it found a place on a terrace.
static func _goat_begin(fa: Fauna, a: Fauna.Animal) -> bool:
	if int(a.key.get_slice("|", 2)) >= 2:  # the third of a herd and on are kids
		a.size *= 0.6
		if a.rig:
			a.rig.queue_free()
			a.rig = null
			fa._attach_rig(a, "anvil_goat_kid")
	for n: Node in fa.get_tree().get_nodes_in_group("anvil_terraces"):
		var tip := n as Node3D
		if fa._l(tip.global_position).distance_to(fa._hex_c(a.hex) if a.hex >= 0 else a.pos) > TERRACE_M:
			continue
		var at: Dictionary = tip_map(fa, tip)["at"]
		# The herd keeps together: each looks for a place near the first one's.
		var r := RandomNumberGenerator.new()
		r.seed = hash([fa.district_seed, "tip", a.hex])
		var keys: Array = at.keys()
		if keys.size() < 20:
			continue
		var first: Vector2i = keys[r.randi() % keys.size()]
		for reach: int in [6, 14, 30, 60]:
			for tries: int in 12:
				var c := Vector2i(fa._rng.randi_range(0, int(tip_map(fa, tip)["benches"]) - 1), first.y + fa._rng.randi_range(-reach, reach))
				if at.has(c) and fa._l(tip.global_transform * (at[c] as Vector3)).distance_to(fa._lumi_pos) < TIP_SEEN_M and _tip_free(fa, a, fa._l(tip.global_transform * (at[c] as Vector3))):
					a.set_meta("tip", {"node": tip, "cell": c, "way": [], "u": 0.0})
					a.pos = fa._l(tip.global_transform * (at[c] as Vector3))
					a.home = a.pos
					a.target = a.pos
					a.remove_meta("arrive")
					a.fade = 0.0 if fa._in_view(a.pos) else 1.0
					a.act = "stand"
					a.act_t = fa._rng.randf_range(3.0, 14.0)
					return true
	return false


## Where a goat can stand on a terraced tip: along the middle of each bench, every TURN radians, where a ray
## from above meets the slag itself (not a planter, a rail or the trestle) and nothing stands in the way.
static func tip_map(fa: Fauna, tip: Node3D) -> Dictionary:
	var id: int = tip.get_instance_id()
	if _tips.has(id):
		return _tips[id]
	var at: Dictionary = {}
	var benches: Array = tip.get_meta("benches")
	var half: float = float(tip.get_meta("arc")) * 0.5
	var space: PhysicsDirectSpaceState3D = fa.get_world_3d().direct_space_state
	for b: int in benches.size():
		var r: float = float(benches[b][0])
		var n: int = int(half / TURN)
		for k: int in range(-n + 2, n - 1):
			var ang: float = k * TURN
			var u: float = 0.5 + ang / (2.0 * half)
			var taper: float = smoothstep(0.0, 0.16, u) * smoothstep(1.0, 0.84, u)
			var y: float = float(benches[b][1]) * taper - 0.25
			if y < 0.8:
				continue
			var p := Vector3(sin(ang) * r, y, -cos(ang) * r)
			var q := PhysicsRayQueryParameters3D.create(tip.global_transform * (p + Vector3(0, 3.0, 0)), tip.global_transform * (p - Vector3(0, 1.0, 0)), 1 | PhysLayers.PROP)
			var hit: Dictionary = space.intersect_ray(q)
			if hit.is_empty():
				continue
			var h: Vector3 = tip.global_transform.affine_inverse() * (hit["position"] as Vector3)
			var up: Vector3 = tip.global_basis.orthonormalized().inverse() * (hit["normal"] as Vector3)
			if absf(h.y - y) < 0.5 and up.y > 0.8 and fa._phys_clear(fa._l(hit["position"]), 0.42):
				at[Vector2i(b, k)] = h
	var map: Dictionary = {"at": at, "benches": benches.size()}
	if at.size() < 20:  # not built yet
		return map
	for old: int in _tips.keys():  # (a base is built anew at each of its steps)
		if not is_instance_id_valid(old):
			_tips.erase(old)
	_tips[id] = map
	if DevHooks.has("fauna-debug") or DevHooks.has("fauna-report"):
		print("[fauna] slag tip %s: %d places for goats" % [tip.get_parent().name, at.size()])
	return _tips[id]


static func _tip_free(fa: Fauna, a: Fauna.Animal, p: Vector3) -> bool:
	return not fa.animals.any(func(o: Fauna.Animal) -> bool: return o != a and o.sp == a.sp and (o.pos.distance_to(p) < 1.3 or o.target.distance_to(p) < 1.3))


static func _tip_goat(fa: Fauna, a: Fauna.Animal, dt: float) -> bool:
	var m: Dictionary = a.get_meta("tip")
	if a.state == Fauna.St.LEAVE or not is_instance_valid(m["node"]):  # (the site was built anew round it)
		_fade_away(fa, a, 1.2)
		return true
	a.act_t -= dt
	var night: bool = FaunaLife.bedtime(a.life, fa._night, a.act == "sleep")
	match a.act:
		"way":
			_tip_walk(fa, a, m, dt)
		"sleep":
			a.state = Fauna.St.SLEEP
			a.bob = lerpf(a.bob, -float(a.life.get("lie", 0.0)) * a.size + sin(fa.age * 1.3 + a.phase) * 0.004, minf(dt * 1.6, 1.0))
			if not night and a.act_t <= 0.0:
				_tip_stand(fa, a)
		_:
			a.bob = 0.0
			if a.state != Fauna.St.GRAZE and fa._lumi_dist(a) < 14.0:
				fa._look_at_lumi(a, dt, 0.8)
			else:
				a.head_yaw = lerpf(a.head_yaw, sin(fa.age * 0.5 + a.phase) * 0.5, minf(dt, 1.0))
			if a.act_t <= 0.0:
				if night:
					a.act = "sleep"
					a.act_t = 5.0
				elif not _tip_plan(fa, a, m):
					_tip_stand(fa, a)
	return true


static func _tip_stand(fa: Fauna, a: Fauna.Animal) -> void:
	a.act = "stand"
	a.state = Fauna.St.GRAZE if fa._rng.randf() < 0.45 else Fauna.St.IDLE
	a.act_t = fa._rng.randf_range(5.0, 13.0)
	a.target = a.pos
	a.bob = 0.0


## The next way along the benches: a few metres on this one, sometimes a jump to the next and a few more.
static func _tip_plan(fa: Fauna, a: Fauna.Animal, m: Dictionary) -> bool:
	var tip: Node3D = m["node"]
	var at: Dictionary = tip_map(fa, tip)["at"]
	var c: Vector2i = m["cell"]
	for tries: int in 6:
		var way: Array[Vector2i] = []
		var p: Vector2i = c
		for leg: int in 2:
			var dir: int = 1 if fa._rng.randf() < 0.5 else -1
			for i: int in fa._rng.randi_range(3, 12):
				if not at.has(p + Vector2i(0, dir)):
					break
				p += Vector2i(0, dir)
				way.append(p)
			if leg == 0 and fa._rng.randf() < 0.6:
				var up: Vector2i = p + Vector2i(1 if fa._rng.randf() < 0.6 else -1, 0)
				if at.has(up):
					p = up
					way.append(p)
					continue
			break
		if way.is_empty() or not _tip_free(fa, a, fa._l(tip.global_transform * (at[p] as Vector3))):
			continue
		m["way"] = way
		m["u"] = 0.0
		a.act = "way"
		a.target = fa._l(tip.global_transform * (at[p] as Vector3))
		return true
	return false


static func _tip_walk(fa: Fauna, a: Fauna.Animal, m: Dictionary, dt: float) -> void:
	var way: Array = m["way"]
	if way.is_empty():
		_tip_stand(fa, a)
		return
	var tip: Node3D = m["node"]
	var at: Dictionary = tip_map(fa, tip)["at"]
	var from: Vector3 = fa._l(tip.global_transform * (at[m["cell"]] as Vector3))
	var to: Vector3 = fa._l(tip.global_transform * (at[way[0]] as Vector3))
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var u: float = float(m["u"])
	if (way[0] as Vector2i).x == (m["cell"] as Vector2i).x:
		a.state = Fauna.St.WALK
		u += dt * 0.6 * a.size / maxf(flat.length(), 0.05)
		a.pos = from.lerp(to, minf(u, 1.0))
		fa._face(a, flat, dt, 4.0)
	else:
		# It turns to the step, gathers itself, and jumps.
		fa._face(a, flat, dt, 5.0)
		var off: float = absf(wrapf(atan2(-flat.x, -flat.z) - a.yaw, -PI, PI))
		if u <= 0.0 and off > 0.25:
			a.state = Fauna.St.IDLE
			return
		u += dt / HOP_S
		var e: float = clampf((u - 0.12) / 0.8, 0.0, 1.0)
		a.state = Fauna.St.FLEE if u > 0.02 else Fauna.St.IDLE
		a.pos = from.lerp(to, e)
		var rise: float = to.y - from.y
		a.pos.y = lerpf(from.y, to.y, e) + (0.45 + 0.35 * absf(rise)) * 4.0 * e * (1.0 - e)
	if u >= 1.0:
		m["cell"] = way.pop_front()
		u = 0.0
		a.pos = to
		if way.is_empty():
			_tip_stand(fa, a)
	m["u"] = u
