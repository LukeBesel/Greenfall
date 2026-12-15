extends GutTest
## F163. Offline edits on two computers with clocks wrong by up to 24 hours: conflict policies
## compared on the same 2,000 seeded scenarios by lost play and false alarms.
## Run: godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_163.gd -gexit
## The scenarios are a model (tools/fable/f163/skew_model.gd). Today's rule in it is the real
## SteamCloud.pick_newer, and the model is checked against the real sync code on disk below.

const Model := preload("res://tools/fable/f163/skew_model.gd")
const Policies := preload("res://systems/fable/f163/policies.gd")
const Device := preload("res://tools/fable/f161/device.gd")
const FakeSteam := preload("res://tools/fable/f161/fake_steam.gd")
const ROOT := "user://fable_f163"
const SEED := 11
const N := 2000
const H := 3600.0


func after_all() -> void:
	Device.wipe(ROOT)


func _line(tag: String, p: String, r: Dictionary) -> void:
	print("[f163] %-22s %-9s lost %6d of %d min (%4.1f%%), %5d min of it with no fork | alarms %4d, false %4d of %d | forks lost silently %3d of %d" % [
		tag, p, r.lost_minutes, r.played_minutes, 100.0 * r.lost_minutes / r.played_minutes, r.lost_minutes_no_fork, r.alarms, r.false_alarms, r.n - r.forks, r.silent_fork_losses, r.forks])


func test_todays_stamp_rule_loses_play_without_any_fork_once_clocks_are_wrong() -> void:
	var last: int = -1
	for skew_h: float in [0.0, 1.0, 6.0, 24.0]:
		var r: Dictionary = Model.sweep("stamp", SEED, N, skew_h * H)
		_line("clock error +-%.0f h" % skew_h, "stamp", r)
		assert_eq(int(r.alarms), 0, "the stamp rule never asks")
		assert_eq(int(r.silent_fork_losses), int(r.forks), "every fork drops one branch without a word")
		if skew_h == 0.0:
			assert_eq(int(r.lost_minutes_no_fork), 0, "with right clocks, taking turns loses nothing")
		else:
			assert_gt(int(r.lost_minutes_no_fork), last, "+-%.0f h: more play lost while only taking turns" % skew_h)
		last = int(r.lost_minutes_no_fork)
	assert_gt(last, 50000, "at +-24 h over 50,000 minutes are lost in scenarios with no conflict at all")


func test_policies_compared_at_24_hours_of_clock_error() -> void:
	var by: Dictionary = {}
	for p: String in Policies.ALL:
		by[p] = Model.sweep(p, SEED, N, 24.0 * H)
		_line("clock error +-24 h", p, by[p])
	by["window48"] = Model.sweep("window", SEED, N, 24.0 * H, 0.0, 48.0 * H)
	_line("clock error +-24 h", "window48", by["window48"])
	var non_forks: int = N - int(by["stamp"].forks)
	# A 24 h window is not enough: two clocks each wrong by 24 h disagree by up to 48 h.
	assert_gt(int(by["window"].lost_minutes_no_fork), 0, "window 24 h still loses play with no fork")
	assert_eq(int(by["window48"].lost_minutes_no_fork), 0, "window 48 h does not")
	assert_gt(int(by["window48"].silent_fork_losses), 0, "but a fork whose two ends are days apart still slips through")
	assert_gt(int(by["window48"].false_alarms), non_forks / 2, "and it alarms on most ordinary turn-taking (%d of %d)" % [by["window48"].false_alarms, non_forks])
	# Play time never picks the ancestor, never asks, and silently drops the shorter branch of a fork.
	assert_eq(int(by["playtime"].lost_minutes_no_fork), 0)
	assert_eq(int(by["playtime"].alarms), 0)
	assert_gt(int(by["playtime"].silent_fork_losses), int(by["stamp"].forks) * 9 / 10)
	assert_lt(int(by["playtime"].lost_minutes), int(by["stamp"].lost_minutes), "it loses less than the stamp rule (it keeps the longer branch)")
	# Choices and lineage: nothing lost, an alarm for every fork and for nothing else.
	for p: String in ["choices", "lineage"]:
		assert_eq(int(by[p].lost_minutes), 0, "%s: no play lost" % p)
		assert_eq(int(by[p].false_alarms), 0, "%s: no false alarm" % p)
		assert_eq(int(by[p].alarms), int(by[p].forks), "%s: one alarm per fork" % p)


