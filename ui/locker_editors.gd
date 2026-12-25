class_name LockerEditors
extends RefCounted
## [ui7] The Locker's Bots and Rocket sections, both in the workbench's list + detail pattern
## (ui/list_detail.gd), with a turning 3D preview in the detail panel.
##   Bots:   pick a robot type, then a Lumi look, Builder parts, fleet livery and glow.
##           Every robot of the type wears it, new ones too.
##   Rocket: the ship's hull paint, trim and engine glow (systems/ship_style.gd).
## Locked models use a masked preview and show the goal before equipping.

const Studio := preload("res://ui/locker_studio.gd")
const WardrobeList := preload("res://ui/locker_list.gd")

# l10n:begin
const BOT_CATS: Array = [["theme", "Look"], ["parts", "Parts"], ["paint", "Paint"], ["glow", "Glow"]]
const SHIP_CATS: Array = [["paints", "Paint"], ["trims", "Trim"], ["glows", "Glow"]]
# l10n:end


static func _tr(s: String) -> String:
	return TranslationServer.translate(s)


## Robot types you can design: researched or already built.
static func bot_types(fleet: Fleet) -> Array[String]:
	var out: Array[String] = []
	for rid: String in Economy.robot_order:
		if (Research.robot_unlocked(rid) and PlanetRobots.allowed_here(rid)) or (fleet and fleet.count(rid) > 0):
			out.append(rid)
	return out


# --- Bots -----------------------------------------------------------------------------------

class BotEditor extends VBoxContainer:
	var world: Node
	var fleet: Fleet
	var _type: String = ""
	var _chips: HFlowContainer
	var _ld: ListDetail
	var modules: bool = false  # [ui7] floating glass modules (ui/holo_frame.gd)

	func _ready() -> void:
		add_theme_constant_override("separation", HoloFrame.GAP if modules else 8)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		if fleet == null and world:
			fleet = world.get("fleet") as Fleet
		_chips = HFlowContainer.new()
		_chips.add_theme_constant_override("h_separation", 6)
		if modules:
			var cm: PanelContainer = HoloFrame.module(6)
			add_child(cm)
			cm.add_child(_chips)
		else:
			add_child(_chips)
		_ld = WardrobeList.new()
		_ld.world = world
		_ld.modules = modules
		_ld.categories = LockerEditors.BOT_CATS
		_ld.provider = func() -> Array: return LockerEditors.bot_rows(fleet, _type)
		_ld.counter = _job_caption
		refresh_types()
		add_child(_ld)

	func _job_caption() -> String:
		if _type == "":
			return ""
		var label := tr(str(Economy.robots[_type].get("name", _type)))
		var mark := Economy.tier_name(fleet.tier_of(_type) if fleet else 0)
		if fleet == null or fleet.tier_of(_type) == 0:
			return mark + "   ·   " + tr("Too rusty to paint until %s") % Economy.tier_name(1)
		return mark + "   ·   " + tr("Every %s wears this") % label

	func refresh_types() -> void:
		var types := LockerEditors.bot_types(fleet)
		for child: Node in _chips.get_children():
			_chips.remove_child(child)
			child.queue_free()
		if not _type in types:
			_type = types[0] if not types.is_empty() else ""
		for rid: String in types:
			var b := Button.new()
			b.text = TranslationServer.translate(str(Economy.robots[rid].get("name", rid)))
			b.custom_minimum_size = Vector2(106, 36)
			b.add_theme_font_size_override("font_size", 16)
			b.set_meta("type", rid)
			b.pressed.connect(func() -> void: set_type(rid))
			_chips.add_child(b)
		_style_chips()
		_ld.select_id("theme_" + RobotDesign.theme_for(_type))

	func set_type(rid: String) -> void:
		if rid == _type or rid not in LockerEditors.bot_types(fleet):
			return
		_type = rid
		Audio.play("click", 1.1, -8.0)
		_style_chips()
		_ld._sel = ""
		_ld.refresh(true)

	func _style_chips() -> void:
		for b: Node in _chips.get_children():
			var on: bool = str(b.get_meta("type")) == _type
			Inst.tab(b as Button, on)

	func first_button() -> Button:
		return _ld.first_button() if _ld else null


