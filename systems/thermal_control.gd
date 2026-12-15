extends RefCounted
## Lumi's field thermostat. All times are *active* play seconds. A reset
## interrupts the booster only. The scoop, basic hover and jump stay usable.
## See climate in data/planets.json. No configuration means a mild world.

const WARN := 0.62
const RESET_S := 7.0
const SAFE := 0.20
const SHELTER_M := 29.0
const FLAG := "field_thermostat"

var planet := ""
var module := ""
var cold := false
var load_fraction := 0.0
var reset_left := 0.0
var _seconds := 60.0
var _floor := 0.0
var _sample := 0.0
var _sheltered := false
var _resistance := 0.0


func configure(pid: String, saved: Dictionary = {}) -> void:
	planet = pid
	var cfg: Dictionary = PlanetCfg.value(pid, "climate", {})
	module = str(cfg.get("module", ""))
	cold = module == "heater"
	_seconds = maxf(1.0, float(cfg.get("exposure_s", 60.0)))
	_floor = clampf(float(cfg.get("night_heat", 0.0)), 0.0, 1.0)
	_sample = 0.0
	_sheltered = false
	load_fraction = 0.0
	reset_left = 0.0
	if module != "" and str(saved.get("planet", "")) == pid:
		load_fraction = clampf(float(saved.get("load", 0.0)), 0.0, 1.0)
		reset_left = clampf(float(saved.get("reset", 0.0)), 0.0, RESET_S)


func snapshot() -> Dictionary:
	return {"planet": planet, "load": load_fraction, "reset": reset_left}


func needs_gauge() -> bool:
	# Leave the core visible for mild weather and short trips.
	return reset_left > 0.0 or load_fraction >= 0.28


func readout() -> String:
	if reset_left > 0.0:
		return tr("BOOST %ds") % ceili(reset_left)
	var percent := mini(99, floori(load_fraction * 100.0))
	return (tr("COLD %d%%") if cold else tr("HEAT %d%%")) % percent


## Hot work builds heat. A walk cools the casing. Rime turns that rule
## around, using heat from the motors to shake off frost. Finishing a
## strip of land carves out a recovery route, even in a snowstorm.
func advance(dt: float, boosting: bool, working: bool, daylight: float, rain: float,
		snow: float, shelter: bool, restored: bool, resistance: float) -> void:
	if dt <= 0.0 or module.is_empty():
		return
	if resistance >= 1.0:
		reset_left = 0.0
		load_fraction = 0.0
		return
	if reset_left > 0.0:
		reset_left = maxf(0.0, reset_left - dt * (3.0 if shelter else 1.0))
		load_fraction = SAFE + (1.0 - SAFE) * reset_left / RESET_S
		return
	var rate: float
	if shelter:
		rate = -0.24
	elif restored:
		rate = -0.08
	elif cold:
		# A first winter at noon is gentle. The long night + whiteout is the worst case.
		rate = (0.44 + 0.20 * (1.0 - daylight) + 0.36 * snow) / _seconds
		if boosting or working:
			rate -= (0.055 if boosting else 0.021) * (1.0 - 0.55 * snow)
	else:
		var sun := lerpf(_floor, 1.0, daylight)
		var demand := 1.0 if boosting else (0.62 if working else 0.0)
		rate = demand * sun / _seconds - rain * 0.075
		if demand <= 0.0 or sun < 0.14:
			rate = -0.067 - rain * 0.065
	if rate > 0.0:
		rate *= 1.0 - clampf(resistance, 0.0, 1.0)
	load_fraction = clampf(load_fraction + dt * rate, 0.0, 1.0)
	if load_fraction >= 0.999999:
		load_fraction = 1.0
		reset_left = RESET_S


static func near_station(sm: SiteManager, pos: Vector3) -> bool:
	if sm:
		for i in mini(sm.built.size(), sm.sites.size()):
			if sm.built[i] == 0:
				continue
			var origin := (sm.sites[i]["transform"] as Transform3D).origin
			if pos.distance_squared_to(origin) <= SHELTER_M * SHELTER_M:
				return true
	return false


## The motor calls this only during live play. Use the sky at Lumi's
## longitude. Never charge elapsed wall time during travel or Continue.
func tick(dt: float, world: Node, pos: Vector3, cell: int, boosting: bool, working: bool) -> bool:
	var pid := PlanetCfg.current_or()
	if pid != planet:
		var stored: Variant = GameState.flags.get(FLAG)
		configure(pid, stored if stored is Dictionary else {})
		GameState.flags.erase(FLAG)
	if module.is_empty() or not world:
		return true
	_sample -= dt
	if _sample <= 0.0:
		_sample = 0.2
		var sites := OrbitSites.of(world)
		_sheltered = near_station(sites.sm if sites else null, pos)
		_resistance = Economy.resistance(module)
	var sky := world.get("sky_director") as SkyDirector
	var field := world.get("field") as HexField
	var green := field != null and cell >= 0 and field.is_clean(cell) and not field.is_water(cell)
	var prev := load_fraction
	advance(dt, boosting, working, sky.daylight if sky else 1.0,
			sky.rain if sky else 0.0, sky.snow if sky else 0.0, _sheltered, green, _resistance)
	if not is_equal_approx(prev, load_fraction):
		if load_fraction <= 0.0:
			GameState.flags.erase(FLAG)
		else:
			GameState.flags[FLAG] = snapshot()
	if prev < WARN and load_fraction >= WARN and Once.take("climate_" + planet):
		var tip := tr("Hot casing. Ease off boost or cross clean ground. Fit an Air Conditioner at the workbench.")
		if cold:
			tip = tr("Frost building. Boost to warm up or cross clean ground. Fit a Heater at the workbench.")
		EventBus.toast.emit(tip, "hint")
	return reset_left <= 0.0


## The map reports protection already installed, so a player choosing a
## course can equip at the current bench before paying for the flight.
static func forecast(pid: String) -> String:
	var cfg: Dictionary = PlanetCfg.value(pid, "climate", {})
	var part := str(cfg.get("module", ""))
	if part == "":
		return TranslationServer.translate("Rain refills the watering can.") if pid in ["verdance", "tidewell"] else ""
	var weather := TranslationServer.translate("Midday heat")
	if part == "heater":
		weather = TranslationServer.translate("Snow and frost")
	elif float(cfg.get("night_heat", 0.0)) > 0.0:
		weather = TranslationServer.translate("All-day heat")
	var name := TranslationServer.translate(str(Economy.upgrade_defs.get(part, {}).get("name", part)))
	var rating := roundi(Economy.resistance(part) * 100.0)
	if rating == 0:
		return weather + "  ·  " + TranslationServer.translate("Fit %s") % name
	return "%s  ·  %s  %d%%" % [weather, name, rating]
