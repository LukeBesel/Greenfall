extends RefCounted
## The island ferry Marigold as she lies on the sand, and all that is around her, for the stage under
## the water glass (lost_dive.gd). Ship space: +Z is the bow, x across, y = 0 the keel amidships.
## The stage's world: y = 0 is the sand, SHIP says how she settled. Nothing is kept between dives.

const WOOD: Shader = preload("res://planet/planets/tidewell/lost_dive_wreck.gdshader")
const SAND: Shader = preload("res://planet/planets/tidewell/lost_dive_sand.gdshader")
const LIFE: Shader = preload("res://planet/planets/tidewell/lost_dive_life.gdshader")
const NET: Shader = preload("res://planet/planets/tidewell/lost_dive_net.gdshader")
const GLOW: Shader = preload("res://planet/planets/tidewell/lost_dive_glow.gdshader")

const LENGTH: float = 24.0
const HALF_BEAM: float = 2.8
const WHITE := "paint:#e6e3d6"
const CANVAS := "paint:#b5ae97"  # painted canvas on the roof, out of the light's glare
const GREEN := "paint:#12402d"
const YELLOW := "paint:#e9a81c"
const VARNISH := "paint:#7a4a26"
const BLACK := "paint:#1c1f20"

## Wheelhouse and its roof hatch (x and z, ship space).
const HOUSE := Rect2(-1.45, 0.5, 2.9, 2.7)
const HATCH := Rect2(-0.8, 1.05, 1.6, 1.45)
const HOUSE_H: float = 2.3
const BELL_Z: float = 4.25
const BELL_H: float = 1.62  # the bell's crown over the deck
const NET_AREA := Rect2(-3.35, 3.5, 6.7, 6.6)

## How she lies: rolled towards the glass, the bow a little up, sunk into the sand.
static var SHIP := Transform3D(Basis(Vector3.BACK, -0.13) * Basis(Vector3.RIGHT, -0.03), Vector3(0, -0.75, 0))


# --- her lines -------------------------------------------------------------------------------------

static func deck_y(z: float) -> float:
	var t: float = z / 12.0
	return 2.35 + (0.85 * t * t if t > 0.0 else 0.3 * t * t)


## Half her width at the deck.
static func half_beam(z: float) -> float:
	if z > -1.5:
		return maxf(HALF_BEAM * pow(maxf(0.0, 1.0 - pow((z + 1.5) / 13.5, 2.5)), 0.85), 0.05)
	var s: float = (-1.5 - z) / 10.5
	return HALF_BEAM * pow(maxf(0.0, 1.0 - pow(s, 4.5)), 0.5) * (1.0 - 0.12 * s) + 0.02


static func _keel_y(z: float) -> float:
	var bow: float = clampf((z - 7.0) / 5.0, 0.0, 1.0)
	var stern: float = clampf((-8.0 - z) / 4.0, 0.0, 1.0)
	return 1.3 * bow * bow + 1.2 * stern * stern


## A point of her side: u = 0 at the top of the bulwark, 1 at the keel.
static func hull_point(z: float, u: float, side: float, inset: float = 0.0) -> Vector3:
	var top: float = deck_y(z) + 0.62
	var deep: float = top - _keel_y(z)
	var fine: float = clampf((absf(z) - 4.0) / 8.0, 0.0, 1.0)
	var p: float = lerpf(3.4, 1.7, fine)
	var a: float = u * PI * 0.5
	var flare: float = 1.03 + 0.12 * fine * (1.0 - u)
	return Vector3(side * maxf(half_beam(z) * flare * pow(maxf(cos(a), 0.0), 2.0 / p) - inset, 0.0), top - deep * pow(sin(a), 2.0 / p), z)


static func to_world(p: Vector3) -> Vector3:
	return SHIP * p


static func bell_rest() -> Vector3:
	return SHIP * Vector3(0, deck_y(BELL_Z) + BELL_H, BELL_Z)


static func net_grab() -> Vector3:
	return Vector3(0.35, deck_y(6.9) + 0.62, 6.9)


static func box_rest() -> Vector3:
	return Vector3(-0.3, deck_y(1.4) + 1.5, 1.45)


## The sand's height: a hollow scoured along her, a drift against the low side.
static func sand_y(x: float, z: float) -> float:
	var y: float = 0.22 * sin(x * 0.21 + 1.0) * cos(z * 0.17) + 0.1 * sin(x * 0.53 + z * 0.41)
	if absf(z) < 13.5:
		var out: float = absf(x) - half_beam(clampf(z, -11.9, 11.9))
		if out > -1.0:
			y += (0.5 if x > 0.0 else 0.3) * exp(-maxf(out, 0.0) * 1.1) * smoothstep(13.5, 9.0, absf(z))
			y -= 0.28 * exp(-pow(out - 2.4, 2.0) * 0.6)
	return y


## The height (world) of what lies right below a point: what the hook's plumb and the hook itself
## come down on. `bare`: ids that are gone already, so the open hatch lets the hook through.
static func top_at(x: float, z: float, gone: Array) -> float:
	var back: Transform3D = SHIP.affine_inverse()
	var y: float = 2.5
	var best: float = 0.0
	for i: int in 3:  # she lies tilted: find the ship's own point under this one
		var p: Vector3 = back * Vector3(x, y, z)
		best = _top_local(p.x, p.z, gone)
		if best < -50.0:
			return sand_y(x, z)
		y = (SHIP * Vector3(p.x, best, p.z)).y
	return maxf(y, sand_y(x, z))


static func _top_local(x: float, z: float, gone: Array) -> float:
	if absf(z) > 12.0 or absf(x) > half_beam(z) * 1.08:
		return -100.0
	var deck: float = deck_y(z)
	if absf(x) > half_beam(z) - 0.12:
		return deck + 0.66
	if HOUSE.grow(0.2).has_point(Vector2(x, z)):
		if gone.has("bell") and HATCH.has_point(Vector2(x, z)):
			if Vector2(x - box_rest().x, z - box_rest().z).length() < 0.5:
				return box_rest().y - 0.35
			return deck + 0.1
		return deck + HOUSE_H + 0.12
	if absf(x) < 1.1 and absf(z + 2.9) < 1.5:
		return deck + (3.1 if Vector2(x, z + 3.0).length() < 0.6 else 0.8)
	if absf(x) < 0.95 and absf(z + 7.0) < 1.1:
		return deck + 0.55
	if absf(x) < 0.75 and absf(z - 6.9) < 0.75:
		return deck + 0.5
	if absf(x) < 0.6 and absf(z - 8.9) < 0.4:
		return deck + 0.65
	return deck


# --- materials -------------------------------------------------------------------------------------