static func _bot_preview(type_id: String, parts: Dictionary, tier: int, change: Dictionary = {}) -> Control:
	var pv := Studio.new()
	var model := Node3D.new()
	model.rotation.y = PI - 0.55  # a three-quarter front view even when the turntable is off
	pv.set_model(model)
	var v := RobotVisual.new()
	pv.robot = v
	v._lod_t = INF  # display stand only, no ground probes or far mesh in the studio
	model.add_child(v)
	var look: String = str(Economy.robot_tiers[clampi(tier, 0, Economy.robot_tiers.size() - 1)].get("look", "salvage"))
	v.build(type_id, look, str(change.get("theme", "@worn")))
	# The flight ring composites over real terrain only. On transparent glass
	# the additive spill and its contact plane leave a rectangular matte.
	if is_instance_valid(v._ground):
		v._ground.hide()
	RobotKit.fit(v, parts, str(Economy.robots.get(type_id, {}).get("role", "clean")))
	RobotDesign.apply_glow(v, str(change.get("glow", RobotDesign.of(type_id).get("glow", ""))))
	var lid: String = str(change.get("livery", RobotDesign.livery_for(type_id)))
	if lid != "":
		var livery := Liveries.build(lid)
		if livery:
			model.add_child(livery)
	var top := BotBadge.top_of(model)
	pv.stage(maxf(2.7, top * 2.1), top * 0.43, 1.05, 0.4)
	return pv


static func _locked_look(cat: String, id: String, goal: String, type_id: String, tier: int) -> Dictionary:
	var hint := _tr("Build the Locker at the workbench, then open it in the yard.")
	var label := ""
	var progress := 0.0
	if LockerCabinet.owned():
		hint = Designs.unlock_text(goal)
		label = Designs.progress_text(goal)
		progress = Designs.progress(goal)
	return {"id": cat + "_" + id, "cat": cat, "name": _tr(LumiStyle.LOCKED_NAME),
		"custom_id": "shadow_%s_%d_%s" % [type_id,tier,cat],
		"custom": func(_w: Node) -> Control:
			var studio := LockerEditors._bot_preview(type_id, {}, tier) as Studio
			studio.shadow()
			return studio,
		"state": "locked", "requires": hint,
		"progress": progress, "progress_label": label}


static func _owned_look(fleet: Fleet, type_id: String, tier: int, cat: String, id: String, title: String, worn: bool, desc: String = "") -> Dictionary:
	tier = maxi(tier, 1)  # garbage can't be painted: a colour is shown as it will look after the first upgrade
	var slot := "livery" if cat == "paint" else cat
	var change := {}
	change[slot] = id
	var item := {"id": cat + "_" + id, "cat": cat, "icon": "star", "name": title, "desc": desc,
		"state": "busy" if worn else "ready", "tag": _tr("WORN") if worn else _tr("OWNED"),
		"price": {}, "wearable": true, "purchase_sound": false,
		"custom_id": "%s_%d_%s_%s" % [type_id, tier, cat, id],
		"custom": func(_w: Node) -> Control: return LockerEditors._bot_preview(type_id, RobotDesign.parts(type_id), tier, change)}
	if cat == "theme" and PatchModel.VARIANTS.has(id):
		var palette: Dictionary = PatchModel.VARIANTS[id]
		item["swatch"] = [palette["paint"], palette["accent"], palette["glow"]]
	elif cat == "glow" and id != "":
		item["swatch"] = [RobotDesign.glow_color(id)]
	if not worn:
		item["action"] = _tr("Wear it")
		item["act"] = func() -> bool:
			if not LockerCabinet.owned():
				return false
			if slot == "theme":
				return RobotDesign.set_theme(fleet, type_id, id)
			return RobotDesign.set_field(fleet, type_id, slot, id)
	return item


