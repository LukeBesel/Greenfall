extends GutTest
## F077: the save file around the final clear of a painted area, replayed.
## See docs/fable/F077.md. Real game, real crew (tools/fable/f077/section_replay.gd).

const Replay := preload("res://tools/fable/f077/section_replay.gd")
const SectionClose := preload("res://systems/fable/f077/section_close.gd")


func _snap(s: Replay) -> Dictionary:
	return {"save": s.save_now(), "ledger": s.ledger.duplicate(true), "dirty": s.dirty_left().size(), "painted": s.painted()}


func test_final_clear_pays_tells_and_reassigns_once_across_a_save() -> void:
	var s := Replay.new(self)
	s.begin()
	await s.new_game(1, "Section")
	s.reset_ledger()
	s.watch()
	s.stage()
	assert_eq(s.patch.size(), 3, "three touching junk hexes near home")
	assert_eq(s.painted(), 3)
	# Play to the final clear with a save taken at the end of every frame.
	var points := {}
	var prev := _snap(s)
	var f := 0
	while f < 3000 and not points.has("after"):
		await get_tree().physics_frame
		f += 1
		if not points.has("gap") and not points.has("closed"):
			var now := _snap(s)
			if now["dirty"] == 0:
				points["before"] = prev
				if int(now["ledger"]["area_signal"]) == 0:
					points["gap"] = now
					# The same moment with the proposed fix: close the area, then save.
					SectionClose.settle(s.crew())
					points["gap, closed before saving"] = _snap(s)
				else:
					points["closed"] = now
			prev = now
		elif int(s.ledger["area_signal"]) > 0 and not points.has("after"):
			await s.play(1.5)
			points["after"] = _snap(s)
	gut.p("final clear at frame %d, save points: %s" % [f, str(points.keys())])
	assert_true(points.has("before") and points.has("after"), "the section was finished")
	assert_eq(points["before"]["dirty"] > 0, true, "the save before still has junk in the section")
	assert_eq(int(s.ledger["area_signal"]), 1, "live: one area signal")
	assert_eq(int(s.ledger["area_notice"]), 1, "live: one notice")
	var live_jobs := s.jobs()
	# Replay each save as a Continue and add what happens after it to what had happened before it.
	for name: String in points:
		var p: Dictionary = points[name]
		s.ledger = (p["ledger"] as Dictionary).duplicate(true)
		await s.replay(p["save"])
		assert_eq(s.crew().units.size(), 3, "%s: the crew is back" % name)
		var waited := 0.0
		while waited < 40.0 and (s.dirty_left().size() > 0 or s.painted() > 0):
			await s.play(0.5)
			waited += 0.5
		await s.play(3.0)
		var l := s.ledger
		gut.p("%s: notice %d, signal %d, paid %s, closed %.1f s after the load, jobs %s, %s m from the section" % [name, l["area_notice"], l["area_signal"], str(l["paid"]), waited, str(s.jobs()), str(s.job_distance_m())])
		assert_eq(s.dirty_left().size(), 0, "%s: the section is clean" % name)
		assert_eq(s.painted(), 0, "%s: its paint is gone" % name)
		for cell: int in s.patch:
			assert_eq(int(l["paid"].get(cell, 0)), 1, "%s: hex %d paid its bonus once" % [name, cell])
		assert_eq(s.paid_in_save(), 3, "%s: all three hexes are recorded as paid" % name)
		assert_eq(int(GameState.stats.get("hexes_cleaned", 0)), (GameState.orbit.get("hexes_paid", {}) as Dictionary).size(), "%s: the hex counter matches the paid list" % name)
		var parts := GameState.get_currency("parts").to_float() + float(GameState.orbit.get("salvage_acc", 0.0)) + float(GameState.flags.get("whole_carry", {}).get("parts", 0.0))
		assert_almost_eq(parts, HexSalvage.per_hex() * float(GameState.stats.get("hexes_cleaned", 0)), 0.001, "%s: salvage Parts once per paid hex" % name)
		if name == "gap":
			assert_eq(int(l["area_notice"]), 0, "DEFECT (gap): the notice is never shown")
			assert_eq(int(l["area_signal"]), 0, "DEFECT (gap): the crew never reports the area finished")
		else:
			assert_eq(int(l["area_notice"]), 1, "%s: one notice in all" % name)
			assert_eq(int(l["area_signal"]), 1, "%s: one area signal in all" % name)
		var taken := {}
		for r: String in s.jobs():
			var job: int = s.jobs()[r]
			if job >= 0:
				assert_false(taken.has(job), "%s: hex %d has one robot" % [name, job])
				taken[job] = r
				assert_false(job in s.patch, "%s: nobody is sent back into the finished section" % name)
		assert_eq(taken.size(), 3, "%s: every robot has its next hex" % name)
		var same := 0
		for r: String in live_jobs:
			if live_jobs[r] in taken:
				same += 1
		gut.p("%s: %d of 3 next hexes are the ones taken without a load" % [name, same])
	s.unwatch()
	await s.end()
