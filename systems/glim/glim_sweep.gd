extends RefCounted
## Juno's short cyan gesture inside a nearby outline. The sky beacon and
## travel route continue to lead to the block, independent of loose pieces.

const PATCH_M := 2.0
const HOLD_M := 1.5
var _cell := -1
var _spot := Vector3.ZERO


func point(world: Node, cell: int) -> Variant:
	var field := world.get("field") as HexField
	var lumi := world.get("patch") as Node3D
	if not field or not lumi or cell < 0 or cell >= field.hex_pieces.size():
		return null
	var globe := field as SphereField
	var centre := field.hex_center(cell)
	var frame := SphereGrid.frame(centre) if globe else Basis.IDENTITY
	var lift := Pace.lift_class()
	var sums: Dictionary[Vector2i, Vector2] = {}
	var counts: Dictionary[Vector2i, int] = {}
	for pid: int in field.hex_pieces[cell]:
		if field.piece_alive[pid] != 1 or not Pace.can_lift(field, pid, lift):
			continue
		var p := field.piece_pos[pid]
		if globe and globe.hex_at_exact(p) != cell:  # pulled across the line by a magnet
			continue
		# Stay put through camera turns, a moving pilot and the first few
		# pickups. Change focus only once this patch is swept.
		if _cell == cell and (p - _spot).slide(frame.y).length_squared() <= HOLD_M * HOLD_M:
			return _spot
		var delta := p - centre
		var ground := Vector2(delta.dot(frame.x), delta.dot(frame.z))
		var key := Vector2i((ground / PATCH_M).round())
		sums[key] = ground + sums.get(key, Vector2.ZERO)
		counts[key] = 1 + int(counts.get(key, 0))

	_cell = -1
	var reach := TargetReach.for_world(world, true)
	var best := INF
	for key: Vector2i in sums:
		# A sweep through two or three pieces is worth a small detour.
		# Cap the preference so a large distant pile can't drown out nearby work.
		var offset := sums[key] / float(counts[key])
		var aim := centre + frame.x * offset.x + frame.z * offset.y
		var score := lumi.global_position.distance_to(aim) - minf(counts[key] - 1, 2) * HOLD_M
		if score >= best:
			continue
		if globe:
			if globe.hex_at_exact(aim) != cell or not reach.is_free(aim):
				continue
			aim = globe.terrain.ground(aim.normalized())
		best = score
		_spot = aim
		_cell = cell
	if _cell == cell:
		return _spot
	return null
