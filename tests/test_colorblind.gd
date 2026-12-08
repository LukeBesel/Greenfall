extends GutTest
## [a11y] Colour-blind modes by numbers (ui/colorblind_palette.gd): under each mode's own vision
## (Machado 2009 simulation, severity 1.0) and under normal vision, the four meaning colours (amber
## next step, red no, green clean, cyan Lumi) stay clearly apart (CIEDE2000), every shade the HUD
## uses for one meaning stays apart from every shade of another once remapped, and every remapped
## colour still reads on the HUD's dark backing. Also: the old on/off option still loads, and the
## remap material lands on interface items only.

const MODES: Dictionary = {
	ColorblindPalette.Mode.PROTANOPIA: "protan",
	ColorblindPalette.Mode.DEUTERANOPIA: "deutan",
	ColorblindPalette.Mode.TRITANOPIA: "tritan",
}
## Clearly different colours, not a near miss (2.3 is just noticeable).
const MIN_ROLES: float = 20.0
## Shades of different meanings after the remap.
const MIN_SHADES: float = 18.0
## The shades the HUD draws each meaning with (ui/*.gd), as shipped.
const SHADES: Dictionary = {
	&"next": [Color(1.0, 0.7, 0.26), Color(1.0, 0.62, 0.25), Color(1.0, 0.82, 0.45), Color(1.0, 0.76, 0.4)],
	&"danger": [Color(1.0, 0.45, 0.35), Color(1.0, 0.55, 0.4), Color(1.0, 0.5, 0.42), Color(0.95, 0.4, 0.35)],
	&"clean": [Color(0.62, 0.86, 0.66), Color(0.45, 0.95, 0.6), Color(0.45, 1.0, 0.6), Color(0.55, 1.0, 0.7), Color(0.5, 0.95, 0.75), Color(0.78, 1.0, 0.78)],
	&"lumi": [Color(0.55, 0.9, 1.0), Color(0.45, 0.85, 1.0), Color(0.5, 0.86, 1.0), Color(0.6, 0.85, 1.0)],
}
## The HUD's dark backing: the text halo (HudReadable.HALO) over a bright daylight sky.
const SKY := Color(0.8, 0.85, 0.9)

var _mode0: int


func before_each() -> void:
	_mode0 = Settings.colorblind_mode


func after_each() -> void:
	Settings.colorblind_mode = _mode0
	ColorblindPalette.apply(get_tree())


static func _min_pair(cols: Array, vision: String) -> Array:
	var best: Array = [INF, -1, -1]
	for i: int in cols.size():
		for j: int in range(i + 1, cols.size()):
			var d: float = ColorCheck.delta_e_seen(cols[i], cols[j], vision)
			if d < float(best[0]):
				best = [d, i, j]
	return best


func test_colour_maths_sanity() -> void:
	assert_almost_eq(ColorCheck.delta_e(Color.RED, Color.RED), 0.0, 0.001)
	# Sharma, Wu & Dalal (2005) CIEDE2000 test data, pairs 1, 7 and 17.
	assert_almost_eq(ColorCheck.delta_e_lab(Vector3(50, 2.6772, -79.7751), Vector3(50, 0, -82.7485)), 2.0425, 0.0005)
	assert_almost_eq(ColorCheck.delta_e_lab(Vector3(50, 0, 0), Vector3(50, -1, 2)), 2.3669, 0.0005)
	assert_almost_eq(ColorCheck.delta_e_lab(Vector3(50, 2.5, 0), Vector3(73, 25, -18)), 27.1492, 0.0005)
	assert_almost_eq(ColorCheck.contrast(Color.WHITE, Color.BLACK), 21.0, 0.01)
	assert_almost_eq(ColorCheck.contrast(Color(0.4627, 0.4627, 0.4627), Color.WHITE), 4.54, 0.05, "#767676 on white is the AA edge")
	var w: Color = ColorCheck.simulate(Color.WHITE, "deutan")
	assert_almost_eq(w.r, 1.0, 0.01, "white stays white")
	var red_p: Color = ColorCheck.simulate(Color.RED, "protan")
	assert_lt(ColorCheck.luminance(red_p), ColorCheck.luminance(Color.RED), "red darkens for a protanope")
	var c := Color(0.3, 0.6, 0.9)
	var back: Color = ColorCheck.from_oklch(ColorCheck.oklch(c))
	assert_almost_eq(back.r, c.r, 0.002)
	assert_almost_eq(back.b, c.b, 0.002)