static func bot_rows(fleet: Fleet, type_id: String) -> Array:
	var out: Array = []
	if type_id == "":
		return out
	var tier: int = fleet.tier_of(type_id) if fleet else 0
	var cur: Dictionary = RobotDesign.parts(type_id)
	var theme := RobotDesign.theme_for(type_id)
	out.append(_owned_look(fleet, type_id, tier, "theme", "", _tr("Stock"), theme == ""))
	for id: String in Designs.ids():
		if not RobotDesign.theme_unlocked(id):
			out.append(_locked_look("theme", id, id, type_id, tier))
			continue
		var design := Designs.def(id)
		out.append(_owned_look(fleet, type_id, tier, "theme", id, _tr(str(design["name"])), id == theme, _tr(str(design["tagline"])) + " · " + Designs.crew_text()))
	# Parts: what you own, plus what you can unlock now (cost only); locked ones stay hidden.
	for slot: String in RobotBuilder.SLOTS:
		for p: Dictionary in RobotBuilder.parts_for_slot(slot):
			var id: String = str(p["id"])
			if not LockerCabinet.owned() or not RobotBuilder.fits(id, type_id):
				continue
			var owned: bool = RobotBuilder.count(id) > 0
			var why: String = "" if owned else RobotBuilder.get_block_reason(id)
			var buyable: bool = not owned and RobotBuilder.source_kind(id) in ["craft", "haggle", "research", "set"] and RobotBuilder.locked_research(id) == ""
			if not owned and not buyable:
				continue
			var worn: bool = str(cur.get(slot, "")) == id
			var src: Dictionary = p.get("source", {})
			var price: Dictionary = {} if owned else {"cubes": float(src.get("cubes", 0)), "parts": RobotBuilder.craft_parts(id) if RobotBuilder.source_kind(id) != "haggle" else float(src.get("parts", 0))}
			var cand: Dictionary = cur.duplicate()
			cand[slot] = id
			var it: Dictionary = {"id": "part_" + id, "cat": "parts", "icon": "star", "name": "%s: %s" % [RobotBuilder.slot_name(slot), _tr(str(p.get("name", id)))],
				"desc": RobotBuilder.part_text(id, type_id), "price": price, "table": [], "requires": "",
				"custom_id": "%s_%d_part_%s_%d" % [type_id, tier, id, cur.hash()], "wearable": owned, "purchase_sound": not owned,
				"custom": func(_w: Node) -> Control: return LockerEditors._bot_preview(type_id, cand, tier)}
			if worn:
				it["state"] = "ready"
				it["tag"] = _tr("WORN")
				it["action"] = _tr("Take it off")
				it["act"] = func() -> bool: return RobotDesign.set_part(fleet, type_id, slot, "") == ""
			elif owned:
				it["state"] = "ready"
				it["tag"] = _tr("OWNED")
				it["action"] = _tr("Wear it")
				it["act"] = func() -> bool: return RobotDesign.set_part(fleet, type_id, slot, id) == ""
			else:
				it["state"] = "ready" if why == "" else "short"
				it["action"] = _tr("Unlock and wear")
				it["act"] = func() -> bool: return RobotBuilder.obtain(id) == "" and RobotDesign.set_part(fleet, type_id, slot, id) == ""
			out.append(it)
	# Paint: the fleet liveries you've won (none = plain).
	var cur_l: String = RobotDesign.livery_for(type_id)
	var paints: Array = [["", _tr("Plain"), ""]]
	for l: Dictionary in Contracts.shop():
		if str(l.get("id", "")) in Contracts.owned():
			paints.append([str(l["id"]), _tr(str(l.get("name", ""))), _tr(str(l.get("desc", ""))), Color.html(str(l.get("color", "#dfdfdf")))])
	for pnt: Array in paints:
		var lid: String = str(pnt[0])
		var paint := _owned_look(fleet, type_id, tier, "paint", lid, str(pnt[1]), lid == cur_l, str(pnt[2]))
		if pnt.size() > 3:
			paint["swatch"] = [pnt[3]]
		out.append(paint)
	# Glow: the light strips' colour.
	var cur_g: String = str(RobotDesign.of(type_id).get("glow", ""))
	var glows: Array = [["", _tr("Stock")]]
	for g: Array in RobotDesign.GLOWS:
		glows.append([str(g[0]), _tr(str(g[1]))])
	for g: Array in glows:
		var gid: String = str(g[0])
		if gid != "" and gid != cur_g and not RobotDesign.theme_unlocked(RobotDesign.GLOW_THEMES[gid]):
			out.append(_locked_look("glow", gid, RobotDesign.GLOW_THEMES[gid], type_id, tier))
		else:
			out.append(_owned_look(fleet, type_id, tier, "glow", gid, str(g[1]), gid == cur_g))
	return out