func test_clock_free_policies_do_not_care_about_the_clock() -> void:
	for p: String in ["playtime", "choices", "lineage"]:
		var a: Dictionary = Model.sweep(p, SEED, N, 0.0)
		var b: Dictionary = Model.sweep(p, SEED, N, 24.0 * H)
		for k: String in ["alarms", "false_alarms", "lost_minutes", "silent_fork_losses"]:
			assert_eq(int(a[k]), int(b[k]), "%s: %s is the same at 0 and 24 h of clock error" % [p, k])


func test_when_choices_can_shrink_only_lineage_stays_free_of_false_alarms() -> void:
	# One session in ten also removes an old flag, as a newer build's migration does.
	var c: Dictionary = Model.sweep("choices", SEED, N, 24.0 * H, 0.1)
	var l: Dictionary = Model.sweep("lineage", SEED, N, 24.0 * H, 0.1)
	_line("10% of sessions prune", "choices", c)
	_line("10% of sessions prune", "lineage", l)
	assert_gt(int(c.false_alarms), 50, "choices: a pruned flag looks like a fork (%d false alarms)" % c.false_alarms)
	assert_eq(int(c.lost_minutes), 0, "but it still loses nothing: it asks instead")
	assert_eq(int(l.false_alarms), 0, "lineage: none")
	assert_eq(int(l.lost_minutes), 0)


func test_the_model_agrees_with_the_real_sync_code_on_disk() -> void:
	# 40 scenarios replayed through SaveManager.write_dict and SteamCloud.sync_dir on two scratch
	# save trees; which sessions survive where must match the model's "stamp" run.
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var checked: int = 0
	for i: int in 40:
		var sc: Dictionary = Model.scenario(rng, 24.0 * H)
		var want: Dictionary = Model.run(sc, "stamp")
		Device.wipe(ROOT)
		var steam := FakeSteam.new()
		var devs := {"A": Device.new("A", ROOT.path_join("A"), steam, float(sc["skew"]["A"])), "B": Device.new("B", ROOT.path_join("B"), steam, float(sc["skew"]["B"]))}
		var live := {"A": Model.start_save(), "B": Model.start_save()}
		# Both start from the same synced save.
		devs["A"].write(devs["A"].slot_path(1, 0), live["A"], 1796000000.0 - float(sc["skew"]["A"]))
		devs["B"].sync()
		for d: String in devs:
			devs[d].online = false
		for step: Dictionary in sc["steps"]:
			var dev: Device = devs[step["dev"]]
			if str(step["do"]) == "play":
				var cur: Dictionary = dev.read(dev.slot_path(1, 0))
				Model.play(cur, step, 0.0)
				dev.write(dev.slot_path(1, 0), cur, float(step["t"]))
			else:
				dev.online = true
				dev.sync()
				dev.online = false
		for d: String in devs:
			var got: Array = _markers(devs[d].read(devs[d].slot_path(1, 0)))
			assert_eq(got, _markers(want[d]), "scenario %d (%s): computer %s holds the same sessions on disk as in the model" % [i, sc["kind"], d])
		checked += 1
	assert_eq(checked, 40)


func _markers(d: Dictionary) -> Array:
	var out: Array = []
	for k: String in d.get("flags", {}):
		if k.begins_with("s_"):
			out.append(k)
	out.sort()
	return out
