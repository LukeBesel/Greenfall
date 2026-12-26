extends GutTest
## Drive the real picker and bubble against a yard away from the origin. These rows
## stand in for data/banter.json so the location rule can land before the lines.

const PLACE: Dictionary = {"id": "test_place", "when": ["juno", "near_verdance_7"], "react": true,
	"beats": [{"lumi": "What for?"}, {"juno": "We get along."}]}
const FIRST: Dictionary = {"id": "test_first", "first": true, "beats": [{"lumi": "What for?"}]}
const FOOT := Vector3(24, 0, -18)

class Yard extends Node3D:
	var patch: Patch
	var orbit: SliceOrbit


class Pilot extends Patch:
	func _ready() -> void:
		add_child(dance)


class Talk extends Banter:
	func play_free() -> bool:
		return true


var _saved: Dictionary
var _planet: String
var _active: String
var _cfg: Dictionary
var _bar: Subtitles
var _chat_up: bool
var _log: Array[Dictionary]
var _yard: Yard
var _sites: OrbitSites
var _hub: HubPurpose
var _site: SitePrefab
var _model: Node3D
var _talk: Talk


func before_each() -> void:
	_saved = GameState.to_dict()
	_planet = PlanetCfg.current
	_active = HubPlan.active_planet
	_cfg = Banter._cfg
	_bar = Subtitles.current
	_chat_up = Subtitles.chat_up
	_log = SaidLately.lines
	SaidLately.lines = []
	GameState.new_game()
	Glim.set_found()
	Banter._cfg = {"moments": [PLACE, FIRST]}
	_yard = Yard.new()
	_yard.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_yard)
	_yard.patch = Pilot.new()
	_yard.add_child(_yard.patch)
	_yard.orbit = SliceOrbit.new()
	_yard.add_child(_yard.orbit)
	_yard.orbit.w = _yard
	_yard.orbit.hub_frame = HubFrame.new()
	_yard.add_child(_yard.orbit.hub_frame)
	_sites = OrbitSites.new()
	_yard.add_child(_sites)
	_yard.orbit.sites = _sites
	_sites.so = _yard.orbit
	_sites.hop = HubHop.new()
	_yard.add_child(_sites.hop)
	_sites.sm = SiteManager.new()
	_yard.add_child(_sites.sm)
	_hub = HubPurpose.new()
	_sites.add_child(_hub)  # attach the manager afterwards, without building the HUD
	_sites.purpose = _hub
	_hub.sm = _sites.sm
	_site = SitePrefab.new()
	_sites.sm.add_child(_site)
	_site.position = Vector3(100, 10, 300)
	_site.content = Node3D.new()
	_site.add_child(_site.content)
	_site.is_built = true
	_model = Node3D.new()
	_site.content.add_child(_model)
	_model.position = Vector3(2, 0, -1)
	_model.set_meta("landmark", {"pos": FOOT, "top": FOOT + Vector3.UP * 15.0})
	_arrive("verdance", 7)
	var director := GlimDirector.new()
	director.name = "GlimDirector"
	_yard.add_child(director)
	director.bot = GlimBot.new()
	_yard.add_child(director.bot)
	_yard.add_child(Subtitles.new())
	_talk = Talk.new()
	_talk.world = _yard
	_yard.add_child(_talk)


func after_each() -> void:
	_yard.free()
	Banter._cfg = _cfg
	Subtitles.current = _bar
	Subtitles.chat_up = _chat_up
	SaidLately.lines = _log
	PlanetCfg.current = _planet
	HubPlan.active_planet = _active
	GameState.from_dict(_saved)


func _arrive(planet: String, index: int) -> void:
	PlanetCfg.current = planet
	_hub.planet = planet
	_hub.site = index
	_sites.sm.planet_id = planet
	_sites.sm.prefabs.clear()
	_sites.sm.prefabs.resize(index + 1)
	_sites.sm.prefabs[index] = _site
	_yard.orbit.hub_frame.hub = index
	_yard.patch.global_position = _model.to_global(FOOT)


func test_only_the_matching_world_and_site_within_wake_reach() -> void:
	for planet: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		_arrive(planet, 5)
		var tag: String = "near_%s_5" % planet
		assert_true(_talk.tag(tag), planet)
		assert_false(_talk.tag("near_%s_7" % planet))
		assert_false(_talk.tag("near_%s_05" % planet))
		_yard.patch.global_position += Vector3.UP * HubPurpose.LANDMARK_REACH_M
		assert_true(_talk.tag(tag), "at the edge")
		_yard.patch.global_position += Vector3.UP * 0.1
		assert_false(_talk.tag(tag), "still in the same yard")
		_yard.patch.global_position = FOOT
		assert_false(_talk.tag(tag), "local coordinates are not world coordinates")
	_arrive("ochre", 7)
	_talk.note("near_verdance_7")
	assert_false(_talk.tag("near_verdance_7"), "same number elsewhere, even with a fresh note")


