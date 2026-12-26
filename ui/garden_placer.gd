class_name GardenPlacer
extends CanvasLayer
## [late] Garden Mode: place, move and remove decorations (systems/decor.gd) on a 1 m grid.
## Opens from Juno's tabs or Pause > Garden Mode. While open Lumi stands still,
## the camera follows a cursor that the move stick / WASD slides over the ground, and a ghost of
## the selected decoration shows where it would go (green = fits, red = it doesn't, with why).
##   Place: interact (E / A)      Rotate: cube (C / X)      Previous / next: mouse wheel, 2 / 3, D-pad left / right
##   Pick up (to move it) or remove: scoop (LMB, X / RT)      Leave: drop (Q / B) or pause
## With the mouse alone (Settings.mouse_only) the pointer is the cursor: left click places, or picks up
## what is there, the wheel changes the item, middle click turns it, right click leaves, and at the
## edge of the screen the view moves on. A row of buttons has the same for a trackpad.
## A picked-up decoration is refunded and selected, so placing it again moves it for free.

signal opened
signal closed

const CURSOR_SPEED: float = 6.5
const EDGE: float = 0.06  # the share of the screen along each side where the pointer moves the view
const POINT_MAX_M: float = 60.0  # no tile further than this from the camera (the pointer near the horizon)

var world: Node
var decor: Decor
var is_open: bool = false
var sel: int = 0
var rot: int = 0
var cell := Vector2i.ZERO
var _cursor: Node3D
var _cursor_pos := Vector3.ZERO
var _ghost: Node3D
var _ghost_type: String = ""
var _tiles: MultiMeshInstance3D
var _crosses: MultiMeshInstance3D  # a cross on each blocked tile, with shapes on
var _ok_mat: StandardMaterial3D
var _bad_mat: StandardMaterial3D
var _tile_mat: StandardMaterial3D
var _root: Control
var _title: Label
var _name: Label
var _info: Label
var _reason: Label
var _count: Label
var _keys: HFlowContainer  # the keys, each with a word
var _hint: Label  # with the mouse alone, instead of the keys
var _charm: Label
var _price: BenchKit.CostRow
var _swipe: float = 0.0
var _cam_target: Node3D
var _cam_dist: float = 6.2
var _cam_pitch: float = -0.3
var _mouse_row: PanelContainer
var _anchor := Vector3.ZERO  # what the camera looks at while the pointer picks the tile
var _pointer_in: bool = true
var _freed: bool = false  # play had the pointer captured


func _ready() -> void:
	layer = 12
	_ok_mat = _ghost_material(Color(0.55, 1.0, 0.65, 0.42))
	_bad_mat = _ghost_material(Color(1.0, 0.42, 0.35, 0.42))
	_tile_mat = StandardMaterial3D.new()
	_tile_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tile_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tile_mat.albedo_color = Color(0.7, 1.0, 0.75, 0.28)
	_tile_mat.no_depth_test = false
	_build_ui()
	Settings.changed.connect(_refresh)


static func _ghost_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