static func material(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


## One material for each kind of stuff; lost_dive.gd tells them all where the hook is.
static func palette() -> Dictionary:
	return {
		"paint": material(WOOD, {"kind": 0, "age": 0.62}),
		"deck": material(WOOD, {"kind": 1, "age": 0.8}),
		"hull": material(WOOD, {"kind": 2, "age": 0.8}),
		"brass": material(WOOD, {"kind": 3, "age": 0.55}),
		"iron": material(WOOD, {"kind": 4, "age": 0.8}),
		"wood": material(WOOD, {"kind": 5, "age": 0.8}),
		"sand": material(SAND, {}),
		"net": material(NET, {"grab_rest": SHIP * net_grab(), "grab_now": SHIP * net_grab()}),
	}


static func _place(root: Node3D, b: KitMesh.Builder, mats: Dictionary, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	for k: int in mi.mesh.get_surface_count():
		mi.set_surface_override_material(k, mats[(mi.mesh as ArrayMesh).surface_get_name(k)])
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func _ship(root: Node3D) -> Node3D:
	var n := Node3D.new()
	n.transform = SHIP
	root.add_child(n)
	return n


## A grid of points as KitMesh arrays. at(i, j) -> [point, uv, shade]; flip turns it over.
static func _sheet(ni: int, nj: int, at: Callable, flip: bool = false) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j: int in nj:
		for i: int in ni:
			var p: Array = at.call(i, j)
			v.append(p[0])
			uv.append(p[1])
			c.append(Color(0.0, float(p[2]), 0.5))
			if i < ni - 1 and j < nj - 1:
				var a: int = j * ni + i
				idx.append_array([a, a + ni, a + 1, a + 1, a + ni, a + ni + 1] if flip else [a, a + 1, a + ni, a + 1, a + ni + 1, a + ni])
	n.resize(v.size())
	for k: int in range(0, idx.size(), 3):
		var nr: Vector3 = (v[idx[k + 2]] - v[idx[k]]).cross(v[idx[k + 1]] - v[idx[k]])
		for e: int in 3:
			n[idx[k + e]] += nr
	for k: int in n.size():
		n[k] = n[k].normalized() if n[k].length_squared() > 1e-12 else Vector3.UP
	return [v, n, c, uv, idx]


## A board bent along a line of points (cap rails, strakes): `wide` across, `high` up.
static func _bent(b: KitMesh.Builder, key: String, line: PackedVector3Array, wide: float, high: float) -> void:
	var last: int = line.size() - 1
	b.add(key, _sheet(5, line.size(), func(i: int, j: int) -> Array:
		var along: Vector3 = (line[mini(j + 1, last)] - line[maxi(j - 1, 0)]).normalized()
		var side: Vector3 = along.cross(Vector3.UP).normalized() * wide * 0.5
		var up: Vector3 = Vector3.UP * high * 0.5
		var corner: Vector3 = [-side - up, -side + up, side + up, side - up, -side - up][i]
		return [line[j] + corner, Vector2(i * 0.1, j * 0.3), 1.0], true))


static func _zs(from: float, to: float, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k: int in n + 1:
		out.append(lerpf(from, to, float(k) / n))
	return out


# --- the ship --------------------------------------------------------------------------------------

static func hull(root: Node3D, mats: Dictionary) -> void:
	var b := KitMesh.Builder.new(7101)
	for side: float in [-1.0, 1.0]:
		b.add("hull", _sheet(15, 53, func(i: int, j: int) -> Array:
			var t: float = float(j) / 52.0
			var z: float = -11.98 + 23.96 * (0.5 - 0.5 * cos(PI * t))  # closer together at the ends
			var u: float = pow(float(i) / 14.0, 1.15)
			var p: Vector3 = hull_point(z, u, side)
			return [p, Vector2(z, deck_y(z) + 0.62 - p.y), 1.0], side < 0.0))
		# Inside of the bulwark.
		b.add(WHITE, _sheet(2, 53, func(i: int, j: int) -> Array:
			var z: float = -11.9 + 23.7 * (0.5 - 0.5 * cos(PI * float(j) / 52.0))
			var p: Vector3 = hull_point(z, 0.0, side, 0.11)
			return [Vector3(p.x, p.y - 0.66 * i, z), Vector2(z, i * 0.6), 1.0 - 0.45 * i], side > 0.0))
	# The rail's cap runs all around her; the strakes only along the sides.
	var cap := PackedVector3Array()
	for k: int in 105:
		var t: float = float(k) / 104.0
		var side: float = 1.0 if t < 0.5 else -1.0
		var w: float = 1.0 - absf(t - 0.5) * 2.0  # 0 at the bow, 1 at the stern
		var z: float = 11.9 - 23.86 * (0.5 - 0.5 * cos(PI * w))
		cap.append(hull_point(z, 0.0, side, 0.05) + Vector3(0, 0.03, 0))
	_bent(b, VARNISH, cap, 0.26, 0.09)
	for side: float in [-1.0, 1.0]:
		var wale := PackedVector3Array()
		var band := PackedVector3Array()
		for z: float in _zs(-11.6, 11.6, 40):
			wale.append(_on_side(z, 0.72, side) + Vector3(side * 0.04, 0, 0))
			band.append(_on_side(z, 1.36, side) + Vector3(side * 0.012, 0, 0))
		_bent(b, GREEN, wale, 0.14, 0.17)
		_bent(b, YELLOW, band, 0.05, 0.07)
	# Stem and stern posts.
	b.box("wood", Vector3(0.16, 3.0, 0.3), KitMesh.xf(Vector3(0, 2.35, 11.98), Vector3(6, 0, 0)), 0.04)
	b.box("wood", Vector3(0.2, 2.6, 0.24), KitMesh.xf(Vector3(0, 1.8, -11.98)), 0.03)
	# The deck, a little cambered.
	b.add("deck", _sheet(9, 47, func(i: int, j: int) -> Array:
		var z: float = -11.8 + 23.5 * float(j) / 46.0
		var x: float = (float(i) / 4.0 - 1.0)
		var w: float = half_beam(z) * 1.0
		return [Vector3(x * w, deck_y(z) + 0.05 * (1.0 - x * x), z), Vector2(x * w, z), 0.55 if absf(x) > 0.9 else 1.0]))
	_place(_ship(root), b, mats)


## The point of her side `down` metres under the rail.
static func _on_side(z: float, down: float, side: float) -> Vector3:
	var lo: float = 0.0
	var hi: float = 1.0
	var top: float = deck_y(z) + 0.62
	for k: int in 12:
		var mid: float = (lo + hi) * 0.5
		if top - hull_point(z, mid, side).y < down:
			lo = mid
		else:
			hi = mid
	return hull_point(z, (lo + hi) * 0.5, side)


## Her name on both bows and over the wheelhouse windows, each letter a cut board of its own.
static func names(root: Node3D, mats: Dictionary) -> void:
	var ship: Node3D = _ship(root)
	var ink := material(WOOD, {"kind": 0, "age": 0.5, "use_tint": true, "tint": Color("#17382b")})
	mats["name"] = ink
	var face: Font = UITheme.face("bold")
	var letters: Dictionary = {}
	for ch: String in "MARIGOLD":
		if letters.has(ch):
			continue
		var tm := TextMesh.new()
		tm.text = ch
		tm.font = face
		tm.font_size = 40
		tm.pixel_size = 0.0125
		tm.depth = 0.05
		tm.curve_step = 3.0
		tm.material = ink
		letters[ch] = tm
	for side: float in [-1.0, 1.0]:
		var walk: float = 9.75
		for k: int in 8:
			var ch: String = "MARIGOLD"[k if side > 0.0 else 7 - k]
			var w: float = (letters[ch] as TextMesh).get_aabb().size.x + 0.09
			var z: float = walk - w * 0.5
			walk -= w * 0.93
			var at: Vector3 = _on_side(z, 0.36, side)
			var ahead: Vector3 = (_on_side(z + 0.15, 0.36, side) - _on_side(z - 0.15, 0.36, side)).normalized()
			var down: Vector3 = (_on_side(z, 0.5, side) - _on_side(z, 0.22, side)).normalized()
			var out: Vector3 = ahead.cross(down).normalized() * side
			if out.x * side < 0.0:
				out = -out
			var mi := MeshInstance3D.new()
			mi.mesh = letters[ch]
			mi.transform = Transform3D(Basis((-down).cross(out).normalized(), -down, out), at + out * 0.02)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ship.add_child(mi)


static func house(root: Node3D, mats: Dictionary) -> void:
	var b := KitMesh.Builder.new(7102)
	var y: float = deck_y(HOUSE.get_center().y) - 0.05
	var c := Vector3(HOUSE.get_center().x, y, HOUSE.get_center().y)
	var hx: float = HOUSE.size.x * 0.5
	var hz: float = HOUSE.size.y * 0.5
	b.box("deck", Vector3(HOUSE.size.x, 0.06, HOUSE.size.y), KitMesh.xf(c + Vector3(0, 0.1, 0)), 0.0)
	b.box(GREEN, Vector3(HOUSE.size.x + 0.12, 0.16, HOUSE.size.y + 0.12), KitMesh.xf(c + Vector3(0, 0.08, 0)), 0.03)
	for s: float in [-1.0, 1.0]:
		# Low walls, a head beam, corner posts, window frames in varnish.
		b.box(WHITE, Vector3(0.09, 1.0, HOUSE.size.y), KitMesh.xf(c + Vector3(s * hx, 0.5, 0)), 0.015)
		b.box(WHITE, Vector3(0.09, 0.32, HOUSE.size.y), KitMesh.xf(c + Vector3(s * hx, HOUSE_H - 0.16, 0)), 0.015)
		b.box(VARNISH, Vector3(0.17, 0.06, HOUSE.size.y + 0.08), KitMesh.xf(c + Vector3(s * hx, 1.03, 0)), 0.015)
		b.box(VARNISH, Vector3(0.12, 0.06, HOUSE.size.y), KitMesh.xf(c + Vector3(s * hx, HOUSE_H - 0.35, 0)), 0.01)
		for z: float in [-hz, -0.08, hz]:
			b.box(WHITE, Vector3(0.13, HOUSE_H, 0.13), KitMesh.xf(c + Vector3(s * hx, HOUSE_H * 0.5, z)), 0.02)
	b.box(WHITE, Vector3(HOUSE.size.x, 1.0, 0.09), KitMesh.xf(c + Vector3(0, 0.5, hz)), 0.015)
	b.box(WHITE, Vector3(HOUSE.size.x, 0.34, 0.09), KitMesh.xf(c + Vector3(0, HOUSE_H - 0.17, hz)), 0.015)
	b.box(VARNISH, Vector3(HOUSE.size.x + 0.1, 0.06, 0.18), KitMesh.xf(c + Vector3(0, 1.03, hz)), 0.015)
	b.box(VARNISH, Vector3(HOUSE.size.x, 0.06, 0.12), KitMesh.xf(c + Vector3(0, HOUSE_H - 0.36, hz)), 0.01)
	for x: float in [-0.5, 0.5]:
		b.box(WHITE, Vector3(0.1, HOUSE_H, 0.12), KitMesh.xf(c + Vector3(x, HOUSE_H * 0.5, hz)), 0.02)
	# Aft wall with the doorway; the door hangs open.
	for x: float in [-0.93, 0.93]:
		b.box(WHITE, Vector3(1.0, HOUSE_H, 0.09), KitMesh.xf(c + Vector3(x, HOUSE_H * 0.5, -hz)), 0.015)
	b.box(VARNISH, Vector3(0.82, 1.9, 0.06), KitMesh.xf(c + Vector3(0.72, 1.05, -hz - 0.36), Vector3(0, 68, 0)), 0.02)
	# The roof around its hatch.
	var ry: float = HOUSE_H + 0.05
	var r: Rect2 = HOUSE.grow(0.24)
	var strips: Array[Rect2] = [
		Rect2(r.position, Vector2(HATCH.position.x - r.position.x, r.size.y)),
		Rect2(Vector2(HATCH.end.x, r.position.y), Vector2(r.end.x - HATCH.end.x, r.size.y)),
		Rect2(Vector2(HATCH.position.x, r.position.y), Vector2(HATCH.size.x, HATCH.position.y - r.position.y)),
		Rect2(Vector2(HATCH.position.x, HATCH.end.y), Vector2(HATCH.size.x, r.end.y - HATCH.end.y))]
	for s: Rect2 in strips:
		var m: Vector2 = s.get_center()
		b.box(CANVAS, Vector3(s.size.x, 0.1, s.size.y), KitMesh.xf(Vector3(m.x, y + ry, m.y)), 0.0)
	var rc := Vector3(r.get_center().x, y + ry, r.get_center().y)
	for s: float in [-1.0, 1.0]:
		b.box(GREEN, Vector3(0.08, 0.17, r.size.y + 0.08), KitMesh.xf(rc + Vector3(s * r.size.x * 0.5, 0, 0)), 0.02)
		b.box(GREEN, Vector3(r.size.x + 0.08, 0.17, 0.08), KitMesh.xf(rc + Vector3(0, 0, s * r.size.y * 0.5)), 0.02)
		b.box(VARNISH, Vector3(0.09, 0.2, HATCH.size.y + 0.1), KitMesh.xf(Vector3(HATCH.get_center().x + s * (HATCH.size.x * 0.5 + 0.03), y + ry + 0.12, HATCH.get_center().y)), 0.02)
		b.box(VARNISH, Vector3(HATCH.size.x + 0.15, 0.2, 0.09), KitMesh.xf(Vector3(HATCH.get_center().x, y + ry + 0.12, HATCH.get_center().y + s * (HATCH.size.y * 0.5 + 0.03))), 0.02)
	# Side lamps on their boards, a horn, the short mast with the lamp three people saw.
	for s: float in [-1.0, 1.0]:
		b.box(BLACK, Vector3(0.05, 0.34, 0.62), KitMesh.xf(rc + Vector3(s * (r.size.x * 0.5 - 0.2), 0.24, 0.9)), 0.015)
		b.cyl("brass", 0.1, 0.24, KitMesh.xf(rc + Vector3(s * (r.size.x * 0.5 - 0.06), 0.1, 0.9)), 0.03, 12)
	var foot: Vector3 = rc + Vector3(1.15, 0.05, -1.15)
	b.rod(WHITE, foot, foot + Vector3(0.1, 2.3, -0.22), 0.06, 10)
	b.cyl("brass", 0.15, 0.32, KitMesh.xf(foot + Vector3(0.1, 2.28, -0.22), Vector3(-6, 0, 0)), 0.05, 14)
	b.cyl("brass", 0.2, 0.05, KitMesh.xf(foot + Vector3(0.11, 2.6, -0.25), Vector3(-6, 0, 0)), 0.02, 14)
	# Inside: the wheel, the chart table with a shelf for the box.
	var hub: Vector3 = c + Vector3(0.62, 1.12, 0.78)
	b.box("wood", Vector3(0.2, 1.1, 0.2), KitMesh.xf(hub + Vector3(0, -0.5, 0.16)), 0.03)
	var ring := PackedVector3Array()
	for k: int in 21:
		ring.append(hub + Vector3(cos(TAU * k / 20.0), sin(TAU * k / 20.0), 0) * 0.42)
	b.tube(VARNISH, ring, 0.035, 7)
	for k: int in 8:
		b.rod(VARNISH, hub, hub + Vector3(cos(TAU * k / 8.0), sin(TAU * k / 8.0), 0) * 0.56, 0.022, 6)
	b.cyl("brass", 0.08, 0.1, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), hub + Vector3(0, 0, 0.04)), 0.02, 12)
	var shelf: Vector3 = box_rest()
	b.box(VARNISH, Vector3(1.35, 0.07, 0.95), KitMesh.xf(Vector3(shelf.x - 0.1, shelf.y - 0.4, shelf.z - 0.05)), 0.015)
	for x: float in [-0.6, 0.55]:
		b.box("wood", Vector3(0.09, 1.0, 0.8), KitMesh.xf(Vector3(shelf.x - 0.1 + x, shelf.y - 0.92, shelf.z - 0.05)), 0.01)
	_place(_ship(root), b, mats)
	# Her name again, small, over the windows.
	var sign_ := MeshInstance3D.new()
	var tm := TextMesh.new()
	tm.text = "MARIGOLD"
	tm.font = UITheme.face("bold")
	tm.font_size = 24
	tm.pixel_size = 0.011
	tm.depth = 0.03
	tm.curve_step = 3.0
	tm.material = mats["name"]
	sign_.mesh = tm
	sign_.transform = SHIP * KitMesh.xf(c + Vector3(0, HOUSE_H - 0.18, hz + 0.055))
	sign_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sign_)