func test_a_pad_is_still_a_fallback_for_other_callers_but_never_for_a_chat() -> void:
	_model.remove_meta("landmark")
	var pad: Dictionary = _hub.landmark(7)
	assert_true(pad.has("pos"))
	assert_eq(_hub.built_landmark(7), {})
	_yard.patch.global_position = pad.get("pos", Vector3.ZERO)
	assert_false(_talk.fits(PLACE))
	var town := VerdanceSite.new()
	_site.content.add_child(town)
	town.dressing = StreetDressing.new()
	town.add_child(town.dressing)
	town.dressing._lm_kind = "crane"
	town.dressing._lm_pos = FOOT
	_yard.patch.global_position = town.dressing.to_global(FOOT)
	assert_true(_talk.fits(PLACE))
	town.free()
	var tide := TideSite.new()
	_site.content.add_child(tide)
	tide._landmark = {"kind": "crane", "pos": FOOT}
	_arrive("tidewell", 7)
	_yard.patch.global_position = tide.to_global(FOOT)
	assert_true(_talk.tag("near_tidewell_7"))
	tide.queue_free()
	assert_false(_talk.tag("near_tidewell_7"))


func test_no_chat_during_flight_rebuild_or_a_stale_visit() -> void:
	assert_true(_talk.fits(PLACE))
	_sites.hop.flying = true
	assert_false(_talk.fits(PLACE))
	_sites.hop.flying = false
	_site.is_built = false
	assert_false(_talk.fits(PLACE))
	_site.is_built = true
	_site.content.hide()
	assert_false(_talk.fits(PLACE))
	_site.content.show()
	_model.hide()
	assert_false(_talk.fits(PLACE))
	_model.show()
	_yard.orbit.hub_frame.hub = -1
	assert_false(_talk.fits(PLACE))
	_yard.orbit.hub_frame.hub = 7
	PlanetCfg.current = ""
	assert_false(_talk.fits(PLACE))
	PlanetCfg.current = "verdance"
	_sites.sm.planet_id = "anvil"
	assert_false(_talk.fits(PLACE))
	_sites.sm.planet_id = "verdance"
	assert_true(_talk.fits(PLACE))
	_sites.sm.remove_child(_site)
	assert_false(_talk.fits(PLACE))
	_sites.sm.add_child(_site)
	assert_true(_talk.fits(PLACE))
	_yard.remove_child(_yard.patch)
	assert_false(_talk.fits(PLACE))
	_yard.add_child(_yard.patch)


func test_departure_before_or_during_play_then_one_complete_chat_across_travel() -> void:
	assert_eq(_talk.pick(true), FIRST)
	Banter.st()["heard"] = 1
	Glim.set_found(false)
	assert_eq(_talk.pick(false), {})
	Glim.set_found()
	var picked: Dictionary = _talk.pick(false)
	assert_eq(picked, PLACE)
	var foot: Vector3 = _yard.patch.global_position
	_yard.patch.global_position = Vector3.ZERO
	_talk.play(picked)
	assert_true(_talk.playing.is_empty())
	_yard.patch.global_position = foot
	_talk.play(picked)
	assert_eq(_talk.playing, PLACE)
	_yard.patch.global_position = Vector3.ZERO
	_talk._play(0.1)
	assert_true(_talk.playing.is_empty())
	assert_false(Subtitles.chat_up)
	assert_eq(_talk.bubble.text(), "")
	assert_false("test_place" in Banter.st()["seen"])
	_yard.patch.global_position = foot
	_talk.play(_talk.pick(false))
	_talk._play(_talk._left + 1.0)
	assert_eq(_talk.beat, 1)
	_talk._play(_talk._left + 1.0)
	assert_true(_talk.playing.is_empty())
	assert_has(Banter.st()["seen"], "test_place")
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	var carry: Dictionary = CradleMode._carry_flags()
	GameState.new_game()
	Banter.keep(carry)
	Glim.set_found()
	_arrive("verdance", 7)
	assert_true(_talk.fits(PLACE))
	assert_has(Banter.st()["seen"], "test_place")
	assert_eq(_talk.pick(false), {})
	assert_eq(_talk.pick(true), FIRST)


func test_other_reactions_can_outlast_their_trigger() -> void:
	_talk.note("cleaned", 0.1)
	var m: Dictionary = {"id": "test_other", "when": ["cleaned"], "beats": FIRST["beats"]}
	_talk.play(m)
	_talk._play(0.2)
	assert_false(_talk.tag("cleaned"))
	assert_eq(_talk.playing, m)
