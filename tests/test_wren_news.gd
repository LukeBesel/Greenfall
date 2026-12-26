extends GutTest
## A return receipt is a result of the landing, not the estimate on the map.

const SHIFT := {"elapsed": 5400.0, "cells": 7, "cubes": 35.0, "pct_gain": 0.004}


class Yard extends Node3D:
	var wren: Wren
	var patch: Patch
	var launching := false
	var building := false


var _old: Array
var _yard: Yard
var _sm: SiteManager
var _bar: Subtitles
var _heard: Array[String] = []
var _was_away: bool


func before_each() -> void:
	_was_away = InputGuard.away
	InputGuard.away = false
	_old = [GameState.flags, GameState.stats, PlanetCfg.current, Subtitles.current, Subtitles.film_holds_toasts,
		Subtitles.race_holds, Subtitles.chat_up, Settings.subtitles_enabled, Settings.subtitle_hold, SaidLately.lines.duplicate()]
	GameState.flags = {"signal_tower": 1, "wren_briefed": true}
	GameState.stats = {}
	PlanetCfg.current = "verdance"
	Subtitles.film_hold(false)
	Subtitles.race_hold(false)
	Subtitles.chat_up = false
	Settings.subtitles_enabled = true
	Settings.subtitle_hold = 1.0
	_heard.clear()
	_yard = Yard.new()
	add_child(_yard)
	_sm = autofree(SiteManager.new())
	_sm.sites = [{"cell": 600}, {"cell": 2}, {"cell": 1}]
	_yard.wren = Wren.new()
	_yard.wren.world = _yard
	_yard.add_child(_yard.wren)
	_yard.wren.set_process(false)
	_bar = Subtitles.new()
	_yard.add_child(_bar)
	_bar.set_process(false)
	_yard.wren.line_out.connect(_bar.show_line)
	_yard.wren.line_out.connect(func(line: String, _stage: int) -> void: _heard.append(line))


func after_each() -> void:
	InputGuard.away = _was_away
	_yard.free()
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	PlanetCfg.current = _old[2]
	Subtitles.current = _old[3]
	Subtitles.film_holds_toasts = _old[4]
	Subtitles.race_holds = _old[5]
	Subtitles.chat_up = _old[6]
	Settings.subtitles_enabled = _old[7]
	Settings.subtitle_hold = _old[8]
	SaidLately.lines = _old[9]


func _play(seconds: int) -> void:
	for _tick: int in range(2 * seconds):
		_yard.wren._process(0.5)
		_bar._process(0.5)
		var news := _yard.get_node_or_null("WrenNews") as WrenNews
		if news and news.is_processing() and not news.is_queued_for_deletion():
			news._process(0.5)


func test_more_than_one_hour_of_play_before_any_boost() -> void:
	var record := {}
	RemoteProgress.add_away(record, 3600.0)
	var shift := {"elapsed": RemoteProgress.landing_claim(record, 0).seconds, "seconds": 7200.0, "cells": 1}
	assert_eq(WrenNews.report(shift), "", "an hour exactly, even with a boosted crew")
	RemoteProgress.add_away(record, 0.25)
	shift.elapsed = RemoteProgress.landing_claim(record, 0).seconds
	shift.seconds = 900.0
	assert_eq(WrenNews.report(shift), tr("Lumi, your crew cleared one more hex."))
	var invalid := [{}, {"elapsed": INF, "cells": 2}, {"elapsed": 4000, "cells": 0, "units": 900.0},
			{"seconds": 4500.0, "cells": 7}, {"elapsed": 3800.0, "cells": -2}, {"elapsed": 5000.0, "cells": 0.8}]
	for bad: Dictionary in invalid:
		assert_eq(WrenNews.report(bad), "")