## The hatch's lid; it turns about its aft edge (node's origin).
static func hatch(root: Node3D, mats: Dictionary) -> Node3D:
	var pivot := Node3D.new()
	var b := KitMesh.Builder.new(7103)
	var w: Vector2 = HATCH.size + Vector2(0.2, 0.16)
	for k: int in 5:
		b.box(GREEN, Vector3(w.x / 5.0 - 0.012, 0.07, w.y), KitMesh.xf(Vector3((k - 2) * w.x / 5.0, 0, w.y * 0.5)), 0.012)
	for z: float in [0.24, w.y - 0.24]:
		b.box(VARNISH, Vector3(w.x - 0.1, 0.05, 0.14), KitMesh.xf(Vector3(0, 0.055, z)), 0.012)
	b.tube("brass", PackedVector3Array([Vector3(-0.13, 0.08, w.y - 0.1), Vector3(-0.1, 0.2, w.y - 0.08), Vector3(0.1, 0.2, w.y - 0.08), Vector3(0.13, 0.08, w.y - 0.1)]), 0.022, 6)
	_place(pivot, b, mats)
	pivot.transform = SHIP * Transform3D(Basis(), hatch_hinge())
	root.add_child(pivot)
	return pivot


static func hatch_hinge() -> Vector3:
	return Vector3(HATCH.get_center().x, deck_y(HOUSE.get_center().y) + HOUSE_H + 0.27, HATCH.position.y - 0.08)


