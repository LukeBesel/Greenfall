class_name CoinFlight
extends Control
## [first] Money and found gears arc from where they were earned into the top-left wallet.
## The wallet is always paid before anything flies. CurrencyCluster only holds the displayed
## gain back and counts up on each landing, so a pause, a menu, a trip or a quit loses nothing.
## Off screen, with the HUD hidden or with reduced motion the counter simply shows the value at once.

const DUR: float = 0.62
const STAGGER: float = 0.045
## Cubes in the air at once. Past this a payment joins the last cube already flying.
const MAX_CUBES := 12
## A block's clean bonus and the crew's own sales come often, so they send fewer than Lumi's sale.
const FEW_CUBES := 3
## A found gear shows for GEAR_SHOW_S where it was found, then leaves for the Parts counter.
const GEAR_SHOW_S := 0.2
const GEAR_DUR := 0.8
const MAX_GEARS := 3
const RECEIPT_S: float = 1.55
const HAUL_READ_S := 0.8
const INTRO_WAIT_S := 3.0
const FIRST_HAUL := "crew_delivery"

var cluster: CurrencyCluster
var _coins: Array[Dictionary] = []
var _gears: Array[Dictionary] = []
var _combo: int = 0
var _combo_t: float = 0.0
var _receipt: Label
var _receipt_icon: CurrencyIcon
var _receipt_at: Vector3
var _receipt_left := 0.0
var _receipt_paid := 0.0
var _receipt_crew := false
var _first_haul := false
var _intro_flags: Dictionary
var _intro_age := 0.0
var _pending_left := 0.0
var _pending_hub := -1
var _pending_haul := 0.0
var _pending_world: Variant
var _fleet: SphereFleet


static var _inst: CoinFlight  # [v1guide]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_receipt = UITheme.label("", 18, FxPalette.PAY)
	_receipt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_receipt.add_theme_constant_override("outline_size", 4)
	_receipt.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.06, 0.9))
	# Include the stationary token in the label's measured bounds so both
	# clear the guide and fade together, even when flights are disabled.
	_receipt_icon = CurrencyIcon.new(Currencies.CUBES, 20.0)
	# The token's light extends three pixels past its solid edge.
	_receipt.custom_minimum_size.y = _receipt_icon.custom_minimum_size.y + 6.0
	_receipt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var pad := StyleBoxEmpty.new()
	pad.content_margin_left = _receipt_icon.custom_minimum_size.x + 9.0
	_receipt.add_theme_stylebox_override("normal", pad)
	_receipt.hide()
	add_child(_receipt)
	_receipt.add_child(_receipt_icon)
	_receipt_icon.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_receipt_icon.size = _receipt_icon.custom_minimum_size
	_receipt_icon.offset_left = 3.0
	_receipt_icon.offset_right = 3.0 + _receipt_icon.custom_minimum_size.x
	_receipt_icon.offset_top = -0.5 * _receipt_icon.custom_minimum_size.y
	_receipt_icon.offset_bottom = 0.5 * _receipt_icon.custom_minimum_size.y
	EventBus.cube_cashed.connect(_on_cashed)
	_inst = self


## [v1guide] Cubes from somewhere that isn't a bale sale (the trash bin before the Baler) fly into
## the counter the same way, without counting as a sold bale. Already added to the wallet.
static func fly(world_pos: Vector3, value: float, most: int = 8) -> void:
	if is_instance_valid(_inst) and value > 0.0:
		_inst._on_cashed(BigNum.from_float(value), world_pos, most)


## Parts Lumi just found (already in the wallet) float up to the Parts counter. Finds close
## together share one gear. False when nothing flies and the counter already shows the gain.
static func fly_parts(world_pos: Vector3, paid: float) -> bool:
	return is_instance_valid(_inst) and paid > 0.0 and _inst._launch_gear(world_pos, paid)


static func coin_count(value: float) -> int:
	return clampi(3 + int(floor(log(maxf(value, 1.0)) / log(10.0))), 3, 8)


