extends Node
## F002. Prints every reserve rule under every income profile.
## godot --headless --path . res://tools/fable/f002/compare.tscn -- --no-steam [--hours=40] [--grid]

const Campaign := preload("res://tools/fable/f002/campaign.gd")


func _ready() -> void:
	var hours := 40.0
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--hours="):
			hours = float(a.get_slice("=", 1))
	var sim := Campaign.new(self)
	sim.hold_game()
	print("[f002] story: %s" % ", ".join(Campaign.story().map(func(s: Dictionary) -> String:
		return "%s %d/%d" % [s.name, int(s.cost.cubes), int(s.cost.parts)])))
	for name: String in ([] if OS.get_cmdline_user_args().has("--grid-only") else Campaign.PROFILES.keys()):
		var set: Dictionary = sim.compare(Campaign.PROFILES[name], Campaign.RULES, {"hours": hours})
		print("[f002] profile %s %s" % [name, Campaign.PROFILES[name]])
		for rule: String in set:
			var r: Dictionary = set[rule]
			print("[f002]   %-8s story %s  robots built %2d (full %s)  line starved longest %s, total %s  worst story delay %s%s  least over reserve %d cubes %d parts  built by hour %s" % [
				rule, _hm(r.story_done_s) if r.story_left == 0 else "NOT DONE, stuck on %s" % r.stuck_on, r.built, _hm(r.full_at_s),
				_hm(r.worst_starve_s), _hm(r.starved_s), _hm(r.worst_delay_s), " (%s)" % r.worst_delay_on if r.worst_delay_on != "" else "",
				int(r.min_over_reserve.cubes) if r.min_over_reserve.cubes != INF else 0, int(r.min_over_reserve.parts) if r.min_over_reserve.parts != INF else 0,
				r.built_by_hour.slice(0, 12)])
	# Where the rules part ways: every mix of cube and Parts income.
	if OS.get_cmdline_user_args().has("--grid"):
		for cubes: float in [8.0, 20.0]:
			for hand: float in [2.0, 4.0, 6.0]:
				for bot: float in [0.0, 0.05, 0.15]:
					var profile := {"cubes": cubes, "parts_hand": hand, "parts_bot": bot}
					var set: Dictionary = sim.compare(profile, ["existing", "parts"], {"hours": hours})
					var line := "[f002] grid cubes %4.1f hand %4.1f bot %4.2f |" % [cubes, hand, bot]
					for rule: String in set:
						var r: Dictionary = set[rule]
						line += " %s: story %s, full %s, starved %s |" % [rule, _hm(r.story_done_s) if r.story_left == 0 else "stuck@" + r.stuck_on, _hm(r.full_at_s), _hm(r.worst_starve_s)]
					print(line)
	sim.restore_game()
	get_tree().quit()


func _hm(s: float) -> String:
	return "never" if s < 0.0 else "%d:%02d" % [int(s) / 3600, (int(s) % 3600) / 60]