## Why the option exists: the shipped colours fall together for each colour-blind vision.
func test_shipped_colours_are_close_under_cvd() -> void:
	var roles: Array = ColorblindPalette.ROLES.map(func(r: StringName) -> Color: return ColorblindPalette.role_color(r, 0))
	for vision: String in ["protan", "deutan", "tritan"]:
		var m: Array = _min_pair(roles, vision)
		gut.p("shipped colours, %s: closest pair %s / %s at %.1f" % [vision, ColorblindPalette.ROLES[m[1]], ColorblindPalette.ROLES[m[2]], m[0]])
		assert_lt(float(m[0]), MIN_ROLES, "%s: the shipped set is the problem being solved" % vision)


func test_each_mode_keeps_the_four_meanings_apart() -> void:
	for mode: int in MODES:
		var roles: Array = ColorblindPalette.ROLES.map(func(r: StringName) -> Color: return ColorblindPalette.role_color(r, mode))
		for vision: String in ["normal", MODES[mode]]:
			var m: Array = _min_pair(roles, vision)
			gut.p("mode %s, %s vision: closest pair %s / %s at %.1f" % [MODES[mode], vision, ColorblindPalette.ROLES[m[1]], ColorblindPalette.ROLES[m[2]], m[0]])
			assert_gte(float(m[0]), MIN_ROLES, "mode %s under %s: %s vs %s" % [MODES[mode], vision, ColorblindPalette.ROLES[m[1]], ColorblindPalette.ROLES[m[2]]])


## Lumi's cyan is hers in every mode; amber stays where it is already apart (protanopia).
func test_lumi_keeps_her_cyan() -> void:
	for mode: int in MODES:
		assert_eq(ColorblindPalette.role_color(&"lumi", mode), ColorblindPalette.LUMI)
		assert_lt(ColorCheck.delta_e(ColorblindPalette.remap(ColorblindPalette.LUMI, mode), ColorblindPalette.LUMI), 0.5, "cyan")
	assert_lt(ColorCheck.delta_e(ColorblindPalette.remap(ColorblindPalette.NEXT, ColorblindPalette.Mode.PROTANOPIA), ColorblindPalette.NEXT), 3.0, "amber")


func test_remap_reaches_the_mode_colours() -> void:
	for mode: int in MODES:
		for role: StringName in [&"next", &"danger", &"clean"]:
			var got: Color = ColorblindPalette.remap(ColorblindPalette.role_color(role, 0), mode)
			assert_lt(ColorCheck.delta_e(got, ColorblindPalette.role_color(role, mode)), 8.0, "%s %s lands near its colour" % [MODES[mode], role])


func test_every_hud_shade_stays_apart_after_the_remap() -> void:
	for mode: int in MODES:
		var mapped: Dictionary = {}
		for role: StringName in SHADES:
			mapped[role] = (SHADES[role] as Array).map(func(c: Color) -> Color: return ColorblindPalette.remap(c, mode))
		for vision: String in ["normal", MODES[mode]]:
			var worst: float = INF
			var what: String = ""
			for a: StringName in mapped:
				for b: StringName in mapped:
					if str(a) >= str(b):
						continue
					for ca: Color in mapped[a]:
						for cb: Color in mapped[b]:
							var d: float = ColorCheck.delta_e_seen(ca, cb, vision)
							if d < worst:
								worst = d
								what = "%s %s vs %s %s" % [a, ca.to_html(false), b, cb.to_html(false)]
			gut.p("mode %s, %s vision: closest shades %.1f (%s)" % [MODES[mode], vision, worst, what])
			assert_gte(worst, MIN_SHADES, "mode %s under %s: %s" % [MODES[mode], vision, what])


## A coloured word still stands out from the cream body text.
func test_meaning_colours_stand_out_from_plain_text() -> void:
	for mode: int in MODES:
		for role: StringName in SHADES:
			for c: Color in SHADES[role]:
				var m: Color = ColorblindPalette.remap(c, mode)
				for vision: String in ["normal", MODES[mode]]:
					assert_gte(ColorCheck.delta_e_seen(m, UITheme.CREAM, vision), 12.0, "%s %s %s vs cream under %s" % [MODES[mode], role, m.to_html(false), vision])


func test_remapped_colours_read_on_the_hud() -> void:
	var halo: Color = ColorCheck.over(HudReadable.HALO, SKY)
	for mode: int in MODES:
		for role: StringName in SHADES:
			for c: Color in SHADES[role]:
				var m: Color = ColorblindPalette.remap(c, mode)
				assert_gte(ColorCheck.contrast(m, halo), 4.5, "%s %s %s on the HUD halo" % [MODES[mode], role, m.to_html(false)])