## Built again on every opening, in the language of that moment.
func _build_ui() -> void:
	if _root:
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_theme()
	_root.visible = false
	add_child(_root)
	# One panel at the top left: at the bottom it lay over Lumi and the subtitles.
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Inst.panel(16))
	panel.position = Vector2(24, 24)
	panel.custom_minimum_size.x = 400
	_root.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	vb.add_child(Inst.header(tr("Garden Mode")))
	_title = Inst.text("", 14, UITheme.MUTED)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_title)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Inst.box(Color(Inst.GRAPHITE, 0.62), Color(Inst.ICE, 0.12), 1, 12))
	vb.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	card.add_child(cv)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	cv.add_child(line)
	_name = Inst.text("", 18, UITheme.CREAM, UITheme.face("semibold"))
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_child(_name)
	_count = Inst.text("", 14, UITheme.MUTED)
	line.add_child(_count)
	_info = Inst.text("", 15, UITheme.MUTED)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_info)
	var pay := HBoxContainer.new()
	pay.add_theme_constant_override("separation", 16)
	cv.add_child(pay)
	_price = BenchKit.CostRow.new(20, 16)
	pay.add_child(_price)
	_charm = Inst.text("", 15, UITheme.GREEN)
	pay.add_child(_charm)
	_reason = Inst.text("", 15, UITheme.GOLD)
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_reason)
	# In the order they are needed: choose, turn, put down, take away, leave.
	_keys = HFlowContainer.new()
	_keys.add_theme_constant_override("h_separation", 20)
	_keys.add_theme_constant_override("v_separation", 6)
	vb.add_child(_keys)
	for k: String in [tr("{@move}  move"), tr("[k]{kbd:@look} scroll to change item[/k][p]{tool_plant}{tool_water}  change item[/p]"), tr("{cube}  turn"),
			tr("{interact}  place"), tr("{scoop}  pick up"), tr("{ui_cancel}  done")]:
		_keys.add_child(PromptLabel.new(k, 14, UITheme.CREAM))
	_hint = Inst.text(tr("Left click: place or pick up   Wheel: item   Middle click: rotate   Right click: done"), 14, UITheme.CREAM)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.visible = false
	vb.add_child(_hint)
	_mouse_row = PanelContainer.new()
	_mouse_row.add_theme_stylebox_override("panel", Inst.panel(12))
	_mouse_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_mouse_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_mouse_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_mouse_row.offset_bottom = -24.0
	_mouse_row.visible = false
	_root.add_child(_mouse_row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", Inst.GAP)
	_mouse_row.add_child(hb)
	for e: Array in [[tr("Previous"), _step.bind(-1)], [tr("Next"), _step.bind(1)], [tr("Rotate"), _turn], [tr("Done"), close]]:
		var b := Button.new()
		b.text = e[0]
		b.custom_minimum_size = Vector2(148, 60)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 20)
		Inst.secondary(b)
		b.pressed.connect(e[1] as Callable)
		hb.add_child(b)


func type_id() -> String:
	var ids: Array[String] = Decor.type_ids()
	return ids[wrapi(sel, 0, ids.size())]


func select(id: String) -> void:
	var i: int = Decor.type_ids().find(id)
	if i >= 0:
		sel = i
	_refresh()


func open() -> bool:
	if is_open or world == null or decor == null or StoryScene.busy(world):
		return false
	if _taken():
		return false
	if not Decor.unlocked():
		EventBus.toast.emit(tr("Garden Mode opens when this base reaches level 5, or once the Cradle comes home."), "info")
		Audio.play("buzz", 1.2, -10.0)
		return false
	var so := world.get("orbit") as SliceOrbit
	if so and so.cam and so.cam.view == "command":
		# From the pause menu in the Command view (a controller's Start): placing is done from the
		# follow camera, and leaving gave Lumi the move keys back under the Command view.
		so.set_command_view(false)
	is_open = true
	var patch: Node3D = world.patch
	var fwd: Vector3 = -patch.global_transform.basis.z
	_cursor_pos = patch.global_position + Vector3(fwd.x, 0, fwd.z).normalized() * 3.0
	if _globe():  # [orbB] the decor's hub frame
		var lp: Vector3 = decor.to_local(patch.global_position)
		var lf: Vector3 = decor.global_basis.inverse() * fwd
		_cursor_pos = lp + Vector3(lf.x, 0, lf.z).normalized() * 3.0
	_cursor_pos.y = 0.0
	_anchor = _cursor_pos
	if _cursor == null or not is_instance_valid(_cursor):
		_cursor = Node3D.new()
		_cursor.name = "GardenCursor"
		_space().add_child(_cursor)
	_cursor.position = _cursor_pos + Vector3(0, 0.5, 0)  # [orbB] (the world's own space on the flat game)
	if world.patch.input is PlayerInput:
		(world.patch.input as PlayerInput).enabled = false
	var cam: Object = _cam()
	_cam_target = cam.get("target")
	_cam_dist = cam.get("distance")
	_cam_pitch = cam.get("pitch")
	cam.set("target", _cursor)
	cam.set("distance", 8.5)
	cam.set("pitch", -0.62)
	_build_ui()
	_root.visible = true
	if world.get("hud") != null:
		world.hud.visible = false  # a clean view of the garden: only the placement panel
	_update_cell(true)
	Audio.play("click", 1.1, -6.0)
	EventBus.ui_modal_changed.emit(true)
	GameState.inc_stat("garden_mode_opened")
	opened.emit()
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	_mouse_row.visible = false
	if _ghost:
		_ghost.queue_free()
		_ghost = null
		_ghost_type = ""
	if _tiles:
		_tiles.visible = false
	if is_instance_valid(_crosses):
		_crosses.visible = false
	var cam: Object = _cam()
	cam.set("lens_view", false)  # its key works on the camera, also in here: Juno's button then only ended the lens
	cam.set("target", _cam_target if is_instance_valid(_cam_target) else world.patch)
	cam.set("distance", _cam_dist)
	cam.set("pitch", _cam_pitch)
	if world.patch.input is PlayerInput:
		(world.patch.input as PlayerInput).enabled = true
	if world.get("hud") != null:
		world.hud.visible = true
	if _freed:
		_freed = false
		var so := world.get("orbit") as SliceOrbit
		if so and so.crews:
			so.crews.on_view(so)
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	EventBus.ui_modal_changed.emit(false)
	closed.emit()


