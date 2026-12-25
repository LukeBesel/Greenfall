class_name RobotDesign
extends RefCounted
## [ui7] Robot looks are designed per robot TYPE (owner: "paint all planting bots green, and every
## planting bot, existing or newly built, wears it"). The Locker's Bots section edits a type's
## design; every robot of that type wears it, including ones built later (Fleet.spawn, the
## Fabricator) and ones restored from a save.
##
## Design (GameState.flags["robot_designs"][type_id]):
##   {"parts": {slot: part_id}  (Robot Builder parts; owned parts fit every robot),
##    "theme": "" | Lumi design id (paint, native tool finish, head accessory and default lights),
##    "livery": "" | livery id (the fleet paints won from Requests: underglow, pennant, halo),
##    "glow": "" | glow id (data below: recolours the robot's light strips)}
## A type with no design keeps the stock look (and the old fleet-wide livery, if one is equipped).

# l10n:begin
const GLOWS: Array = [
	["cyan", "Cyan", "#4cd8ff"], ["mint", "Mint", "#59f2b0"], ["amber", "Amber", "#ffb347"],
	["rose", "Rose", "#ff6f9a"], ["violet", "Violet", "#b98cff"], ["white", "Moonlight", "#e8f0ff"],
]
# l10n:end
## Each light swatch is recovered with its matching suit.
const GLOW_THEMES := {"cyan": "aurora", "mint": "sprout", "amber": "bolt", "rose": "pixel", "violet": "nova", "white": "patch"}


static func _all() -> Dictionary:
	var v: Variant = GameState.flags.get("robot_designs")
	if not (v is Dictionary):
		v = {}
		GameState.flags["robot_designs"] = v
	return v


static func of(type_id: String) -> Dictionary:
	# Looking up a design for a preview or a stock robot must not create save state.
	var designs: Variant = GameState.flags.get("robot_designs")
	if not designs is Dictionary:
		return {}
	var d: Variant = (designs as Dictionary).get(type_id, {})
	return d if d is Dictionary else {}


static func parts(type_id: String) -> Dictionary:
	return of(type_id).get("parts", {})


## Designs are earned once for the crew. Wearing one here never changes Lumi's bonus.
static func theme_unlocked(id: String) -> bool:
	return LockerCabinet.owned() and (id == "" or (not Designs.def(id).is_empty() and Designs.is_unlocked(id)))


static func theme_for(type_id: String) -> String:
	# A worn design still travels with its crew to a planet without a local Locker.
	var id: String = str(of(type_id).get("theme", ""))
	return id if id != "" and not Designs.def(id).is_empty() and Designs.is_unlocked(id) else ""


static func set_theme(fleet: Fleet, type_id: String, id: String) -> bool:
	return set_field(fleet, type_id, "theme", id)


static func glow_unlocked(id: String) -> bool:
	return LockerCabinet.owned() and (id == "" or (GLOW_THEMES.has(id) and theme_unlocked(GLOW_THEMES[id])))


static func glow_color(id: String) -> Color:
	for g: Array in GLOWS:
		if str(g[0]) == id:
			return Color.html(str(g[2]))
	return Color(0, 0, 0, 0)


## Changes one field of a type's design and puts it on every robot of that type now.
static func set_field(fleet: Fleet, type_id: String, key: String, value: Variant) -> bool:
	if not Economy.robots.has(type_id) or not LockerCabinet.owned() or not value is String:
		return false
	match key:
		"theme":
			if not theme_unlocked(value):
				return false
		"glow":
			if not glow_unlocked(value):
				return false
		"livery":
			if value != "" and (Contracts.shop_item(value).is_empty() or value not in Contracts.owned()):
				return false
		_:
			return false
	_wear(fleet, type_id, key, value)
	return true


static func _wear(fleet: Fleet, type_id: String, key: String, value: Variant) -> void:
	var d: Dictionary = of(type_id).duplicate(true)
	d[key] = value
	_all()[type_id] = d
	if key in ["theme", "parts"]:  # both can change the speed (a suit, the Settler set)
		EventBus.crew_design_changed.emit(type_id + ".speed")
	GameState.inc_stat("robot_designs_changed")
	apply_type(fleet, type_id)


