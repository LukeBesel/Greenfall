class_name BenchBots
extends RefCounted
## [ui7] Rows for the workbench Bots tab, in the same list + detail pattern as Upgrades / Build /
## Research (ui/list_detail.gd). Categories:
##   Build      - one row per robot type: build the next one (cubes + Parts); locked types are
##                "? ?" rows that name the research. The Multibot job board once there are any.
##   Tiers      - the next Mk step of each robot type you have.
##   Fleet      - the fleet upgrades (speed, hopper, ...): the cheapest few you can buy soon plus
##                at most two locked rows.
##   Fabricator - placeholder for orbC's Bot Fabricator (Tidewell). Hidden until something plugs
##                in: BenchBots.set_fabricator(func(world: Node) -> Array) returning rows in the
##                ListDetail row format with cat "fabricator". An empty result keeps it hidden.

# l10n:begin
const CATS: Array = [["build", "Build"], ["tiers", "Models"], ["fleet", "Robots"], ["fabricator", "Fabricator"]]
# l10n:end
const ROLE_ICON: Dictionary = {"clean": "scoop", "haul": "cube", "plant": "plant", "water": "water", "skim": "water", "any": "star"}

static var _fabricator: Callable


## orbC: register the Fabricator's rows (its build queue). Pass an invalid Callable to remove.
static func set_fabricator(provider: Callable) -> void:
	_fabricator = provider


static func _tr(s: String) -> String:
	return TranslationServer.translate(s)