func _process(delta: float) -> void:
	if not is_open:
		return
	var v: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if _by_pointer():
		_follow_pointer(v, delta)
		return
	if _mouse_row.visible:  # a controller took over
		_mouse_row.visible = false
		_refresh()
	if v.length() > 0.05 and not InputGuard.behind():  # a controller goes on sending behind another window
		var w: Vector3 = Basis(Vector3.UP, _cam_yaw()) * Vector3(v.x, 0.0, v.y)
		_cursor_pos += w.limit_length(1.0) * CURSOR_SPEED * delta
		var lim: float = float(world.field.radius + 1) * world.field.hex_size * 1.75 if not _globe() else 150.0  # [orbB] the hub region
		_cursor_pos.x = clampf(_cursor_pos.x, -lim, lim)
		_cursor_pos.z = clampf(_cursor_pos.z, -lim, lim)
		_update_cell(false)
	var cp: Vector3 = Decor.center_of(type_id(), cell, rot)
	cp.y = decor.ground_y(cp) if _globe() else 0.0
	_cursor.position = _cursor.position.lerp(cp + Vector3(0, 0.5, 0), minf(delta * 10.0, 1.0))


# --- The mouse alone --------------------------------------------------------------------------

func _by_pointer() -> bool:
	return Settings.mouse_only and not Settings.last_input_pad


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_pointer_in = false  # left the window over its edge: the view must not go on by itself
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		_pointer_in = true


## The camera stays on `_anchor`, not on the tile: following the tile, the view would run away from
## under the pointer.
func _follow_pointer(v: Vector2, delta: float) -> void:
	if not _mouse_row.visible:
		_mouse_row.visible = true
		_anchor = _cursor_pos
		_refresh()
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_freed = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var at: Vector2 = get_viewport().get_mouse_position()
	v = (v + _edge_push(at)).limit_length(1.0)
	if v.length() > 0.05:
		_anchor = _inside(_anchor + Basis(Vector3.UP, _cam_yaw()) * Vector3(v.x, 0.0, v.y) * CURSOR_SPEED * delta)
	_point_at(at)
	var look: Vector3 = _anchor
	look.y = decor.ground_y(look) if _globe() else 0.0
	_cursor.position = _cursor.position.lerp(look + Vector3(0, 0.5, 0), minf(delta * 10.0, 1.0))


