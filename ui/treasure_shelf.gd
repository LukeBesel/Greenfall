class_name TreasureShelf
extends RefCounted
## The Keepsakes "Treasures" tab (ui/extras_panel.gd): the things Lumi found and keeps
## (story/treasures.gd, data/treasures.json). Left, a shelf of cards, one per base: a found
## treasure turns slowly in its own little light, a missing one is a dark shape with the base it
## hides in. Right, the chosen one: larger, its name, where it was found and its note. When a
## planet's set is complete its letter can be read again here.

const CARD := Vector2(192, 180)
const BIG := Vector2(300, 230)
const LABEL_COL := UITheme.MUTED
## The small pictures of the Codex, drawn once from the models (tools/treasure_pictures.gd).
const PICTURES: Array[String] = ["tin_rocket", "seed_tin", "work_whistle", "hand_radio", "ride_token", "harmonica",
	"lunch_tin", "shift_tally", "dust_goggles", "keeper_log", "oil_can", "headset",
	"thermos", "mitten", "pocket_thermometer", "approved_stamp", "adding_roll", "name_plate"]
const PICTURE_PX: int = 192
const PICTURE_COLS: int = 6
const PICTURE_SHEET: String = "res://ui/treasure_pictures.png"

static var selected: String = ""
static var shown: String = ""  # the planet on the shelf ("": where Lumi is)


static func _t(s: String) -> String:
	return TranslationServer.translate(s)


## A treasure's picture; a plain shape in one dim colour while it is missing.
static func picture(kind: String, have: bool, px: float) -> Control:
	var i: int = PICTURES.find(kind)
	if i < 0 or not ResourceLoader.exists(PICTURE_SHEET):
		return CollectIcon.new("box", have, UITheme.ICE, px)
	var at := AtlasTexture.new()
	at.atlas = load(PICTURE_SHEET)
	at.region = Rect2(Vector2(i % PICTURE_COLS, floori(float(i) / PICTURE_COLS)) * PICTURE_PX, Vector2.ONE * PICTURE_PX).grow(-16.0)
	var view := TextureRect.new()
	view.texture = at
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.custom_minimum_size = Vector2(px, px)
	view.size = Vector2(px, px)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not have:
		if _shape == null:
			var code := Shader.new()
			code.code = "shader_type canvas_item;\nuniform vec4 ink : source_color;\nvoid fragment() { COLOR = vec4(ink.rgb, ink.a * texture(TEXTURE, UV).a); }"
			_shape = ShaderMaterial.new()
			_shape.shader = code
			_shape.set_shader_parameter("ink", Color(0.27, 0.36, 0.42, 0.95))
		view.material = _shape
	return view


static var _shape: ShaderMaterial