## Funnel, casing, skylight, windlass, bitts, rails, empty davits, and where the benches stood.
static func fittings(root: Node3D, mats: Dictionary) -> void:
	var b := KitMesh.Builder.new(7104)
	var y: float = deck_y(-2.9)
	b.box(WHITE, Vector3(2.2, 0.8, 3.0), KitMesh.xf(Vector3(0, y + 0.4, -2.9)), 0.05)
	b.box(GREEN, Vector3(2.34, 0.08, 3.14), KitMesh.xf(Vector3(0, y + 0.82, -2.9)), 0.03)
	var rake := Basis(Vector3.RIGHT, -0.12)
	var fy := Vector3(0, y + 0.85, -2.85)
	b.cyl(YELLOW, 0.58, 2.4, Transform3D(rake, fy), 0.02, 28)
	b.cyl(GREEN, 0.595, 0.34, Transform3D(rake, fy + rake.y * 1.55), 0.01, 28)
	b.cyl(BLACK, 0.6, 0.34, Transform3D(rake, fy + rake.y * 2.08), 0.02, 28)
	b.tube(BLACK, _ring(Transform3D(rake, fy + rake.y * 2.44), 0.57, 24), 0.05, 7)
	b.cyl("iron", 0.5, 0.02, Transform3D(rake, fy + rake.y * 2.4), 0.0, 24)
	b.cyl(YELLOW, 0.63, 0.1, Transform3D(rake, fy), 0.02, 28)
	b.rod("brass", fy + Vector3(0.1, 0.2, 0.62), fy + rake * Vector3(0.1, 2.0, 0.66), 0.05, 10)
	b.cyl("brass", 0.09, 0.22, Transform3D(rake, fy + rake * Vector3(0.1, 1.95, 0.66)), 0.02, 12)
	for s: float in [-1.0, 1.0]:  # two cowls beside it, looking forward
		var foot := Vector3(s * 0.78, y + 0.84, -1.75)
		b.cyl(WHITE, 0.15, 0.75, KitMesh.xf(foot), 0.02, 14)
		b.add(WHITE, KitMesh.lathe(PackedVector3Array([Vector3(0.14, 0, 0), Vector3(0.17, 0.16, 0), Vector3(0.27, 0.34, 0), Vector3(0.31, 0.38, 1), Vector3(0.28, 0.38, 0), Vector3(0.12, 0.12, 0), Vector3(0, 0.1, 0)]), 16),
			KitMesh.xf(foot + Vector3(0, 0.72, -0.05), Vector3(68, 0, 0)))
	# Skylight aft.
	y = deck_y(-7.0)
	b.box(VARNISH, Vector3(1.8, 0.34, 2.1), KitMesh.xf(Vector3(0, y + 0.17, -7.0)), 0.03)
	for s: float in [-1.0, 1.0]:
		b.box(WHITE, Vector3(1.0, 0.05, 2.1), KitMesh.xf(Vector3(s * 0.46, y + 0.47, -7.0), Vector3(0, 0, -s * 24.0)), 0.015)
		for k: int in 3:
			b.box(BLACK, Vector3(0.66, 0.02, 0.5), KitMesh.xf(Vector3(s * 0.47, y + 0.5, -7.66 + k * 0.66), Vector3(0, 0, -s * 24.0)), 0.0)
	# Foredeck: the hatch under the net, the windlass, bitts, the jack staff.
	y = deck_y(6.9)
	b.box(VARNISH, Vector3(1.5, 0.4, 1.5), KitMesh.xf(Vector3(0, y + 0.2, 6.9)), 0.03)
	for k: int in 4:
		b.box("wood", Vector3(0.36, 0.07, 1.56), KitMesh.xf(Vector3(-0.555 + k * 0.37, y + 0.44, 6.9)), 0.015)
	y = deck_y(8.9)
	b.cyl("wood", 0.2, 1.0, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.5, y + 0.42, 8.9)), 0.03, 14)
	for s: float in [-1.0, 1.0]:
		b.box(VARNISH, Vector3(0.14, 0.75, 0.42), KitMesh.xf(Vector3(s * 0.58, y + 0.36, 8.9)), 0.03)
		b.cyl("iron", 0.27, 0.07, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(s * 0.34, y + 0.42, 8.9)), 0.01, 14)
	for z: float in [9.9, -10.3]:
		for s: float in [-1.0, 1.0]:
			var x: float = s * 0.42
			b.cyl(BLACK, 0.1, 0.5, KitMesh.xf(Vector3(x, deck_y(z), z)), 0.03, 12)
			b.cyl(BLACK, 0.135, 0.07, KitMesh.xf(Vector3(x, deck_y(z) + 0.47, z)), 0.025, 12)
		b.rod(BLACK, Vector3(-0.62, deck_y(z) + 0.26, z), Vector3(0.62, deck_y(z) + 0.26, z), 0.05, 8)
	b.rod(WHITE, Vector3(0, deck_y(11.2), 11.2), Vector3(0, deck_y(11.2) + 1.9, 11.75), 0.05, 8)
	b.cyl(YELLOW, 0.085, 0.12, KitMesh.xf(Vector3(0, deck_y(11.2) + 1.88, 11.74)), 0.05, 10)
	# Her anchor, still at its place on the bow.
	var an := Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.0, deck_y(9.2) + 0.12, 9.1))
	b.rod("iron", an * Vector3(0, -0.6, 0), an * Vector3(0, 0.6, 0), 0.05, 8)
	b.rod("iron", an * Vector3(-0.4, 0.5, 0), an * Vector3(0.4, 0.5, 0), 0.04, 8)
	b.tube("iron", PackedVector3Array([an * Vector3(-0.42, -0.3, 0), an * Vector3(-0.3, -0.52, 0), an * Vector3(0, -0.62, 0), an * Vector3(0.3, -0.52, 0), an * Vector3(0.42, -0.3, 0)]), 0.055, 8)
	# Open rail over the bulwark along the passengers' deck.
	for s: float in [-1.0, 1.0]:
		for h: float in [0.35, 0.62]:
			var line := PackedVector3Array()
			for z: float in _zs(-10.8, 0.0, 22):
				line.append(hull_point(z, 0.0, s, 0.05) + Vector3(0, h, 0))
			if s > 0.0:  # one length is gone on the low side
				b.tube(WHITE, line.slice(0, 9), 0.032, 6)
				b.tube(WHITE, line.slice(12), 0.032, 6)
			else:
				b.tube(WHITE, line, 0.032, 6)
		for k: int in 12:
			if s > 0.0 and k in [4, 5]:
				continue
			var p: Vector3 = hull_point(-10.8 + k * 0.982, 0.0, s, 0.05)
			b.rod(WHITE, p, p + Vector3(0, 0.66, 0), 0.034, 6)
	# Both davits swung out and empty: the boat got away.
	for z: float in [-5.4, -2.9]:
		var p: Vector3 = hull_point(z, 0.0, -1.0, 0.12)
		b.tube(WHITE, PackedVector3Array([p + Vector3(0, -0.6, 0), p + Vector3(0, 1.4, 0), p + Vector3(-0.1, 1.9, 0), p + Vector3(-0.45, 2.2, 0), p + Vector3(-0.95, 2.22, 0)]), 0.06, 8, 0.12)
		b.rod("wood", p + Vector3(-0.95, 2.2, 0), p + Vector3(-0.98, 1.0, 0.05), 0.018, 5)
		b.box("wood", Vector3(0.1, 0.2, 0.14), KitMesh.xf(p + Vector3(-0.98, 0.9, 0.05)), 0.02)
	# Cleats where the benches were; two boards of one are left.
	for k: int in 4:
		var z: float = -4.9 - k * 1.05 if k < 1 else -8.5 - (k - 1) * 0.75
		for x: float in [-1.75, -1.3, 1.3, 1.75]:
			b.box("wood", Vector3(0.07, 0.05, 0.42), KitMesh.xf(Vector3(x * (1.0 if k < 1 else 0.86), deck_y(z) + 0.05, z)), 0.01)
	b.box("wood", Vector3(0.24, 0.05, 1.9), KitMesh.xf(Vector3(1.5, deck_y(-5.6) + 0.09, -5.5), Vector3(0, 21, 3)), 0.012)
	# A coil of rope that never moved.
	for k: int in 4:
		b.tube("wood", _ring(KitMesh.xf(Vector3(-1.55, deck_y(-0.6) + 0.07 + k * 0.075, -0.75)), 0.36 - k * 0.02, 18), 0.042, 6)
	_place(_ship(root), b, mats)


