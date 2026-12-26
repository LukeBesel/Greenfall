class_name RocketsPanel
extends VBoxContainer
## Workbench launch pad status, local supply range and optional hull.

var world: Node
var _buy: Button  # the hull upgrade, when one is offered
var _entry: Button  # the list row that opened this panel
var _shown: String = ""  # what the panel was made from (_state)


## Keep the supply upgrades on every globe, even on saves that first
## bought a drive with a smaller rocket. Mk V includes all the Mk IV parts.
static func offer_limit() -> int:
	return 3 if Homeward.drive() >= 5 else RocketTiers.max_tier()


## A workbench row can survive a click in the other upgrade control.
## Only charge for the model on the button.
static func buy_offer(tier: int) -> bool:
	return tier == RocketTiers.tier() + 1 and tier <= offer_limit() and RocketTiers.upgrade()


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	refresh()


func _ready_to_launch() -> bool:
	if world == null:
		return false
	if not Demo.rockets_allowed():  # [steam]
		return false
	var sites: OrbitSites = OrbitSites.of(world)
	if sites:
		return sites.rocket_unlocked()
	return world.rocket_status() == "" if world.has_method("rocket_status") else ((world.hub != null and Hub.rocket_open(world.hub.level)) or DevHooks.has("rocket"))


## A on the list row steps in here (ListDetail), B or Esc steps back out.
func focus_controls(row: Button) -> void:
	_entry = row
	if is_instance_valid(_buy) and not _buy.disabled:
		_buy.grab_focus()
	else:
		Audio.play("buzz", 1.2, -10.0)


func _back(event: InputEvent, button: Button) -> void:
	if (Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause")) and is_instance_valid(_entry) and _entry.is_visible_in_tree():
		button.accept_event()
		_entry.grab_focus()


## A glass box with its small heading.
func _box(heading: String) -> VBoxContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Inst.box(Color(Inst.GRAPHITE, 0.62), Color(Inst.ICE, 0.14), 1, 12))
	add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	box.add_child(v)
	v.add_child(UITheme.label(heading, 13, UITheme.MUTED))
	return v


## The list keeps this panel as long as its row stays chosen, also while the workbench is shut.
func refresh_if_changed() -> void:
	if _state() == _shown:
		return
	var held: bool = is_instance_valid(_buy) and _buy.has_focus()
	refresh()
	if not held:
		return
	if is_instance_valid(_buy) and not _buy.disabled:
		_buy.grab_focus()
	elif is_instance_valid(_entry) and _entry.is_visible_in_tree():
		_entry.grab_focus()


func _state() -> String:
	return "%d|%s|%s|%s" % [RocketTiers.tier(), RocketTiers.blocker(), Hub.flight_cost(), _ready_to_launch()]