static func rows(fleet: Fleet, build_at: Callable) -> Array:
	var out: Array = []
	if fleet == null:
		return out
	var world: Node = fleet.world
	var tiers_n: int = Economy.robot_tiers.size()
	for rid: String in Economy.robot_order:
		var def: Dictionary = Economy.robots[rid]
		if not PlanetRobots.allowed_here(rid, fleet.count(rid)):
			continue  # [planets] another planet's own robot: its workbench builds it
		var name_: String = _tr(str(def.get("name", rid)))
		var icon: String = str(ROLE_ICON.get(str(def.get("role", "clean")), "star"))
		var n: int = fleet.count(rid)
		var t: int = fleet.tier_of(rid)
		var crew: String = Fleet.crew_of_type(rid)
		var cap: int = fleet.crew_cap()
		var in_crew: int = fleet.crew_size(crew)
		# Build.
		if not Research.robot_unlocked(rid) and n == 0:
			out.append({"id": "build_" + rid, "cat": "build", "state": "locked", "name": name_,
				"requires": Research.robot_lock_text(rid),  # [v4bots] research, or "comes later"
				"custom": func(_w: Node) -> Control:  # [machines] what it will do, even before it opens
					var bp := BuildPlate.new()
					bp.fleet = fleet
					bp.type_id = rid
					bp.locked = true
					return bp})
		else:
			var cost: Dictionary = {"cubes": fleet.build_cost(rid).to_float(), "parts": fleet.build_parts(rid).to_float()}
			var why: String = fleet.build_block_reason(rid)
			var short: bool = why == _tr("Not enough parts") or why == _tr("Not enough %s") % Currencies.local_unit()
			# [machines] The counts live on the Bot Bay's own plate (BuildPlate: the spots at this base
			# as painted squares, the tier); the table keeps only the cost (the chips show it).
			var table: Array = [[_tr("Cost"), Currencies.cost_text(cost)]]
			var blocked: bool = why != "" and not short and n > 0  # crew full: the button says why
			out.append({"id": "build_" + rid, "cat": "build", "icon": icon, "name": name_, "desc": _tr(str(def.get("desc", ""))),
				"lv": mini(in_crew, cap), "max": cap if cap <= 10 else 0, "price": cost,
				"state": "ready" if why == "" else ("short" if short or n > 0 else "locked"),  # owned types keep their name
				"table": table, "requires": "" if why == "" or short or blocked else why,
				"action": why if blocked else (_tr("Build a %s") % name_ if n > 0 else _tr("Build your first %s") % name_),
				"act": func() -> bool: return fleet.build(rid, build_at.call() if build_at.is_valid() else Vector3.ZERO) != null,
				"custom": func(_w: Node) -> Control:
					var bp := BuildPlate.new()
					bp.fleet = fleet
					bp.type_id = rid
					return bp})
		# Tiers (only for types you have).
		if n > 0:
			var req: Dictionary = fleet.tier_requirements(rid)
			if not req.get("maxed", false):
				var nt: Dictionary = req["next"]
				var tc: Dictionary = {"cubes": (req["cost"] as BigNum).to_float(), "parts": (req["parts"] as BigNum).to_float()}
				out.append({"id": "tier_" + rid, "cat": "tiers", "icon": icon, "name": "%s  ·  %s" % [name_, _tr(str(nt["name"]))],
					"desc": _tr("Every %s gets the new look and works faster.") % name_, "lv": t + 1, "max": tiers_n, "price": tc,
					"state": "ready" if bool(req["ok"]) else "short",
					# [machines] one now -> next line (ListDetail.squeeze_table), the robot count under it
					"table": [[_tr("Now"), "%s  ·  x%s" % [Economy.tier_name(t), str(snappedf(float(Economy.robot_tiers[t].get("mult", 1.0)), 0.1))]],
						[_tr("Next"), "%s  ·  x%s" % [_tr(str(nt["name"])), str(snappedf(float(nt["mult"]), 0.1))]],
						[_tr("Robots"), str(n)], [_tr("Cost"), Currencies.cost_text(tc)]],
					"requires": "", "action": _tr("Upgrade to %s") % _tr(str(nt["name"])),
					"act": func() -> bool: return fleet.upgrade_tier(rid),
					"custom": func(_w: Node) -> Control:  # [machines2] the new look
						var tp := TierPlate.new()
						tp.type_id = rid
						tp.tier = t + 1
						return tp})
	# Multibot jobs: a custom detail (the allocation board) once there are multibots.
	if fleet.count("multibot") > 0 and not AutoGrow.on():  # [v13goals] a Multibot finds its own job now
		out.append({"id": "multibot_jobs", "cat": "build", "icon": "star", "name": _tr("Multibot jobs"), "desc": "",
			"state": "done", "table": [], "action": "", "custom": func(_w: Node) -> Control:
				var ab := AllocationBoard.new()
				ab.fleet = fleet
				ab.world = world
				return ab})
	# Fleet upgrades: per type, only types you have; the cheapest few + two locked.
	var fleet_rows: Array = []
	for id: String in Economy.upgrade_order:
		var rid2: String = str(Economy.upgrade_defs[id].get("robot", ""))
		if rid2 == "" or fleet.count(rid2) == 0:
			continue
		var it: Dictionary = BenchLists._upgrade_item(id, "fleet")
		it["icon"] = str(ROLE_ICON.get(str(Economy.robots[rid2].get("role", "clean")), "star"))
		it["icon_set"] = "hud"
		fleet_rows.append(it)
	out.append_array(BenchLists._trim(fleet_rows))
	# The Bot Fabricator (orbC, robots/fabricator/): one row whose detail is its panel (mix, pause).
	var fab: BotFabricator = BotFabricator.of(world) if world else null
	if fab:
		out.append({"id": "fabricator", "cat": "fabricator", "icon": "auto", "icon_set": "ui", "name": _tr("Bot Fabricator"),
			"desc": _tr("A bot that builds bots."), "state": "busy", "tag": _tr("PAUSED") if fab.paused() else _tr("ACTIVE"),
			"table": [], "action": "", "custom": func(_w: Node) -> Control:
				var fp := FabricatorPanel.new()
				fp.fab = fab
				return fp})
	# Anything else plugged in through set_fabricator().
	if _fabricator.is_valid():
		var fr: Variant = _fabricator.call(world)
		if fr is Array:
			out.append_array(fr)
	return out