static func _ring(t: Transform3D, r: float, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in n + 1:
		out.append(t * Vector3(cos(TAU * k / n) * r, 0, sin(TAU * k / n) * r))
	return out


## The small gallows the bell hangs from.
static func gallows(root: Node3D, mats: Dictionary) -> void:
	var b := KitMesh.Builder.new(7105)
	var y: float = deck_y(BELL_Z)
	for s: float in [-1.0, 1.0]:
		b.box(VARNISH, Vector3(0.13, BELL_H + 0.34, 0.15), KitMesh.xf(Vector3(s * 0.62, y + (BELL_H + 0.34) * 0.5, BELL_Z)), 0.025)
		b.box(VARNISH, Vector3(0.12, 0.62, 0.1), KitMesh.xf(Vector3(s * 0.62, y + 0.26, BELL_Z - 0.26), Vector3(40, 0, 0)), 0.02)
	b.box(VARNISH, Vector3(1.62, 0.16, 0.19), KitMesh.xf(Vector3(0, y + BELL_H + 0.36, BELL_Z)), 0.035)
	b.box("brass", Vector3(0.2, 0.05, 0.22), KitMesh.xf(Vector3(0, y + BELL_H + 0.26, BELL_Z)), 0.012)
	_place(_ship(root), b, mats)


## The ship's bell; its origin is the eye at its crown, where the hook takes it.
static func bell(root: Node3D, mats: Dictionary) -> Node3D:
	var n := Node3D.new()
	var b := KitMesh.Builder.new(7106)
	var shell := PackedVector3Array([Vector3(0, -0.12, 0), Vector3(0.1, -0.125, 0), Vector3(0.19, -0.17, 0), Vector3(0.225, -0.26, 0), Vector3(0.235, -0.3, 1), Vector3(0.222, -0.31, 0),
		Vector3(0.24, -0.46, 0), Vector3(0.285, -0.6, 0), Vector3(0.36, -0.7, 0), Vector3(0.39, -0.735, 1), Vector3(0.385, -0.765, 0), Vector3(0.34, -0.75, 0), Vector3(0.25, -0.58, 0), Vector3(0.19, -0.3, 0), Vector3(0, -0.2, 0)])
	shell.reverse()
	b.add("brass", KitMesh.lathe(shell, 32))
	b.tube("brass", _ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.06, 0)), 0.075, 14), 0.024, 7)
	b.rod("iron", Vector3(0, -0.25, 0), Vector3(0.03, -0.76, 0), 0.02, 6)
	b.cyl("iron", 0.06, 0.1, KitMesh.xf(Vector3(0.03, -0.83, 0)), 0.03, 10)
	_place(n, b, mats)
	n.transform = SHIP * Transform3D(Basis(), SHIP.affine_inverse() * bell_rest())
	root.add_child(n)
	return n


