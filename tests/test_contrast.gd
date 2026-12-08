extends GutTest
## [a11y] WCAG AA for the interface text: 4.5:1 or more between each text colour and the backing it
## is read on, with the world behind at its worst (a bright daylight sky, or white under the menu
## dim). Colours come from the theme constants, so a change to them is checked here.

## A bright daylight sky behind the HUD.
const SKY := Color(0.8, 0.85, 0.9)
const AA: float = 4.5


static func _bg(layers: Array, world: Color) -> Color:
	var c: Color = world
	for l: Color in layers:
		c = ColorCheck.over(l, c)
	return c


func _check(texts: Dictionary, bg: Color, where: String) -> void:
	for n: String in texts:
		var ratio: float = ColorCheck.contrast(texts[n], bg)
		gut.p("%s: %s %.2f" % [where, n, ratio])
		assert_gte(ratio, AA, "%s: %s %s on %s" % [where, n, (texts[n] as Color).to_html(false), bg.to_html(false)])


## Settings (title and pause): the panel over the menu dim, over a white world (worst case).
func test_settings_panel_text() -> void:
	var dim := Color(0.03, 0.035, 0.04, 0.55)
	var panel := Color(0.02, 0.035, 0.045, 0.9)
	var texts: Dictionary = {
		"row name": UITheme.CREAM, "hint": UITheme.MUTED, "value": UITheme.GOLD,
		"section": UITheme.GOLD.darkened(0.1), "title": BenchKit.HOLO, "conflict": ColorblindPalette.DANGER,
	}
	_check(texts, _bg([dim, panel, Color(1, 1, 1, 0.025)], Color.WHITE), "settings row")
	_check(texts, _bg([dim, panel, Color(1, 0.7, 0.26, 0.08)], Color.WHITE), "settings row (focused)")
	_check({"button": UITheme.CREAM, "hover": UITheme.GOLD}, _bg([dim, panel, UITheme.TEAL], Color.WHITE), "settings button")


## The subtitle bar: every speaker and message colour on the soft and solid band over a bright sky;
## with no band, on its own outline.
func test_subtitle_text() -> void:
	var texts: Dictionary = {"speech": Color(0.95, 0.94, 0.9)}
	for spk: String in Subtitles.SPEAKERS:
		if str(Subtitles.SPEAKERS[spk]["tag"]) != "":
			texts["tag " + spk] = Subtitles.SPEAKERS[spk]["tag_col"]
		texts["line " + spk] = Subtitles.SPEAKERS[spk]["col"]
	for k: String in Subtitles.TOAST_KINDS:
		if not k in Subtitles.CUT_KINDS:
			texts["toast " + k] = Subtitles.TOAST_KINDS[k]["col"]
	for level: int in [Settings.SubtitleBacking.SOFT, Settings.SubtitleBacking.SOLID]:
		var band: Color = Subtitles.backing_style(level).bg_color
		_check(texts, _bg([band], SKY), "subtitles backing %d" % level)
		_check(texts, _bg([band], Color.WHITE), "subtitles backing %d, white" % level)
	_check(texts, _bg([Color(0, 0, 0, 0.9)], SKY), "subtitles, no backing (outline)")


## HUD text reads on its dark halo (HudReadable) over a bright sky.
func test_hud_text_on_its_halo() -> void:
	var halo: Color = _bg([HudReadable.HALO], SKY)
	_check({
		"text": UITheme.CREAM, "secondary": UITheme.MUTED, "next (amber)": UITheme.GOLD, "clean": UITheme.GREEN,
		"lumi": BenchKit.HOLO, "context": HUD.CONTEXT_COLOR, "card hint": ObjectiveCard.HINT, "card why": ObjectiveCard.WHY,
		"card accent": ObjectiveCard.ACCENT, "key": KeyHints.KEY_COLOR, "key name": KeyHints.NAME_COLOR,
		"short": BenchKit.SHORT, "ok": BenchKit.OK, "no": ColorblindPalette.DANGER,
	}, halo, "HUD halo")