func test_report_names_only_a_unique_leader_by_cell_not_site_index() -> void:
	var shift := SHIFT.duplicate(true)
	shift["hubs"] = [{"hub": 1, "cells": 2}, {"hub": 2, "cells": 5}]
	var name_of_yard := HubPlan.hub_name("verdance", 1)
	assert_ne(name_of_yard, "")
	assert_ne(name_of_yard, HubPlan.hub_name("verdance", 2))
	assert_eq(WrenNews.report(shift, _sm), tr("The crew at %s cleared the most hexes, Lumi.") % name_of_yard)
	var total := tr("Your crew cleared %d more hexes, Lumi.") % 7
	var unranked := [[{"hub": 2, "cells": 7}], [{"hub": 2, "cells": 3}, {"hub": 1, "cells": 3}, {"hub": 600, "cells": 1}],
			[{"hub": 1, "cells": 2}, {"hub": 777, "cells": 5}], [{"hub": 1, "cells": 1}, {"hub": 2, "cells": 4}]]
	for rows: Array in unranked:
		shift["hubs"] = rows
		assert_eq(WrenNews.report(shift, _sm), total)


func test_the_receipt_has_its_own_turn_and_wren_reports_once() -> void:
	var pay := RemoteProgress.arrival_text(SHIFT, "Verdance")
	_bar.queue_toast(pay, "story")
	WrenNews.offer(_yard, SHIFT, _sm)
	WrenNews.offer(_yard, SHIFT, _sm)
	assert_eq(_bar._cur.get("notice"), pay)
	_play(12)
	assert_true(_heard.is_empty())
	_play(60)
	assert_eq(_heard, [WrenNews.report(SHIFT)])
	assert_eq(_bar.starts_total, 2)


func test_no_speaker_still_leaves_the_normal_pay_notice() -> void:
	Settings.subtitles_enabled = false
	var pay := RemoteProgress.arrival_text(SHIFT, "Verdance")
	_bar.queue_toast(pay, "story")
	WrenNews.offer(_yard, SHIFT, _sm)
	assert_null(_yard.get_node_or_null("WrenNews"))
	assert_eq(_bar._cur.get("notice"), pay)
	_play(20)
	assert_eq(_bar.starts_total, 1)
	assert_true(_heard.is_empty())


func test_film_before_delivery_and_race_give_way_to_a_new_quiet_turn() -> void:
	WrenNews.offer(_yard, SHIFT, _sm)
	_play(12)
	assert_eq(_yard.wren.queued(), 1)
	_yard.add_to_group(StoryScene.FILMS)
	_play(16)
	assert_true(_heard.is_empty())
	assert_eq(_yard.wren.queued(), 0)
	_yard.remove_from_group(StoryScene.FILMS)
	Subtitles.race_hold(true)
	_play(16)
	Subtitles.race_hold(false)
	_play(11)
	assert_true(_heard.is_empty())
	_play(2)
	assert_eq(_heard, [WrenNews.report(SHIFT)])


func test_a_departure_or_replaced_save_retires_the_queued_report(change: String = use_parameters(["flight", "flags", "planet"])) -> void:
	WrenNews.offer(_yard, SHIFT, _sm)
	_play(12)
	assert_eq(_yard.wren.queued(), 1)
	match change:
		"flight":
			_yard.launching = true
		"flags":
			GameState.flags = GameState.flags.duplicate(true)
		"planet":
			PlanetCfg.current = "ochre"
	_play(1)
	assert_true(_heard.is_empty())
	assert_eq(_yard.wren.queued(), 0)


func test_a_long_scene_cannot_leave_a_backlog() -> void:
	WrenNews.offer(_yard, SHIFT, _sm)
	Subtitles.film_hold(true)
	_play(121)
	Subtitles.film_hold(false)
	_play(20)
	assert_true(_heard.is_empty())
	assert_eq(_yard.wren.queued(), 0)


func test_return_tally_waits_for_focus_even_if_already_in_wrens_queue() -> void:
	WrenNews.offer(_yard, SHIFT, _sm)
	_play(12)
	assert_eq(_yard.wren.queued(), 1)
	InputGuard.away = true
	_play(121)
	assert_true(_heard.is_empty())
	assert_eq(_yard.wren.queued(), 0)
	InputGuard.away = false
	_play(12)
	assert_true(_heard.is_empty())
	_play(1)
	assert_eq(_heard, [WrenNews.report(SHIFT)])