## The purser's tin box; its origin is the handle on the lid.
static func tin(root: Node3D, mats: Dictionary) -> Node3D:
	var n := Node3D.new()
	var b := KitMesh.Builder.new(7107)
	b.box("paint:#a8352a", Vector3(0.66, 0.24, 0.44), KitMesh.xf(Vector3(0, -0.24, 0)), 0.03)
	b.box("paint:#b8402f", Vector3(0.69, 0.1, 0.47), KitMesh.xf(Vector3(0, -0.08, 0)), 0.035)
	b.box(BLACK, Vector3(0.7, 0.014, 0.48), KitMesh.xf(Vector3(0, -0.132, 0)), 0.0)
	for x: float in [-0.335, 0.335]:
		for z: float in [-0.225, 0.225]:
			b.box("brass", Vector3(0.07, 0.38, 0.07), KitMesh.xf(Vector3(x, -0.2, z)), 0.02)
	b.box("brass", Vector3(0.12, 0.13, 0.03), KitMesh.xf(Vector3(0, -0.15, 0.24)), 0.012)
	b.box("paint:#e9dfc2", Vector3(0.3, 0.012, 0.16), KitMesh.xf(Vector3(0, -0.026, 0.12)), 0.0)
	b.tube("brass", PackedVector3Array([Vector3(-0.15, -0.03, 0), Vector3(-0.13, 0.05, 0), Vector3(-0.06, 0.08, 0), Vector3(0.06, 0.08, 0), Vector3(0.13, 0.05, 0), Vector3(0.15, -0.03, 0)]), 0.02, 7)
	_place(n, b, mats)
	n.transform = SHIP * KitMesh.xf(box_rest(), Vector3(0, 24, 0))
	root.add_child(n)
	return n


## The net, draped over what stands there: a cloth of points that sank onto the deck.
static func net(root: Node3D, mats: Dictionary) -> MeshInstance3D:
	const N: int = 46
	var lie := PackedFloat32Array()
	var flat: Array[Vector2] = []
	for j: int in N:
		for i: int in N:
			var u := Vector2(float(i) / (N - 1), float(j) / (N - 1)) * 2.0 - Vector2.ONE
			# A square cloth thrown down: rounded, one corner over the side.
			var round_: Vector2 = Vector2(u.x * sqrt(1.0 - u.y * u.y * 0.36), u.y * sqrt(1.0 - u.x * u.x * 0.36))
			var a: float = u.angle()
			round_ *= 1.0 + 0.07 * sin(a * 3.0 + 0.8) + 0.05 * sin(a * 7.0)
			var p: Vector2 = NET_AREA.get_center() + round_ * NET_AREA.size * 0.5 + Vector2(0.25 * sin(u.y * 3.0), 0.2 * sin(u.x * 4.0))
			flat.append(p)
			var y: float = _top_local(p.x, p.y, [])
			if absf(p.x) < 0.85 and absf(p.y - BELL_Z) < 0.2:
				y = deck_y(BELL_Z) + BELL_H + 0.5
			if y < -50.0:
				y = deck_y(clampf(p.y, -12, 12)) + 0.6 - (absf(p.x) - half_beam(p.y)) * 2.4
			lie.append(y)
	var top: PackedFloat32Array = lie.duplicate()
	for pass_: int in 9:
		var was: PackedFloat32Array = lie.duplicate()
		for j: int in range(1, N - 1):
			for i: int in range(1, N - 1):
				var k: int = j * N + i
				lie[k] = maxf(top[k], (was[k - 1] + was[k + 1] + was[k - N] + was[k + N]) * 0.25 - 0.012)
	var at := func(i: int, j: int) -> Vector3:
		var k: int = j * N + i
		return SHIP * Vector3(flat[k].x, lie[k] + 0.05 + 0.03 * sin(i * 1.9) * cos(j * 1.3), flat[k].y)
	var b := KitMesh.Builder.new(7108)
	b.add("net", _sheet(N, N, func(i: int, j: int) -> Array:
		return [at.call(i, j), Vector2(i, j) * 0.15, 1.0], true))
	# Its head rope with corks and lead, and weed that settled in it. Red in COLOR = solid.
	var edge := PackedVector3Array()
	for k: int in N - 1:
		edge.append(at.call(k, 0))
	for k: int in N - 1:
		edge.append(at.call(N - 1, k))
	for k: int in N - 1:
		edge.append(at.call(N - 1 - k, N - 1))
	for k: int in N:
		edge.append(at.call(0, N - 1 - k))
	_solid(b, "paint:#8d7a52", KitMesh.sweep(edge, 0.035, 5), Transform3D.IDENTITY)
	for k: int in range(2, edge.size() - 2, 5):
		var along: Vector3 = (edge[k + 1] - edge[k - 1]).normalized()
		var cork: Transform3D = KitMesh.look_y(edge[k] - along * 0.1 + Vector3(0, 0.05, 0), along)
		_solid(b, "paint:#b8683a" if k % 3 else "paint:#c9b184", KitMesh.bevel_cylinder(0.1, 0.2, 0.05, 10), cork)
	var mi: MeshInstance3D = _place(root, b, {"net": mats["net"], "paint": mats["net"]})
	mi.custom_aabb = AABB(Vector3(-8, -2, -2), Vector3(16, 26, 20))  # it is lifted in its shader
	return mi


static func _solid(b: KitMesh.Builder, key: String, prim: Array, t: Transform3D) -> void:
	var p: Array = prim.duplicate()
	var c: PackedColorArray = (prim[2] as PackedColorArray).duplicate()
	for k: int in c.size():
		c[k].r = 1.0
	p[2] = c
	b.add(key, p, t)


# --- around her ------------------------------------------------------------------------------------

static func ground(root: Node3D, mats: Dictionary) -> void:
	const N: int = 84
	var b := KitMesh.Builder.new(7110)
	b.add("sand", _sheet(N, N, func(i: int, j: int) -> Array:
		var u := Vector2(i, j) / (N - 1.0) * 2.0 - Vector2.ONE
		var x: float = 34.0 * u.x * (0.42 + 0.58 * absf(u.x))
		var z: float = 38.0 * u.y * (0.42 + 0.58 * absf(u.y))
		var out: float = absf(x) - half_beam(clampf(z, -11.9, 11.9)) if absf(z) < 12.5 else 3.0
		return [Vector3(x, sand_y(x, z), z), Vector2(x, z), lerpf(0.35, 1.0, smoothstep(-0.2, 1.3, out))]))
	_place(root, b, mats, false)
	# Beyond the sand only water: the same shader, so far off that it is all veil.
	var far_ := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 46.0
	dome.height = 92.0
	dome.radial_segments = 32
	dome.rings = 16
	dome.flip_faces = true
	dome.material = mats["sand"]
	far_.mesh = dome
	far_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(far_)
	# Stones, and what she lost on her way down: a plank or two and a lifebuoy.
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var s := KitMesh.Builder.new(7111)
	for k: int in 34:
		var a: float = r.randf() * TAU
		var d: float = r.randf_range(5.0, 19.0)
		var p := Vector3(cos(a) * d, 0, sin(a) * d * 1.3)
		if absf(p.x) < 4.2 and absf(p.z) < 13.0:
			p.x = signf(p.x) * r.randf_range(4.4, 8.0)
		var big: float = r.randf_range(0.5, 1.7) if k < 11 else r.randf_range(0.15, 0.4)
		p.y = sand_y(p.x, p.z) - big * 0.12
		s.add("stone", KitMesh.pebble(k % 3), Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(big, big * r.randf_range(0.6, 1.0), big) * _pebble_scale()), p))
	for spec: Array in [[Vector3(5.2, 0, 1.2), 34.0, 2.6], [Vector3(6.1, 0, 0.1), 71.0, 1.5], [Vector3(4.7, 0, 8.6), -20.0, 1.9]]:
		var p: Vector3 = spec[0]
		s.box("wood", Vector3(0.24, 0.06, float(spec[2])), KitMesh.xf(Vector3(p.x, sand_y(p.x, p.z) + 0.05, p.z), Vector3(4, float(spec[1]), 5)), 0.015)
	var buoy := KitMesh.xf(Vector3(6.3, sand_y(6.3, 4.6) + 0.12, 4.6), Vector3(14, 0, -9))
	s.tube(WHITE, _ring(buoy, 0.42, 26), 0.115, 10)
	for k: int in 4:
		var turn: Transform3D = buoy * Transform3D(Basis(Vector3.UP, TAU * k / 4.0), Vector3.ZERO)
		s.cyl("paint:#b5402c", 0.128, 0.2, turn * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.42, 0, -0.1)), 0.02, 12)
	var all: Dictionary = mats.duplicate()
	all["stone"] = material(WOOD, {"kind": 0, "age": 0.5, "use_tint": true, "tint": Color("#5c5d55")})
	mats["stone"] = all["stone"]
	_place(root, s, all)