func _edge_push(at: Vector2) -> Vector2:
	if not _pointer_in or _over_panel(at):
		return Vector2.ZERO
	var p: Vector2 = at / get_viewport().get_visible_rect().size
	return Vector2(float(p.x > 1.0 - EDGE) - float(p.x < EDGE), float(p.y > 1.0 - EDGE) - float(p.y < EDGE))


func _over_panel(at: Vector2) -> bool:
	for c: Node in _root.get_children():
		if c is Control and (c as Control).visible and (c as Control).get_global_rect().has_point(at):
			return true
	return false


func _inside(p: Vector3) -> Vector3:
	var lim: float = float(world.field.radius + 1) * world.field.hex_size * 1.75 if not _globe() else 150.0
	return Vector3(clampf(p.x, -lim, lim), 0.0, clampf(p.z, -lim, lim))


## The tile under a point of the screen becomes the cursor's.
func _point_at(at: Vector2) -> void:
	var cam3d: Camera3D = get_viewport().get_camera_3d()
	if cam3d == null or _over_panel(at):
		return
	var inv: Transform3D = _space().global_transform.affine_inverse()
	var from: Vector3 = inv * cam3d.project_ray_origin(at)
	var dir: Vector3 = inv.basis * cam3d.project_ray_normal(at)
	var hit := Vector3.ZERO
	var y: float = 0.0
	for i: int in 3:  # the ground is not flat: again at the height found there
		if dir.y > -0.02 or from.y <= y:
			return
		hit = from + dir * ((y - from.y) / dir.y)
		if hit.distance_to(from) > POINT_MAX_M:
			return
		y = decor.ground_y(hit) if _globe() else 0.0
	_cursor_pos = _inside(hit)
	_update_cell(false)


func _click(mb: InputEventMouseButton) -> void:
	if not mb.pressed:
		return
	match mb.button_index:
		MOUSE_BUTTON_LEFT:
			_point_at(mb.position)
			if decor.item_at(cell) >= 0:
				pick_up()
			else:
				try_place()
		MOUSE_BUTTON_RIGHT:
			close()
		MOUSE_BUTTON_MIDDLE:
			_turn()
		MOUSE_BUTTON_WHEEL_UP:
			_step(-1)
		MOUSE_BUTTON_WHEEL_DOWN:
			_step(1)


func _step(by: int) -> void:
	sel = wrapi(sel + by, 0, Decor.type_ids().size())
	Audio.play("click", 1.0, -8.0)
	_refresh()


func _turn() -> void:
	rot = (rot + 1) % 4
	Audio.play("click", 1.3, -8.0)
	_refresh()


## Moves the cursor to a cell directly (dev hooks, tests, the autoplay bot).
func move_to(c: Vector2i) -> void:
	_cursor_pos = Vector3((c.x + 0.5) * Decor.grid(), 0.0, (c.y + 0.5) * Decor.grid())
	_update_cell(true)


func _update_cell(force: bool) -> void:
	var c: Vector2i = Decor.cell_at(_cursor_pos)
	if c == cell and not force:
		return
	cell = c
	_refresh()