# --- Rocket ---------------------------------------------------------------------------------

static func _ship_preview(slot: String, id: String) -> Control:
	var pv := Studio.new()
	# ShipModel reads the current finish while it builds. Give it a temporary copy
	# so browsing a paint never mutates the saved dictionary or the actual ship.
	var before: Variant = GameState.flags.get("ship_style")
	GameState.flags["ship_style"] = before.duplicate(true) if before is Dictionary else {}
	ShipStyle.st()[ShipStyle.KEY[slot]] = id
	var tier := ShipTiers.look()
	var ship := ShipModel.for_display(tier)
	if before != null:
		GameState.flags["ship_style"] = before
	else:
		GameState.flags.erase("ship_style")
	ship.rotation.y = 2.54 if slot == "glows" else -0.66
	pv.set_model(ship)
	var span := ShipModel.extent(tier).y
	pv.stage(3.4 * span, 1.12, span * 1.24, 0.26)
	return pv


static func ship_rows(world: Node) -> Array:
	var out: Array = []
	for slot: String in ShipStyle.SLOTS:
		var first := out.size()
		for it: Dictionary in ShipStyle.items(slot):
			var id: String = str(it["id"])
			if not ShipStyle.listed(slot, id):
				continue  # looks behind a rocket tier or a planet stay hidden
			var unl: bool = ShipStyle.unlocked(slot, id)
			var worn: bool = ShipStyle.worn(slot) == id
			var price: Dictionary = ShipStyle.price(slot, id)
			out.append({"id": "%s_%s" % [slot, id], "cat": slot, "icon": "star", "name": _tr(str(it.get("name", id))), "desc": "",
				"state": "busy" if worn else ("ready" if unl or GameState.can_afford_all(price) else "short"), "tag": _tr("WORN") if worn else (_tr("OWNED") if unl else ""),
				"price": price, "table": [], "action": "" if worn else (_tr("Wear it") if unl else _tr("Unlock and wear")),
				"wearable": unl, "purchase_sound": not unl, "swatch": [Color.html(str(it["color"]))] if unl else [Color("071522")],
				"custom_id": "%s_%s_%s" % [slot,id,unl],
				"custom": func(_w: Node) -> Control:
					var studio := LockerEditors._ship_preview(slot, id if unl else ShipStyle.worn(slot)) as Studio
					if not unl:
						studio.shadow()
					return studio,
				"act": func() -> bool:
					if not unl and not ShipStyle.buy(slot, id):
						return false
					var ok: bool = ShipStyle.wear(slot, id)
					if ok and world and world.has_method("refresh_rocket"):
						world.refresh_rocket()
					return ok})
		var more := ShipStyle.more_text(slot)
		if out.size() > first and more != "":
			out[first]["footer"] = _more_to_come.bind(more)
	return out


## Under a list that keeps some looks back: how to get to them.
static func _more_to_come(text: String) -> Control:
	var l := Inst.text(text, 15, Inst.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.y = 34
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


class ShipEditor extends VBoxContainer:
	var world: Node
	var _ld: ListDetail
	var modules: bool = false  # [ui7]

	func _ready() -> void:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		_ld = WardrobeList.new()
		_ld.world = world
		_ld.modules = modules
		_ld.categories = LockerEditors.SHIP_CATS
		_ld.provider = func() -> Array: return LockerEditors.ship_rows(world)
		_ld.counter = func() -> String: return ShipTiers.mark(ShipTiers.look()) + "   ·   " + tr("Rocket")
		add_child(_ld)

	func first_button() -> Button:
		return _ld.first_button() if _ld else null