func _camera_at(at: Vector3) -> Camera3D:
	if not is_visible_in_tree() or not is_instance_valid(cluster) or not cluster.is_visible_in_tree():
		return null
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(at) > 36.0 * 36.0 or not cam.is_position_in_frustum(at):
		return null
	return cam


## One line for the whole batch. An automatic delivery never covers Lumi's own sale.
## Mark the crew's introduction only once the player can actually see it.
static func receipt(at: Vector3, paid: float, crew: bool = false, perfect: bool = false) -> bool:
	if not is_instance_valid(_inst) or paid <= 0.0 or not is_finite(paid):
		return false
	return _inst._show_receipt(at, paid, crew, perfect)


func watch_crew(fleet: SphereFleet) -> void:
	if fleet and fleet.crew and not Once.done(FIRST_HAUL):
		_fleet = fleet
		fleet.crew.hub_bale_cashed.connect(_on_delivery.bind(fleet))


## Belt deliveries go through a physical scale instead of the crew's direct sale signal.
static func belt_delivery(at: Vector3, paid: float) -> void:
	if not is_instance_valid(_inst) or not _inst._can_intro() or not is_instance_valid(_inst._fleet):
		return
	var crew := _inst._fleet.crew
	if is_instance_valid(crew) and crew.surface:
		_inst._on_delivery(crew.nearest_hub(crew.surface.up_at(at)), paid, _inst._fleet)


func _wallet_visible() -> bool:
	return is_visible_in_tree() and is_instance_valid(cluster) and cluster.is_visible_in_tree() \
		and not Loader.active and not Subtitles.film_holds_toasts and not get_tree().paused


func _can_intro() -> bool:
	return not Once.done(FIRST_HAUL) and _wallet_visible()


## The crew emits before trying the receipt at the scale. Let the visible receipt appear first.
## Other yards report separately when Lumi returns.
func _on_delivery(hub: int, paid: float, fleet: SphereFleet) -> void:
	if _can_intro() and hub >= 0 and is_instance_valid(fleet) and fleet.here_hub() == hub:
		# Combine only sales from this frame. A newer load replaces any
		# label still waiting for Lumi to finish at the scale.
		if not is_same(_pending_world, GameState.flags) or _pending_left < INTRO_WAIT_S:
			_pending_world = GameState.flags
			_pending_haul = 0.0
		_pending_hub = hub
		_pending_left = INTRO_WAIT_S
		_pending_haul += Currencies.local_gain(paid)


func _show_receipt(at: Vector3, paid: float, crew: bool, perfect: bool) -> bool:
	var cam := _camera_at(at)
	if cam == null or (crew and _receipt_left > 0.0 and not _receipt_crew):
		return false
	var gain := Currencies.local_gain(paid)
	if gain <= 0.0:
		return false
	if _receipt_crew != crew or _receipt_left < RECEIPT_S - 0.8 or at.distance_squared_to(_receipt_at) > 16.0:
		# A sale can replace the crew line before its first HUD update. Return
		# only our own unseen introduction, never one from a newly loaded save.
		if _intro_age == 0.0 and is_same(_intro_flags, GameState.flags.get(Once.FLAG)):
			_intro_flags.erase(FIRST_HAUL)
		_intro_flags = {}
		_receipt_paid = 0.0
		_first_haul = crew and Once.take(FIRST_HAUL)
		if _first_haul:
			_intro_flags = GameState.flags[Once.FLAG]
			_intro_age = 0.0
	_receipt_paid += gain
	_receipt_crew = crew
	_receipt_at = at
	_receipt_left = RECEIPT_S
	_receipt.text = (tr("Haulers") + "  " if _first_haul else "") + Currencies.local_amount(_receipt_paid, "", true)
	_receipt.add_theme_color_override("font_color", Color.WHITE if perfect else CurrencyCluster.gain_color())
	_receipt_icon.color = Currencies.local_color()
	_receipt_icon.queue_redraw()
	_receipt.reset_size()
	_receipt.show()
	_place_receipt(cam)
	return true


