class_name HomecomingShelf
extends Node3D
## The true ending (story/homecoming.gd): what Lumi brought home, on the sill under the vault's glass. Only
## what this save has: the planets' relics (Homeward.relics()) and the treasures it found
## (Treasures.found_ids()), in the order of the journey. Two low steps following the wall, no labels. The last
## thing is not on it yet: Lumi sets it down in the film.

## Angles run from the middle of the window, to the right seen from the room.
const FROM_DEG := -21.0
const TO_DEG := 25.0
const STEP_DEG := 3.4  # between two things when there is room
const FRONT_R := 4.66
const BACK_R := 4.93
const TOP := 1.045
const RISE := 0.11
const WIDEST := 0.2
const TALLEST := 0.3

var things: Array[Dictionary] = []  # {id, node, at (angle in degrees), pos}
var last: Dictionary = {}


## What goes on it: [{id, kind "relic"|"treasure"}], world by world in the order of the journey.
static func finds() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var relics: Array = Homeward.relics()
	var found: Array = Treasures.found_ids()
	for k: int in Homeward.planets().size():
		var d: Dictionary = Homeward.planet_def(k)
		for t: Dictionary in Treasures.list(str(d["id"])):
			if str(t["id"]) in found:
				out.append({"id": str(t["id"]), "kind": "treasure", "model": str(t["kind"])})
		var rid: String = str(d.get("relic", ""))
		if rid != "" and rid in relics:  # the world's own gift closes its part of the row, Anvil's the whole row
			out.append({"id": rid, "kind": "relic", "model": rid})
	return out


## Where thing `i` of `n` stands: x its angle in degrees, y 1 on the upper step.
static func slot(i: int, n: int) -> Vector2:
	var step: float = minf(STEP_DEG, (TO_DEG - FROM_DEG) / maxf(1.0, n - 1.0))
	return Vector2(TO_DEG - step * (n - 1 - i), 1.0 if (n - 1 - i) % 2 == 1 else 0.0)


static func spot(deg: float, r: float, y: float) -> Vector3:
	var a: float = deg_to_rad(deg)
	return Vector3(sin(a) * r, y, -cos(a) * r)


static func model(f: Dictionary) -> Node3D:
	var n: Node3D
	if f["kind"] == "relic":
		var m := Museum.new()
		n = m._piece(Museum.exhibit(str(f["id"])), Vector2i.ONE)
		m.free()
	else:
		n = TreasureProps.build(str(f["model"]))
	return n


## The size of everything under `n`, in its own space.
static func bounds(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var xf := Transform3D()
		var at: Node = mi
		while at != n:
			xf = (at as Node3D).transform * xf
			at = at.get_parent()
		var b: AABB = xf * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## Builds the sill and what stands on it, a thing a frame (`breath`: awaited between two).
func raise(breath: Callable = Callable()) -> void:
	var list: Array[Dictionary] = finds()
	if list.is_empty():
		return
	_build_sill()
	for i: int in list.size():
		var s: Vector2 = slot(i, list.size())
		var holder := Node3D.new()
		holder.name = "Find_" + str(list[i]["id"])
		var n: Node3D = model(list[i])
		var b: AABB = bounds(n)
		var k: float = minf(0.62, minf(WIDEST / maxf(0.01, maxf(b.size.x, b.size.z)), TALLEST / maxf(0.01, b.size.y)))
		n.scale *= k
		var mid: Vector3 = b.get_center() * k
		n.position = Vector3(-mid.x, -b.position.y * k, -mid.z)
		holder.add_child(n)
		var pos: Vector3 = spot(s.x, BACK_R if s.y > 0.5 else FRONT_R, TOP + RISE * s.y)
		holder.position = pos
		holder.rotation.y = -deg_to_rad(s.x) + (0.16 if i % 3 == 0 else -0.1)  # set down by hand, facing the room
		add_child(holder)
		var e: Dictionary = {"id": list[i]["id"], "node": holder, "at": s.x, "pos": pos}
		things.append(e)
		last = e
		if breath.is_valid():
			await breath.call()


## Two steps of warm white board on a graphite edge, following the wall under the glass.
func _build_sill() -> void:
	var white: ShaderMaterial = SpaceStage.panel_mat(0.0, 0.9, 0.12)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.17, 0.19)
	dark.metallic = 0.4
	dark.roughness = 0.45
	_board(4.5, 5.12, TOP - 0.035, TOP, white)
	_board(4.49, 5.12, TOP - 0.06, TOP - 0.035, dark)
	_board(4.8, 5.12, TOP, TOP + RISE - 0.012, dark)
	_board(4.79, 5.12, TOP + RISE - 0.012, TOP + RISE, white)
	for deg: float in [FROM_DEG, -6.0, 10.0, TO_DEG]:  # it hangs on the wall
		var b := MeshInstance3D.new()
		b.mesh = ProcMesh.box(Vector3(0.05, 0.09, 0.5))
		b.material_override = white
		b.position = spot(deg, 4.86, TOP - 0.105)
		b.rotation.y = -deg_to_rad(deg)
		add_child(b)


## A bent board from radius r0 to r1, y0 to y1.
func _board(r0: float, r1: float, y0: float, y1: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 40
	var from: float = FROM_DEG - 3.0
	var to: float = TO_DEG + 3.0
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
		for p: Vector3 in ([a, b, c, a, c, d] if (b - a).cross(c - a).dot(normal) < 0.0 else [a, c, b, a, d, c]):
			st.set_normal(normal)
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
	for i: int in n:
		var a: float = lerpf(from, to, float(i) / n)
		var b: float = lerpf(from, to, float(i + 1) / n)
		quad.call(spot(a, r0, y1), spot(b, r0, y1), spot(b, r1, y1), spot(a, r1, y1), Vector3.UP)
		quad.call(spot(a, r0, y0), spot(b, r0, y0), spot(b, r1, y0), spot(a, r1, y0), Vector3.DOWN)
		quad.call(spot(a, r0, y0), spot(b, r0, y0), spot(b, r0, y1), spot(a, r0, y1), -spot((a + b) * 0.5, 1.0, 0.0))
	for a: float in [from, to]:
		quad.call(spot(a, r0, y0), spot(a, r1, y0), spot(a, r1, y1), spot(a, r0, y1), Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a))) * signf(a))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
