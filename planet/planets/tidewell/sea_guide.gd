extends Node3D
## The marked way for the mail boat to a landing: looks it up over the sea (mail_lane.gd, on a worker),
## lays cork floats along it and says where to steer. A boat that has left its way gets a new one.
## Used by lost_run.gd.

const MailProps := preload("res://planet/planets/tidewell/mail_props.gd")
const SeaWay := preload("res://planet/planets/tidewell/sea_way.gd")
const LOST_M: float = 180.0
const AHEAD_M: float = 28.0
const SIDE_M: float = 3.4
const AGAIN_MS: int = 5000      # a search that found no way is tried again after this

var mail: Node3D                 # mail_run.gd
var every_m: float = 45.0
var _way: SeaWay
var _to: int = -1                # the cell the way leads to
var _wanted: int = -1            # the latest request, even while a different lane is being found
var _looking: bool = false
var _looked_ms: int = -AGAIN_MS
var _floats: MultiMeshInstance3D


## Keeps the way to a place marked; call it a few times a second while the boat is under way.
func lead(to: Vector3) -> void:
	visible = true
	var end: int = mail.lane.grid.cell_at_exact(to)
	_wanted = end
	var p: Vector3 = mail.boat.lumi.global_position
	var again: bool = _way == null and Time.get_ticks_msec() - _looked_ms > AGAIN_MS
	if not _looking and (_to != end or again or (_way != null and _way.off_m(p) > LOST_M)):
		_look(end, p)


func clear() -> void:
	_wanted = -1
	visible = false


## The point to steer for on the way to a place; the boat's own place while the way is looked up.
func steer(to: Vector3) -> Vector3:
	var p: Vector3 = mail.boat.lumi.global_position
	if p.distance_to(to) < 40.0:
		return to
	if _way == null or _to != mail.lane.grid.cell_at_exact(to):
		return p
	return _way.at(_way.nearest_m(p) + AHEAD_M) * p.length()


func _look(end: int, p: Vector3) -> void:
	_looking = true
	var lane: RefCounted = mail.lane
	var cells: PackedInt32Array = await lane.find(lane.grid.cell_at_exact(p), end, get_tree())
	_looking = false
	if not SiteReach._alive(self) or not lane.here(mail) or mail.lane != lane or not visible or _wanted != end:
		return
	_looked_ms = Time.get_ticks_msec()
	_to = end
	_way = SeaWay.new(lane.grid, Array(cells), lane.radius) if cells.size() > 1 else null
	_lay()


func _lay() -> void:
	if _floats != null:
		_floats.queue_free()
		_floats = null
	if _way == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = MailProps.float_mesh()
	mm.instance_count = int(_way.length_m() / every_m)
	for i: int in mm.instance_count:
		var m: float = (i + 0.5) * every_m
		var up: Vector3 = _way.at(m)
		var on: Vector3 = (_way.at(m + 6.0) - _way.at(m - 6.0)).slide(up).normalized()
		up = (up + on.cross(up) * (SIDE_M if i % 2 == 0 else -SIDE_M) / _way.radius).normalized()
		mm.set_instance_transform(i, Transform3D(SphereMath.basis_from_up_fwd(up, on.slide(up).normalized()), up * mail.boat_sea(up)))
	_floats = MultiMeshInstance3D.new()
	_floats.multimesh = mm
	_floats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floats)