func _place_receipt(cam: Camera3D) -> void:
	# Keep the whole line between the corner cards and above prompts and the hotbar.
	var vs := get_viewport_rect().size
	var p := cam.unproject_position(_receipt_at) - Vector2(_receipt.size.x * 0.5, _receipt.size.y + 12.0)
	var low := vs * Vector2(0.27, 0.24)
	var high := vs * Vector2(0.68, 0.63) - _receipt.size
	p = p.clamp(low, high)
	# A dialogue line can lift the interaction prompt above the usual bottom band.
	var hud := get_canvas_layer_node() as HUD
	if hud:
		for panel: Rect2 in hud.guide_panels():
			if panel.has_area() and panel.grow(6.0).intersects(Rect2(p, _receipt.size)):
				var above := panel.position.y - _receipt.size.y - 8.0
				p.y = above if above >= low.y else minf(high.y, panel.end.y + 8.0)
	_receipt.position = p.round()
	_receipt.modulate.a = minf(1.0, _receipt_left / 0.32)


func _launch_gear(at: Vector3, paid: float) -> bool:
	if Settings.reduced_motion or _camera_at(at) == null or not cluster.hold_parts(paid):
		return false
	if not _gears.is_empty() and (float(_gears[-1]["t"]) < GEAR_SHOW_S or _gears.size() >= MAX_GEARS):
		_gears[-1]["share"] = float(_gears[-1]["share"]) + paid
	else:
		_gears.append({"from": _camera_at(at).unproject_position(at), "t": 0.0, "share": paid})
	return true


func _on_cashed(v: BigNum, world_pos: Vector3, most: int = 8) -> void:
	var cam := _camera_at(world_pos)
	if cam == null:
		return
	var value := v.to_float()
	if Settings.reduced_motion or value >= 1.0e9:
		cluster.land(0.0)
		return
	var from: Vector2 = cam.unproject_position(world_pos)
	cluster.hold(value)
	var n: int = mini(mini(coin_count(value), most), MAX_CUBES - _coins.size())
	if n <= 0:
		_coins[-1]["share"] = float(_coins[-1]["share"]) + value
		return
	_combo = _combo + 1 if _combo_t > 0.0 else 0
	_combo_t = 1.5
	for k: int in n:
		# Fan out in launch order so the silhouettes stay separate.
		var angle := lerpf(-0.85, 0.85, float(k) / maxi(1, n - 1))
		var kick := Vector2.UP.rotated(angle) * randf_range(56.0, 84.0)
		_coins.append({"from": from, "kick": kick, "t": -k * STAGGER, "share": value / n, "k": k})


## Allow a quick turn away from the scale while the first line is
## still hard to read. Only an entirely unseen line can be taken back.
func _follow_intro(delta: float) -> void:
	if is_same(_intro_flags, GameState.flags.get(Once.FLAG)):
		if not _wallet_visible():
			if _intro_age == 0.0:
				_intro_flags.erase(FIRST_HAUL)
			_receipt.hide()
			_receipt_left = 0.0
		elif _camera_at(_receipt_at) == null:
			cluster.show_first_haul(_receipt_paid)
		else:
			_intro_age += delta
			if _intro_age < HAUL_READ_S:
				return
	_intro_flags = {}


## Give Lumi's sale priority. When its coins land and the receipt clears,
## explain the local crew's payment in the rate slot without a second flight.
func _finish_delivery(delta: float) -> void:
	if _pending_haul > 0.0 and is_same(_pending_world, GameState.flags) and _can_intro():
		if not _receipt.visible and _coins.is_empty():
			if is_instance_valid(_fleet) and _fleet.here_hub() == _pending_hub and Once.take(FIRST_HAUL):
				cluster.show_first_haul(_pending_haul)
		else:
			_pending_left -= delta
			if _pending_left > 0.0:
				return
	_pending_haul = 0.0
	_pending_world = null


