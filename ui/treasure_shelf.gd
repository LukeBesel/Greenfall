class_name TreasureShelf
extends RefCounted
## The Keepsakes "Treasures" tab (ui/extras_panel.gd): the things Lumi found and keeps
## (story/treasures.gd, data/treasures.json). Left, a shelf of cards, one per base: a found
## treasure turns slowly in its own little light, a missing one is a dark shape with the base it
## hides in. Right, the chosen one: larger, its name, where it was found and its note. When a
## planet's set is complete its letter can be read again here.

const CARD := Vector2(196, 176)
const BIG := Vector2(300, 230)
const LABEL_COL := Color(0.62, 0.64, 0.64)

static var selected: String = ""
static var shown: String = ""  # the planet on the shelf ("": where Lumi is)


static func _t(s: String) -> String:
	return TranslationServer.translate(s)


static func build(panel: Node, body: Control, set_first: Callable, rebuild: Callable) -> void:
	var here: String = _shown_planet()
	var tabs: Array[String] = shelf_planets(here)
	var pid: String = shown if shown in tabs else here
	var items: Array = Treasures.list(pid)
	var others: Array = Treasures.others(pid)
	if selected == "" or Treasures.planet_of(selected) != pid:
		selected = ""
		for d: Dictionary in items + others:  # start on the newest find, else the first card
			if Treasures.is_found(str(d["id"])):
				selected = str(d["id"])
		if selected == "" and not items.is_empty():
			selected = str(items[0]["id"])
	# Left: the shelf.
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", UITheme.box(UITheme.CARD_BG, Color(1, 1, 1, 0.06), 1, 8, 16))
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	left.add_child(lv)
	if tabs.size() > 1:  # a row of worlds once Lumi has finds on more than one
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		lv.add_child(row)
		for t_pid: String in tabs:
			var pb := Button.new()
			pb.text = "%s  %d/%d" % [Tunes.planet_name(t_pid), Treasures.found_on(t_pid) + Treasures.others_tally(t_pid).x, Treasures.all(t_pid).size()]
			pb.custom_minimum_size = Vector2(0, 30)
			pb.add_theme_font_size_override("font_size", 13)
			var on: bool = t_pid == pid
			pb.add_theme_stylebox_override("normal", UITheme.box(Color(0.2, 0.15, 0.07, 0.9) if on else UITheme.TEAL, UITheme.GOLD if on else Color(1, 1, 1, 0.08), 1, 5, 8))
			pb.add_theme_color_override("font_color", UITheme.GOLD if on else UITheme.CREAM)
			pb.pressed.connect(func() -> void:
				Audio.play("click", 1.0, -8.0)
				shown = t_pid
				selected = ""
				rebuild.call())
			row.add_child(pb)
	var head := HBoxContainer.new()
	lv.add_child(head)
	var owner_: String = str(Treasures.planet_cfg(pid).get("owner", ""))
	var t: Label = UITheme.label((_t("%s's things") % owner_.get_slice(" ", 0)).to_upper() if owner_ != "" else _t("TREASURES"), 13, LABEL_COL)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UITheme.label(_t("%d of %d found") % [Treasures.found_on(pid), Treasures.total_on(pid)], 13, UITheme.GOLD if Treasures.set_done(pid) else LABEL_COL))
	var into: VBoxContainer = lv
	if not others.is_empty():  # one to every later base: more than fits
		var scroll := ScrollContainer.new()
		scroll.follow_focus = true
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		lv.add_child(scroll)
		into = VBoxContainer.new()
		into.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		into.add_theme_constant_override("separation", 12)
		scroll.add_child(into)
	_grid(into, pid, items, set_first, rebuild)
	if not others.is_empty():
		var tally: Vector2i = Treasures.others_tally(pid)
		var row2 := HBoxContainer.new()
		into.add_child(row2)
		var t2: Label = UITheme.label(_t("Left behind by others").to_upper(), 13, LABEL_COL)
		t2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(t2)
		row2.add_child(UITheme.label(_t("%d of %d found") % [tally.x, tally.y], 13, UITheme.GOLD if tally.x >= tally.y else LABEL_COL))
		_grid(into, pid, others, set_first, rebuild)
	var by_crew: Array = Treasures.crew(pid)
	if Treasures.crew_tally(pid).x > 0:  # the row opens with the crew's first find
		var turned_up: Vector2i = Treasures.crew_tally(pid)
		var row3 := HBoxContainer.new()
		into.add_child(row3)
		var t3: Label = UITheme.label(_t("Turned up by the crew").to_upper(), 13, LABEL_COL)
		t3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row3.add_child(t3)
		row3.add_child(UITheme.label(_t("%d of %d found") % [turned_up.x, turned_up.y], 13, UITheme.GOLD if turned_up.x >= turned_up.y else LABEL_COL))
		_grid(into, pid, by_crew, set_first, rebuild)
	# Right: the chosen treasure.
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", UITheme.box(Color(0.07, 0.075, 0.08, 0.96), Color(1, 1, 1, 0.06), 1, 8, 16))
	right.custom_minimum_size = Vector2(340, 0)
	body.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	var d0: Dictionary = Treasures.def(selected)
	if d0.is_empty():
		rv.add_child(_wrap(_t("Nothing to show yet."), 14, UITheme.MUTED))
		return
	var have: bool = Treasures.is_found(selected)
	rv.add_child(_turntable(str(d0.get("kind", "")), BIG, have, 0.22))
	rv.add_child(UITheme.label(_t(str(d0.get("name", ""))) if have else _t("Not found yet"), 20, UITheme.CREAM if have else UITheme.MUTED))
	var base: String = base_label(pid, int(d0.get("site", 0)), selected)
	if have:
		if d0.has("owner"):
			rv.add_child(UITheme.label(_t(str(d0["owner"])), 13, UITheme.CREAM))
		rv.add_child(UITheme.label(_t("Found in %s") % base, 12, LABEL_COL))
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
		rv.add_child(_wrap(_t(str(d0.get("hint", ""))), 14, UITheme.MUTED))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(spacer)
	if Treasures.set_done(pid):
		var s: Dictionary = Treasures.planet_cfg(pid).get("set", {})
		rv.add_child(_wrap(_t(str(s.get("done", ""))), 13, UITheme.GOLD))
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