func _refresh() -> void:
	if not is_open:
		return
	var t: String = type_id()
	if _ghost_type != t:
		if _ghost:
			_ghost.queue_free()
		_ghost = DecorProps.build(t)
		_ghost.name = "GardenGhost"
		for sb: Node in _ghost.find_children("*", "StaticBody3D", true, false):
			sb.queue_free()
		for l: Node in _ghost.find_children("*", "Light3D", true, false):
			l.queue_free()
		_space().add_child(_ghost)
		_ghost_type = t
	var why: String = decor.place_block_reason(t, cell, rot)
	var buy: String = Decor.buy_block_reason(t)
	var mat: StandardMaterial3D = _ok_mat if why == "" and buy == "" else _bad_mat
	for mi: Node in _ghost.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).material_override = mat
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p: Vector3 = Decor.center_of(t, cell, rot)
	if world.get("layout") != null and world.layout:
		p.y = clampf(world.layout.height_at(p.x, p.z), 0.0, 0.3)
	_ghost.position = p + Vector3(0, 0.02, 0)
	_ghost.rotation.y = rot * PI * 0.5
	if _globe():  # [orbB]
		p.y = decor.ground_y(p)
		_ghost.transform = Transform3D(decor.up_basis(p) * Basis(Vector3.UP, rot * PI * 0.5), p + Vector3(0, 0.02, 0))
	_draw_tiles(t, why == "")
	var d: Dictionary = Decor.def(t)
	var ids: Array[String] = Decor.type_ids()
	_name.text = tr(str(d.get("name", t)))
	_count.text = "%d / %d" % [wrapi(sel, 0, ids.size()) + 1, ids.size()]
	_info.text = tr(str(d.get("desc", "")))
	_price.set_cost(Decor.cost(t))
	_charm.text = tr("charm +%.1f") % float(d.get("charm", 0.0))
	var under: int = decor.item_at(cell)
	if under >= 0:
		_reason.text = tr("Here: %s") % tr(str(Decor.def(str(decor.items[under]["t"])).get("name", "")))
	else:
		_reason.text = why if why != "" else buy
	_reason.visible = _reason.text != ""
	_title.text = tr("Charm %.1f. Plants here grow %.1f%% faster.") % [decor.charm(), Decor.charm_bonus(decor.charm()) * 100.0]
	_keys.visible = not _by_pointer()
	_hint.visible = _by_pointer()


func _draw_tiles(t: String, ok: bool) -> void:
	if _tiles == null or not is_instance_valid(_tiles):
		_tiles = MultiMeshInstance3D.new()
		_tiles.name = "GardenTiles"
		_tiles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var q := PlaneMesh.new()
		q.size = Vector2(0.92, 0.92) * Decor.grid()
		mm.mesh = q
		_tiles.multimesh = mm
		_tiles.material_override = _tile_mat
		_space().add_child(_tiles)
	_tiles.visible = true
	_tile_mat.albedo_color = Color(0.7, 1.0, 0.75, 0.3) if ok else Color(1.0, 0.5, 0.4, 0.3)
	var cells: Array[Vector2i] = Decor.footprint(t, cell, rot)
	_tiles.multimesh.instance_count = cells.size()
	for i: int in cells.size():
		var c: Vector2i = cells[i]
		var p := Vector3((c.x + 0.5) * Decor.grid(), 0.0, (c.y + 0.5) * Decor.grid())
		if world.get("layout") != null and world.layout:
			p.y = clampf(world.layout.height_at(p.x, p.z), 0.0, 0.3)
		if _globe():  # [orbB]
			p.y = decor.ground_y(p)
		_tiles.multimesh.set_instance_transform(i, Transform3D(decor.up_basis(p) if _globe() else Basis(), p + Vector3(0, 0.04, 0)))
	_draw_crosses(not ok and Settings.show_shapes())


