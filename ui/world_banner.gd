class_name WorldBanner
extends CanvasLayer
## [late] The arrival card on a new Cradle Mode world: its number and name, world type, the two
## modifiers spelled out, and the Heirloom starting kit. Fades in, holds, fades out.

const HOLD_S: float = 9.0
const WIDE: float = 660.0
const NARROW: float = 380.0
const TOP: float = 70.0  # under the compass and its distance


## Half its width and its top: with a large HUD it keeps under the compass and, as far as the words allow,
## clear of the goal card.
static func place(view_w: float) -> Vector2:
	var goal: float = HudReadable.SAFE + (ChecklistCard.W + 24.0) * Settings.hud_factor()
	var half: float = clampf(view_w * 0.5 - goal - 12.0, NARROW * 0.5, WIDE * 0.5)
	return Vector2(half if ReadableUI.drawn() > 1.0 else WIDE * 0.5, TOP * ReadableUI.drawn())


static func show_world(world: Node, w: Dictionary) -> WorldBanner:
	# After a flight the pad's one arrival title says all of this too. Leave the approach clear: this
	# card would lie over that title.
	var k := Homeward.current_planet()
	var sites := OrbitSites.of(world)
	if k > 0 and ((sites and sites.flown_in) or (Loader.active and not Loader.flight_destination.is_empty())):
		if sites and sites.purpose and sites.purpose.queue_planet_title(k, Loader.first_orbit):
			return null
	var b := WorldBanner.new()
	b.name = "WorldBanner"
	world.add_child(b)
	b._build(w)
	return b


func _build(w: Dictionary) -> void:
	layer = 14
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = HudReadable.theme()  # [hudpro] the HUD's font, halo and type scale
	add_child(root)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Inst.panel(20))
	pc.anchor_left = 0.5
	pc.anchor_right = 0.5
	pc.anchor_top = 0.0
	var at: Vector2 = place(get_viewport().get_visible_rect().size.x)
	pc.offset_left = -at.x
	pc.offset_right = at.x
	pc.offset_top = at.y
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	var k: int = Homeward.current_planet()
	# [planets] A campaign planet (data/homeward.json) says which of the five it is, not the old Seed Mission's world count.
	var head: String = tr("PLANET %d OF %d") % [k + 1, Homeward.planets().size()] if k > 0 else tr("SEED MISSION  ·  WORLD %d") % (int(w.get("index", 0)) + 1)
	var sub := UITheme.label(head, HudReadable.PX_CAPTION, UITheme.MUTED)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	var t := UITheme.label(str(w.get("name", "")).to_upper(), 34, UITheme.CREAM)
	ObjectiveCard.lettering(t, "semibold", 2)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var ty: Dictionary = WorldGen.world_type(str(w.get("type", "")))
	var tl := UITheme.label("%s  ·  %s" % [tr(str(ty.get("name", ""))), tr(str(ty.get("desc", "")))], HudReadable.PX_BODY, UITheme.CREAM)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.visible = str(ty.get("name", "")) != ""  # the first world has no type: a lone dot stood here
	vb.add_child(tl)
	vb.add_child(UITheme.hazard_strip(4))
	for id: Variant in w.get("modifiers", []):
		var m: Dictionary = WorldGen.modifier(str(id))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		vb.add_child(row)
		row.add_child(UITheme.label(tr(str(m.get("name", id))).to_upper(), HudReadable.PX_CAPTION, UITheme.ICE))
		var d := UITheme.label(tr(str(m.get("desc", ""))), HudReadable.PX_BODY, UITheme.MUTED)
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(d)
	var kit := UITheme.label(kit_text(k), HudReadable.PX_BODY, UITheme.CREAM)  # [hudpro] green is for clean ground and plants
	kit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(kit)
	var training := crew_text()
	if k > 0 and not training.is_empty():
		var carried := UITheme.label(training, HudReadable.PX_BODY, UITheme.MUTED)
		carried.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		carried.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(carried)
	root.modulate.a = 1.0 if DevHooks.has("banner-hold") else 0.0  # shots: already up
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(root, "modulate:a", 1.0, 0.8)
	tw.tween_interval(DevHooks.get_f("banner-hold", HOLD_S))
	tw.tween_property(root, "modulate:a", 0.0, 1.2)
	tw.tween_callback(queue_free)
	Audio.play("chime", 0.8, -6.0)
	if k <= 0:  # [planets] a campaign planet's arrival is told by WREN's arrival lines (data/story_arc.json)
		EventBus.toast.emit(tr("Lumi's pod is down on %s. It is buried in trash. Time to clean.") % str(w.get("name", "")), "story")