static func _pebble_scale() -> float:
	var box := AABB()
	for v: Vector3 in KitMesh.pebble(0)[0]:
		box = box.expand(v)
	return 1.0 / maxf(box.get_longest_axis_size(), 0.01)


static func _many(root: Node3D, mesh: Mesh, at: Array[Transform3D], mat: ShaderMaterial, seed_: int, shadow: bool) -> MultiMeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for k: int in at.size():
		mm.set_instance_transform(k, at[k])
		mm.set_instance_custom_data(k, Color(r.randf(), r.randf(), r.randf(), 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-40, -3, -40), Vector3(80, 20, 80))
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## A tapering leaf: from `root` it rises and leans over by `lean`.
static func _leaf(st: SurfaceTool, root: Vector3, rise: float, lean: Vector3, wide: float, turn: float, segs: int) -> void:
	var side := Vector3(cos(turn), 0, sin(turn)) * wide * 0.5
	for k: int in segs:
		for e: Array in [[k, 0], [k + 1, 0], [k, 1], [k, 1], [k + 1, 0], [k + 1, 1]]:
			var t: float = float(e[0]) / segs
			var w: float = sin(clampf(t * 0.86 + 0.14, 0.0, 1.0) * PI) * 0.9 + 0.1
			if segs > 8:  # broad leaves are crimped along their edges
				w = pow(w, 0.45) * (1.0 + (0.22 if int(e[0]) % 2 == 0 else -0.12))
			st.set_uv(Vector2(float(e[1]), t))
			st.set_normal((side.cross(Vector3.UP) + Vector3.UP * 0.7).normalized())
			st.add_vertex(root + Vector3(0, rise * t, 0) + lean * t * t + side * w * (float(e[1]) * 2.0 - 1.0))


static func _grass(blades: int, h: float, spread: float, wide: float, seed_: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in blades:
		var a: float = r.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		_leaf(st, out * spread * sqrt(r.randf()), h * r.randf_range(0.55, 1.0), out * h * r.randf_range(0.15, 0.45), wide * r.randf_range(0.7, 1.2), r.randf() * TAU, 4)
	return st.commit()


static func _kelp() -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 7:  # long straps from one holdfast, their ends streaming
		var a: float = k * 2.4
		var out := Vector3(cos(a), 0, sin(a))
		_leaf(st, out * 0.08, r.randf_range(2.6, 4.6), out * r.randf_range(0.5, 1.5) + Vector3(0.7, -0.3, 0.3), r.randf_range(0.2, 0.34), a + PI * 0.5 + r.randf_range(-0.5, 0.5), 11)
	return st.commit()


static func plants(root: Node3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 91
	var at: Array[Transform3D] = []
	# Kelp stands in a few groves behind and beside her, never before the glass.
	for g: Array in [[Vector2(-7.0, 4.5), 11, 2.2], [Vector2(-8.5, -4.0), 14, 2.8], [Vector2(4.6, -11.5), 9, 1.9], [Vector2(-5.0, 12.5), 8, 1.8], [Vector2(-13.0, 1.0), 12, 3.4], [Vector2(8.8, -4.6), 5, 1.2]]:
		for k: int in int(g[1]):
			var p: Vector2 = (g[0] as Vector2) + Vector2.from_angle(r.randf() * TAU) * float(g[2]) * sqrt(r.randf())
			at.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.55, 1.05)), Vector3(p.x, sand_y(p.x, p.y) - 0.05, p.y)))
	_many(root, _kelp(), at, material(LIFE, {"sway": 0.75, "tall": 4.4, "low_col": Color("#33290f"), "high_col": Color("#94752a")}), 1, true)
	# Sea grass on the sand, thicker near the hull.
	at = []
	for k: int in 150:
		var a: float = r.randf() * TAU
		var grove: Vector2 = [Vector2(6.5, 8.5), Vector2(8.0, -1.5), Vector2(-6.0, 0.5), Vector2(3.0, 14.5), Vector2(-5.5, -8.0)][k % 5]
		var p: Vector2 = grove + Vector2.from_angle(a) * 3.0 * pow(r.randf(), 0.7)
		var beam: float = half_beam(clampf(p.y, -11.9, 11.9)) + 0.45 if absf(p.y) < 12.6 else 0.0
		if absf(p.x) < beam:
			p.x = (signf(p.x) if p.x != 0.0 else 1.0) * (beam + r.randf() * 0.5)
		at.append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * r.randf_range(0.55, 1.15)), Vector3(p.x, sand_y(p.x, p.y) - 0.03, p.y)))
	_many(root, _grass(11, 0.85, 0.26, 0.05, 3), at, material(LIFE, {"sway": 0.2, "tall": 0.85, "low_col": Color("#1c3317"), "high_col": Color("#6f9440")}), 2, false)
	# Weed on her rails and in the corners of her deck.
	at = []
	for k: int in 120:
		var s: float = -1.0 if k % 2 == 0 else 1.0
		var z: float = lerpf(-11.0, 11.0, r.randf())
		z += 0.6 * sin(z * 2.2)
		var p: Vector3 = hull_point(z, 0.0, s, 0.04) + Vector3(0, 0.05, 0)
		if k % 4 == 0:
			p = Vector3(s * (half_beam(z) - 0.2), deck_y(z), z)
		elif k % 5 == 0:
			p = _on_side(z, 0.78, s) + Vector3(s * 0.06, 0, 0)
		at.append(SHIP * Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.45, 1.1)), p))
	for k: int in 14:
		var z: float = r.randf_range(-4.2, 3.2)
		at.append(SHIP * Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.4, 0.75)), Vector3(r.randf_range(-1.6, 1.6), deck_y(z) + (HOUSE_H + 0.1 if z > 0.4 else 0.86), z if z > 2.7 or z < -1.5 else 2.85)))
	_many(root, _grass(9, 0.42, 0.13, 0.06, 4), at, material(LIFE, {"sway": 0.13, "tall": 0.42, "low_col": Color("#23290f"), "high_col": Color("#75772e")}), 3, false)


