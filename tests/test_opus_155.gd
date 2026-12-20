extends GutTest
## O155 regression: Command's "send to the selection" racing the zone's own dispatch while the
## count changes, robots are hired, moved away and back, and saves round-trip. On the O041 ledger
## (L1-L5) plus: no two cleaners share a job, no sent robot drives to a tile another holds, every
## painted tile finishes. Small slice of tools/opus/o155/dispatch_fuzz.gd.

const Probe := preload("res://tools/opus/o155/dispatch_fuzz.gd")


func test_orders_and_zone_dispatch_never_share_or_lose_a_tile() -> void:
	var p := Probe.new()
	add_child(p)
	var tot: Dictionary = p.measure(6, "base", false)
	assert_eq(int(tot["faulty"]), 0, str(tot["lines"]))
	assert_eq(int(tot["orphans"]), 0)
	assert_eq(int(tot["outcome"].get("stolen", 0)), 0)
	assert_eq(int(tot["outcome"].get("diverted", 0)), 0, str(tot["diverted"]))
	assert_gt(int(tot["sent"]), 0, "some sends went out")
	p.free()