func _process(delta: float) -> void:
	_combo_t -= delta
	if not _intro_flags.is_empty():
		_follow_intro(delta)
	if _pending_world != null:
		_finish_delivery(delta)
	if _receipt.visible:
		_receipt_left -= delta
		var cam := _camera_at(_receipt_at)
		if _receipt_left <= 0.0 or cam == null:
			_receipt.hide()
			_receipt_left = 0.0
		else:
			_place_receipt(cam)
	if _coins.is_empty() and _gears.is_empty():
		return
	var skip := Settings.reduced_motion or not is_visible_in_tree() or not is_instance_valid(cluster) or not cluster.is_visible_in_tree()
	for i: int in range(_coins.size() - 1, -1, -1):
		var c: Dictionary = _coins[i]
		c["t"] = float(c["t"]) + delta
		if skip or float(c["t"]) >= DUR:
			if is_instance_valid(cluster):
				cluster.land(float(c["share"]))
			if not skip:
				Audio.play("tick", 1.0 + 0.06 * float(c["k"]) + 0.03 * mini(_combo, 6), -14.0, 0.0)
			_coins.remove_at(i)
	for i: int in range(_gears.size() - 1, -1, -1):
		var g: Dictionary = _gears[i]
		g["t"] = float(g["t"]) + delta
		if skip or float(g["t"]) >= GEAR_DUR:
			_gears.remove_at(i)
			if is_instance_valid(cluster):
				cluster.land_parts(float(g["share"]))
			if not skip:
				Audio.play("tick", 0.85, -16.0, 0.08)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(cluster):
		return
	_draw_gears()
	if _coins.is_empty():
		return
	var to := cluster.icon_center()
	var tint := Currencies.local_color()
	for c: Dictionary in _coins:
		var t: float = float(c["t"])
		if t < 0.0:
			continue
		var u: float = clampf(t / DUR, 0.0, 1.0)
		var from: Vector2 = c["from"]
		# Approach the live icon from below, clear of the balance digits.
		var kick: Vector2 = c["kick"]
		var hop := from + kick * (1.0 - pow(1.0 - minf(u * 4.0, 1.0), 2.0))
		var ctrl := to + (hop - to) * Vector2(0.15, 0.62)
		var e := smoothstep(0.14, 1.0, u)
		var p := hop.lerp(ctrl, e).lerp(ctrl.lerp(to, e), e)
		var radius := lerpf(10.0, 7.5, e)
		# Blend into the larger token instead of stacking faces over it.
		var alpha := smoothstep(0.0, 0.1, u) * smoothstep(0.0, 16.0, p.distance_to(to))
		CurrencyIcon.draw_token(self, Currencies.CUBES, p, radius, Color(tint, alpha), 1.3)


func _draw_gears() -> void:
	var to := cluster.parts_center()
	for g: Dictionary in _gears:
		var t: float = g["t"]
		var show := clampf(t / GEAR_SHOW_S, 0.0, 1.0)
		var from: Vector2 = g["from"]
		var hop := from + Vector2.UP * 22.0 * (1.0 - pow(1.0 - show, 2.0))
		var e := smoothstep(0.0, 1.0, clampf((t - GEAR_SHOW_S) / (GEAR_DUR - GEAR_SHOW_S), 0.0, 1.0))
		# Out to the side first, then up, so it leaves the middle of the view at once.
		var ctrl := to + (hop - to) * Vector2(0.15, 0.62)
		var p := hop.lerp(ctrl, e).lerp(ctrl.lerp(to, e), e)
		var alpha := smoothstep(0.0, 0.5, show) * smoothstep(0.0, 14.0, p.distance_to(to))
		draw_set_transform(p, -PI * 0.5 * e)
		CurrencyIcon.draw_token(self, Currencies.PARTS, Vector2.ZERO, lerpf(15.0, 9.0, e) * lerpf(0.6, 1.0, show), Color(1, 1, 1, alpha), 1.3)
	draw_set_transform(Vector2.ZERO)