static func _fish_mesh() -> ArrayMesh:
	# Rings along the body, +Z the nose; then tail and back fins. One metre long.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = [[0.5, 0.0, 0.0], [0.42, 0.035, 0.06], [0.22, 0.062, 0.13], [0.0, 0.06, 0.145], [-0.22, 0.035, 0.09], [-0.36, 0.014, 0.035]]
	var point := func(i: int, k: int) -> Vector3:
		var a: float = TAU * k / 8.0
		return Vector3(cos(a) * float(rings[i][1]), sin(a) * float(rings[i][2]), float(rings[i][0]))
	for i: int in rings.size() - 1:
		for k: int in 8:
			for e: Array in [[i, k], [i, k + 1], [i + 1, k], [i, k + 1], [i + 1, k + 1], [i + 1, k]]:
				var p: Vector3 = point.call(e[0], e[1])
				st.set_normal(Vector3(p.x * 4.0, p.y, 0.02).normalized())
				st.set_uv(Vector2(0, 0))
				st.add_vertex(p)
	for tri: Array in [[Vector3(0, 0.01, -0.33), Vector3(0, 0.15, -0.54), Vector3(0, 0.0, -0.45)], [Vector3(0, -0.01, -0.33), Vector3(0, -0.15, -0.54), Vector3(0, 0.0, -0.45)],
			[Vector3(0, 0.13, 0.12), Vector3(0, 0.23, -0.1), Vector3(0, 0.1, -0.2)], [Vector3(0, -0.12, 0.0), Vector3(0, -0.19, -0.14), Vector3(0, -0.08, -0.2)]]:
		for p: Vector3 in tri:
			st.set_normal(Vector3(0.8, 0.6, 0))
			st.set_uv(Vector2(0, 1))
			st.add_vertex(p)
	return st.commit()


## Two companies of fish: [node, how many]. swim() moves them.
static func fishes(root: Node3D) -> Array[MultiMeshInstance3D]:
	var mesh: ArrayMesh = _fish_mesh()
	var out: Array[MultiMeshInstance3D] = []
	for spec: Array in [[26, Color("#1d3b48"), Color("#d6e2dc")], [5, Color("#6b4a22"), Color("#e6b35a")]]:
		var at: Array[Transform3D] = []
		at.resize(int(spec[0]))
		at.fill(Transform3D.IDENTITY)
		out.append(_many(root, mesh, at, material(LIFE, {"fish": true, "low_col": spec[1], "high_col": spec[2]}), 10 + out.size(), true))
	swim(out, 0.0)
	return out


## Where every fish is at `t` seconds: a loose school on a wide round, a few larger ones close to her.
static func swim(schools: Array[MultiMeshInstance3D], t: float) -> void:
	for s: int in schools.size():
		var mm: MultiMesh = schools[s].multimesh
		for k: int in mm.instance_count:
			var h: float = fposmod(k * 0.618034, 1.0)
			var g: float = fposmod(k * 0.381966 + 0.2, 1.0)
			var where := func(time: float) -> Vector3:
				if s == 0:
					var a: float = time * 0.085 - 0.3 + (h - 0.5) * 0.62
					var rr: float = 1.0 + (g - 0.5) * 0.34
					return Vector3(cos(a) * 7.0 * rr + 0.6, 3.4 + sin(a * 2.0 + 0.4) * 0.8 + (fposmod(k * 0.27, 1.0) - 0.5) * 1.7 + 0.12 * sin(time * 0.7 + k), sin(a) * 10.0 * rr + 1.0)
				var b: float = -time * (0.05 + 0.014 * g) + k * 1.32
				return Vector3(cos(b) * (4.6 + g * 1.8), 1.5 + h * 1.3 + 0.15 * sin(time * 0.5 + k), sin(b) * (8.0 + h * 4.0) + 1.0)
			var p: Vector3 = where.call(t)
			var ahead: Vector3 = (where.call(t + 0.4) as Vector3) - p
			var size: float = lerpf(0.45, 0.68, g) if s == 0 else lerpf(0.6, 0.85, h)
			mm.set_instance_transform(k, Transform3D(Basis.looking_at(-ahead.normalized(), Vector3.UP).scaled_local(Vector3.ONE * size), p))


## Shafts of light, the sea's fine drift, and the mark for the next thing (returned).
static func light_and_drift(root: Node3D, sun: Vector3) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var at: Array[Transform3D] = []
	for k: int in 9:
		var foot := Vector3(-9.0 + k * 2.1 + r.randf_range(-0.8, 0.8), 0.6, r.randf_range(-9.0, 6.0) if k % 3 else r.randf_range(4.0, 9.0))
		var long: float = 13.0
		var side: Vector3 = sun.cross(Vector3.FORWARD).normalized() * r.randf_range(0.8, 2.3)
		at.append(Transform3D(Basis(side, sun * long, side.cross(sun).normalized()), foot + sun * long * 0.5))
	_many(root, quad, at, material(GLOW, {"kind": 0, "strength": 0.085, "tint": Color(0.62, 0.95, 0.88)}), 21, false)
	at = []
	for k: int in 260:
		at.append(Transform3D(Basis.from_scale(Vector3.ONE * r.randf_range(0.02, 0.055)), Vector3(r.randf_range(-9, 11), r.randf_range(0, 10), r.randf_range(-9, 14))))
	_many(root, quad, at, material(GLOW, {"kind": 1, "strength": 0.55, "tint": Color(0.75, 0.95, 0.9)}), 22, false)
	var mark := MeshInstance3D.new()
	mark.mesh = quad
	mark.scale = Vector3.ONE * 1.5
	mark.material_override = material(GLOW, {"kind": 2, "tint": Color(0.36, 0.9, 1.0)})
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.material_override.render_priority = 10  # over the net's strands
	mark.visible = false
	root.add_child(mark)
	return mark


## The hook with its lead: its origin is the inside of the bend, where things hang.
static func hook(root: Node3D, mats: Dictionary) -> Node3D:
	var n := Node3D.new()
	var b := KitMesh.Builder.new(7120)
	var bend := PackedVector3Array()
	bend.append(Vector3(0, 0.62, 0))
	bend.append(Vector3(0, 0.3, 0))
	for k: int in 10:
		var a: float = PI - deg_to_rad(222.0) * k / 9.0
		bend.append(Vector3(0.15 + cos(a) * 0.15, 0.11 - sin(PI - a) * 0.15 - 0.02, 0))
	b.tube("steel", bend, 0.036, 9)
	var tip: Vector3 = bend[-1]
	b.rod("steel", tip, tip + Vector3(-0.05, 0.09, 0), 0.026, 7)
	b.tube("steel", _ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.7, 0)), 0.075, 14), 0.024, 7)
	# The lead that takes it down.
	b.cyl("lead", 0.105, 0.3, KitMesh.xf(Vector3(0, 0.84, 0)), 0.045, 14)
	b.tube("steel", _ring(Transform3D(Basis(), Vector3(0, 1.17, 0)), 0.05, 12), 0.02, 6)
	var all: Dictionary = {
		"steel": material(WOOD, {"kind": 3, "age": 0.0}),
		"lead": material(WOOD, {"kind": 4, "age": 0.35}),
	}
	mats["steel"] = all["steel"]
	mats["lead"] = all["lead"]
	_place(n, b, all)
	root.add_child(n)
	return n


## A line of rope between two points; set line_a / line_b / line_sag on its material.
static func line(root: Node3D, radius: float, colour: Color) -> MeshInstance3D:
	var b := KitMesh.Builder.new(7121)
	b.add("line", _sheet(8, 33, func(i: int, j: int) -> Array:
		var a: float = TAU * i / 7.0
		return [Vector3(cos(a), j / 32.0, sin(a)), Vector2(i, j), 1.0]))
	var mi: MeshInstance3D = _place(root, b, {"line": material(WOOD, {"kind": 6, "use_tint": true, "tint": colour, "line_r": radius})})
	mi.material_override = mi.get_surface_override_material(0)
	mi.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 40, 40))
	return mi