## The same tiles again, each with a cross lying on it.
func _draw_crosses(on: bool) -> void:
	if not is_instance_valid(_crosses):
		if not on:
			return
		_crosses = MultiMeshInstance3D.new()
		_crosses.name = "GardenCrosses"
		_crosses.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bar := PlaneMesh.new()
		bar.size = Vector2(1.05, 0.1) * Decor.grid()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for turn: float in [PI * 0.25, -PI * 0.25]:
			st.append_from(bar, 0, Transform3D(Basis(Vector3.UP, turn), Vector3(0, 0.02, 0)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = st.commit()
		_crosses.multimesh = mm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = UITheme.CREAM
		_crosses.material_override = mat
		_space().add_child(_crosses)
	_crosses.visible = on
	if not on:
		return
	var tiles: MultiMesh = _tiles.multimesh
	_crosses.multimesh.instance_count = tiles.instance_count
	for i: int in tiles.instance_count:
		_crosses.multimesh.set_instance_transform(i, tiles.get_instance_transform(i))


## Place the selected decoration at the cursor. Returns true if it went down.
func try_place() -> bool:
	var t: String = type_id()
	var why: String = decor.place_block_reason(t, cell, rot)
	if why == "":
		why = Decor.buy_block_reason(t)
	if why != "":
		EventBus.toast.emit(why, "info")
		Audio.play("buzz", 1.2, -10.0)
		return false
	decor.place(t, cell, rot)
	if world.get("wren") != null and int(GameState.stats.get("decor_placed", 0)) in [1, 10, 25]:
		world.wren.say("garden_place", 1.0, true)
	_refresh()
	return true


## Pick up the decoration under the cursor (refunded) and select it, ready to put down elsewhere.
func pick_up() -> bool:
	var i: int = decor.item_at(cell)
	if i < 0:
		return false
	var it: Dictionary = decor.remove(i)
	rot = int(it.get("r", 0))
	select(str(it["t"]))
	Audio.play("whoosh", 1.3, -8.0, 0.04, "menu")
	EventBus.toast.emit(tr("Picked up: %s. Put it down somewhere else, or leave it in storage.") % tr(str(Decor.def(str(it["t"])).get("name", ""))), "hint")
	_refresh()
	return true


## The wheel (two fingers on a trackpad) goes through the decorations, before the camera zooms on it.
func _input(event: InputEvent) -> void:
	if not is_open or get_tree().paused:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.is_pressed():
			_step(1 if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	elif event is InputEventPanGesture:
		_swipe += (event as InputEventPanGesture).delta.y
		if absf(_swipe) >= 2.0:
			_step(1 if _swipe > 0.0 else -1)
			_swipe = 0.0
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseButton and _by_pointer():
		_click(event as InputEventMouseButton)
		get_viewport().set_input_as_handled()
		return
	var used: bool = true
	if Settings.just_pressed(event, "interact"):
		try_place()
	elif Settings.just_pressed(event, "cube"):
		_turn()
	elif Settings.just_pressed(event, "tool_water"):
		_step(1)
	elif Settings.just_pressed(event, "tool_plant"):
		_step(-1)
	elif Settings.just_pressed(event, "scoop"):
		pick_up()
	elif Settings.just_pressed(event, "drop") or Settings.just_pressed(event, "pause") or Settings.just_pressed(event, "open_juno") or Settings.just_pressed(event, "ui_cancel"):
		close()
	elif Settings.just_pressed(event, "open_globe") or Settings.just_pressed(event, "tool_scoop"):
		pass  # swallowed while placing
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()


## Something else has the screen or the camera: a rocket flight (leaving Garden Mode gave Lumi the
## keys back in the air), the map, the rocket's list.
func _taken() -> bool:
	if world.get("launching") == true:
		return true
	var so := world.get("orbit") as SliceOrbit
	if so == null:
		return false
	return so.overlay_open() or (so.sites != null and so.sites.hop != null and so.sites.hop.flying)


# --- [orbB] The globe: the placer works in the decor's hub frame; the camera is the SphereCam ----

func _globe() -> bool:
	return world != null and world.get("orbit") != null


## Where the cursor, ghost and tiles live: the decor's frame on the globe, the world on the flat.
func _space() -> Node3D:
	return decor if _globe() else world


func _cam() -> Object:
	return world.cam if world.get("cam") != null else (world.orbit as SliceOrbit).cam


## The camera's heading in the space the cursor moves in.
func _cam_yaw() -> float:
	if not _globe():
		return world.cam.yaw
	var cam3d: Camera3D = get_viewport().get_camera_3d()
	if cam3d == null:
		return 0.0
	var f: Vector3 = decor.global_basis.inverse() * -cam3d.global_basis.z
	return atan2(-f.x, -f.z)


## The frame moved to another hub (or slept): a new decor, or none.
func set_decor(d: Decor) -> void:
	if is_open:
		close()
	decor = d
	_cursor = null
	_ghost = null
	_ghost_type = ""
	_tiles = null
