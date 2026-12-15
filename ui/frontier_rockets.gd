class_name FrontierRockets
extends RefCounted
## [biomes] The "FRONTIERS" section of the workbench Rockets tab: the four late-game districts
## (planet/frontiers.gd) with their unlock checklist and a Launch button once they are open.


static func add_section(panel: Control, world: Node, pad_ready: bool) -> void:
	var planet: PlanetData = world.planet
	if planet.frontier_hubs.is_empty():
		return
	panel.add_child(MachineKit.eyebrow(TranslationServer.translate("FRONTIERS")))
	for fid: String in Frontiers.ids():
		if not planet.frontier_hubs.has(fid):
			continue
		var hub_i: int = int(planet.frontier_hubs[fid])
		var d: Dictionary = Frontiers.def(fid)
		var st: Dictionary = Frontiers.unlock_status(fid, planet.frontier_hubs)
		var open: bool = Frontiers.can_launch(planet, hub_i)
		var here: bool = hub_i == int(world.hub_index)
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN, 3, 10, MachineKit.SEAM))  # [machines]
		panel.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 1)
		hb.add_child(vb)
		vb.add_child(MachineKit.heading(TranslationServer.translate(str(d.get("name", fid))), 18, MachineKit.CREAM if open else MachineKit.MUTED))
		var tag := MachineKit.text(TranslationServer.translate(str(d.get("tagline", ""))), 14, MachineKit.MUTED)
		tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(tag)
		if not open:
			for line: String in st["lines"]:
				vb.add_child(MachineKit.text(line, 13, MachineKit.OLIVE if line.begins_with("✓") else MachineKit.MUTED))
		else:
			var lvl: int = Frontiers.base_level(hub_i)
			@warning_ignore("incompatible_ternary")
			vb.add_child(MachineKit.text(TranslationServer.translate("You are here") if here else (TranslationServer.translate("Base level %d") % lvl if lvl > 0 else TranslationServer.translate("Unexplored  ·  bales sell x%d here") % int(float(d.get("value_mult", 1.0)))), 13, MachineKit.OLIVE))
		var b := Button.new()
		b.text = TranslationServer.translate("Launch")
		b.custom_minimum_size = Vector2(110, 38)
		MachineKit.quiet(b)
		b.disabled = not (open and pad_ready) or here
		b.pressed.connect(func() -> void:
			if world.upgrades:
				world.upgrades.close_screen()
			world._launch(hub_i))
		hb.add_child(b)