static func _grid(into: Control, pid: String, items: Array, set_first: Callable, rebuild: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	into.add_child(grid)
	for d: Dictionary in items:
		var b: Button = _card(pid, d, rebuild)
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


## The worlds the shelf can show: where Lumi is, and every world with a find on it (game order).
static func shelf_planets(here: String) -> Array[String]:
	var out: Array[String] = []
	for p: String in Treasures.planets():
		if p == here or Treasures.found_on(p) + Treasures.others_tally(p).x > 0:
			out.append(p)
	if out.is_empty():
		out.append(here)
	return out


## A base's name, or "Ochre, base 2" on a world without named bases.
static func base_label(pid: String, site: int, id: String = "") -> String:
	var n: String = HubPlan.hub_name(pid, site)
	if n == "" and id != "":
		n = Treasures.place(id)  # the base's town name, once Lumi has been there
	return n if n != "" else _t("%s, base %d") % [Tunes.planet_name(pid), site + 1]


static func _card(pid: String, d: Dictionary, rebuild: Callable) -> Button:
	var id: String = str(d["id"])
	var have: bool = Treasures.is_found(id)
	var on: bool = id == selected
	var b := Button.new()
	b.custom_minimum_size = CARD
	b.focus_mode = Control.FOCUS_ALL
	var bg: Color = Color(0.11, 0.115, 0.12, 0.95) if have else Color(0.075, 0.08, 0.085, 0.95)
	var edge: Color = UITheme.GOLD if on else Color(1, 1, 1, 0.07)
	b.add_theme_stylebox_override("normal", UITheme.box(bg, edge, 1, 6, 8))
	b.add_theme_stylebox_override("hover", UITheme.box(bg.lightened(0.06), UITheme.GOLD if on else Color(1, 1, 1, 0.2), 1, 6, 8))
	b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 1, 6, 8))
	b.add_theme_stylebox_override("pressed", UITheme.box(bg, UITheme.GOLD, 1, 6, 8))
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 8
	vb.offset_right = -8
	vb.offset_top = 6
	vb.offset_bottom = -8
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)
	b.add_child(vb)
	var view: Control = _view(d, Vector2(CARD.x - 16, 118), have, on)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(view)
	var name_l: Label = UITheme.label(_t(str(d.get("name", ""))) if have else "?", 14, UITheme.CREAM if have else UITheme.MUTED)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_l)
	var where: Label = UITheme.label(base_label(pid, int(d.get("site", 0)), id), 11, LABEL_COL)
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


## What a card shows. The set stands there as models; the many things of others are photographs,
## and a plain card while they are missing.
static func _view(d: Dictionary, size: Vector2, have: bool, on: bool) -> Control:
	var key: String = "treasure:" + str(d["id"])
	if not d.has("owner") or not CodexArt.has(key):
		return _turntable(str(d.get("kind", "")), size, have, 0.16 if on else 0.0)
	var pic := TextureRect.new()
	pic.custom_minimum_size = size
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if have:
		pic.texture = CodexArt.picture(key)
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
		dark.albedo_color = Color(0.17, 0.18, 0.19)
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
