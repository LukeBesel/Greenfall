extends GutTest
## F176: how long a distant painted order waits after the first patch is finished.
## Report: docs/fable/F176.md. Full table: tools/fable/f176/measure.gd.

const Measure := preload("res://tools/fable/f176/measure.gd")
const Probe := preload("res://systems/fable/f176/order_probe.gd")

var g: SphereGrid


func before_all() -> void:
	g = Probe.new_grid()


func _wait(layout: int, rule: String, budget: int = 0) -> Dictionary:
	return Measure.run(g, self, Measure.LAYOUTS[layout], rule, budget, 176, true)


## The reported delay belongs to the earlier rule (the whole group sweeps two rings first).
func test_the_reported_delay_is_the_whole_group_staying() -> void:
	var stay := _wait(1, "stay")
	gut.p("2 cleaners, order 8 rings away, whole group stays: %.0f s" % stay.far_wait)
	assert_gt(float(stay.far_wait), 20.0 * 60.0, "over 20 minutes")
	assert_lt(float(stay.far_wait), 40.0 * 60.0)
	assert_gt(int(stay.local_first), 15, "because the two rings beside the patch were cleaned first")


## Today's rule on this base (half the group leaves at once) already removes most of it.
func test_todays_rule_is_far_shorter() -> void:
	var base := _wait(1, "base")
	gut.p("same layout, today's rule: %.0f s" % base.far_wait)
	assert_lt(float(base.far_wait), 8.0 * 60.0)


## What is left: an order with more tiles than half the group still waits for one cleaner.
func test_a_large_order_still_waits_for_one_cleaner_today() -> void:
	var base := _wait(5, "base")
	var sized := _wait(5, "sized")
	gut.p("2 cleaners, 6-tile order 12 rings away: today %.0f s, one cleaner per open tile %.0f s" % [base.far_wait, sized.far_wait])
	assert_gt(float(base.far_wait), 15.0 * 60.0)
	assert_lt(float(sized.far_wait), float(base.far_wait) * 0.7, "sending a cleaner per open tile cuts it by a third or more")


## The sized rule keeps a spare cleaner beside the patch when the order is small.
func test_sized_rule_keeps_spare_cleaners_local() -> void:
	var sized := _wait(3, "sized")
	var all_go := _wait(3, "preempt")
	gut.p("3 cleaners, 2-tile order: sized %.0f s with %d local tiles first, everyone leaves %.0f s with %d" % [sized.far_wait, sized.local_first, all_go.far_wait, all_go.local_first])
	assert_gt(int(sized.local_first), int(all_go.local_first), "the third cleaner worked beside the patch meanwhile")
	assert_lt(float(sized.far_wait), float(all_go.far_wait) + 60.0, "at no real cost to the order")


## A lone cleaner: today one local tile comes first.
func test_lone_cleaner() -> void:
	var base := _wait(0, "base")
	var sized := _wait(0, "sized")
	gut.p("1 cleaner: today %.0f s, sized %.0f s" % [base.far_wait, sized.far_wait])
	assert_lt(float(sized.far_wait), float(base.far_wait), "going at once saves the one local tile")