static func build(panel: Node, body: Control, set_first: Callable, rebuild: Callable) -> void:
	var here: String = _shown_planet()
	var view: Vector2 = body.get_viewport_rect().size
	var roomy: bool = view.x >= 1000.0
	var tall: bool = view.y >= 860.0
	var tabs: Array[String] = shelf_planets(here)
	var pid: String = shown if shown in tabs else here
	var items: Array = Treasures.list(pid)
	var others: Array = Treasures.others(pid)
	if selected == "" or Treasures.planet_of(selected) != pid:
		var kept := _kept_here(pid)
		selected = str(kept.back()) if not kept.is_empty() else ""
		if selected == "" and not items.is_empty():
			selected = str(items[0]["id"])
	# Left: the shelf.
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", _glass(16))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(_scrolled(lv))
	if tabs.size() > 1:  # a row of worlds once Lumi has finds on more than one
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 8)
		lv.add_child(row)
		for t_pid: String in tabs:
			var pb := Button.new()
			pb.text = "%s  %d/%d" % [Tunes.planet_name(t_pid), _kept_here(t_pid).size(), Treasures.all(t_pid).size()]
			pb.custom_minimum_size = Vector2(0, 30)
			pb.add_theme_font_size_override("font_size", 14)
			Inst.tab(pb, t_pid == pid)
			pb.pressed.connect(func() -> void:
				Audio.play("click", 1.0, -8.0)
				shown = t_pid
				selected = ""
				rebuild.call())
			row.add_child(pb)
	var head := HBoxContainer.new()
	lv.add_child(head)
	var owner_: String = str(Treasures.planet_cfg(pid).get("owner", ""))
	var t: Label = UITheme.label((_t("%s's things") % owner_.get_slice(" ", 0)).to_upper() if owner_ != "" else _t("TREASURES"), 14, LABEL_COL)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UITheme.label(_t("%d of %d found") % [Treasures.found_on(pid), Treasures.total_on(pid)], 14, UITheme.GREEN if Treasures.set_done(pid) else LABEL_COL))
	var high: float = 240.0 if tall and roomy else CARD.y
	_grid(lv, pid, items, 3 if roomy else 2, set_first, rebuild, high)
	if not others.is_empty():
		var tally: Vector2i = Treasures.others_tally(pid)
		var row2 := HBoxContainer.new()
		lv.add_child(row2)
		var t2: Label = UITheme.label(_t("Left behind by others").to_upper(), 14, LABEL_COL)
		t2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(t2)
		row2.add_child(UITheme.label(_t("%d of %d found") % [tally.x, tally.y], 14, UITheme.GREEN if tally.x >= tally.y else LABEL_COL))
		_grid(lv, pid, others, 3 if roomy else 2, set_first, rebuild, high)
	var turned_up: Vector2i = Treasures.crew_tally(pid)
	if turned_up.x > 0:  # the row opens with the crew's first find
		var row3 := HBoxContainer.new()
		lv.add_child(row3)
		var t3: Label = UITheme.label(_t("Turned up by the crew").to_upper(), 14, LABEL_COL)
		t3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row3.add_child(t3)
		row3.add_child(UITheme.label(_t("%d of %d found") % [turned_up.x, turned_up.y], 14, UITheme.GREEN if turned_up.x >= turned_up.y else LABEL_COL))
		_grid(lv, pid, Treasures.crew(pid), 3 if roomy else 2, set_first, rebuild, high)
	# Right: the chosen treasure.
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", _glass(16))
	right.custom_minimum_size = Vector2(332 if roomy else 272, 0)
	body.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_scrolled(rv))
	var d0: Dictionary = Treasures.def(selected)
	if d0.is_empty():
		rv.add_child(_wrap(_t("Clear the trash near a base and look for a glint on the ground."), 14, UITheme.MUTED))
		return
	var have: bool = Treasures.is_found(selected)
	rv.add_child(_turntable(str(d0.get("kind", "")), (Vector2(BIG.x, 320) if tall else BIG) if roomy and view.y >= 600.0 else Vector2(240, 130), have, 0.22))
	rv.add_child(UITheme.label(_t(str(d0.get("name", ""))) if have else _t("Not found yet"), 20, UITheme.CREAM if have else UITheme.MUTED))
	var base: String = base_label(pid, site_of(d0), selected)
	if have:
		if d0.has("owner"):
			rv.add_child(UITheme.label(_t(str(d0["owner"])), 14, UITheme.CREAM))
		if base != "":
			rv.add_child(UITheme.label(_t("Found in %s") % base, 14, LABEL_COL))
		var note := PanelContainer.new()
		note.add_theme_stylebox_override("panel", UITheme.box(Color(0.93, 0.9, 0.82, 0.92), Color(0, 0, 0, 0), 0, 2, 12))
		rv.add_child(note)
		var nl: Label = _wrap(_t(str(d0.get("note", ""))), 15, Color(0.17, 0.16, 0.15))
		nl.add_theme_constant_override("outline_size", 0)  # ink on paper: no glow round the letters
		nl.add_theme_constant_override("shadow_outline_size", 0)
		nl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		nl.add_theme_constant_override("line_spacing", 3)
		note.add_child(nl)
	else:
		rv.add_child(_wrap(_t(str(d0.get("hint", ""))), 15, UITheme.MUTED))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(spacer)
	if Treasures.set_done(pid):
		var s: Dictionary = Treasures.planet_cfg(pid).get("set", {})
		rv.add_child(_wrap(_t(str(s.get("done", ""))), 15, UITheme.GREEN))
		var rb := Button.new()
		rb.text = _t("Read the letter")
		rb.custom_minimum_size = Vector2(0, 40)
		rb.pressed.connect(func() -> void:
			var w: Node = panel.get("world")
			var dv: Variant = w.get("doc_view") if w else null
			if dv:
				panel.call("close_panel")
				(dv as DocumentView).show_doc(Treasures.set_doc(pid)))
		rv.add_child(rb)


static func _grid(into: Control, pid: String, items: Array, cols: int, set_first: Callable, rebuild: Callable, height: float) -> void:
	var grid := GridContainer.new()
	grid.columns = cols  # (the panel builds again when the window changes)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	into.add_child(grid)
	for d: Dictionary in items:
		var b: Button = _card(pid, d, rebuild, height)
		grid.add_child(b)
		if str(d["id"]) == selected:
			set_first.call(b)


## The planet whose shelf shows: where Lumi is, else the first planet with treasures.
static func _shown_planet() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var so: Node = tree.get_first_node_in_group("hub_frame") if tree else null
	if so:
		var tr_: Node = so.get_node_or_null("Treasures")
		if tr_ and Treasures.total_on(str(tr_.get("planet"))) > 0:
			return str(tr_.get("planet"))
	var ps: Array[String] = Treasures.planets()
	return "verdance" if "verdance" in ps or ps.is_empty() else ps[0]


## The tab, its count and its opening card all include the crew row.
## Preserve pickup order, independent of which row each find belongs to.
static func _kept_here(pid: String) -> Array:
	var ids := Treasures.all(pid).map(func(d: Dictionary) -> String: return str(d["id"]))
	return Treasures.found_ids().filter(func(id: String) -> bool: return id in ids)


