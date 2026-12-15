extends GutTest
## [F065] One action and one target from the card, optional Bot Bay invitations and timed
## discoveries, through menus, flights and Continue. The primary steps are the game's own: the real
## Objectives.current() and step_target() at each state of the card's way from the crash to the
## rocket (the F061 story world). F065_WIDE=1 prints the tables.

const QuestWorld := preload("res://systems/fable/f061/quest_world.gd")
const QuestSearch := preload("res://tools/fable/f061/quest_search.gd")
const OneAction := preload("res://systems/fable/f065/one_action.gd")
const Reader := preload("res://systems/fable/f065/card_reader.gd")
const Replay := preload("res://tools/fable/f065/interrupt_replay.gd")

var primaries: Array[Dictionary] = []
var wide := false
var bay: Dictionary
var back: Dictionary
var part: Dictionary


func before_all() -> void:
	wide = OS.get_environment("F065_WIDE") == "1"
	var q := QuestWorld.new()
	q.open(self)
	var srch := QuestSearch.new(q)
	var fresh := q.fresh()
	srch.explore(fresh, 0, "fresh")
	var last := ""
	for s: Dictionary in srch.card_states(fresh):
		q.restore(s)
		var card := q.card()
		var p := Reader.primary(card, q.ob.step_target(card))
		if str(p.id) != last:
			primaries.append(p)
			last = str(p.id)
	q.close()
	var offer := {"id": "hex3", "_scoopie_offer": true}
	bay = Reader.invitations(offer, Vector3(4, 0, 2))[0]
	back = Reader.return_invite("Garden Row", Vector3(9, 0, 9))
	part = Reader.part_signal(true, Vector3(30, 0, 5), 40.0)


func test_the_real_card_gives_the_primary_steps() -> void:
	assert_eq(primaries.size(), 20, "one per card step from the crash to the rocket")
	var open := 0
	for p: Dictionary in primaries:
		assert_ne(str(p.id), "")
		assert_true(str(p.to) in ["bench", "hex"], "%s: %s" % [p.id, p.to])
		open += 1 if str(p.to) == "hex" else 0
	assert_eq(open, 5, "open-ended cleanup steps")
	assert_eq(str(primaries[0].id), "dump3")
	assert_eq(str(primaries[primaries.size() - 1].id), "shuttle")


func test_the_reader_takes_the_cards_own_interruptions() -> void:
	assert_eq(Reader.primary({"id": "tower", "_bay_action": "sell"}, {"to": "bench"}).action, "sell", "a carried bale first")
	assert_eq(Reader.primary({"id": "tower", "_bay_action": "sell"}, {"to": "bench"}).to, "depot")
	assert_eq(Reader.primary({"id": "robot", "_bay_action": "save"}, {"to": "hex"}).action, "earn")
	assert_eq(Reader.primary({"id": "robot", "_bay_order": "scoopie", "_bay_site": "home"}, {"to": "place"}).to, "bay")
	assert_eq(Reader.primary({"id": "research1", "_research_active": true}, {"to": "hex"}).action, "wait")
	assert_eq(Reader.invitations({"id": "hex10", "_haul_offer": true})[0].id, "hire_haulbug")
	assert_eq(Reader.invitations({"id": "hex10"}).size(), 0)
	assert_eq(float(back.lasts), 25.0, "Objectives.RETURN_INVITE_MS")
	assert_true(Reader.primary({}).is_empty())


func test_the_rules_one_by_one() -> void:
	var hex := {"id": "hex10", "action": "do", "to": "hex"}
	var bench := {"id": "base2", "action": "do", "to": "bench"}
	var memo := OneAction.new_memo()
	var offers: Array = [bay, back]
	OneAction.observe(memo, offers, 100.0)
	var d := OneAction.decide(bench, offers, "", 100.0, memo)
	assert_eq(d.source, "primary", "a step with a place of its own keeps the target")
	assert_eq(d.also, ["hire_scoopie", "return_yard"] as Array[String], "both offers are notes")
	d = OneAction.decide(hex, offers, "", 100.0, memo)
	assert_eq(d.source, "timed:return_yard", "an open-ended step lends the target to a timed discovery")
	assert_eq(d.primary, "hex10", "and stays the primary step")
	assert_eq(d.also, ["hire_scoopie"] as Array[String])
	d = OneAction.decide(hex, offers, "", 125.0, memo)
	assert_eq(d.source, "primary", "the window closed")
	assert_true(OneAction.take(memo, offers, "hire_scoopie", 126.0))
	d = OneAction.decide(bench, offers, "", 126.0, memo)
	assert_eq(d.source, "invite:hire_scoopie", "an invitation the player took is the action")
	assert_eq(d.to, "bay")
	d = OneAction.decide(bench, offers, "modal", 126.0, memo)
	assert_eq(d.source, "hold")
	assert_eq(d.to, "")
	assert_eq(d.resume.source, "invite:hire_scoopie", "what comes back after the menu")
	OneAction.observe(memo, [back], 130.0)
	assert_eq(memo.taken, "", "the Bot Bay withdrew the offer: back to the card")
	assert_eq(OneAction.decide(bench, [back], "", 130.0, memo).source, "primary")
	assert_false(OneAction.take(memo, [back], "return_yard", 130.0), "a closed window cannot be taken")
	OneAction.observe(memo, offers, 140.0)
	OneAction.decline(memo, "hire_scoopie")
	assert_eq(OneAction.decide(bench, offers, "", 141.0, memo).also, [] as Array[String], "declined: not even a note")
	var text := JSON.stringify(memo)
	assert_eq(JSON.stringify(JSON.parse_string(text)), text, "the memo is plain JSON")