func test_greys_and_off_are_untouched() -> void:
	for c: Color in [UITheme.CREAM, UITheme.MUTED, Color.WHITE, Color.BLACK, Color(0.05, 0.06, 0.065, 0.62)]:
		for mode: int in MODES:
			assert_eq(ColorblindPalette.remap(c, mode), c, "%s stays in %s" % [c.to_html(), MODES[mode]])
	assert_eq(ColorblindPalette.remap(ColorblindPalette.DANGER, ColorblindPalette.Mode.OFF), ColorblindPalette.DANGER)
	var a := Color(1.0, 0.45, 0.35, 0.3)
	assert_almost_eq(ColorblindPalette.remap(a, ColorblindPalette.Mode.DEUTERANOPIA).a, 0.3, 0.0001, "alpha kept")
	# Dark tints (the pressed-button fill, a dim red) turn but keep their depth.
	for dark: Color in [Color(0.2, 0.15, 0.07), Color(0.3, 0.08, 0.06), Color(0.05, 0.12, 0.06)]:
		for mode: int in MODES:
			var l0: float = ColorCheck.oklch(dark).x
			assert_lt(absf(ColorCheck.oklch(ColorblindPalette.remap(dark, mode)).x - l0), 0.06, "%s keeps its lightness in %s" % [dark.to_html(false), MODES[mode]])


## Old settings files had an on/off option: on becomes deuteranopia (the commonest); the mode saves.
func test_old_on_off_setting_still_loads() -> void:
	var path0: String = Settings.settings_path
	var path: String = "user://test_colorblind_%d.cfg" % OS.get_process_id()
	Settings.settings_path = path
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "colorblind", true)
	cfg.save(path)
	Settings.colorblind_mode = 0
	Settings.load_settings()
	assert_eq(Settings.colorblind_mode, ColorblindPalette.Mode.DEUTERANOPIA)
	assert_true(Settings.colorblind)
	Settings.colorblind_mode = ColorblindPalette.Mode.TRITANOPIA
	Settings.colorblind = true  # the legacy switch keeps a picked mode
	assert_eq(Settings.colorblind_mode, ColorblindPalette.Mode.TRITANOPIA)
	Settings.save_settings()
	Settings.colorblind_mode = 0
	Settings.load_settings()
	assert_eq(Settings.colorblind_mode, ColorblindPalette.Mode.TRITANOPIA, "the mode round-trips")
	var back := ConfigFile.new()
	back.load(path)
	assert_true(bool(back.get_value("ui", "colorblind", false)), "older builds still read on")
	Settings.colorblind = false
	assert_eq(Settings.colorblind_mode, 0)
	Settings.settings_path = path0
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_material_goes_on_interface_items_only() -> void:
	var host := Control.new()
	add_child_autofree(host)
	var own := ShaderMaterial.new()
	var l := Label.new()
	var pic := TextureRect.new()
	var mine := ColorRect.new()
	mine.material = own
	host.add_child(l)
	host.add_child(pic)
	host.add_child(mine)
	Settings.colorblind_mode = ColorblindPalette.Mode.PROTANOPIA
	ColorblindPalette.apply(get_tree())
	var m: ShaderMaterial = ColorblindPalette.material()
	assert_not_null(m)
	assert_eq(l.material, m, "a label gets the remap")
	assert_null(pic.material, "pictures keep their colours")
	assert_eq(mine.material, own, "a material of its own stays")
	var late := Button.new()
	host.add_child(late)
	assert_eq(late.material, m, "new items get it as they enter")
	for k: String in ["band0", "anchor2", "shift1", "attract", "chroma_gate", "l_floor"]:
		assert_true(m.shader.code.contains("uniform") and m.shader.code.contains(k), "shader has " + k)
	Settings.colorblind_mode = ColorblindPalette.Mode.OFF
	ColorblindPalette.apply(get_tree())
	assert_null(l.material, "off takes it away")
	assert_eq(mine.material, own)