## The worlds the shelf can show: where Lumi is, and every world with a find on it (game order).
static func shelf_planets(here: String) -> Array[String]:
	var out: Array[String] = []
	for p: String in Treasures.planets():
		if p == here or not _kept_here(p).is_empty():
			out.append(p)
	if out.is_empty():
		out.append(here)
	return out


## The base a find belongs to. What the crew turns up has none of its own: the base it lay near,
## -1 as long as it has not turned up.
static func site_of(d: Dictionary) -> int:
	if d.has("site"):
		return int(d["site"])
	var spots: Variant = GameState.flags.get("treasure_spots")
	var spot: Variant = (spots as Dictionary).get(str(d["id"])) if spots is Dictionary else null
	return int((spot as Dictionary).get("hub", -1)) if spot is Dictionary else -1


## A base's name, or "Ochre, base 2" on a world without named bases ("" for no base, -1).
static func base_label(pid: String, site: int, id: String = "") -> String:
	if site < 0:
		return ""
	var n: String = HubPlan.hub_name(pid, site)
	if n == "" and id != "":
		n = Treasures.place(id)  # the base's town name, once Lumi has been there
	return n if n != "" else _t("%s, base %d") % [Tunes.planet_name(pid), site + 1]


static func _scrolled(c: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.add_child(c)
	return sc


static func _glass(pad: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = UITheme.row_box()
	sb.set_content_margin_all(pad)
	return sb


static func _card(pid: String, d: Dictionary, rebuild: Callable, height: float = CARD.y) -> Button:
	var id: String = str(d["id"])
	var have: bool = Treasures.is_found(id)
	var on: bool = id == selected
	var b := Button.new()
	b.custom_minimum_size = Vector2(CARD.x, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.set_meta("got", have)
	CodexScreen.dress(b, on)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 8
	vb.offset_right = -8
	vb.offset_top = 6
	vb.offset_bottom = -8
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)
	b.add_child(vb)
	var view: Control = _view(d, Vector2(CARD.x - 16, height - 66.0), have)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(view)
	var name_l: Label = UITheme.label(_t(str(d.get("name", ""))) if have else _t("Not found yet"), 15, UITheme.CREAM if have else UITheme.MUTED)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_l)
	var where: Label = UITheme.label(base_label(pid, site_of(d), id), 14, LABEL_COL)
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	where.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(where)
	b.pressed.connect(func() -> void:
		if have and Audio.has_sound("shelf_set"):
			Audio.play("shelf_set", 1.0, -8.0)  # [sound] a found thing set down on the shelf (PR 54)
		else:
			Audio.play("click", 1.0, -8.0)
		selected = id
		rebuild.call())
	return b


## What a card shows: the find's photograph, or its dark shape while it is missing.
static func _view(d: Dictionary, size: Vector2, have: bool) -> Control:
	var key: String = "treasure:" + str(d["id"])
	if not have or not CodexArt.has(key):
		return picture(str(d.get("kind", "")), have, size.y)
	var pic := TextureRect.new()
	pic.texture = CodexArt.picture(key)
	pic.custom_minimum_size = size
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	return pic


## A small lit stage with the model on it. Found: in its own colours, turning slowly (spin: turns
## per second; 0 holds still). Missing: a dark shape.
static func _turntable(kind: String, size: Vector2, have: bool, spin: float) -> Control:
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = size
	svc.stretch = true
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	sv.size = Vector2i(size)
	svc.add_child(sv)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.57, 0.6)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)
	var key := DirectionalLight3D.new()  # warm key from the upper left, as the game's sun
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = 1.25
	key.rotation_degrees = Vector3(-42, -38, 0)
	sv.add_child(key)
	var rim := DirectionalLight3D.new()  # a cool, soft rim from behind
	rim.light_color = Color(0.7, 0.8, 0.95)
	rim.light_energy = 0.45
	rim.rotation_degrees = Vector3(-20, 150, 0)
	sv.add_child(rim)
	var m: Node3D = TreasureProps.build(kind)
	var box: AABB = bounds(m)
	var span: float = maxf(box.size.length(), 0.12)
	m.position = -box.get_center()
	var holder := Node3D.new()
	holder.rotation_degrees = Vector3(0, -30, 0)
	holder.add_child(m)
	sv.add_child(holder)
	if not have:
		var dark := StandardMaterial3D.new()
		dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dark.albedo_color = Color(0.2, 0.28, 0.33)
		for c: Node in m.find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).material_override = dark
	var cam := Camera3D.new()
	cam.fov = 30.0
	var dist: float = span * 2.05 + 0.08
	cam.position = Vector3(0, dist * 0.42, dist)
	sv.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, 0, 0), Vector3.UP)
	if have and spin > 0.0:
		var a0: float = holder.rotation.y
		var tw := holder.create_tween().set_loops()
		tw.tween_method(func(a: float) -> void: holder.rotation.y = a, a0, a0 + TAU, 1.0 / spin)
	return svc


## The model's bounds in its own space (built, not yet in a tree).
static func bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first: bool = true
	for c: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var xf: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != null and p != root:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var b: AABB = xf * mi.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


static func _wrap(text: String, size: int, col: Color) -> Label:
	var l: Label = UITheme.label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
