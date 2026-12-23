class_name AnvilOutskirtsShots
extends Node
## [anvil-land] Dev only: stands Lumi on a way between two bases and takes pictures of the foundry
## land on the real globe (anvil_outskirts_field.gd). Does nothing without its flags.
##   --anvil-land-goto=ALONG[,SIDE[,LINK]]  Lumi stands ALONG m from the way's first base, SIDE m
##                                          to the right of it (LINK 0 = Cinder Gate to its nearest)
##   --anvil-land-shots=DIR [--anvil-land-shots-wait=S]  a rendered tour: ground views walking out
##       of the first base, a flying view down the line, then the same with the land shown as
##       clean (derelict against restored). PNGs in DIR, then the game quits.

var field: AnvilOutskirtsField
var host: Node3D
var _cam: Camera3D


static func attach(p_field: AnvilOutskirtsField, p_host: Node3D) -> void:
	if not (DevHooks.has("anvil-land-goto") or DevHooks.has("anvil-land-shots")):
		return
	var s := AnvilOutskirtsShots.new()
	s.name = "AnvilOutskirtsShots"
	s.field = p_field
	s.host = p_host
	p_field.add_child(s)


func _ready() -> void:
	if DevHooks.has("anvil-land-shots"):
		_tour.call_deferred()
	else:
		_goto_flag.call_deferred()


func _goto_flag() -> void:
	await get_tree().create_timer(DevHooks.get_f("anvil-land-goto-wait", 3.0)).timeout
	var a: PackedStringArray = DevHooks.get_s("anvil-land-goto", "200").split(",")
	stand(int(a[2]) if a.size() > 2 else 0, float(a[0]), float(a[1]) if a.size() > 1 else 0.0)
	var at: Vector3 = (field.focus as Node3D).global_position
	print("[anvil-land] Lumi stands at %.2f,%.2f,%.2f" % [at.x, at.y, at.z])


## Lumi on way `link`, looking along it, the game's own camera behind him.
func stand(link: int, along: float, side: float = 0.0, back: bool = false) -> void:
	var xf: Transform3D = field.way_point(link, along, side)
	var fwd: Vector3 = -xf.basis.x if back else xf.basis.x
	var lumi: Node3D = field.focus
	if lumi == null:
		return
	if lumi.has_method("place_on_sphere"):
		lumi.call("place_on_sphere", xf.origin + xf.basis.y * 0.6, fwd)
	else:
		lumi.global_position = xf.origin
	var so: Variant = host.get("orbit")
	if so != null and so.get("cam") != null:
		so.get("cam").call("reset_frame", fwd)
	if _cam:
		_cam.current = false


## A camera of our own: `up_m` above the way at `along`, looking at the way at `to_along`.
func fly(link: int, along: float, side: float, up_m: float, to_along: float, to_side: float = 0.0) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 4000.0
		_cam.fov = 60.0
		add_child(_cam)
	var from: Transform3D = field.way_point(link, along, side)
	var to: Transform3D = field.way_point(link, to_along, to_side)
	var eye: Vector3 = from.origin + from.basis.y * up_m
	_cam.look_at_from_position(eye, to.origin, from.basis.y)
	_cam.current = true


func _settle(max_s: float) -> void:
	var until: int = Time.get_ticks_msec() + int(max_s * 1000.0)
	await DevHooks.wait_wall_for(2.0)
	while not field.is_settled() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	await DevHooks.wait_wall_for(6.0)


func _shot(dir: String, name: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DevHooks.save_viewport(dir.path_join(name + ".png"))


func _tour() -> void:
	var dir: String = DevHooks.get_s("anvil-land-shots", "/tmp/anvil_land")
	await DevHooks.wait_wall_for(DevHooks.get_f("anvil-land-shots-wait", 150.0))
	var l: AnvilOutskirtsField.Link = field.links[0]
	var s0: float = field.hub_r[l.ia] + AnvilOutskirts.BASE_MARGIN_M
	for look: String in ["derelict", "restored"]:
		if look == "restored":
			field.force_rest = 1.0
		stand(0, s0 - 14.0)
		await _settle(60.0)
		print("[anvil-land] %s %s" % [look, str(field.stats)])
		await _shot(dir, "ground_leaving_cinder_gate_" + look)
		stand(0, s0 + 70.0, 2.0)
		await _settle(40.0)
		await _shot(dir, "ground_70m_out_" + look)
		stand(0, s0 + 170.0, -3.0)
		await _settle(40.0)
		await _shot(dir, "ground_170m_out_" + look)
		stand(0, s0 + 190.0, 20.0, true)
		await _settle(40.0)
		await _shot(dir, "ground_looking_back_" + look)
		fly(0, s0 + 20.0, 60.0, 55.0, s0 + 260.0)
		await DevHooks.wait_wall_for(2.0)
		await _shot(dir, "flying_down_the_line_" + look)
		fly(0, s0 + 190.0, 150.0, 90.0, s0 + 190.0, 0.0)
		await DevHooks.wait_wall_for(2.0)
		await _shot(dir, "flying_side_on_" + look)
		stand(0, s0 + 190.0, 0.0)
	print("[anvil-land] tour done")
	get_tree().quit()
