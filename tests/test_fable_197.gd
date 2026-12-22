extends GutTest
## F197: the crew finishes the last block a bank transition needs while Lumi is at the
## bridge controls. No order of "crew finishes" and "press" loses the block's credit or
## takes the repair price twice, on a fresh profile and on an older save, and the same
## holds for the last block of each bank after the bridge.

const Race := preload("res://tools/fable/f197/repair_race.gd")
const PRICE := 25.0

var h: Race
var slot: int = 0


func before_all() -> void:
	h = Race.new(self)
	h.begin()
	h.listen()


func after_all() -> void:
	await h.end()


## A saved game one block short of the bridge, with Lumi's wallet at `wallet` parts.
func _one_short(kind: String) -> int:
	slot += 1
	assert_eq(await h.open_profile(kind, slot), "")
	var need: int = h.reading()["repair_at"]
	h.stage("west", need - 1)
	await h.save_and_continue(slot)
	assert_eq(h.reading()["west"], need - 1, "staged one short")
	return need


func _again() -> void:
	await h.continue_game(slot)  # the save still holds the game one block short
	h.toasts.clear()
	assert_true(await h.to_controls(), "Lumi is at the controls and they are offered")


func test_bridge_repair_while_the_crew_finishes_the_last_block() -> void:
	for kind: String in ["fresh", "old"]:
		var need: int = await _one_short(kind)

		# Press before the block is done: refused, nothing taken.
		await _again()
		h.set_parts(PRICE + 5.0)
		h.press()
		h.press()
		var s: Dictionary = h.snap()
		assert_eq([s["parts"], s["fixed_flag"], s["deck"], s["repairs"]], [PRICE + 5.0, false, false, 0], kind + ": early press")

		# The crew finishes and Lumi presses in the same frame, in every order.
		for order: Array in [["A", "P"], ["P", "A", "P"], ["A", "P", "P", "P"], ["P", "P", "A", "P", "P"]]:
			await _again()
			h.set_parts(PRICE + 5.0)
			var last: int = h.next_block("west")
			var paid: Dictionary = {}
			var spent: float = 0.0
			for a: String in order:
				if a == "A":
					paid = h.crew_finish(last)
				else:
					var p0: float = h.parts()
					h.press()
					spent += p0 - h.parts()
			s = h.snap()
			var name: String = "%s %s" % [kind, " ".join(order)]
			assert_eq(paid["counted"], 1, name + ": the block is counted once")
			assert_gt(float(paid["cubes"]), 0.0, name + ": the block is paid")
			assert_eq(spent, PRICE, name + ": the price is taken once")
			assert_eq([s["fixed_flag"], s["deck"], s["repairs"], s["open_notes"]], [true, true, 1, 1], name)
			assert_eq(s["west"], need, name)
			# More presses and a second finishing write on the same block change nothing.
			var again: Dictionary = h.crew_finish(last)
			h.press()
			await h.frames(3)
			h.press()
			assert_eq([again["cubes"], again["parts"], again["counted"]], [0.0, 0.0, 0], name + ": no second pay for the block")
			var s2: Dictionary = h.snap()
			assert_eq([s2["parts"], s2["repairs"], s2["open_notes"]], [s["parts"], 1, 1], name + ": later presses")

		# Lumi holds the key down frame after frame; the crew finishes on the fourth.
		await _again()
		h.set_parts(PRICE)
		var block: int = h.next_block("west")
		var before: float = h.parts()
		var earned: float = 0.0
		for f: int in 10:
			h.press()
			if f == 3:
				earned = float(h.crew_finish(block)["parts"])
			await h.frames(1)
		s = h.snap()
		assert_eq(s["parts"], before + earned - PRICE, kind + ": held key, one price")
		assert_eq([s["repairs"], s["open_notes"], s["fixed_flag"]], [1, 1, true])

		# The crew's last bite leaves a crumb (under 5%): the block still counts.
		await _again()
		h.set_parts(PRICE + 5.0)
		var crumb: Dictionary = h.crew_finish(h.next_block("west"), 0.04)
		h.press()
		s = h.snap()
		assert_eq([crumb["counted"], s["fixed_flag"], s["repairs"]], [1, true, 1], kind + ": a crumb left")

		# One part short when the block lands. Whatever the block pays in parts is Lumi's;
		# the bridge opens only once the price is there, and takes it once.
		await _again()
		h.set_parts(PRICE - 1.0)
		var pay: Dictionary = h.crew_finish(h.next_block("west"))
		var have: float = h.parts()
		h.press()
		s = h.snap()
		if have < PRICE:
			assert_eq([s["parts"], s["fixed_flag"], s["repairs"]], [have, false, 0], kind + ": short by a part")
			h.set_parts(PRICE)
			h.press()
			s = h.snap()
		assert_eq([s["fixed_flag"], s["repairs"]], [true, 1])
		assert_eq(s["parts"], maxf(have, PRICE) - PRICE)
		print("[f197] %s: last block paid %.1f cubes and %d parts; bridge at %d blocks" % [kind, pay["cubes"], int(pay["parts"]), need])

		# The block lands, the game is saved and continued before any press: still offered.
		await _again()
		h.set_parts(PRICE)
		h.crew_finish(h.next_block("west"))
		var kept: float = h.parts()
		slot += 1
		SaveManager.finish_write()
		# Save to the same profile is fine: this is the last case for this profile.
		await h.save_and_continue(slot - 1)
		slot -= 1
		h.toasts.clear()
		assert_eq(h.reading()["west"], need, kind + ": the block is in the save")
		assert_eq(h.parts(), kept)
		assert_true(await h.to_controls())
		h.press()
		s = h.snap()
		assert_eq([s["fixed_flag"], s["repairs"], s["parts"]], [true, 1, kept - PRICE], kind + ": repair after Continue")
		# Repaired, saved, continued: the bridge stays open and takes nothing more.
		await h.save_and_continue(slot)
		h.toasts.clear()
		var open_ok: bool = await h.to_controls()
		h.press()
		s = h.snap()
		assert_false(open_ok, kind + ": no controls offered on an open bridge")
		assert_eq([s["fixed_flag"], s["deck"], s["repairs"], s["parts"], s["open_notes"]], [true, true, 1, kept - PRICE, 0])