static func counter(fleet: Fleet) -> String:
	if fleet == null:
		return ""
	var total: int = fleet.robot_total()  # [orbC] globe crews
	# [machines] plain words, no shouting: "3 robots working" (the spots per type are on each row)
	var line: String = TranslationServer.translate_plural("%d robot working", "%d robots working", total) % total
	if fleet is SphereFleet and (fleet as SphereFleet).crew != null:  # [v6crew] what this hub's crew gets done
		var cr: SphereCrew = (fleet as SphereFleet).crew
		var hub: int = cr.nearest_hub(cr.surface.up_at(cr.focus.global_position)) if cr.focus != null and is_instance_valid(cr.focus) else cr.hub_cell
		var rate: float = float(cr.hub_summary(hub)["hexes_per_hour"])
		if rate >= 1.0:
			line += "\n" + _tr("About %d hexes an hour") % roundi(rate)  # [v10ui] critic 18: its own line, never broken mid-phrase
	return line


## [machines] The Bot Bay's detail for a robot type (docs/MACHINE_SCREENS.md): [machines2] its
## picture (RobotPortrait: the real model in its tier look, a dark silhouette while locked) and
## beside it the spots at this base as painted slots (filled = a robot working here, outline =
## room for one more) with the plain count, and the Water Tanks for Drips. A locked type shows
## what it will do; ListDetail says what opens it under the plate. It keeps itself up to date
## while it is shown (twice a second, cheap: the portrait rebuilds only when its robot changes).
class BuildPlate extends VBoxContainer:
	var fleet: Fleet
	var type_id: String = ""
	var locked: bool = false  # only the one line of what it does (ListDetail hides desc on locked rows)
	var portrait: RobotPortrait
	var _row: HBoxContainer
	var _col: VBoxContainer
	var _eyebrow: Label
	var _slots: Slots
	var _count: Label
	var _extra: Label
	var _t: float = 0.0

	func _ready() -> void:
		add_theme_constant_override("separation", 6)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 2)
		add_child(gap)
		_row = HBoxContainer.new()
		_row.add_theme_constant_override("separation", 14)
		add_child(_row)
		portrait = RobotPortrait.take()
		var h: float = RobotPortrait.height_for(self)
		portrait.set_px(Vector2(roundf(h * 1.22), h))
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_row.add_child(portrait)
		portrait.squeeze.connect(_squeeze)
		_side()
		refresh()

	## A short screen (interface scale 1.5): the picture is at its least, drop the eyebrow too.
	func _squeeze() -> void:
		if _eyebrow != null and is_instance_valid(_eyebrow):
			_eyebrow.visible = false
		if _col != null and is_instance_valid(_col):
			_col.add_theme_constant_override("separation", 4)

	## The column beside the picture: the spots (built type) or what it will do (locked).
	func _side() -> void:
		for c: Node in _row.get_children():
			if c != portrait:
				_row.remove_child(c)
				c.queue_free()
		_slots = null
		_count = null
		_extra = null
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.add_theme_constant_override("separation", 4 if portrait.squeezed else 8)
		_row.add_child(col)
		_col = col
		_eyebrow = null
		if locked:
			var d: Label = MachineKit.text(TranslationServer.translate(str(Economy.robots.get(type_id, {}).get("desc", ""))), 16, MachineKit.MUTED)
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size.x = 120
			col.add_child(d)
			return
		_eyebrow = MachineKit.eyebrow(TranslationServer.translate("At this base"))
		_eyebrow.visible = not portrait.squeezed
		col.add_child(_eyebrow)
		_slots = Slots.new()
		col.add_child(_slots)
		_count = MachineKit.text("", 16, MachineKit.CREAM)
		_count.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_count.custom_minimum_size.x = 120
		col.add_child(_count)
		_extra = MachineKit.text("", 14, MachineKit.MUTED)
		_extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_extra.custom_minimum_size.x = 120
		col.add_child(_extra)

	func refresh() -> void:
		if fleet == null or not is_instance_valid(fleet):
			return
		var n: int = fleet.count(type_id)
		var now_locked: bool = not Research.robot_unlocked(type_id) and n == 0
		if now_locked != locked:  # opened (or lost) while the Bot Bay is open
			locked = now_locked
			_side()
		if portrait != null and is_instance_valid(portrait):
			var design: Dictionary = RobotDesign.of(type_id)
			portrait.show_robot(type_id, fleet.tier_of(type_id), locked,
				RobotDesign.parts(type_id) if design.has("parts") else {}, str(design.get("glow", "")))
		if _count == null:
			return
		var cap: int = fleet.crew_cap()
		var in_crew: int = mini(fleet.crew_size(Fleet.crew_of_type(type_id)), cap)
		_slots.set_counts(in_crew, cap)
		# Full: the button says how to get more spots ("Crew full (3/3): upgrade the base").
		_count.text = (TranslationServer.translate("%d built  ·  full") % n) if in_crew >= cap \
				else (TranslationServer.translate("%d built  ·  %d free") % [n, cap - in_crew])
		var water: bool = str(Economy.robots.get(type_id, {}).get("role", "")) == "water" and fleet.water_net != null and n > 0
		_extra.visible = water
		if water:
			_extra.text = TranslationServer.translate("Water Tanks %d / %d  ·  place them from the Command view") % [fleet.water_net.tanks.size(), int(WaterNet.cfg().get("max", 6))]

	func _process(delta: float) -> void:
		_t += delta
		if _t >= 0.5:
			_t = 0.0
			refresh()