## Levels already installed, grouped by the robot that benefits. The Bot
## Bay shows how many each individual upgrade contributed.
static func crew_text() -> String:
	var carried: Dictionary = GameState.flags.get("arrival_crew_levels", {})
	var totals := {}
	for id: String in carried:
		var bot := str(Economy.upgrade_defs.get(id, {}).get("robot", ""))
		if Economy.robots.has(bot):
			totals[bot] = int(totals.get(bot, 0)) + int(carried[id])
	if totals.is_empty():
		return ""
	var bits: Array[String] = [TranslationServer.translate("Levels from earlier crews")]
	for bot: String in totals:
		bits.append("%s +%d" % [TranslationServer.translate(str(Economy.robots[bot]["name"])), int(totals[bot])])
	return "   ·   ".join(bits)


## [planets] The kit Lumi lands with: a campaign planet's arrival kit (data/homeward.json "arrival":
## the planet's own money, Parts, the robots waiting, research known), else the Seed Mission's
## Heirloom kit.
static func kit_text(k: int, compact: bool = false) -> String:
	if k <= 0:
		return ArkBridge._kit_text(CradleMode.start_kit(CradleMode.profile.get("heirlooms", {})))
	var a: Dictionary = Homeward.arrival_kit(k)
	var bits: Array[String] = []
	if float(a.get("cubes", 0)) > 0.0:
		bits.append(L10nFmt.amount("cubes", float(a["cubes"]), false, str(Homeward.planet_def(k).get("id", ""))))
	if float(a.get("parts", 0)) > 0.0:
		bits.append(L10nFmt.amount("parts", float(a["parts"])))
	var bots: Array = a.get("robots", [])
	if not bots.is_empty():
		bits.append(TranslationServer.translate("robots waiting: %d") % bots.size())
	if compact and not bits.is_empty():
		return "   ·   ".join(bits)
	if int(a.get("research_tier", 0)) > 0:
		bits.append(TranslationServer.translate("research tier %d known") % int(a["research_tier"]))
	if bits.is_empty():
		return TranslationServer.translate("Starting kit: just Lumi. Heirlooms add to it.")
	return TranslationServer.translate("Starting kit: %s") % ", ".join(bits)


## Reread the full briefing with this planet's memo, including after
## skipping the approach. The kit is descriptive and never granted here.
static func planet_notes(k: int) -> String:
	var d := Homeward.planet_def(k)
	var lines: Array[String] = [TranslationServer.translate("PLANET %d OF %d") % [k + 1, Homeward.planets().size()] + "  ·  " + Homeward.planet_name(k)]
	var tool := StoryArc.local_tool_goal(k)
	if not tool.is_empty():
		lines.append(tool)
	var facts: Array[Dictionary] = [WorldGen.world_type(str(d["type"]))]
	for id: String in d.get("mods", []):
		facts.append(WorldGen.modifier(id))
	for item: Dictionary in facts:
		lines.append("%s  ·  %s" % [TranslationServer.translate(str(item["name"])), TranslationServer.translate(str(item["desc"]))])
	lines.append(kit_text(k))
	if k == Homeward.current_planet():
		var training := crew_text()
		if not training.is_empty():
			lines.append(training)
	return "\n\n".join(lines)
