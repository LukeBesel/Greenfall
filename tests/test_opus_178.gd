extends GutTest
## O178 (docs/opus/O178.md): remote credit when the last tiles need an upgrade Lumi lacks.
## The loaded-globe half (real crews on every Verdance site, real laid cells classed with
## Pace.hex_clearable, real landings and surveys) is tools/opus/o178/probe.gd. Here: the credit
## rule those landings go through, Homeward.store_current / cap_for / clean_share on the real
## profile state, with a remote planet % above the cap of a missing later-planet tech.

var _keep_profile: Dictionary
var _keep_persist: bool


func before_each() -> void:
	_keep_profile = CradleMode.profile.duplicate(true)
	_keep_persist = CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.from_dict({"current": 0, "worlds": [{"index": 0, "slot": 0, "name": "Verdance", "planet": "verdance"}]})
	Homeward.techs().clear()


func after_each() -> void:
	CradleMode.profile = _keep_profile
	CradleMode.persist = _keep_persist


func test_survey_credit_stops_at_the_cap_and_resumes_with_the_tech() -> void:
	assert_eq(Homeward.current_planet(), 0)
	var cap: float = Homeward.cap_for(0)
	assert_eq(Homeward.blocking_tech(0), "deep_drill")
	assert_almost_eq(cap, 0.68, 1e-9)
	# The crews cleaned 99.526 % remotely (probe: 8822 / 8864 counted cells, bridge broken).
	var live: float = 8822.0 / 8864.0
	Homeward.store_current(live)
	assert_almost_eq(Homeward.stored_pct(0), cap, 1e-9, "credit stops at the cap")
	# A second survey at the same share neither lowers nor raises it.
	Homeward.store_current(live)
	assert_almost_eq(Homeward.stored_pct(0), cap, 1e-9)
	# The tech arrives from another planet: the already-cleaned cells count at the next survey.
	Homeward.techs().append("deep_drill")
	assert_almost_eq(Homeward.cap_for(0), 0.8, 1e-9)
	assert_eq(Homeward.blocking_tech(0), "tide_pump")
	Homeward.store_current(live)
	assert_almost_eq(Homeward.stored_pct(0), 0.8, 1e-9, "none of the remote work is lost")
	for t: String in ["tide_pump", "heat_core", "cryo_beacon"]:
		Homeward.techs().append(t)
	Homeward.store_current(live)
	assert_almost_eq(Homeward.stored_pct(0), live, 1e-9, "every tech in: the live share")
	assert_lt(Homeward.stored_pct(0), 1.0, "the last 42 cells (far bank of the Wend) still wait for Lumi or the bridge")


func test_stored_share_never_drops_when_a_cap_returns() -> void:
	Homeward.techs().append("deep_drill")
	Homeward.store_current(0.75)
	assert_almost_eq(Homeward.stored_pct(0), 0.75, 1e-9)
	Homeward.techs().clear()  # a profile that lost the tech (rollback): the best value stays
	Homeward.store_current(0.75)
	assert_almost_eq(Homeward.stored_pct(0), 0.75, 1e-9)
	assert_almost_eq(Homeward.clean_share(0), 0.75, 1e-9)