## After the bridge: the crew finishes the last block of the last bank.
func test_parts_found_once_when_the_crew_finishes_a_bank() -> void:
	for plan: Array in [["fresh", "east"], ["old", "east"], ["old", "west"]]:
		slot += 1
		var kind: String = plan[0]
		var last_bank: String = plan[1]
		assert_eq(await h.open_profile(kind, slot), "")
		var r: Dictionary = h.reading()
		h.stage("west", r["repair_at"])
		h.set_parts(PRICE)
		h.town().use()
		assert_true(Bellford.bridge_fixed())
		var goal: Dictionary = {"west": int(r["goal_w"]), "east": int(r["goal_e"])}
		var other: String = "west" if last_bank == "east" else "east"
		h.stage(other, goal[other])
		h.stage(last_bank, goal[last_bank] - 1)
		await h.save_and_continue(slot)
		h.toasts.clear()
		r = h.reading()
		assert_eq([r["task"], r["banks"]], ["wend_" + last_bank, false], "%s: one %s block to go" % [kind, last_bank])
		var c0: float = h.cubes()
		var pay: Dictionary = h.crew_finish(h.next_block(last_bank))
		assert_eq(pay["counted"], 1)
		# The save falls in the same frame, before the town has measured again.
		assert_false(bool(GameState.flags.get(Bellford.FLAG_BANKS, false)), "not measured yet")
		var name: String = "%s, last %s block" % [kind, last_bank]
		var live: bool = slot % 2 == 0
		if live:
			for k: int in 3:
				await get_tree().process_frame
			var s: Dictionary = h.snap()
			assert_eq([s["banks"], s["parts_notes"]], [true, 1], name + ": found while playing")
			await h.frames(150)  # 2.5 s: past the town's slow poll
			assert_eq(h.snap()["parts_notes"], 1, name + ": told once")
		await h.save_and_continue(slot)
		var s3: Dictionary = h.snap()
		assert_true(s3["banks"], name + ": the parts are found after Continue")
		assert_eq(s3["parts_notes"], 1, name + ": told once in all")
		# Staging pays nothing, so this block is the save's first counted one: the
		# "Clean Slate" achievement (25 cubes) lands with it when the game keeps running.
		var slate: float = 25.0 if h.toasts.any(func(t: String) -> bool: return t.contains("Clean Slate")) else 0.0
		assert_almost_eq(h.cubes(), c0 + float(pay["cubes"]) + slate, 0.01, name + ": the block was paid once")
		assert_eq(h.reading()["task"], "", name + ": the card moves on")
		await h.save_and_continue(slot)
		assert_eq(h.snap()["parts_notes"], 1, name + ": a second Continue tells nothing new")
