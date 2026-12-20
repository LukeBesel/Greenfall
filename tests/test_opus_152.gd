extends GutTest
## O152 regression: painted zones that split and rejoin across save round trips keep one
## completion cue per finished connected patch, credit no tile twice and lose none.
## Small slice of tools/opus/o152/split_rejoin.gd (all 8 scripts, 4 seeds = all 4 gap classes).

const Probe := preload("res://tools/opus/o152/split_rejoin.gd")


func test_split_and_rejoin_across_saves_keep_the_ledger() -> void:
	var p := Probe.new()
	add_child(p)
	for hot: bool in [false, true]:
		var totals: Dictionary = p.measure(4, "base", hot, false)
		for name: String in totals:
			var tt: Dictionary = totals[name]
			assert_eq(int(tt["faulty"]), 0, "%s%s: %s" % [name, " hot" if hot else "", str(tt["lines"])])
			assert_gt(int(tt["cues"]), 0, name + " produced completion cues")
	p.free()
