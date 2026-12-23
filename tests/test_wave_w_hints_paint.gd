extends GutTest
## A paint found under the trash is named on the screen.

var _flags: Dictionary
var _stats: Dictionary
var _orbit: Dictionary
var _funds: Dictionary
var _income: Array[Vector2]
var _profile: Dictionary
var _planet: String
var _radius: float
var _shown: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_orbit = GameState.orbit
	_funds = GameState.currencies
	_income = GameState._income_log
	_profile = CradleMode.profile
	_planet = PlanetCfg.current
	_radius = JunkCube.planet_radius
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {}
	GameState.currencies = {}
	GameState._income_log = []
	CradleMode.profile = CradleMode.default_profile()
	PlanetCfg.current = "verdance"
	JunkCube.planet_radius = 0.0
	_shown.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.orbit = _orbit
	GameState.currencies = _funds
	GameState._income_log = _income
	CradleMode.profile = _profile
	PlanetCfg.current = _planet
	JunkCube.planet_radius = _radius


## Only what the message bar really shows.
func _on_toast(text: String, kind: String) -> void:
	if not Subtitles.cut(text, kind):
		_shown.append(text)


func test_a_paint_found_under_the_trash_is_named() -> void:
	GameState.flags = {"locker_owned": true, "paint_search": 2}
	var grid := SphereGrid.new()
	grid.generate(2)
	grid.radius_m = SphereGrid.radius_for(2, 10.0)
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = autofree(Node3D.new())
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.cells = SphereCells.new(grid.cell_count())
	orbit.globe.field = SphereField.new(grid, SphereTerrain.new(grid, 17), orbit.globe.cells, 17)
	orbit.on_hex_clean(3, false, {}, true)
	assert_true(LumiStyle.swatch_unlocked("copper"), "the third block Lumi clears holds a paint")
	var paint := tr(str(LumiStyle.swatch("copper").name))
	assert_eq(_shown.filter(func(line: String) -> bool: return line.contains(paint)).size(), 1, "and the screen says so")
