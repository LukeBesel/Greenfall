extends RefCounted
## The remains of Bellford's landing stages. The dimensions below are in
## metres along each post's own axis from the waterline. Everything joins
## the waterfront's existing surface, including the ironwork and paint.

const JOIST := 0.8
const TOP := 0.935
const FERRULES: Array[Color] = [
	Color(0.16, 0.25, 0.24), Color(0.12, 0.19, 0.2), Color(0.35, 0.2, 0.12),
	Color(0.52, 0.29, 0.11), Color(0.53, 0.49, 0.39)]


## The original post and water band used 35 triangles. Three continuous
## sections put a weathered ferrule at the top for the same cost.
static func post(g: BuildingDetail.Geo, xf: Transform3D, h: float, r: float, wood: Color) -> void:
	var tide := 0.13 + 0.08 * sin(xf.origin.x * 1.5 + xf.origin.z * 1.3)
	var lip := h - minf(h * 0.25, 0.18)
	g.mat(BuildingDetail.K_FLAT, Color(0.078, 0.095, 0.056))
	g.cyl(xf.translated_local(Vector3.UP * ((tide - 1.2) * 0.5)), r, r * 1.12, tide + 1.2, 5, false)
	g.mat(BuildingDetail.K_TIMBER, wood)
	g.cyl(xf.translated_local(Vector3.UP * ((lip + tide) * 0.5)), r * 0.91, r, lip - tide, 5, false)
	g.mat(BuildingDetail.K_METAL, FERRULES[int(r * 1000.0) % FERRULES.size()], 0, BuildingDetail.F_RUST)
	g.cyl(xf.translated_local(Vector3.UP * ((h + lip) * 0.5)), r * 1.08, r * 0.91, h - lip, 5)


## A bowed handrail over a rusty lower bar. Hide both ends inside the
## posts and reserve those end faces for the bend. Twenty triangles.
static func rails(g: BuildingDetail.Geo, a: Transform3D, b: Transform3D, ha: float, hb: float, slip: float, sag: float) -> void:
	var upper_a := a.origin + a.basis.y * (ha - 0.09)
	var upper_b := b.origin + b.basis.y * (hb - 0.09 - minf(slip, hb * 0.3))
	var up := (a.basis.y + b.basis.y).normalized()
	var side := (upper_b - upper_a).cross(up).normalized()
	var mid := (upper_a + upper_b) * 0.5 - up * (0.042 + sag * 0.4) + side * (slip * 0.32)
	g.mat(BuildingDetail.K_METAL, Color(0.17, 0.25, 0.245), 0, BuildingDetail.F_RUST)
	_tube(g, upper_a, mid, up, side, 0.054, 3)
	_tube(g, mid, upper_b, up, side, 0.054, 3)
	g.mat(BuildingDetail.K_METAL, Color(0.22, 0.15, 0.105), 0, BuildingDetail.F_RUST)
	_tube(g, a.origin + a.basis.y * (ha * 0.48),
		b.origin + b.basis.y * (hb * 0.4 - minf(sag, hb * 0.25)), up, side, 0.038, 4)


static func _tube(g: BuildingDetail.Geo, a: Vector3, b: Vector3, up: Vector3, side: Vector3, r: float, sides: int) -> void:
	var delta := b - a
	var edge := up * r
	for i: int in range(1, sides + 1):
		var angle := i * TAU / sides
		var other := (up * cos(angle) + side * sin(angle)) * r
		var n := (edge + other).slide(delta.normalized()).normalized()
		g.quad(a + edge, a + other, b + other, b + edge, n)
		edge = other


static func joist(g: BuildingDetail.Geo, a: Transform3D, b: Transform3D) -> void:
	var left := a.origin + a.basis.y * JOIST
	var right := b.origin + b.basis.y * JOIST
	var x := (right - left).normalized()
	var z := x.cross(a.basis.y + b.basis.y).normalized()
	var frame := Transform3D(Basis(x, z.cross(x), z), (left + right) * 0.5)
	var save := g.uv
	g.uv = Vector2(x.x, x.z).normalized()
	g.mat(BuildingDetail.K_TIMBER, Color(0.17, 0.128, 0.091))
	g.box(frame, Vector3(left.distance_to(right), 0.192, 0.192))
	g.uv = save


## A lone cap board can sit on two posts. The boards behind it need both
## joists. Interpolate their ends along those joists so a skewed landing
## never leaves a plank hanging in the air beside the posts.
static func planks(g: BuildingDetail.Geo, row: Array[Transform3D], last: Array[Transform3D], supported: bool, count: int) -> void:
	var up := (row[0].basis.y + row[1].basis.y).normalized()
	var save := g.uv
	for i: int in (count if supported and last.size() == 2 else 1):
		var a := row[0].origin + row[0].basis.y * TOP
		var b := row[1].origin + row[1].basis.y * TOP
		if i > 0:
			a = a.lerp(last[0].origin + last[0].basis.y * TOP, i * 0.15)
			b = b.lerp(last[1].origin + last[1].basis.y * TOP, i * 0.15)
		var x := (b - a).normalized()
		var z := x.cross(up).normalized()
		var frame := Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5)
		g.uv = Vector2(x.x, x.z).normalized()
		g.mat(BuildingDetail.K_TIMBER, Color(0.33, 0.23, 0.15).darkened(0.11 * i))
		g.box(frame, Vector3(a.distance_to(b) + 0.36 - i * 0.08, 0.112, 0.272 - 0.018 * i))
	g.uv = save