func refresh() -> void:
	_buy = null
	_shown = _state()
	for c: Node in get_children():
		c.queue_free()
	if world == null or world.get("planet") == null:
		return
	var planet: PlanetData = world.planet
	var ready_: bool = _ready_to_launch()
	var sv := _box(tr("LAUNCH PAD"))
	var why: String = world.rocket_status() if world.get("orbit") == null and world.has_method("rocket_status") else ""
	if OrbitSites.grounded():
		var wreck := UITheme.label(OrbitSites.grounded_text(), 17, UITheme.CREAM)
		wreck.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(wreck)
	elif ready_:
		sv.add_child(BenchKit.body(tr("A flight costs %s.") % Currencies.local_amount(Hub.flight_cost()), UITheme.CREAM))
		if world.get("orbit") != null:
			var go := HBoxContainer.new()
			go.add_theme_constant_override("separation", 8)
			go.add_child(PromptGlyph.new("interact", 18))
			go.add_child(BenchKit.body(tr("At the rocket: choose where to fly."), UITheme.CREAM, 15))
			sv.add_child(go)
	elif why.begins_with(tr("Energy cells recharging: %s. Rocket upgrades refill them faster.").get_slice("%", 0)):  # [l10n]
		var lr := UITheme.label(why, 17, UITheme.CREAM)
		lr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(lr)
	else:
		var lvl: int = world.hub.level if world.hub else 1
		sv.add_child(UITheme.label(tr("Not built yet"), 18, UITheme.CREAM))
		var l := UITheme.label(Hub.rocket_lock_text(lvl), 15, UITheme.MUTED)
		if not Demo.rockets_allowed():  # [steam]
			l.text = tr("Rockets to the rest of Verdance are in the full game. The demo stays in the first district.")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(l)
	if not ready_ and not OrbitSites.grounded():
		var bar := FabricatorPanel.assembly_bar()
		bar.value = minf(1.0, float(world.hub.level if world.hub else 1) / float(maxi(Hub.rocket_level(), 1)))
		sv.add_child(bar)
	_tier_box()
	if world.get("orbit") != null:
		# [v5play] On the round planet the rocket itself is the way to fly (press E at the pad, pick
		# a hub). The list below launched the flat game's rocket: script errors, no flight.
		return
	add_child(UITheme.label(tr("NEARBY BASES"), 13, UITheme.MUTED))
	var here_i: int = int(world.hub_index)
	var here: Vector3 = planet.grid.centers[planet.hubs[here_i]]
	var order: Array = range(planet.base_hub_count if planet.base_hub_count > 0 else planet.hubs.size())  # [biomes] frontiers listed below
	order.sort_custom(func(a: int, b: int) -> bool:
		return here.angle_to(planet.grid.centers[planet.hubs[a]]) < here.angle_to(planet.grid.centers[planet.hubs[b]]))
	for i: int in order.filter(func(x: int) -> bool: return x != here_i).slice(0, 7):  # [biomes]
		var cell: int = planet.hubs[i]
		var nm: String = tr(str(planet.cities[planet.city[cell]]["name"])) if planet.city[cell] >= 0 else tr("%s site") % PlanetData.biome_name(planet.biome[cell])
		var km: float = here.angle_to(planet.grid.centers[cell]) * planet.radius_m / 1000.0
		var visited: bool = GameState.districts.has(i) and not (GameState.districts[i] as Dictionary).is_empty()
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.box(UITheme.TEAL, UITheme.RUST, 1, 5, 10))
		add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)
		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 0)
		hb.add_child(vb)
		vb.add_child(UITheme.label(nm, 17, UITheme.CREAM))
		vb.add_child(UITheme.label(tr("%d sectors away  ·  %s") % [int(km * 1000.0 / 17.3), "visited" if visited else "unexplored"], 12, UITheme.GREEN if visited else UITheme.MUTED))
		var b := Button.new()
		b.text = tr("Launch")
		b.custom_minimum_size = Vector2(110, 38)
		b.disabled = not ready_
		b.pressed.connect(func() -> void:
			if world.upgrades:
				world.upgrades.close_screen()
			world._launch(i))
		hb.add_child(b)
	FrontierRockets.add_section(self, world, ready_)  # [biomes] late-game frontier destinations


## The globe runs HubHop for every model. Old countdown, warp and cargo
## schedules don't apply to the pilot's flight or to cargo at the yard.
func _tier_box() -> void:
	var v := _box(tr("ROCKET"))
	var d: Dictionary = RocketTiers.def()
	v.add_child(UITheme.label(tr(str(d.get("name", ""))), 18, UITheme.CREAM))
	var coverage: String = tr("Supplies every base on this planet") if RocketTiers.tier() >= 3 else tr("Supplies up to %d bases") % RocketTiers.hub_limit()
	var reach := UITheme.label(coverage, 15, UITheme.MUTED)
	reach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(reach)
	var nd: Dictionary = RocketTiers.next_def()
	if nd.is_empty() or int(nd["tier"]) > offer_limit():
		return
	v.add_child(HSeparator.new())
	v.add_child(UITheme.label(tr("Next").to_upper() + "  ·  " + tr(str(nd["name"])).to_upper(), 13, Inst.ICE))
	var desc := UITheme.label(tr(str(nd.get("desc", ""))), 15, UITheme.CREAM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(desc)
	v.add_child(BenchKit.flight_price(nd.get("cost", {})))
	var b := Button.new()
	var why: String = RocketTiers.blocker()
	b.text = tr("Upgrade to %s") % tr(str(nd["name"])) if why == "" else why
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = why != ""
	b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 16)
	Inst.primary(b)
	b.gui_input.connect(_back.bind(b))
	b.pressed.connect(func() -> void:
		if buy_offer(int(nd["tier"])):
			Audio.play("buy", 0.8, -2.0)
			Audio.music_sting("upgrade")
			if world and world.has_method("refresh_rocket"):
				world.refresh_rocket()
		else:
			Audio.play("buzz", 1.2, -8.0)
		var held := b.has_focus()
		refresh()
		if held and is_instance_valid(_entry):
			_entry.grab_focus())
	v.add_child(b)
	_buy = b