## [palette] The guide (story/waypoint.gd: the beam, its pool of light and the trail in the world;
## ui/edge_arrow.gd: the arrow on the screen edge) is the next step, amber. In every mode it stays
## clearly apart from "no" (the danger colour and every red shade the HUD draws, as remapped), and
## from Lumi's cyan and "clean", under the mode's own vision and normal vision: as the world draws
## it (Waypoint.guide_color) and as the arrow shows it after the interface remap.
func test_guide_is_one_of_the_checked_roles() -> void:
	assert_eq(Waypoint.COLOR, ColorblindPalette.NEXT, "the guide is the next-step amber")
	assert_eq(EdgeArrow.new().color, ColorblindPalette.NEXT, "and so is its edge arrow")
	var h: float = ColorCheck.oklch(Waypoint.COLOR).z
	assert_lt(absf(ColorCheck.hue_diff(h, ColorblindPalette.ANCHORS[&"next"].z)), 10.0, "amber, not violet")
	var modes: Dictionary = MODES.duplicate()
	modes[ColorblindPalette.Mode.OFF] = "normal"
	for mode: int in modes:
		var world: Color = Waypoint.guide_color(mode)
		var arrow: Color = ColorblindPalette.remap(ColorblindPalette.NEXT, mode)
		assert_lt(ColorCheck.delta_e(world, arrow), 8.0, "%s: the beam and its arrow are one colour" % modes[mode])
		var others: Dictionary = {
			"danger": [ColorblindPalette.role_color(&"danger", mode)] + (SHADES[&"danger"] as Array).map(func(c: Color) -> Color: return ColorblindPalette.remap(c, mode)),
			"lumi": [ColorblindPalette.role_color(&"lumi", mode)],
			"clean": [ColorblindPalette.role_color(&"clean", mode)],
		}
		for vision: String in ["normal", modes[mode]]:
			for g: Color in [world, arrow]:
				for role: String in others:
					var worst: float = INF
					for o: Color in others[role]:
						worst = minf(worst, ColorCheck.delta_e_seen(g, o, vision))
					gut.p("guide %s vs %s, mode %s, %s vision: %.1f" % [g.to_html(false), role, modes[mode], vision, worst])
					assert_gte(worst, MIN_SHADES if role == "danger" else MIN_ROLES, "mode %s under %s: guide %s vs %s" % [modes[mode], vision, g.to_html(false), role])


## [palette] WREN's speaker colour (ui/subtitles.gd) is her own: clearly apart from the four meaning
## colours under normal vision, never moved by the remap, and still apart from them (as each mode
## draws them) under that mode's vision. Her name is written beside it, so 8 is the floor there.
func test_wren_has_her_own_colour() -> void:
	var w: Color = Subtitles.WREN_TAG
	for role: StringName in ColorblindPalette.ROLES:
		assert_gte(ColorCheck.delta_e(w, ColorblindPalette.role_color(role, 0)), 20.0, "WREN vs %s" % role)
	for mode: int in MODES:
		assert_eq(ColorblindPalette.remap(w, mode), w, "the remap leaves WREN's colour alone (%s)" % MODES[mode])
		for role: StringName in ColorblindPalette.ROLES:
			var r: Color = ColorblindPalette.remap(ColorblindPalette.role_color(role, 0), mode)
			var d: float = ColorCheck.delta_e_seen(w, r, MODES[mode])
			gut.p("WREN vs %s, mode %s: %.1f" % [role, MODES[mode], d])
			assert_gte(d, 8.0, "mode %s: WREN vs %s" % [MODES[mode], role])


## [palette] Part rarity (UITheme.rarity_color) is not reached by the interface remap (the found
## part's glint and name are in the world; the HUD's detector line keeps its own palette), so every
## mode has its own five colours. Off: apart under normal vision; each mode: under its own vision
## and normal vision. All of them read on the HUD halo and keep off the meaning colours and the
## cream text (Worn is the plain one and may sit near the cream).
func test_rarity_colours_stay_apart_in_every_mode() -> void:
	var n: int = (Economy.parts.get("rarities", []) as Array).size()
	assert_eq(n, 5, "Rusty, Worn, Restored, Vintage, Legendary")
	var halo: Color = ColorCheck.over(HudReadable.HALO, SKY)
	var modes: Dictionary = {ColorblindPalette.Mode.OFF: ["normal"]}
	for mode: int in MODES:
		modes[mode] = ["normal", MODES[mode]]
	for mode: int in modes:
		var off: bool = mode == ColorblindPalette.Mode.OFF
		var cols: Array = range(n).map(func(i: int) -> Color: return UITheme.rarity_color(i, mode))
		var others: Array = ColorblindPalette.ROLES.map(func(r: StringName) -> Color: return ColorblindPalette.role_color(r, mode))
		for vision: String in modes[mode]:
			var m: Array = _min_pair(cols, vision)
			gut.p("rarity, mode %d, %s vision: closest %d / %d at %.1f" % [mode, vision, m[1], m[2], m[0]])
			assert_gte(float(m[0]), 23.0 if off else 16.0, "mode %d under %s: rarity %d vs %d" % [mode, vision, m[1], m[2]])
			for i: int in n:
				for o: Color in others + ([] if i == 1 else [UITheme.CREAM]):
					var d: float = ColorCheck.delta_e_seen(cols[i], o, vision)
					assert_gte(d, 12.0 if off else 10.0, "mode %d under %s: rarity %d %s vs %s" % [mode, vision, i, (cols[i] as Color).to_html(false), o.to_html(false)])
		for i: int in n:
			assert_gte(ColorCheck.contrast(cols[i], halo), 4.5, "mode %d: rarity %d reads on the HUD" % [mode, i])
	var plain := Label.new()
	plain.set_meta(&"a11y_own_palette", true)
	assert_false(ColorblindPalette.eligible(plain), "a label with its own palette is not remapped on top")
	plain.free()