func _scripts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sets := Replay.offer_sets(bay, back, part)
	var breaks := Replay.break_sets()
	for i: int in primaries.size() - 1:
		for name: String in sets:
			for cut: String in breaks:
				out.append({"name": "%s to %s, %s, %s" % [primaries[i].id, primaries[i + 1].id, name, cut], "offer_set": name, "cut": cut,
					"primaries": [[0, primaries[i]], [60, primaries[i + 1]]], "offers": sets[name].offers, "acts": sets[name].acts, "breaks": breaks[cut]})
	return out


func test_every_second_gives_one_answer_and_every_interruption_recovers() -> void:
	var replay := Replay.new()
	var runs := 0
	var skipped := 0
	var bad: Array[String] = []
	for script: Dictionary in _scripts():
		if Replay.act_in_flight(script):
			skipped += 1
			continue
		runs += 1
		var diff := replay.differences(script)
		if not diff.is_empty():
			bad.append("%s: second %d" % [script.name, diff[0]])
	assert_eq(replay.faults.size(), 0, "rule faults, first: %s" % ("" if replay.faults.is_empty() else replay.faults[0]))
	assert_eq(bad.size(), 0, "plays that do not recover, first: %s" % ("" if bad.is_empty() else bad[0]))
	assert_eq(runs, 3401)
	assert_eq(skipped, 190)
	if wide:
		print("F065 plays replayed %d, not comparable %d, seconds checked %d" % [runs, skipped, runs * 2 * Replay.LENGTH])


## The same plays under the rule the game uses for Juno's return invitation today: a window on
## the engine's tick clock, held in memory only. Dropping it on Continue is the game's choice
## (tests/test_story_arc.gd pins it); the menu case is the one worth a look.
func test_a_window_on_the_tick_clock_does_not_recover() -> void:
	var replay := Replay.new()
	var by_cut: Dictionary = {}
	var runs := 0
	var lost := 0
	for script: Dictionary in _scripts():
		if Replay.act_in_flight(script) or not str(script.offer_set).begins_with("return invitation") and str(script.offer_set) != "all three":
			continue
		runs += 1
		var diff := replay.differences(script, "ticks")
		var kind := str(script.cut).get_slice(" at ", 0)
		if not by_cut.has(kind):
			by_cut[kind] = [0, 0]
		by_cut[kind][1] += 1
		if not diff.is_empty():
			by_cut[kind][0] += 1
			lost += 1
	assert_eq(int(by_cut["none"][0]), 0, "no interruption, no difference")
	assert_eq(int(by_cut["flight"][0]), 0, "a flight is play time on both clocks")
	assert_gt(int(by_cut["menu"][0]), 0, "a menu eats the window")
	assert_gt(int(by_cut["Continue"][0]), 0, "Continue drops it (the game means to)")
	if wide:
		print("F065 tick clock: %d of %d plays with a return invitation differ after the interruption: %s" % [lost, runs, by_cut])
	gut.p("tick clock: %d of %d differ %s" % [lost, runs, by_cut])


func test_a_window_survives_a_menu_and_continue_to_the_second() -> void:
	var hex := {"id": "hex10", "action": "do", "to": "hex"}
	var memo := OneAction.new_memo()
	OneAction.observe(memo, [back], 200.0)
	assert_eq(OneAction.closes_at(back, memo), 225.0)
	# Forty seconds in the pause menu: the play clock still reads 210.
	OneAction.observe(memo, [back], 210.0, "modal")
	assert_eq(OneAction.decide(hex, [back], "modal", 210.0, memo).resume.source, "timed:return_yard")
	memo = JSON.parse_string(JSON.stringify(memo))
	OneAction.observe(memo, [back], 210.0)
	assert_eq(OneAction.decide(hex, [back], "", 224.0, memo).source, "timed:return_yard", "still open after Continue")
	assert_eq(OneAction.decide(hex, [back], "", 225.0, memo).source, "primary", "closed on time")
	OneAction.observe(memo, [], 230.0)
	OneAction.observe(memo, [back], 240.0)
	assert_eq(OneAction.decide(hex, [back], "", 240.0, memo).source, "primary", "the same discovery never opens twice")


func test_an_offer_first_seen_behind_a_menu_starts_when_it_can_be_shown() -> void:
	var hex := {"id": "hex3", "action": "do", "to": "hex"}
	var memo := OneAction.new_memo()
	OneAction.observe(memo, [back], 50.0, "flight")
	assert_false((memo.seen as Dictionary).has("return_yard"))
	assert_eq(OneAction.decide(hex, [back], "flight", 50.0, memo).resume.source, "primary")
	OneAction.observe(memo, [back], 58.0)
	assert_eq(OneAction.closes_at(back, memo), 83.0, "the full 25 s from landing")