## Fits a Builder part ("" = stock) into a slot of a type's design. Returns "" or why not.
static func set_part(fleet: Fleet, type_id: String, slot: String, part_id: String) -> String:
	if not LockerCabinet.owned() or not Economy.robots.has(type_id):
		return TranslationServer.translate("Not unlocked yet")
	if part_id != "":
		var p: Dictionary = RobotBuilder.part(part_id)
		if p.is_empty() or str(p.get("slot", "")) != slot:
			return TranslationServer.translate("Wrong slot")
		if not RobotBuilder.fits(part_id, type_id):
			return TranslationServer.translate("Doesn't fit a %s") % TranslationServer.translate(str(Economy.robots.get(type_id, {}).get("name", type_id)))
		if RobotBuilder.count(part_id) <= 0:
			return TranslationServer.translate("Not unlocked yet")
	var ps: Dictionary = parts(type_id).duplicate()
	if part_id == "":
		ps.erase(slot)
	else:
		ps[slot] = part_id
		GameState.inc_stat("builder_parts_fitted")
	_wear(fleet, type_id, "parts", ps)
	RobotBuilder.note_build(ps)
	return ""


## Puts the type's design on every robot of that type.
static func apply_type(fleet: Fleet, type_id: String) -> void:
	if fleet == null:
		return
	if fleet is SphereFleet:
		# Only visible units have a visual. Far records read this job's design on promotion.
		var crew: SphereCrew = (fleet as SphereFleet).crew
		if crew == null:
			return
		for unit: Dictionary in crew.robots():
			if unit["type"] != type_id:
				continue
			var bot := unit.get("bot") as SphereBot
			if not is_instance_valid(bot) or not bot.visual is RobotVisual:
				continue
			var v := bot.visual as RobotVisual
			v.build(type_id, v.look)
			dress_sphere(bot, v, type_id, int(unit["tier"]))
			var badge := bot.get_node_or_null("Badge") as BotBadge
			if badge != null:
				badge.position.y = BotBadge.top_of(v) + 0.22
		return
	for r: Robot in fleet.robots():
		if r.type_id == type_id:
			# Refresh even when there are no Builder parts. Switching back to stock has
			# to remove the old shell, head accessory and manually overridden lights.
			if of(type_id).has("parts"):
				apply(r)
			elif r.visual != null:
				r.rebuild_visual()
	Liveries.sync(fleet)


## Puts its type's design on one robot (a fresh build, a restored save, a design change).
static func apply(r: Robot) -> void:
	if of(r.type_id).has("parts"):
		RobotBuilder.set_build(r, parts(r.type_id))  # rebuilds the visual; after_visual() recolours
	else:
		after_visual(r)


## Called after a robot's visual is (re)built: the type's glow colour on its light strips.
static func after_visual(r: Robot) -> void:
	apply_glow(r.visual, str(of(r.type_id).get("glow", "")))


static func apply_glow(visual: Node3D, gid: String) -> void:
	var col: Color = glow_color(gid)
	if col.a == 0.0 or not visual is RobotVisual:
		return
	var v := visual as RobotVisual
	if v.look == "salvage":
		return  # garbage can't be painted (RobotVisual.scrap)
	for m: StandardMaterial3D in v._glow_mats:
		m.emission = col
		m.albedo_color = col.darkened(0.3)
	if v._worker:
		v._far_mat.set_shader_parameter("glow", col)
		v._tint_ground()


## The livery a robot wears: its type's choice if the design has one, else the fleet-wide one.
## `look`: a Mk I ("salvage") is garbage and wears none.
static func livery_for(type_id: String, look: String = "") -> String:
	if look == "salvage":
		return ""
	var d: Dictionary = of(type_id)
	return str(d["livery"]) if d.has("livery") else Liveries.equipped()


static var _hooked: bool = false


## [ui7] Globe robots (robots/sphere/) are dressed through SphereCrew.dress_hooks: the same type
## design (parts, livery, glow) as the flat fleet's robots. Idempotent; Fleet._ready calls it.
static func register_hooks() -> void:
	if _hooked:
		return
	_hooked = true
	SphereCrew.dress_hooks.append(dress_sphere)


static func dress_sphere(body: Node3D, visual: Node3D, type_id: String, _tier: int) -> void:
	var want: String = livery_for(type_id, (visual as RobotVisual).look if visual is RobotVisual else "")
	var cur: Node = body.get_node_or_null(Liveries.NODE_NAME)
	if cur and str(cur.get_meta("livery", "")) != want:
		body.remove_child(cur)
		cur.queue_free()
		cur = null
	if cur == null and want != "":
		var n: Node3D = Liveries.build(want)
		if n:
			body.add_child(n)
	if visual == null:
		return
	if of(type_id).has("parts") and visual is RobotVisual:
		RobotKit.fit(visual as RobotVisual, parts(type_id), str(Economy.robots.get(type_id, {}).get("role", "clean")))
	apply_glow(visual, str(of(type_id).get("glow", "")))