## [machines2] The Tiers detail: the new look, in the same one portrait as the Build rows (given
## up on a screen too short for it: interface scale 1.5 at 720p).
class TierPlate extends VBoxContainer:
	var type_id: String = ""
	var tier: int = 0  # the look to show (the next Mk)
	var portrait: RobotPortrait

	func _ready() -> void:
		portrait = RobotPortrait.take()
		portrait.set_px(Vector2(0, roundf(RobotPortrait.height_for(self) * 0.74)))  # under the now -> next line: lower
		portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(portrait)
		portrait.squeeze.connect(_squeeze)
		var design: Dictionary = RobotDesign.of(type_id)
		portrait.show_robot(type_id, tier, false, RobotDesign.parts(type_id) if design.has("parts") else {}, str(design.get("glow", "")))

	## Too short a screen even for the least picture: the now -> next line says it, no scrolling.
	## The plate hides whole (no empty gap left in the detail); the portrait's stage goes with it.
	func _squeeze() -> void:
		visible = false


## Spots as small painted slots: a filled cream plate with two closed happy eyes for a robot
## working here, a faint outline for a free spot. More than MAX_SHOWN: the count line says it.
class Slots extends Control:
	const W: float = 20.0
	const H: float = 24.0
	const GAP: float = 6.0
	const MAX_SHOWN: int = 12
	var filled: int = 0
	var total: int = 0
	var _on: StyleBoxFlat
	var _off: StyleBoxFlat

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_on = MachineKit.fill(MachineKit.CREAM, 4, 0)
		_on.border_color = Color(1.0, 0.98, 0.92, 0.55)  # a lit top edge on the paint
		_on.border_width_top = 1
		_off = MachineKit.fill(MachineKit.STEEL_DOWN, 4, 0, Color(MachineKit.CREAM, 0.32))

	func set_counts(f: int, t: int) -> void:
		if f == filled and t == total:
			return
		filled = f
		total = t
		var shown: int = total if total <= MAX_SHOWN else 0
		custom_minimum_size = Vector2(maxf(shown * (W + GAP) - GAP, 0.0), H)
		visible = shown > 0
		queue_redraw()

	func _draw() -> void:
		if total > MAX_SHOWN:
			return
		for i: int in total:
			var r := Rect2(i * (W + GAP), 0.0, W, H)
			if i < filled:
				draw_style_box(_on, r)
				var y: float = r.position.y + H * 0.5
				for s: float in [-1.0, 1.0]:
					draw_arc(Vector2(r.get_center().x + s * W * 0.2, y), W * 0.12, PI * 1.12, PI * 1.88, 8, MachineKit.INK, 1.7, true)
			else:
				draw_style_box(_off, r)


## [machines] The Bot Bay header's one plain line (MachineKit.header sub).
static func subtitle() -> String:
	return _tr("Build robots that clean for you.")
